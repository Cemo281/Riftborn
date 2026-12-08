--!strict
--[[
	HubService

	Le Nexus (hub) côté serveur :
	- Arrivée : un joueur qui rejoint apparaît à `Nexus.Jeu.PlayerSpawn`, avec `Zone = "Nexus"`.
	- Vide : un joueur du Nexus qui tombe revient au spawn, sans mourir.
	- Réapparition : mort au Nexus -> retour au Nexus après Players.RespawnTime. En mission,
	  WaveService décide (le mort attend la vague suivante).
	- Portails de mission (`Nexus.Jeu.Portails.<id>`, config dans Data/Missions) : un joueur vivant
	  dans le cercle (`Zone`) d'un portail ouvert lance un compte à rebours, remis à zéro si le
	  cercle se vide. À 0, les joueurs du cercle partent ensemble (WaveService.startMission).
	  Une seule mission à la fois : pendant une mission, les portails sont « en mission ».
	- Fin de mission : WaveService rend ses joueurs, qui reviennent au Nexus.

	Attributs écrits (contrats du tour 4, docs/PARALLELE.md) :
	- sur chaque Player : `Zone` = "Nexus" | "Mission".
	- sur chaque Model de portail : `Nom`, `Etat` ("Libre" | "Decompte" | "EnMission" | "Scelle"),
	  `Decompte` (secondes restantes), `Joueurs` (nombre dans le cercle), `JoueursMax`.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local CharacterService = require(ServerScriptService.Services.CharacterService)
local WaveService = require(ServerScriptService.Services.WaveService)

local SPAWN_SPREAD = 5 -- les joueurs apparaissent dans un rayon de 5 studs autour du repère
local VOID_DEPTH = 40 -- un joueur à plus de 40 studs sous le spawn est tombé dans le vide
local TICK = 0.1 -- secondes entre deux vérifications (vide, cercles des portails)
local ZONE_HEIGHT = 6 -- hauteur au-dessus du cercle où l'on compte encore le joueur (comme le client)

local HubService = {}

type Portal = {
	id: string,
	model: Model,
	zone: BasePart,
	mission: Missions.MissionConfig,
	endsAt: number?, -- fin du compte à rebours en cours (os.clock), nil sinon
}

local playerSpawn: BasePart
local portals: { Portal } = {}
local rng = Random.new()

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

-- Pose un personnage au spawn du Nexus, un peu décalé, tourné comme le repère.
local function placeAtNexus(character: Model)
	local angle = rng:NextNumber(0, math.pi * 2)
	local radius = rng:NextNumber(0, SPAWN_SPREAD)
	local position = playerSpawn.Position + Vector3.new(math.cos(angle) * radius, 3, math.sin(angle) * radius)
	local look = playerSpawn.CFrame.LookVector
	character:PivotTo(CFrame.lookAt(position, position + Vector3.new(look.X, 0, look.Z)))
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

-- Ramène des joueurs au Nexus (fin de mission) : vivants téléportés, morts réapparus.
local function sendToNexus(players: { Player })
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
			-- En mission, le mort attend la vague suivante (WaveService le fait revenir).
			if WaveService.isInMission(player) and not WaveService.canRespawnNow() then
				return
			end
			CharacterService.load(player)
		end)
	end)
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("Zone", "Nexus")
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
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
		if root and isAlive(player) and not isInMissionZone(player) and isInside(portal.zone, root.Position) then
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

-- Met à jour un portail ; lance la mission quand son compte à rebours arrive à 0.
local function updatePortal(portal: Portal)
	local mission = portal.mission
	if mission.sealed then
		portal.endsAt = nil
		setPortal(portal, "Scelle", 0, 0)
		return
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
	if WaveService.startMission(portal.id, group) then
		setPortal(portal, "EnMission", 0, #inside)
	else
		setPortal(portal, "Libre", 0, #inside)
	end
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
			local portal: Portal = { id = id, model = model, zone = zone, mission = mission, endsAt = nil }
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
