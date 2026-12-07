--!strict
--[[
	EnemyService

	Fait apparaître les ennemis à partir de Data/Enemies, garde la liste des ennemis vivants et les retire à leur mort.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local EnemyAI = require(ServerScriptService.Enemies.EnemyAI)

-- Le corps reste un instant au sol, puis disparaît.
local CORPSE_DURATION = 2

local EnemyService = {}

local enemiesFolder: Folder
local aliveEnemies: { Model } = {}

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
	humanoid.Died:Connect(function()
		local index = table.find(aliveEnemies, model)
		if index then
			table.remove(aliveEnemies, index)
		end
		task.delay(CORPSE_DURATION, function()
			model:Destroy()
		end)
	end)

	EnemyAI.start(model, config, damageMultiplier or 1)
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
