--!strict
--[[
	WaveService

	Joue une mission : les états d'une partie (attente, combat, pause, défaite) et la montée de la
	difficulté, d'après Data/Waves. Une seule mission à la fois par serveur, pour un groupe de
	joueurs choisi au départ (le cercle d'un portail du Nexus, voir HubService). Dans le jeu publié,
	chaque groupe a son propre serveur (voir TravelService).
	Gère aussi la réapparition des joueurs de la mission : un joueur mort en combat attend la vague
	suivante, et si tous sont morts, la mission échoue et ils reviennent au Nexus.
	Un joueur peut quitter la mission (`leaveMission`, bouton « Rentrer au Nexus ») : les autres
	continuent ; s'il était le dernier, la mission s'arrête sans écran de défaite.
	Dans Studio seulement : commande de debug pour lancer une mission à une vague donnée.

	La mission se joue dans la map de Data/Missions (ex. Workspace.VilleEnvahie.Jeu) : les ennemis
	sortent des portails (Jeu.SpawnPoints), les joueurs apparaissent sur la place (Jeu.PlayerSpawn).
	Les joueurs de la mission ont l'attribut `Zone = "Mission"` (les ennemis ne visent qu'eux).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Ship = require(ReplicatedStorage.Shared.Data.Ship)
local Waves = require(ReplicatedStorage.Shared.Data.Waves)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local EnemyService = require(ServerScriptService.Services.EnemyService)
local EnemyAI = require(ServerScriptService.Enemies.EnemyAI)
local CharacterService = require(ServerScriptService.Services.CharacterService)
local DropService = require(ServerScriptService.Services.DropService)

--[[
	État de la partie, publié en attributs sur ReplicatedStorage. Les attributs sont
	copiés chez tous les clients, même ceux qui arrivent en cours de partie.
		 WaveState   : "Attente" (aucune mission) | "Pause" | "Combat" | "Defaite"
		 Wave        : numéro de la vague
		 WaveEndsAt  : fin du compte à rebours (heure serveur), 0 sinon
		 EnemiesLeft : ennemis à tuer dans la vague
]]

local DEFEAT_DURATION = 5 -- secondes d'écran « Défaite » avant le retour au Nexus
local JUMP_DELAY = 3 -- secondes de pause avant la vague choisie par la commande de debug
local CHECK_INTERVAL = 0.25 -- secondes entre deux vérifications (fin de vague, défaite, saut)
local AFTER_DROP = 3 -- secondes entre la fin du largage et la vague
-- Places des joueurs autour du repère (x, z), dans l'ordre du saut : les premiers derrière, ils
-- voient les suivants atterrir devant eux. Assez loin pour ne pas se toucher.
local PLAYER_SPOTS = { Vector2.new(3, 3), Vector2.new(-3, 3), Vector2.new(3, -3), Vector2.new(-3, -3) }

-- Commande de debug (Studio seulement) : lance une mission à la vague N avec le joueur qui la tape
-- (ou, en pleine mission, saute à la vague N) :
--   - dans le chat : /vague 12
--   - dans la barre de commande (côté serveur, en Play) :
--     game.ServerScriptService:SetAttribute("DebugWave", 12)   (avec le premier joueur)
local DEBUG_ATTRIBUTE = "DebugWave"
local DEBUG_CHAT_PREFIX = "/vague"

type Outcome = "Cleared" | "Defeat" | "Jump" | "Abandon"

-- Repères d'une map de mission (lus une fois).
type MapInfo = {
	spawnPoints: { BasePart },
	center: Vector3, -- milieu des portails ennemis
	playerSpawn: BasePart,
}

local WaveService = {}

local maps: { [string]: MapInfo } = {}
local warnedMissing: { [string]: boolean } = {}
local rng = Random.new()
local currentState = "Attente"
local pauseEndsAt = 0 -- fin de la pause en cours (os.clock)
local pendingJump: number? = nil -- vague demandée par la commande de debug

-- Mission en cours (nil = aucune).
local currentMap: MapInfo? = nil
local missionPlayers: { Player } = {}
local enrolled: { [number]: boolean } = {} -- UserId déjà entrés dans la mission en cours

-- Appelé à la fin d'une mission avec ses joueurs encore connectés (HubService les ramène au Nexus).
local returnHandler: ((players: { Player }) -> ())? = nil

local function setState(state: string, wave: number, endsAt: number?)
	currentState = state
	ReplicatedStorage:SetAttribute("WaveState", state)
	ReplicatedStorage:SetAttribute("Wave", wave)
	ReplicatedStorage:SetAttribute("WaveEndsAt", endsAt or 0)
end

local function setEnemiesLeft(count: number)
	ReplicatedStorage:SetAttribute("EnemiesLeft", count)
end

local function isAlive(player: Player): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function hasAlivePlayer(): boolean
	for _, player in missionPlayers do
		if isAlive(player) then
			return true
		end
	end
	return false
end

-- Fait réapparaître un joueur mort (ou sans personnage). Bloque jusqu'à ce que le personnage existe.
-- HubService le pose ensuite au bon endroit (CharacterAdded).
local function respawn(player: Player)
	if player.Parent ~= Players or isAlive(player) then
		return
	end
	CharacterService.load(player) -- en R6, avec l'apparence du joueur
end

local function respawnAllDead()
	for _, player in table.clone(missionPlayers) do
		respawn(player)
	end
end

-- Lit (une fois) les repères d'une map. Renvoie nil si la map n'est pas dans la place.
local function loadMap(mapName: string): MapInfo?
	local cached = maps[mapName]
	if cached then
		return cached
	end
	local map = workspace:FindFirstChild(mapName)
	local jeu = map and map:FindFirstChild("Jeu")
	local spawnFolder = jeu and jeu:FindFirstChild("SpawnPoints")
	local playerSpawn = jeu and jeu:FindFirstChild("PlayerSpawn")
	if not (spawnFolder and playerSpawn and playerSpawn:IsA("BasePart")) then
		return nil
	end
	local points: { BasePart } = {}
	local sum = Vector3.zero
	for _, point in spawnFolder:GetChildren() do
		if point:IsA("BasePart") then
			table.insert(points, point)
			sum += point.Position
		end
	end
	if #points == 0 then
		return nil
	end
	local info: MapInfo = { spawnPoints = points, center = sum / #points, playerSpawn = playerSpawn }
	maps[mapName] = info
	return info
end

-- Pose un personnage sur la place de la mission, un peu décalé (à plusieurs, on n'apparaît
-- pas les uns dans les autres), tourné comme le repère.
function WaveService.placeOnSpawn(character: Model)
	local map = currentMap
	if not map then
		return
	end
	local spawn = map.playerSpawn
	local look = spawn.CFrame.LookVector
	local player = Players:GetPlayerFromCharacter(character)
	local index = player and table.find(missionPlayers, player) or 1
	local spot = PLAYER_SPOTS[(index - 1) % #PLAYER_SPOTS + 1]
	local flat = CFrame.lookAt(Vector3.zero, Vector3.new(look.X, 0, look.Z))
	local position = spawn.Position + flat * Vector3.new(spot.X, 3, spot.Y)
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

-- Une mission est-elle en cours ?
function WaveService.isRunning(): boolean
	return currentMap ~= nil
end

function WaveService.isInMission(player: Player): boolean
	return table.find(missionPlayers, player) ~= nil
end

-- Un joueur de la mission mort peut-il revenir tout de suite ? (pendant la pause seulement :
-- en combat, il attend la vague suivante)
function WaveService.canRespawnNow(): boolean
	return currentState == "Pause"
end

function WaveService.setReturnHandler(handler: (players: { Player }) -> ())
	returnHandler = handler
end

-- Ce qui doit interrompre la vague en cours : un saut de debug, plus aucun joueur dans la
-- mission (tous rentrés ou partis), ou plus aucun joueur en vie.
local function interruption(): Outcome?
	if pendingJump then
		return "Jump"
	end
	if #missionPlayers == 0 then
		return "Abandon"
	end
	if not hasAlivePlayer() then
		return "Defeat"
	end
	return nil
end

-- Un portail ennemi au hasard, un peu décalé, tourné vers le centre de la place.
local function randomSpawnCFrame(map: MapInfo): CFrame
	local point = map.spawnPoints[rng:NextInteger(1, #map.spawnPoints)]
	local position = point.Position + Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
	return CFrame.lookAt(position, Vector3.new(map.center.X, position.Y, map.center.Z))
end

-- Liste mélangée des ennemis à faire apparaître (le boss en premier).
local function buildQueue(wave: number): { string }
	local config = Waves.get(wave)
	local queue: { string } = {}
	for id, count in config.enemies do
		for _ = 1, count do
			table.insert(queue, id)
		end
	end
	-- Mélange de Fisher-Yates : chaque ordre a la même chance.
	for i = #queue, 2, -1 do
		local j = rng:NextInteger(1, i)
		queue[i], queue[j] = queue[j], queue[i]
	end

	local boss = config.boss
	if boss then
		if Enemies[boss] then
			table.insert(queue, 1, boss)
		elseif not warnedMissing[boss] then
			warnedMissing[boss] = true
			warn(("[Vagues] boss %s pas encore dans Enemies : vague %d sans boss"):format(boss, wave))
		end
	end
	return queue
end

-- Joue une vague jusqu'à ce que tous ses ennemis soient morts, ou qu'elle soit interrompue.
local function runWave(map: MapInfo, wave: number): Outcome
	local config = Waves.get(wave)
	local queue = buildQueue(wave)
	local remaining = #queue
	setEnemiesLeft(remaining)

	local nextIndex = 1
	while remaining > 0 do
		local outcome = interruption()
		if outcome then
			return outcome
		end

		if nextIndex <= #queue and EnemyService.countAlive() < Waves.MAX_ALIVE then
			local model = EnemyService.spawn(
				queue[nextIndex],
				randomSpawnCFrame(map),
				config.healthMultiplier,
				config.damageMultiplier
			)
			nextIndex += 1

			-- Compté une seule fois, qu'il meure ou qu'il disparaisse (chute hors de la carte).
			local counted = false
			local function countDown()
				if counted then
					return
				end
				counted = true
				remaining -= 1
				setEnemiesLeft(remaining)
			end
			local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
			humanoid.Died:Connect(countDown)
			model.Destroying:Connect(countDown)

			task.wait(Waves.SPAWN_INTERVAL)
		else
			task.wait(CHECK_INTERVAL)
		end
	end
	return "Cleared"
end

-- Pause avant une vague. Interrompue par un saut de debug, ou si plus aucun joueur de la mission
-- n'est connecté.
local function runPause(wave: number, delay: number): Outcome?
	setState("Pause", wave, workspace:GetServerTimeNow() + delay)
	pauseEndsAt = os.clock() + delay
	while os.clock() < pauseEndsAt do
		if pendingJump then
			return "Jump"
		end
		if #missionPlayers == 0 then
			return "Abandon"
		end
		task.wait(CHECK_INTERVAL)
	end
	return nil
end

-- La vague attend que le groupe ait sauté.
local function holdForDrop(duration: number)
	local endsAt = os.clock() + duration + AFTER_DROP
	if currentState == "Pause" and endsAt > pauseEndsAt then
		pauseEndsAt = endsAt
		ReplicatedStorage:SetAttribute("WaveEndsAt", workspace:GetServerTimeNow() + duration + AFTER_DROP)
	end
end

-- Saut de debug : la vague en cours est abandonnée, la vague choisie commence après une courte pause.
local function takeJump(): number
	local wave = pendingJump :: number
	pendingJump = nil
	EnemyService.clearAll()
	setEnemiesLeft(0)
	print(("[Vagues] debug : saut à la vague %d"):format(wave))
	return wave
end

-- Fin de mission : ennemis retirés, écran de défaite, puis tout le monde revient au Nexus.
local function endMission(wave: number)
	EnemyService.clearAll()
	setEnemiesLeft(0)
	setState("Defaite", wave)
	print(("[Vagues] défaite à la vague %d"):format(wave))
	task.wait(DEFEAT_DURATION)

	local players = table.clone(missionPlayers)
	for _, player in players do
		DropService.forget(player)
	end
	table.clear(missionPlayers)
	currentMap = nil
	pendingJump = nil
	setState("Attente", 0)
	if returnHandler then
		returnHandler(players)
	end
end

-- Mission abandonnée (plus aucun joueur) : ennemis retirés, portails libres, sans écran de défaite.
local function abandonMission(wave: number)
	EnemyService.clearAll()
	setEnemiesLeft(0)
	table.clear(missionPlayers)
	currentMap = nil
	pendingJump = nil
	setState("Attente", 0)
	print(("[Vagues] mission abandonnée à la vague %d"):format(wave))
end

-- Boucle d'une mission : (pause -> combat) x vagues, jusqu'à la défaite ou l'abandon.
local function runMission(map: MapInfo, startWave: number, firstDelay: number)
	local wave = startWave
	local delay = firstDelay
	while true do
		-- Les joueurs morts pendant la vague précédente reviennent pour la suivante.
		respawnAllDead()
		local outcome = runPause(wave, delay)
		if not outcome then
			respawnAllDead() -- mort pendant la pause (chute…) : il ne rate pas la vague
			setState("Combat", wave)
			outcome = runWave(map, wave)
		end

		if outcome == "Defeat" then
			endMission(wave)
			return
		elseif outcome == "Abandon" then
			abandonMission(wave)
			return
		elseif outcome == "Jump" then
			wave = takeJump()
			delay = JUMP_DELAY
		else
			wave += 1
			delay = Waves.PAUSE_DURATION
		end
	end
end

-- Inscrit un joueur dans la mission en cours, et le pose sur la place s'il est vivant.
-- `drop` : il arrive par le vaisseau (DropService, scène jouée par ShipController).
local function enroll(player: Player, drop: boolean)
	table.insert(missionPlayers, player)
	enrolled[player.UserId] = true
	player:SetAttribute("Zone", "Mission")
	if isAlive(player) and player.Character then
		WaveService.placeOnSpawn(player.Character)
	end
	if drop then
		DropService.expect(player)
	end
end

-- Un joueur du groupe arrive après le début (chargement long, reconnexion). Renvoie false s'il n'y
-- a pas de mission en cours. Déjà passé par cette mission, il attend la vague suivante comme un
-- mort : se déconnecter ne permet pas de revenir plus vite.
function WaveService.joinMission(player: Player): boolean
	if not currentMap or currentState == "Defaite" or player.Parent ~= Players then
		return false
	end
	if table.find(missionPlayers, player) then
		return true
	end
	local returning = enrolled[player.UserId]
	-- Pas de scène en plein combat : son personnage, déjà au sol, serait une cible facile.
	enroll(player, not returning and currentState == "Pause")
	print(("[Vagues] %s rejoint la mission"):format(player.Name))
	if not returning or currentState == "Pause" then
		respawn(player)
	end
	return true
end

-- Lance la mission `missionId` pour ces joueurs (placés sur la place de la map, `Zone = "Mission"`).
-- Renvoie false si une mission est déjà en cours, si la mission est inconnue ou si sa map manque.
function WaveService.startMission(missionId: string, players: { Player }, startWave: number?): boolean
	if currentMap then
		return false
	end
	local mission = Missions[missionId]
	if not mission or #players == 0 then
		return false
	end
	local map = loadMap(mission.map)
	if not map then
		warn(
			("[Vagues] map %s introuvable (Jeu.PlayerSpawn, Jeu.SpawnPoints) : mission %s annulée"):format(
				mission.map,
				missionId
			)
		)
		return false
	end

	currentMap = map
	table.clear(missionPlayers)
	table.clear(enrolled)
	pendingJump = nil
	for _, player in players do
		if player.Parent == Players then
			enroll(player, startWave == nil)
		end
	end
	print(("[Vagues] mission %s lancée pour %d joueur(s)"):format(missionId, #missionPlayers))

	local wave = startWave or 1
	local delay = if startWave then JUMP_DELAY else Waves.FIRST_WAVE_DELAY + Ship.DROP_TIME
	task.spawn(runMission, map, wave, delay)
	return true
end

-- Retire un joueur de la mission (il rentre au Nexus). Renvoie false s'il n'y était pas.
-- La boucle de mission voit qu'il n'y a plus personne et s'arrête d'elle-même.
function WaveService.leaveMission(player: Player): boolean
	local index = table.find(missionPlayers, player)
	if not index then
		return false
	end
	table.remove(missionPlayers, index)
	DropService.forget(player)
	print(("[Vagues] %s rentre au Nexus (%d joueur(s) restent)"):format(player.Name, #missionPlayers))
	return true
end

-- Première mission jouable de Data/Missions (pour la commande de debug).
local function defaultMission(): string?
	for id, mission in Missions do
		if not mission.sealed then
			return id
		end
	end
	return nil
end

-- Commande de debug : en mission, saute à la vague ; sinon, lance une mission à cette vague.
local function requestWave(value: any, player: Player?)
	if not RunService:IsStudio() then
		return
	end
	local wave = tonumber(value)
	if not wave or wave < 1 or wave % 1 ~= 0 then
		warn(("[Vagues] debug : vague invalide (%s)"):format(tostring(value)))
		return
	end
	if currentMap then
		pendingJump = wave
		return
	end
	local starter = player or Players:GetPlayers()[1]
	local missionId = defaultMission()
	if starter and missionId then
		print(("[Vagues] debug : mission %s à la vague %d"):format(missionId, wave))
		WaveService.startMission(missionId, { starter }, wave)
	end
end

local function setupDebugCommand()
	if not RunService:IsStudio() then
		return
	end

	ServerScriptService:SetAttribute(DEBUG_ATTRIBUTE, 0)
	ServerScriptService:GetAttributeChangedSignal(DEBUG_ATTRIBUTE):Connect(function()
		local value = ServerScriptService:GetAttribute(DEBUG_ATTRIBUTE)
		if value and value ~= 0 then
			requestWave(value, nil)
			ServerScriptService:SetAttribute(DEBUG_ATTRIBUTE, 0)
		end
	end)

	local function listen(player: Player)
		player.Chatted:Connect(function(message)
			local prefix, argument = message:match("^(%S+)%s+(%S+)")
			if prefix and prefix:lower() == DEBUG_CHAT_PREFIX then
				requestWave(argument, player)
			end
		end)
	end
	Players.PlayerAdded:Connect(listen)
	for _, player in Players:GetPlayers() do
		listen(player)
	end
	print("[Vagues] debug Studio : « /vague N » dans le chat pour lancer (ou sauter à) la vague N")
end

function WaveService.init()
	setState("Attente", 0)
	setEnemiesLeft(0)
	DropService.setLaunchHandler(holdForDrop)
	-- Un ennemi coincé dans le décor revient à un portail de la mission en cours.
	EnemyAI.setRescuePoint(function(): CFrame?
		local map = currentMap
		return if map then randomSpawnCFrame(map) else nil
	end)
	-- Un joueur qui quitte le serveur quitte la mission.
	Players.PlayerRemoving:Connect(function(player)
		local index = table.find(missionPlayers, player)
		if index then
			table.remove(missionPlayers, index)
		end
	end)
	setupDebugCommand()
end

return WaveService
