--!strict
--[[
	CapitaineVortex

	Boss Capitaine Vortex (vague 10) : aspire les joueurs vers lui puis déclenche une onde de choc.
	  1. Signal violet : un grand disque montre la zone d'aspiration.
	  2. Aspiration : les joueurs dans la zone sont tirés vers lui, moins vite qu'ils ne marchent.
	  3. Signal rouge : un disque montre la zone de l'onde de choc.
	  4. Onde de choc : dégâts à tous les joueurs encore dans le disque rouge.
	Entre deux attaques, il poursuit et frappe comme un ennemi normal.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local CombatService = require(ServerScriptService.Services.CombatService)
local EnemyAI = require(ServerScriptService.Enemies.EnemyAI)
local Telegraph = require(script.Parent.Telegraph)

-- Délai avant la première attaque : court, pour qu'elle arrive avant qu'il soit au contact.
local FIRST_ATTACK_DELAY = 1
-- Écart vertical maximal pour être aspiré ou touché par l'onde.
local HIT_HEIGHT = 10
-- On arrête de tirer un joueur arrivé à cette distance (il est déjà collé au boss).
local PULL_STOP_DISTANCE = 5
-- Force maximale de l'aspiration, par unité de masse du personnage.
-- Mesuré en jeu (vitesse de marche 16) : à 1000, un joueur immobile est tiré à ~6 studs/s et un joueur
-- qui s'éloigne s'échappe à ~9 studs/s ; dès 1200, la marche ne suffit plus. 900 garde une marge.
local PULL_FORCE_PER_MASS = 900
local PULL_TICK = 0.1

local CapitaineVortex = {}

type Victim = { humanoid: Humanoid, root: BasePart, character: Model }

-- Joueurs vivants à moins de `radius` (à l'horizontale) de `center`.
local function playersWithin(center: Vector3, radius: number): { Victim }
	local found: { Victim } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			local offset = root.Position - center
			if Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius and math.abs(offset.Y) <= HIT_HEIGHT then
				table.insert(found, { humanoid = humanoid, root = root, character = character })
			end
		end
	end
	return found
end

-- Tire les joueurs proches vers le boss pendant `duration` secondes.
-- Le personnage est simulé par le client du joueur : on lui ajoute une contrainte de vitesse
-- (elle est copiée chez lui) au lieu de le déplacer depuis le serveur.
local function pull(brain: EnemyAI.Brain, vortex: Types.VortexConfig, center: Vector3): boolean
	local pulls: { [BasePart]: LinearVelocity } = {}

	local function release(root: BasePart)
		local constraint = pulls[root]
		if constraint then
			pulls[root] = nil
			if constraint.Attachment0 then
				constraint.Attachment0:Destroy()
			end
			constraint:Destroy()
		end
	end

	local endsAt = os.clock() + vortex.pullDuration
	while os.clock() < endsAt and EnemyAI.isAlive(brain) do
		local inZone: { [BasePart]: boolean } = {}
		for _, victim in playersWithin(center, vortex.pullRadius) do
			local root = victim.root
			local offset = center - root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			-- Pendant l'esquive (attribut Invincible), l'aspiration ne tient pas.
			if flat.Magnitude > PULL_STOP_DISTANCE and not victim.character:GetAttribute("Invincible") then
				inZone[root] = true
				local constraint: LinearVelocity? = pulls[root]
				if not constraint then
					local attachment = Instance.new("Attachment")
					attachment.Name = "VortexPull"
					attachment.Parent = root
					local created = Instance.new("LinearVelocity")
					created.Name = "VortexPull"
					created.Attachment0 = attachment
					created.RelativeTo = Enum.ActuatorRelativeTo.World
					-- Seule la vitesse vers le boss est imposée : le joueur reste libre sur les côtés.
					created.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
					created.ForceLimitMode = Enum.ForceLimitMode.Magnitude
					created.MaxForce = root.AssemblyMass * PULL_FORCE_PER_MASS
					created.LineVelocity = vortex.pullSpeed
					created.Parent = root
					constraint = created
					pulls[root] = created
				end
				local active = constraint :: LinearVelocity
				active.LineDirection = flat.Unit
			end
		end
		for root in pulls do
			if not inZone[root] or not root.Parent then
				release(root)
			end
		end
		task.wait(PULL_TICK)
	end

	for root in pulls do
		release(root)
	end
	return EnemyAI.isAlive(brain)
end

-- Une attaque complète : signal, aspiration, signal, onde de choc.
local function doVortex(brain: EnemyAI.Brain, vortex: Types.VortexConfig)
	local model, humanoid, root = brain.model, brain.humanoid, brain.root

	-- Il reste sur place pendant toute l'attaque.
	humanoid:MoveTo(root.Position)
	humanoid.WalkSpeed = 0
	local center = Telegraph.groundBelow(model, root.Position) or root.Position

	local highlight = Telegraph.highlight(model, Telegraph.VORTEX)
	local disc = Telegraph.groundDisc(model, center, vortex.pullRadius, Telegraph.VORTEX, 0.75)

	local function cleanup()
		highlight:Destroy()
		disc:Destroy()
		humanoid.WalkSpeed = brain.config.walkSpeed
	end

	-- 1-2. Signal violet, puis aspiration.
	if not Telegraph.waitAlive(brain, vortex.pullWindup) or not pull(brain, vortex, center) then
		cleanup()
		return
	end

	-- 3. Signal rouge : la zone de l'onde de choc.
	disc:Destroy()
	highlight.FillColor = Telegraph.DANGER
	highlight.OutlineColor = Telegraph.DANGER
	disc = Telegraph.groundDisc(model, center, vortex.shockRadius, Telegraph.DANGER, 0.5)
	if not Telegraph.waitAlive(brain, vortex.shockWindup) then
		cleanup()
		return
	end

	-- 4. Onde de choc.
	local damage = vortex.shockDamage * brain.damageMultiplier
	for _, victim in playersWithin(center, vortex.shockRadius) do
		CombatService.damageHumanoid(victim.humanoid, damage)
	end
	Telegraph.burst(model, center, vortex.shockRadius, Telegraph.DANGER)
	cleanup()
end

function CapitaineVortex.start(model: Model, config: Types.EnemyConfig, damageMultiplier: number)
	local vortex = config.vortex
	assert(vortex, "CapitaineVortex : `vortex` manquant dans sa config")
	local brain = EnemyAI.newBrain(model, config, damageMultiplier)
	local nextAttack = os.clock() + FIRST_ATTACK_DELAY

	task.spawn(function()
		while EnemyAI.isAlive(brain) do
			local target, targetRoot, distance = EnemyAI.findNearestPlayer(brain.root.Position)
			if targetRoot and os.clock() >= nextAttack and distance <= vortex.triggerRange then
				doVortex(brain, vortex)
				nextAttack = os.clock() + vortex.cooldown
			else
				EnemyAI.chaseStep(brain, target, targetRoot, distance)
			end
			task.wait(EnemyAI.THINK_INTERVAL)
		end
	end)
end

return CapitaineVortex
