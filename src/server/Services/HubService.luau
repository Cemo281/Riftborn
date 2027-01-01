--!strict
--[[
	HubService

	Le Nexus (hub) côté serveur :
	- Arrivée : un joueur qui rejoint apparaît à `Nexus.Jeu.PlayerSpawn`, avec `Zone = "Nexus"`.
	  Rues étroites : chaque point d'apparition (décalé au hasard) est vérifié avant d'y poser
	  le personnage : place libre pour son corps, sol à la hauteur du spawn (pas un toit), aucun
	  mur entre lui et le repère. Sinon on en tire un autre, et en dernier recours le repère même.
	- Vide : un joueur du Nexus qui tombe revient au spawn, sans mourir.
	- Réapparition : mort au Nexus -> retour au Nexus après Players.RespawnTime. En mission,
	  WaveService décide (le mort attend la vague suivante).
	- Portails de mission (`Nexus.Jeu.Portails.<id>`, config dans Data/Missions) : un joueur vivant
	  dans le cercle (`Zone`) d'un portail ouvert lance un compte à rebours, remis à zéro si le
	  cercle se vide. À 0, les joueurs du cercle partent ensemble dans leur propre serveur
	  (TravelService) : le vaisseau posé sur le cercle décolle (`Envol`, scène côté client), et le
	  portail rouvre quand le suivant est posé. Dans Studio, la mission se joue
	  dans le même serveur : une seule à la fois, et les portails sont alors « en mission ».
	- Fin de mission : WaveService rend ses joueurs, qui reviennent au Nexus.
	- « Rentrer au Nexus » (Remote `ReturnToNexus`) : un joueur de la mission, vivant ou mort, la
	  quitte et revient au Nexus. Ce qu'il a gagné est déjà dans ses données : il le garde.

	Attributs écrits (contrats du tour 4, docs/PARALLELE.md) :
	- sur chaque Player : `Zone` = "Nexus" | "Mission".
	- sur chaque Model de portail : `Nom`, `Etat` ("Libre" | "Decompte" | "Decollage" | "EnMission" | "Scelle"),
	  `Decompte` (secondes restantes), `Joueurs` (nombre dans le cercle), `JoueursMax`,
	  `Envol` (heure serveur du dernier décollage).
	- sur chaque Player : `EnVol` = id du portail pendant le décollage, nil sinon.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Ship = require(ReplicatedStorage.Shared.Data.Ship)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RateLimit = require(ServerScriptService.Util.RateLimit)
local CharacterService = require(ServerScriptService.Services.CharacterService)
local TravelService = require(ServerScriptService.Services.TravelService)
local WaveService = require(ServerScriptService.Services.WaveService)

local SPAWN_SPREAD = 5 -- les joueurs apparaissent dans un rayon de 5 studs autour du repère
local SPAWN_TRIES = 12 -- points tirés au hasard avant de prendre le repère lui-même
local ROOT_HEIGHT = 3 -- hauteur de la racine R6 au-dessus du sol
local BODY_SIZE = Vector3.new(4, 5, 3) -- place à laisser libre pour un corps R6 (un peu large)
local GROUND_TOLERANCE = 3 -- écart de hauteur admis entre le sol trouvé et le repère
local VOID_DEPTH = 40 -- un joueur à plus de 40 studs sous le spawn est tombé dans le vide
local TICK = 0.1 -- secondes entre deux vérifications (vide, cercles des portails)
local ZONE_HEIGHT = 6 -- hauteur au-dessus du cercle où l'on compte encore le joueur (comme le client)
local RETURN_INTERVAL = 2 -- secondes au moins entre deux demandes « Rentrer au Nexus »

local HubService = {}

type Portal = {
	id: string,
	model: Model,
	zone: BasePart,
	mission: Missions.MissionConfig,
	endsAt: number?, -- fin du compte à rebours en cours (os.clock), nil sinon
	reopensAt: number, -- le vaisseau suivant est posé (os.clock)
}

local playerSpawn: BasePart
local portals: { Portal } = {}
local rng = Random.new()
local returnLimiter = RateLimit.new()

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function isAlive(player: Player): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function isInMissionZone(player: Player): boolean
	return player:GetAttribute("Zone") == "Mission"
end

-- Décor solide seulement : les personnages et ce qui ne se touche pas ne comptent pas.
local function sceneryFilter(): { Instance }
	local ignored: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignored, player.Character)
		end
	end
	return ignored
end

-- Hauteur du sol du spawn : le dessus du repère s'il est solide, sinon le sol sous lui.
local function spawnFloorY(ignored: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true
	local origin = playerSpawn.Position + Vector3.new(0, playerSpawn.Size.Y / 2 + 0.5, 0)
	local hit = workspace:Raycast(origin, Vector3.new(0, -20, 0), params)
	return if hit then hit.Position.Y else playerSpawn.Position.Y + playerSpawn.Size.Y / 2
end

-- Point libre pour une racine posée en `position` ? Sol à la hauteur `floorY` juste dessous
-- (pas un toit, pas un trou), corps sans contact avec le décor, aucun mur depuis le repère.
local function isClear(position: Vector3, floorY: number, ignored: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true
	local ground = workspace:Raycast(position, Vector3.new(0, -(ROOT_HEIGHT + GROUND_TOLERANCE + 1), 0), params)
	if not ground or math.abs(ground.Position.Y - floorY) > GROUND_TOLERANCE then
		return false
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignored
	overlap.RespectCanCollide = true
	local body = CFrame.new(ground.Position + Vector3.new(0, BODY_SIZE.Y / 2 + 0.3, 0))
	if #workspace:GetPartBoundsInBox(body, BODY_SIZE, overlap) > 0 then
		return false
	end
	local from = Vector3.new(playerSpawn.Position.X, position.Y, playerSpawn.Position.Z)
	return workspace:Raycast(from, position - from, params) == nil
end

-- Pose un personnage au spawn du Nexus, un peu décalé, tourné comme le repère.
local function placeAtNexus(character: Model)
	local ignored = sceneryFilter()
	local floorY = spawnFloorY(ignored)
	local center = Vector3.new(playerSpawn.Position.X, floorY + ROOT_HEIGHT, playerSpawn.Position.Z)
	local position = center
	for _ = 1, SPAWN_TRIES do
		local angle = rng:NextNumber(0, math.pi * 2)
		local radius = rng:NextNumber(0, SPAWN_SPREAD)
		local candidate = center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		if isClear(candidate, floorY, ignored) then
			position = candidate
			break
		end
	end
	local look = playerSpawn.CFrame.LookVector
	local target = CFrame.lookAt(position, position + Vector3.new(look.X, 0, look.Z))
	-- On place la racine (le pivot du personnage peut être ailleurs, sa tête par exemple).
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		character:PivotTo(target * root.CFrame:ToObjectSpace(character:GetPivot()))
		root.AssemblyLinearVelocity = Vector3.zero
	else
		character:PivotTo(target)
	end
end

-- Ramène des joueurs au Nexus (fin de mission) : vivants téléportés, morts réapparus.
local function sendToNexus(players: { Player })
	if TravelService.isMissionServer() then
		TravelService.goHome(players) -- le Nexus est sur un autre serveur
		return
	end
	for _, player in players do
		if player.Parent == Players then
			player:SetAttribute("Zone", "Nexus")
			if isAlive(player) and player.Character then
				placeAtNexus(player.Character)
			else
				task.spawn(CharacterService.load, player)
			end
		end
	end
end

-- Demande du client : quitter la mission. Le serveur vérifie tout, le client ne choisit rien.
local function onReturnRequest(player: Player)
	if not returnLimiter:tryUse(player, RETURN_INTERVAL) then
		return
	end
	if WaveService.leaveMission(player) then
		sendToNexus({ player })
	end
end

-- Nouveau personnage : posé au Nexus ou sur la place de la mission selon la zone du joueur.
local function onCharacterAdded(player: Player, character: Model)
	if character:WaitForChild("HumanoidRootPart", 10) then
		if isInMissionZone(player) and WaveService.isInMission(player) then
			WaveService.placeOnSpawn(character)
		else
			player:SetAttribute("Zone", "Nexus")
			placeAtNexus(character)
		end
	end
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	humanoid.Died:Connect(function()
		task.delay(Players.RespawnTime, function()
			if player.Parent ~= Players or player.Character ~= character then
				return
			end
			-- Mission finie sur son serveur : il est en route vers le Nexus.
			if TravelService.isMissionServer() and not WaveService.isInMission(player) then
				return
			end
			-- En mission, le mort attend la vague suivante (WaveService le fait revenir).
			if WaveService.isInMission(player) and not WaveService.canRespawnNow() then
				return
			end
			CharacterService.load(player)
		end)
	end)
end

local function onPlayerAdded(player: Player)
	local onMission = TravelService.receive(player)
	player:SetAttribute("Zone", if onMission then "Mission" else "Nexus")
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if onMission then
		return -- la mission le fait apparaître quand le groupe est là
	end
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	else
		CharacterService.load(player)
	end
end

-- Le point est-il dans le cercle ? Même règle que PortalController (cylindre d'axe X, ou bloc).
local function isInside(zone: BasePart, position: Vector3): boolean
	local localPos = zone.CFrame:PointToObjectSpace(position)
	local size = zone.Size
	if zone:IsA("Part") and zone.Shape == Enum.PartType.Cylinder then
		local radius = math.min(size.Y, size.Z) / 2
		return math.abs(localPos.X) <= size.X / 2 + ZONE_HEIGHT
			and Vector2.new(localPos.Y, localPos.Z).Magnitude <= radius
	end
	return math.abs(localPos.X) <= size.X / 2
		and math.abs(localPos.Z) <= size.Z / 2
		and math.abs(localPos.Y) <= size.Y / 2 + ZONE_HEIGHT
end

-- Joueurs vivants du Nexus dans le cercle d'un portail.
local function playersInCircle(portal: Portal): { Player }
	local found: { Player } = {}
	for _, player in Players:GetPlayers() do
		local root = getRoot(player)
		if
			root
			and isAlive(player)
			and not isInMissionZone(player)
			and not TravelService.isTraveling(player)
			and player:GetAttribute("EnVol") == nil
			and isInside(portal.zone, root.Position)
		then
			table.insert(found, player)
		end
	end
	return found
end

local function setPortal(portal: Portal, state: string, countdown: number, count: number)
	local model = portal.model
	model:SetAttribute("Etat", state)
	model:SetAttribute("Decompte", countdown)
	model:SetAttribute("Joueurs", count)
end

-- Passager du vaisseau : immobile (caché chez les joueurs) jusqu'à son débarquement.
local function setBoarded(player: Player, portalId: string?)
	player:SetAttribute("EnVol", portalId)
	local root = getRoot(player)
	if root then
		root.Anchored = portalId ~= nil
	end
end

-- Départ raté : le joueur revient au spawn (dans le cercle, le compte à rebours repartirait seul).
local function disembark(player: Player)
	setBoarded(player, nil)
	if player.Character then
		placeAtNexus(player.Character)
	end
end

-- Envoie d'avance au joueur la place de la mission : décor et lumières sont prêts quand il saute.
local function preloadMission(player: Player, mission: Missions.MissionConfig)
	local map = workspace:FindFirstChild(mission.map)
	local jeu = map and map:FindFirstChild("Jeu")
	local spawnPoint = jeu and jeu:FindFirstChild("PlayerSpawn")
	if spawnPoint and spawnPoint:IsA("BasePart") then
		local ok, err = pcall(player.RequestStreamAroundAsync, player, spawnPoint.Position, 10)
		if not ok then
			warn("[Nexus] préchargement de la mission : " .. tostring(err))
		end
	end
end

-- Le vaisseau décolle avec le groupe, puis la mission commence (autre serveur, ou ici dans Studio).
local function takeOff(portal: Portal, group: { Player })
	portal.reopensAt = os.clock() + Ship.RETURN_TIME
	for _, player in group do
		setBoarded(player, portal.id)
	end
	portal.model:SetAttribute("Envol", workspace:GetServerTimeNow())
	setPortal(portal, "Decollage", 0, #group)

	if TravelService.isEnabled() then
		for _, player in group do
			local connection: RBXScriptConnection
			connection = player:GetAttributeChangedSignal("Voyage"):Connect(function()
				if player:GetAttribute("Voyage") == "Echec" then
					connection:Disconnect()
					disembark(player)
				end
			end)
		end
		TravelService.depart(portal.id, group, Ship.SEND_DELAY)
		return
	end
	for _, player in group do
		task.spawn(preloadMission, player, portal.mission)
	end
	task.delay(Ship.DEPART_TIME, function()
		local present: { Player } = {}
		for _, player in group do
			if player.Parent == Players then
				setBoarded(player, nil)
				table.insert(present, player)
			end
		end
		if #present > 0 and not WaveService.startMission(portal.id, present) then
			for _, player in present do
				disembark(player)
			end
		end
	end)
end

-- Met à jour un portail ; lance la mission quand son compte à rebours arrive à 0.
local function updatePortal(portal: Portal)
	local mission = portal.mission
	if mission.sealed then
		portal.endsAt = nil
		setPortal(portal, "Scelle", 0, 0)
		return
	end
	if os.clock() < portal.reopensAt then
		return -- le vaisseau est parti, le suivant arrive
	end
	local inside = playersInCircle(portal)
	if WaveService.isRunning() then
		portal.endsAt = nil
		setPortal(portal, "EnMission", 0, #inside)
		return
	end
	if #inside == 0 then
		portal.endsAt = nil
		setPortal(portal, "Libre", 0, 0)
		return
	end

	local now = os.clock()
	local endsAt = portal.endsAt
	if not endsAt then
		endsAt = now + mission.countdown
		portal.endsAt = endsAt
	end
	local left = math.max(0, (endsAt :: number) - now)
	if left > 0 then
		setPortal(portal, "Decompte", math.ceil(left), #inside)
		return
	end

	-- Départ : les premiers arrivés dans la limite des places.
	portal.endsAt = nil
	local group = table.move(inside, 1, math.min(#inside, mission.maxPlayers), 1, {})
	takeOff(portal, group)
end

-- Un joueur du Nexus tombé dans le vide revient au spawn (sans mourir).
local function catchFallers()
	local limit = playerSpawn.Position.Y - VOID_DEPTH
	for _, player in Players:GetPlayers() do
		if not isInMissionZone(player) and isAlive(player) then
			local root = getRoot(player)
			if root and root.Position.Y < limit and player.Character then
				placeAtNexus(player.Character)
			end
		end
	end
end

local function loadPortals(jeu: Instance)
	local folder = jeu:WaitForChild("Portails", 10)
	if not folder then
		warn("[Nexus] Nexus.Jeu.Portails introuvable : aucun portail de mission")
		return
	end
	for id, mission in Missions do
		local model = folder:FindFirstChild(id)
		local zone = model and model:FindFirstChild("Zone", true)
		if model and model:IsA("Model") and zone and zone:IsA("BasePart") then
			model:SetAttribute("Nom", mission.displayName)
			model:SetAttribute("JoueursMax", mission.maxPlayers)
			local portal: Portal =
				{ id = id, model = model, zone = zone, mission = mission, endsAt = nil, reopensAt = 0 }
			table.insert(portals, portal)
			setPortal(portal, if mission.sealed then "Scelle" else "Libre", 0, 0)
		else
			warn(("[Nexus] portail %s (Model avec une Part Zone) introuvable"):format(id))
		end
	end
end

function HubService.init()
	local jeu = workspace:WaitForChild("Nexus"):WaitForChild("Jeu")
	playerSpawn = jeu:WaitForChild("PlayerSpawn") :: BasePart
	loadPortals(jeu)

	WaveService.setReturnHandler(sendToNexus)
	Remotes.get("ReturnToNexus").OnServerEvent:Connect(onReturnRequest)

	-- Les apparitions sont gérées ici et dans WaveService (un mort en combat attend la vague suivante).
	Players.CharacterAutoLoads = false
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	task.spawn(function()
		while true do
			catchFallers()
			for _, portal in portals do
				updatePortal(portal)
			end
			task.wait(TICK)
		end
	end)
end

return HubService
