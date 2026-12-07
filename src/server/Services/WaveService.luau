--!strict
--[[
	WaveService

	Gère les états d'une partie (attente, combat, pause, fin) et la montée de la difficulté, d'après Data/Waves.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Waves = require(ReplicatedStorage.Shared.Data.Waves)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local EnemyService = require(ServerScriptService.Services.EnemyService)

--[[
	État de la partie, publié en attributs sur ReplicatedStorage. Les attributs sont
	copiés chez tous les clients, même ceux qui arrivent en cours de partie.
		 WaveState   : "Attente" | "Pause" | "Combat" | "Defaite"
		 Wave        : numéro de la vague
		 WaveEndsAt  : fin du compte à rebours (heure serveur), 0 sinon
		 EnemiesLeft : ennemis à tuer dans la vague
]]

local WaveService = {}

local spawnPoints: { BasePart } = {}
local arenaCenter = Vector3.zero
local warnedMissing: { [string]: boolean } = {}
local rng = Random.new()

local function setState(state: string, wave: number, endsAt: number?)
	ReplicatedStorage:SetAttribute("WaveState", state)
	ReplicatedStorage:SetAttribute("Wave", wave)
	ReplicatedStorage:SetAttribute("WaveEndsAt", endsAt or 0)
end

local function setEnemiesLeft(count: number)
	ReplicatedStorage:SetAttribute("EnemiesLeft", count)
end

local function hasAlivePlayer(): boolean
	for _, player in Players:GetPlayers() do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			return true
		end
	end
	return false
end

-- Un point d'apparition au hasard, un peu décalé, tourné vers le centre de l'arène.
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

-- Joue une vague jusqu'à ce que tous ses ennemis soient morts.
local function runWave(wave: number)
	local config = Waves.get(wave)
	local queue = buildQueue(wave)
	local remaining = #queue
	setEnemiesLeft(remaining)

	local nextIndex = 1
	while remaining > 0 do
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
			task.wait(0.25)
		end
	end
end

-- Boucle principale : attente -> (pause -> combat) x vagues.
-- T2.8 : la mort des joueurs arrêtera la partie.
local function runGame()
	while true do
		setState("Attente", 0)
		setEnemiesLeft(0)
		while not hasAlivePlayer() do
			task.wait(0.5)
		end

		local wave = 1
		local delay = Waves.FIRST_WAVE_DELAY
		while true do
			setState("Pause", wave, workspace:GetServerTimeNow() + delay)
			task.wait(delay)
			setState("Combat", wave)
			runWave(wave)
			wave += 1
			delay = Waves.PAUSE_DURATION
		end
	end
end

function WaveService.init()
	local arena = workspace:WaitForChild("Arena") :: Model
	arenaCenter = arena:GetPivot().Position
	for _, point in (arena:WaitForChild("SpawnPoints")):GetChildren() do
		if point:IsA("BasePart") then
			table.insert(spawnPoints, point)
		end
	end
	assert(#spawnPoints > 0, "Aucun point d'apparition dans Arena.SpawnPoints")

	task.spawn(runGame)
end

return WaveService
