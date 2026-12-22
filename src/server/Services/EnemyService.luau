--!strict
--[[
	EnemyService

	Fait apparaître les ennemis à partir de Data/Enemies, garde la liste des ennemis vivants et les retire à leur mort.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local EnemyAI = require(ServerScriptService.Enemies.EnemyAI)

-- Le corps reste un instant au sol, puis disparaît.
local CORPSE_DURATION = 2

local EnemyService = {}

-- Émis à la mort d'un ennemi : (modèle, clé de config, vague où il est apparu).
-- ProgressionService s'en sert pour les récompenses.
local diedEvent = Instance.new("BindableEvent")
EnemyService.Died = diedEvent.Event

local enemiesFolder: Folder
local aliveEnemies: { Model } = {}

-- Un comportement d'ennemi : EnemyAI ou un module de Enemies/Bosses.
type Behavior = {
	start: (model: Model, config: Types.EnemyConfig, damageMultiplier: number) -> (),
}

local function getBossBehavior(name: string): Behavior
	local module = ServerScriptService.Enemies.Bosses:FindFirstChild(name)
	assert(module and module:IsA("ModuleScript"), "Comportement de boss manquant dans Enemies.Bosses : " .. name)
	return (require :: any)(module) :: Behavior
end

-- Fait apparaître un ennemi de la config à la position donnée et renvoie son modèle.
-- Les multiplicateurs viennent de la vague (1 = valeurs de la config).
function EnemyService.spawn(
	enemyId: string,
	cframe: CFrame,
	healthMultiplier: number?,
	damageMultiplier: number?
): Model
	local config = Enemies[enemyId]
	local template = ServerStorage.EnemyModels:FindFirstChild(enemyId)
	assert(config, "Ennemi inconnu dans Enemies : " .. enemyId)
	assert(template and template:IsA("Model"), "Modèle manquant dans EnemyModels : " .. enemyId)

	local model = template:Clone()
	model.Name = config.displayName -- affiché au-dessus de sa tête
	model:SetAttribute("EnemyId", enemyId)
	-- Vague en cours à l'apparition (attribut de WaveService), pour le bonus des récompenses.
	local wave = ReplicatedStorage:GetAttribute("Wave")
	local spawnWave = if typeof(wave) == "number" and wave >= 1 then wave else 1
	if config.behavior then
		model:SetAttribute("IsBoss", true) -- pour l'affichage (barre de boss, etc.)
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local maxHealth = math.round(config.maxHealth * (healthMultiplier or 1))
	humanoid.MaxHealth = maxHealth
	humanoid.Health = maxHealth
	humanoid.WalkSpeed = config.walkSpeed
	-- On cache le nom et la barre de Roblox : le client affiche les nôtres.
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	model:PivotTo(cframe)
	model.Parent = enemiesFolder

	-- Le serveur calcule lui-même la physique de l'ennemi (sinon un client proche le ferait).
	local root = model.PrimaryPart :: BasePart
	root:SetNetworkOwner(nil)

	table.insert(aliveEnemies, model)
	local function forget()
		local index = table.find(aliveEnemies, model)
		if index then
			table.remove(aliveEnemies, index)
		end
	end
	-- Détruit sans mourir (chute hors de la carte) : sinon il garderait une place dans MAX_ALIVE.
	model.Destroying:Connect(forget)
	humanoid.Died:Connect(function()
		forget()
		diedEvent:Fire(model, enemyId, spawnWave)
		task.delay(CORPSE_DURATION, function()
			model:Destroy()
		end)
	end)

	-- Comportement : celui du boss s'il en a un (Enemies/Bosses), sinon l'IA normale.
	local behavior = if config.behavior then getBossBehavior(config.behavior) else EnemyAI
	behavior.start(model, config, damageMultiplier or 1)
	return model
end

-- Copie de la liste des ennemis vivants (pour l'IA et les vagues).
function EnemyService.getAlive(): { Model }
	return table.clone(aliveEnemies)
end

function EnemyService.countAlive(): number
	return #aliveEnemies
end

-- Retire tous les ennemis (fin de partie).
function EnemyService.clearAll()
	table.clear(aliveEnemies)
	enemiesFolder:ClearAllChildren()
end

function EnemyService.init()
	enemiesFolder = Instance.new("Folder")
	enemiesFolder.Name = "Enemies"
	enemiesFolder.Parent = workspace
end

return EnemyService
