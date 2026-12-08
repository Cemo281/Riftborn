--!strict
--[[
	WaveService

	Gère les états d'une partie (attente, combat, pause, défaite) et la montée de la difficulté, d'après Data/Waves.
	Gère aussi la réapparition des joueurs : un joueur mort en combat attend la vague suivante,
	et si tous les joueurs sont morts, la partie s'arrête (retour à la vague 1).
	Dans Studio seulement : commande de debug pour sauter à une vague.

	La partie se joue dans la Ville envahie (Workspace.VilleEnvahie.Jeu) : les ennemis sortent
	des portails (Jeu.SpawnPoints), les joueurs apparaissent sur la place (Jeu.PlayerSpawn).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Waves = require(ReplicatedStorage.Shared.Data.Waves)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local EnemyService = require(ServerScriptService.Services.EnemyService)
local CharacterService = require(ServerScriptService.Services.CharacterService)

--[[
	État de la partie, publié en attributs sur ReplicatedStorage. Les attributs sont
	copiés chez tous les clients, même ceux qui arrivent en cours de partie.
		 WaveState   : "Attente" | "Pause" | "Combat" | "Defaite"
		 Wave        : numéro de la vague
		 WaveEndsAt  : fin du compte à rebours (heure serveur), 0 sinon
		 EnemiesLeft : ennemis à tuer dans la vague
]]

local DEFEAT_DURATION = 5 -- secondes d'écran « Défaite » avant la remise à zéro
local JUMP_DELAY = 3 -- secondes de pause avant la vague choisie par la commande de debug
local CHECK_INTERVAL = 0.25 -- secondes entre deux vérifications (fin de vague, défaite, saut)

-- Commande de debug (Studio seulement) :
--   - dans le chat : /vague 12
--   - dans la barre de commande (côté serveur, en Play) :
--     game.ServerScriptService:SetAttribute("DebugWave", 12)
local DEBUG_ATTRIBUTE = "DebugWave"
local DEBUG_CHAT_PREFIX = "/vague"

type Outcome = "Cleared" | "Defeat" | "Jump"

local WaveService = {}

local PLAYER_SPAWN_SPREAD = 6 -- les joueurs apparaissent dans un rayon de 6 studs autour du repère

local spawnPoints: { BasePart } = {}
local arenaCenter = Vector3.zero -- centre de la place (milieu des portails)
local playerSpawn: BasePart
local warnedMissing: { [string]: boolean } = {}
local rng = Random.new()
local currentState = "Attente"
local pendingJump: number? = nil -- vague demandée par la commande de debug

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
	for _, player in Players:GetPlayers() do
		if isAlive(player) then
			return true
		end
	end
	return false
end

-- Fait réapparaître un joueur mort (ou sans personnage). Bloque jusqu'à ce que le personnage existe.
local function respawn(player: Player)
	if player.Parent ~= Players or isAlive(player) then
		return
	end
	CharacterService.load(player) -- en R6, avec l'apparence du joueur
end

local function respawnAllDead()
	for _, player in Players:GetPlayers() do
		respawn(player)
	end
end

-- Pose un personnage qui vient d'apparaître sur la place, un peu décalé (à plusieurs,
-- on n'apparaît pas les uns dans les autres), tourné comme le repère.
local function placeOnSpawn(character: Model)
	local angle = rng:NextNumber(0, math.pi * 2)
	local radius = rng:NextNumber(0, PLAYER_SPAWN_SPREAD)
	local offset = Vector3.new(math.cos(angle) * radius, 3, math.sin(angle) * radius)
	local look = playerSpawn.CFrame.LookVector
	local position = playerSpawn.Position + offset
	character:PivotTo(CFrame.lookAt(position, position + Vector3.new(look.X, 0, look.Z)))
end

-- Mort d'un joueur : hors combat, il revient après Players.RespawnTime.
-- En combat, il attend la vague suivante (respawnAllDead au début de la pause).
local function onCharacterAdded(player: Player, character: Model)
	if character:WaitForChild("HumanoidRootPart", 10) then
		placeOnSpawn(character)
	end
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	humanoid.Died:Connect(function()
		task.delay(Players.RespawnTime, function()
			if player.Character == character and (currentState == "Attente" or currentState == "Pause") then
				respawn(player)
			end
		end)
	end)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	else
		-- Un joueur qui arrive entre directement, même en plein combat.
		respawn(player)
	end
end

-- Ce qui doit interrompre la vague en cours : un saut de debug, ou plus aucun joueur en vie.
local function interruption(): Outcome?
	if pendingJump then
		return "Jump"
	end
	if not hasAlivePlayer() then
		return "Defeat"
	end
	return nil
end

-- Attend `duration` secondes, ou moins si la vague est interrompue.
local function waitOrInterrupt(duration: number): Outcome?
	local endsAt = os.clock() + duration
	repeat
		local outcome = interruption()
		if outcome then
			return outcome
		end
		task.wait(math.min(CHECK_INTERVAL, math.max(0, endsAt - os.clock())))
	until os.clock() >= endsAt
	return interruption()
end

-- Un portail au hasard, un peu décalé, tourné vers le centre de la place.
local function randomSpawnCFrame(): CFrame
	local point = spawnPoints[rng:NextInteger(1, #spawnPoints)]
	local position = point.Position + Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
	return CFrame.lookAt(position, Vector3.new(arenaCenter.X, position.Y, arenaCenter.Z))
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
local function runWave(wave: number): Outcome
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
				randomSpawnCFrame(),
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

-- Pause avant une vague. Interrompue par un saut de debug, ou si plus personne n'est connecté.
local function runPause(wave: number, delay: number): Outcome?
	setState("Pause", wave, workspace:GetServerTimeNow() + delay)
	local endsAt = os.clock() + delay
	while os.clock() < endsAt do
		if pendingJump then
			return "Jump"
		end
		if #Players:GetPlayers() == 0 then
			return "Defeat"
		end
		task.wait(CHECK_INTERVAL)
	end
	return nil
end

-- Défaite : ennemis retirés, écran de défaite, puis tout le monde revient (retour à l'Attente).
local function runDefeat(wave: number)
	EnemyService.clearAll()
	setEnemiesLeft(0)
	setState("Defaite", wave)
	print(("[Vagues] défaite à la vague %d"):format(wave))
	task.wait(DEFEAT_DURATION)
	respawnAllDead()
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

-- Boucle principale : attente -> (pause -> combat) x vagues -> défaite -> attente.
local function runGame()
	while true do
		setState("Attente", 0)
		setEnemiesLeft(0)
		while not hasAlivePlayer() do
			task.wait(0.5)
		end

		local wave = 1
		local delay = Waves.FIRST_WAVE_DELAY
		if pendingJump then
			wave = takeJump()
			delay = JUMP_DELAY
		end

		while true do
			-- Les joueurs morts pendant la vague précédente reviennent pour la suivante.
			respawnAllDead()
			local outcome = runPause(wave, delay)
			if not outcome then
				respawnAllDead() -- mort pendant la pause (chute…) : il ne rate pas la vague
				setState("Combat", wave)
				outcome = runWave(wave)
			end

			if outcome == "Defeat" then
				runDefeat(wave)
				break
			elseif outcome == "Jump" then
				wave = takeJump()
				delay = JUMP_DELAY
			else
				wave += 1
				delay = Waves.PAUSE_DURATION
			end
		end
	end
end

-- Demande de saut, validée (nombre entier >= 1). Ignorée hors de Studio.
local function requestJump(value: any)
	if not RunService:IsStudio() then
		return
	end
	local wave = tonumber(value)
	if not wave or wave < 1 or wave % 1 ~= 0 then
		warn(("[Vagues] debug : vague invalide (%s)"):format(tostring(value)))
		return
	end
	pendingJump = wave
end

local function setupDebugCommand()
	if not RunService:IsStudio() then
		return
	end

	ServerScriptService:SetAttribute(DEBUG_ATTRIBUTE, 0)
	ServerScriptService:GetAttributeChangedSignal(DEBUG_ATTRIBUTE):Connect(function()
		local value = ServerScriptService:GetAttribute(DEBUG_ATTRIBUTE)
		if value and value ~= 0 then
			requestJump(value)
			ServerScriptService:SetAttribute(DEBUG_ATTRIBUTE, 0)
		end
	end)

	local function listen(player: Player)
		player.Chatted:Connect(function(message)
			local prefix, argument = message:match("^(%S+)%s+(%S+)")
			if prefix and prefix:lower() == DEBUG_CHAT_PREFIX then
				requestJump(argument)
			end
		end)
	end
	Players.PlayerAdded:Connect(listen)
	for _, player in Players:GetPlayers() do
		listen(player)
	end
	print("[Vagues] debug Studio : « /vague N » dans le chat pour sauter à la vague N")
end

function WaveService.init()
	local jeu = workspace:WaitForChild("VilleEnvahie"):WaitForChild("Jeu")
	local sum = Vector3.zero
	for _, point in (jeu:WaitForChild("SpawnPoints")):GetChildren() do
		if point:IsA("BasePart") then
			table.insert(spawnPoints, point)
			sum += point.Position
		end
	end
	assert(#spawnPoints > 0, "Aucun portail dans VilleEnvahie.Jeu.SpawnPoints")
	arenaCenter = sum / #spawnPoints
	playerSpawn = jeu:WaitForChild("PlayerSpawn") :: BasePart

	-- La réapparition est gérée ici (un mort en combat attend la vague suivante).
	Players.CharacterAutoLoads = false
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	setupDebugCommand()
	task.spawn(runGame)
end

return WaveService
