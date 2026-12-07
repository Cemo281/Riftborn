--!strict
--[[
	Brisecoque

	Mini-boss Quartier-maître Brisecoque (vague 5) : charge en ligne droite vers un joueur.
	Signal avant la charge : il devient rouge et une bande rouge au sol montre sa trajectoire.
	Entre deux charges, il poursuit et frappe comme un ennemi normal.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local CombatService = require(ServerScriptService.Services.CombatService)
local EnemyAI = require(ServerScriptService.Enemies.EnemyAI)
local Telegraph = require(script.Parent.Telegraph)

-- Délai avant la première charge : court, sinon il arrive au contact à pied avant d'avoir chargé.
local FIRST_CHARGE_DELAY = 0.5
-- Écart vertical maximal pour qu'un joueur soit touché par la charge.
local HIT_HEIGHT = 6
-- Pas de vérification du sol le long de la trajectoire (studs).
local GROUND_STEP = 2

local Brisecoque = {}

-- Longueur de charge sans tomber dans le vide ni traverser un mur.
local function safeLength(brain: EnemyAI.Brain, direction: Vector3, maxLength: number): number
	local root = brain.root
	local params = Telegraph.sceneryParams(brain.model)

	-- Mur devant lui : il s'arrête un peu avant.
	local wall = workspace:Raycast(root.Position, direction * maxLength, params)
	local length = if wall then math.max(0, wall.Distance - 3) else maxLength

	-- Vide devant lui : il s'arrête au dernier point où il y a du sol.
	local distance = GROUND_STEP
	while distance <= length do
		local probe = root.Position + direction * distance + Vector3.new(0, 2, 0)
		if not Telegraph.groundBelow(brain.model, probe, 20) then
			return math.max(0, distance - GROUND_STEP * 2)
		end
		distance += GROUND_STEP
	end
	return length
end

-- Joueurs vivants proches de lui pendant la charge.
local function playersInReach(root: BasePart, radius: number): { Humanoid }
	local found: { Humanoid } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local playerRoot = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and playerRoot and playerRoot:IsA("BasePart") then
			local offset = playerRoot.Position - root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
			if flat <= radius and math.abs(offset.Y) <= HIT_HEIGHT then
				table.insert(found, humanoid)
			end
		end
	end
	return found
end

-- Une charge complète : signal, course en ligne droite, retour à la normale.
local function doCharge(brain: EnemyAI.Brain, charge: Types.ChargeConfig, targetRoot: BasePart)
	local model, humanoid, root = brain.model, brain.humanoid, brain.root

	local offset = targetRoot.Position - root.Position
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if flat.Magnitude < 0.1 then
		return
	end
	local direction = flat.Unit
	local length = safeLength(brain, direction, charge.distance)
	if length < charge.minRange then
		return -- pas assez de sol devant lui : il ne charge pas
	end

	-- Signal : il s'arrête, se tourne vers sa cible, devient rouge, et sa trajectoire s'affiche.
	humanoid:MoveTo(root.Position)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + direction)
	local start = Telegraph.groundBelow(model, root.Position) or root.Position
	local finish = start + direction * length
	local highlight = Telegraph.highlight(model, Telegraph.DANGER)
	local line = Telegraph.groundLine(model, start, finish, charge.hitRadius * 2, Telegraph.DANGER)

	local function cleanup()
		highlight:Destroy()
		line:Destroy()
		humanoid.WalkSpeed = brain.config.walkSpeed
	end

	if not Telegraph.waitAlive(brain, charge.windup) then
		cleanup()
		return
	end

	-- La charge : la direction a été choisie au début du signal, on peut donc l'éviter de côté.
	local target = root.Position + direction * length
	humanoid.WalkSpeed = charge.speed
	humanoid:MoveTo(target)

	local damage = charge.damage * brain.damageMultiplier
	local alreadyHit: { Humanoid } = {}
	local startedAt = os.clock()
	local maxDuration = length / charge.speed + 0.5
	while EnemyAI.isAlive(brain) do
		for _, victim in playersInReach(root, charge.hitRadius) do
			if not table.find(alreadyHit, victim) then
				table.insert(alreadyHit, victim) -- une seule fois par charge
				CombatService.damageHumanoid(victim, damage)
			end
		end

		local elapsed = os.clock() - startedAt
		local remaining = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z).Magnitude
		local speed = root.AssemblyLinearVelocity.Magnitude
		if remaining < 2 or elapsed > maxDuration or (elapsed > 0.4 and speed < 3) then
			break -- arrivé, trop long, ou bloqué
		end
		task.wait(0.05)
	end

	humanoid:MoveTo(root.Position)
	cleanup()
end

function Brisecoque.start(model: Model, config: Types.EnemyConfig, damageMultiplier: number)
	local charge = config.charge
	assert(charge, "Brisecoque : `charge` manquant dans sa config")
	local brain = EnemyAI.newBrain(model, config, damageMultiplier)
	local nextCharge = os.clock() + FIRST_CHARGE_DELAY

	task.spawn(function()
		while EnemyAI.isAlive(brain) do
			local target, targetRoot, distance = EnemyAI.findNearestPlayer(brain.root.Position)
			if
				targetRoot
				and os.clock() >= nextCharge
				and distance >= charge.minRange
				and distance <= charge.maxRange
			then
				doCharge(brain, charge, targetRoot)
				nextCharge = os.clock() + charge.cooldown
			else
				EnemyAI.chaseStep(brain, target, targetRoot, distance)
			end
			task.wait(EnemyAI.THINK_INTERVAL)
		end
	end)
end

return Brisecoque
