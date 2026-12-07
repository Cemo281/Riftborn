--!strict
--[[
	EnemyAI

	Comportement d'un ennemi normal : poursuivre le joueur le plus proche et l'attaquer au corps à corps.
	Les boss (Enemies/Bosses) réutilisent ces fonctions entre leurs attaques spéciales.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local CombatService = require(ServerScriptService.Services.CombatService)

local EnemyAI = {}

-- L'ennemi « réfléchit » 5 fois par seconde : assez réactif, et léger pour le serveur.
EnemyAI.THINK_INTERVAL = 0.2

-- Ce qu'un ennemi sait de lui-même pendant sa vie.
export type Brain = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	config: Types.EnemyConfig,
	damageMultiplier: number, -- multiplicateur de la vague, pour toutes ses attaques
	lastAttack: number,
}

function EnemyAI.newBrain(model: Model, config: Types.EnemyConfig, damageMultiplier: number): Brain
	return {
		model = model,
		humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = model.PrimaryPart :: BasePart,
		config = config,
		damageMultiplier = damageMultiplier,
		lastAttack = 0,
	}
end

function EnemyAI.isAlive(brain: Brain): boolean
	return brain.humanoid.Health > 0 and brain.model.Parent ~= nil
end

-- Renvoie le joueur vivant le plus proche de `from` : son Humanoid, sa racine et la distance.
function EnemyAI.findNearestPlayer(from: Vector3): (Humanoid?, BasePart?, number)
	local bestHumanoid: Humanoid? = nil
	local bestRoot: BasePart? = nil
	local bestDistance = math.huge

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			local distance = (root.Position - from).Magnitude
			if distance < bestDistance then
				bestHumanoid, bestRoot, bestDistance = humanoid, root, distance
			end
		end
	end

	return bestHumanoid, bestRoot, bestDistance
end

-- Un pas de comportement normal : poursuivre la cible, ou la frapper si elle est à portée.
function EnemyAI.chaseStep(brain: Brain, target: Humanoid?, targetRoot: BasePart?, distance: number)
	local humanoid, root, config = brain.humanoid, brain.root, brain.config
	if target and targetRoot then
		if distance <= config.attackRange then
			humanoid:MoveTo(root.Position) -- au contact : on s'arrête
			local now = os.clock()
			if now - brain.lastAttack >= config.attackCooldown then
				brain.lastAttack = now
				CombatService.damageHumanoid(target, config.damage * brain.damageMultiplier)
			end
		else
			humanoid:MoveTo(targetRoot.Position)
		end
	else
		humanoid:MoveTo(root.Position) -- personne à poursuivre
	end
end

-- Lance le comportement d'un ennemi normal. La boucle s'arrête seule à sa mort.
-- `damageMultiplier` vient de la vague en cours.
function EnemyAI.start(model: Model, config: Types.EnemyConfig, damageMultiplier: number)
	local brain = EnemyAI.newBrain(model, config, damageMultiplier)
	task.spawn(function()
		while EnemyAI.isAlive(brain) do
			EnemyAI.chaseStep(brain, EnemyAI.findNearestPlayer(brain.root.Position))
			task.wait(EnemyAI.THINK_INTERVAL)
		end
	end)
end

return EnemyAI
