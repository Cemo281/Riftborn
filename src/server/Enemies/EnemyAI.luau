--!strict
--[[
	EnemyAI

	Comportement d'un ennemi normal : poursuivre le joueur le plus proche et l'attaquer au corps à corps.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local CombatService = require(ServerScriptService.Services.CombatService)

-- L'ennemi « réfléchit » 5 fois par seconde : assez réactif, et léger pour le serveur.
local THINK_INTERVAL = 0.2

local EnemyAI = {}

-- Renvoie le joueur vivant le plus proche de `from` : son Humanoid, sa racine et la distance.
local function findNearestPlayer(from: Vector3): (Humanoid?, BasePart?, number)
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

-- Lance le comportement d'un ennemi. La boucle s'arrête seule à sa mort.
-- `damageMultiplier` vient de la vague en cours.
function EnemyAI.start(model: Model, config: Types.EnemyConfig, damageMultiplier: number)
	local damage = config.damage * damageMultiplier
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart
	local lastAttack = 0

	task.spawn(function()
		while humanoid.Health > 0 and model.Parent do
			local target, targetRoot, distance = findNearestPlayer(root.Position)

			if target and targetRoot then
				if distance <= config.attackRange then
					humanoid:MoveTo(root.Position) -- au contact : on s'arrête
					local now = os.clock()
					if now - lastAttack >= config.attackCooldown then
						lastAttack = now
						CombatService.damageHumanoid(target, damage)
					end
				else
					humanoid:MoveTo(targetRoot.Position)
				end
			else
				humanoid:MoveTo(root.Position) -- personne à poursuivre
			end

			task.wait(THINK_INTERVAL)
		end
	end)
end

return EnemyAI
