--!strict
--[[
	ProgressionService

	XP, niveaux, points de stats (3 par niveau), effets des stats sur le personnage et remise à zéro des stats.

	- Récompenses : à la mort d'un ennemi (EnemyService.Died), chaque joueur en mission
	  (attribut `Zone == "Mission"`) reçoit l'XP et l'or entiers de l'ennemi, × bonus de vague.
	- Données : lues et modifiées seulement par DataService.get / DataService.update.
	- Effets, recopiés en attributs du joueur (le serveur les pose, le client les lit) :
	  `DamageMultiplier` (Force, lu par CombatService), `SpeedMultiplier` (Agilité, lu par
	  MovementController), PV max du personnage (Vitalité). Aussi `Level`, `Points` et
	  `Stat_<Id>` pour l'écran des stats.
	- Debug Studio : « /xp N » (gagner N XP) et « /tuer » (tuer tous les ennemis) dans le chat.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local Progression = require(ReplicatedStorage.Shared.Data.Progression)
local DataService = require(ServerScriptService.Services.DataService)
local EnemyService = require(ServerScriptService.Services.EnemyService)
local RateLimit = require(ServerScriptService.Util.RateLimit)

-- Anti-spam : délai minimal entre deux demandes d'un même joueur (secondes).
local ALLOCATE_INTERVAL = 0.1
local RESET_INTERVAL = 1

local ProgressionService = {}

local allocateLimiter = RateLimit.new()
local resetLimiter = RateLimit.new()

----------------------------------------------------------------------
-- Effets des stats
----------------------------------------------------------------------

-- PV max du personnage. Le pourcentage de PV est gardé : à moitié blessé, on reste à moitié blessé.
-- (Ajouter les PV gagnés permettrait de se soigner sans fin : remise à zéro, puis Vitalité de nouveau.)
local function applyHealth(player: Player, data: Types.PlayerData, fullHeal: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local maxHealth = Progression.maxHealth(data.stats)
	-- Lu avant de changer MaxHealth, qui peut raboter Health.
	local ratio = if humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 1
	humanoid.MaxHealth = maxHealth
	humanoid.Health = if fullHeal then maxHealth else maxHealth * ratio
end

-- Recopie les données utiles en attributs du joueur et applique les effets au personnage.
local function refresh(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	player:SetAttribute("Level", data.level)
	player:SetAttribute("Points", data.points)
	for _, info in Progression.STATS do
		player:SetAttribute("Stat_" .. info.id, data.stats[info.id] or 0)
	end
	player:SetAttribute("DamageMultiplier", Progression.damageMultiplier(data.stats))
	player:SetAttribute("SpeedMultiplier", Progression.speedMultiplier(data.stats))
	applyHealth(player, data, false)
end

local function onCharacterAdded(player: Player, character: Model)
	character:WaitForChild("Humanoid", 10)
	local data = DataService.get(player)
	if data and player.Character == character then
		applyHealth(player, data, true)
	end
end

----------------------------------------------------------------------
-- XP et or
----------------------------------------------------------------------

-- Donne de l'XP et de l'or ; passe autant de niveaux qu'il faut (3 points chacun).
function ProgressionService.give(player: Player, xp: number, gold: number)
	if not DataService.get(player) then
		return
	end
	local levelsGained = 0
	DataService.update(player, function(data)
		data.gold += math.max(math.floor(gold), 0)
		if data.level >= Progression.MAX_LEVEL then
			data.xp = 0
			return
		end
		data.xp += math.max(math.floor(xp), 0)
		while data.level < Progression.MAX_LEVEL and data.xp >= Progression.xpForLevel(data.level) do
			data.xp -= Progression.xpForLevel(data.level)
			data.level += 1
			data.points += Progression.POINTS_PER_LEVEL
			levelsGained += 1
		end
		if data.level >= Progression.MAX_LEVEL then
			data.xp = 0
		end
	end)
	if levelsGained > 0 then
		local data = DataService.get(player) :: Types.PlayerData
		print(("[Progression] %s passe niveau %d (+%d points)"):format(player.Name, data.level, levelsGained * Progression.POINTS_PER_LEVEL))
		refresh(player)
	end
end

-- Récompense d'un ennemi tué, partagée : chaque joueur en mission la reçoit en entier.
local function onEnemyDied(_model: Model, enemyId: string, wave: number)
	local config = Enemies[enemyId]
	if not config then
		return
	end
	local multiplier = Progression.rewardMultiplier(wave)
	local xp = math.round(config.xp * multiplier)
	local gold = math.round(config.gold * multiplier)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Zone") == "Mission" then
			ProgressionService.give(player, xp, gold)
		end
	end
end

----------------------------------------------------------------------
-- Dépense et remise à zéro des points (demandes du client, tout est vérifié)
----------------------------------------------------------------------

local function onAllocateStat(player: Player, statId: any, amount: any)
	local info = Progression.getStat(statId)
	if not info then
		return -- stat inconnue
	end
	if typeof(amount) ~= "number" or amount ~= amount or amount % 1 ~= 0 or amount < 1 then
		return -- pas un entier > 0 (NaN et infini compris)
	end
	local data = DataService.get(player)
	if not data or amount > data.points then
		return -- pas assez de points
	end
	if not allocateLimiter:tryUse(player, ALLOCATE_INTERVAL) then
		return
	end
	DataService.update(player, function(d)
		if amount <= d.points then
			d.points -= amount
			d.stats[info.id] = (d.stats[info.id] or 0) + amount
		end
	end)
	refresh(player)
end

local function onResetStats(player: Player)
	if not DataService.get(player) or not resetLimiter:tryUse(player, RESET_INTERVAL) then
		return
	end
	DataService.update(player, function(d)
		local spent = 0
		for id, points in d.stats do
			spent += points
			d.stats[id] = 0
		end
		d.points += spent
	end)
	refresh(player)
end

----------------------------------------------------------------------
-- Debug Studio
----------------------------------------------------------------------

local function setupDebugCommands()
	if not RunService:IsStudio() then
		return
	end
	local function listen(player: Player)
		player.Chatted:Connect(function(message)
			local command, argument = message:lower():match("^(/%a+)%s*(%S*)")
			if command == "/xp" then
				local amount = tonumber(argument)
				if amount and amount > 0 then
					ProgressionService.give(player, amount, 0)
				end
			elseif command == "/tuer" then
				for _, enemy in EnemyService.getAlive() do
					local humanoid = enemy:FindFirstChildOfClass("Humanoid")
					if humanoid then
						humanoid.Health = 0
					end
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(listen)
	for _, player in Players:GetPlayers() do
		listen(player)
	end
	print("[Progression] debug Studio : « /xp N » pour gagner N XP, « /tuer » pour tuer tous les ennemis")
end

----------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	refresh(player) -- si les données sont déjà là
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

function ProgressionService.init()
	Remotes.get("AllocateStat").OnServerEvent:Connect(onAllocateStat)
	Remotes.get("ResetStats").OnServerEvent:Connect(onResetStats)
	EnemyService.Died:Connect(onEnemyDied)

	DataService.Loaded:Connect(function(player: Player)
		refresh(player)
		local data = DataService.get(player)
		if data then
			applyHealth(player, data, true)
		end
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	setupDebugCommands()
end

return ProgressionService
