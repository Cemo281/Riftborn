--!strict
--[[
	EnemyAI

	Comportement d'un ennemi normal : poursuivre le joueur le plus proche et l'attaquer au corps à corps.
	Les boss (Enemies/Bosses) réutilisent ces fonctions entre leurs attaques spéciales.

	Déplacement : si rien ne bloque la ligne droite jusqu'au joueur, l'ennemi fonce droit.
	Sinon (voitures, barricades, coins d'immeubles de la ville), il suit un chemin calculé par
	PathfindingService, recalculé régulièrement. S'il reste bloqué malgré tout, il saute.
	Coincé pour de bon (Waves.STUCK_RESCUE_TIME sans avancer, hors de portée d'attaque) : il est
	ramené à un portail par le point de retour que fournit WaveService (`setRescuePoint`).
	Les boss n'y passent qu'entre leurs attaques spéciales (dans `chaseStep`), jamais pendant.
]]

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Waves = require(ReplicatedStorage.Shared.Data.Waves)
local CombatService = require(ServerScriptService.Services.CombatService)

local EnemyAI = {}

-- L'ennemi « réfléchit » 5 fois par seconde : assez réactif, et léger pour le serveur.
EnemyAI.THINK_INTERVAL = 0.2

local PATH_REFRESH = 1 -- secondes entre deux calculs de chemin
local PATH_GOAL_MOVED = 6 -- recalcul si le joueur s'est éloigné de plus de 6 studs du but
local WAYPOINT_REACHED = 3 -- un point du chemin est atteint à moins de 3 studs (à plat)
local STUCK_TIME = 1.5 -- secondes sans avancer d'1 stud avant de sauter et recalculer
-- Au-delà, un joueur n'est pas dans la même map que l'ennemi (par exemple un personnage qui vient
-- de réapparaître au Nexus avant d'être posé sur la place de la mission) : il est ignoré.
local MAX_TARGET_DISTANCE = 1000 -- maps de mission : ~4 000 studs du Nexus, points d'apparition à 320 au plus
-- Longueur maximale du rayon de `hasClearLine` (Roblox refuse un shapecast de plus de 1024 studs).
local MAX_CLEAR_LINE = 500
-- Un pas de poursuite arrivé plus de 1 s après le précédent : l'ennemi faisait autre chose (attaque
-- spéciale d'un boss). Ce temps-là ne compte pas comme du temps coincé.
local STEP_GAP = 1
local RESCUE_PROGRESS = 4 -- studs à parcourir pour compter comme « a vraiment avancé »

-- Donne l'endroit où ramener un ennemi coincé (un portail de la mission en cours), ou nil.
local rescuePoint: (() -> CFrame?)? = nil

-- Ce qu'un ennemi sait de lui-même pendant sa vie.
export type Brain = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	config: Types.EnemyConfig,
	damageMultiplier: number, -- multiplicateur de la vague, pour toutes ses attaques
	lastAttack: number,
	-- Chemin en cours (quand la ligne droite est bloquée).
	path: Path,
	waypoints: { PathWaypoint }?,
	waypointIndex: number,
	pathAt: number, -- moment du dernier calcul
	pathGoal: Vector3, -- position du joueur au dernier calcul
	-- Détection de blocage.
	lastProgressAt: number,
	lastProgressPosition: Vector3,
	-- Blocage durable (remis à zéro seulement par un vrai déplacement, pas par les sauts).
	rescueAt: number,
	rescuePosition: Vector3,
	lastStepAt: number,
}

function EnemyAI.newBrain(model: Model, config: Types.EnemyConfig, damageMultiplier: number): Brain
	local root = model.PrimaryPart :: BasePart
	-- Taille de l'ennemi pour le calcul de chemin (une Brute ne passe pas partout).
	local extents = model:GetExtentsSize()
	local path = PathfindingService:CreatePath({
		AgentRadius = math.max(1.5, math.max(extents.X, extents.Z) / 2),
		AgentHeight = math.max(4, extents.Y),
		AgentCanJump = true,
		AgentCanClimb = false,
	})
	return {
		model = model,
		humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = root,
		config = config,
		damageMultiplier = damageMultiplier,
		lastAttack = 0,
		path = path,
		waypoints = nil,
		waypointIndex = 0,
		pathAt = -math.huge,
		pathGoal = Vector3.zero,
		lastProgressAt = os.clock(),
		lastProgressPosition = root.Position,
		rescueAt = os.clock(),
		rescuePosition = root.Position,
		lastStepAt = os.clock(),
	}
end

function EnemyAI.setRescuePoint(provider: () -> CFrame?)
	rescuePoint = provider
end

-- Ce n'est pas un blocage : l'ennemi est au contact, n'a personne à suivre, ou vient d'avancer.
local function resetRescue(brain: Brain)
	brain.rescueAt = os.clock()
	brain.rescuePosition = brain.root.Position
end

-- Coincé depuis trop longtemps : ramené à un portail, avec ses PV actuels. Renvoie true s'il l'a été.
local function rescueIfStuck(brain: Brain): boolean
	local position = brain.root.Position
	if (position - brain.rescuePosition).Magnitude > RESCUE_PROGRESS then
		resetRescue(brain)
		return false
	end
	if os.clock() - brain.rescueAt < Waves.STUCK_RESCUE_TIME or not rescuePoint then
		return false
	end
	local target = rescuePoint()
	if not target then
		return false
	end
	local root = brain.root
	-- On pose la racine au-dessus du portail (le pivot du modèle peut être ailleurs).
	brain.model:PivotTo((target + Vector3.new(0, 3, 0)) * root.CFrame:ToObjectSpace(brain.model:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
	brain.waypoints = nil
	brain.lastProgressAt = os.clock()
	brain.lastProgressPosition = root.Position
	resetRescue(brain)
	print(("[Ennemis] %s coincé %d s : ramené à un portail"):format(brain.model.Name, Waves.STUCK_RESCUE_TIME))
	return true
end

function EnemyAI.isAlive(brain: Brain): boolean
	return brain.humanoid.Health > 0 and brain.model.Parent ~= nil
end

-- Cette cible peut-elle encore être visée depuis `from` ? Joueur de la mission (`Zone = "Mission"`),
-- vivant, personnage en place et dans la même map (à moins de MAX_TARGET_DISTANCE).
function EnemyAI.isValidTarget(target: Humanoid, targetRoot: BasePart, from: Vector3): boolean
	local character = target.Parent
	local player = character and Players:GetPlayerFromCharacter(character)
	return player ~= nil
		and player:GetAttribute("Zone") == "Mission"
		and target.Health > 0
		and targetRoot.Parent == character
		and (targetRoot.Position - from).Magnitude <= MAX_TARGET_DISTANCE
end

-- Renvoie le joueur vivant le plus proche de `from` : son Humanoid, sa racine et la distance.
-- Seuls les joueurs de la mission (`Zone = "Mission"`) sont visés : ceux du Nexus sont ignorés.
function EnemyAI.findNearestPlayer(from: Vector3): (Humanoid?, BasePart?, number)
	local bestHumanoid: Humanoid? = nil
	local bestRoot: BasePart? = nil
	local bestDistance = math.huge

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and root and root:IsA("BasePart") and EnemyAI.isValidTarget(humanoid, root, from) then
			local distance = (root.Position - from).Magnitude
			if distance < bestDistance then
				bestHumanoid, bestRoot, bestDistance = humanoid, root, distance
			end
		end
	end

	return bestHumanoid, bestRoot, bestDistance
end

-- La ligne droite de l'ennemi jusqu'à sa cible est-elle libre ? (décor solide seulement)
local function hasClearLine(brain: Brain, targetRoot: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignored: { Instance } = { brain.model }
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		table.insert(ignored, enemies)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignored, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true
	local from = brain.root.Position
	local offset = Vector3.new(targetRoot.Position.X - from.X, 0, targetRoot.Position.Z - from.Z)
	if offset.Magnitude < 1 then
		return true
	end
	if offset.Magnitude > MAX_CLEAR_LINE then
		return false -- trop loin pour un seul rayon : on passe par le chemin calculé
	end
	-- Un rayon « épais » à hauteur de hanches : la largeur du corps compte.
	return workspace:Spherecast(from, 1.5, offset, params) == nil
end

-- Avance le long du chemin calculé vers `goal` (le recalcule s'il est vieux ou si le joueur a bougé).
local function followPath(brain: Brain, goal: Vector3)
	local now = os.clock()
	local stale = now - brain.pathAt > PATH_REFRESH or (goal - brain.pathGoal).Magnitude > PATH_GOAL_MOVED
	if not brain.waypoints or stale then
		brain.pathAt = now
		brain.pathGoal = goal
		local ok = pcall(function()
			brain.path:ComputeAsync(brain.root.Position, goal)
		end)
		if ok and brain.path.Status == Enum.PathStatus.Success then
			brain.waypoints = brain.path:GetWaypoints()
			brain.waypointIndex = 2 -- le premier point est la position de départ
		else
			brain.waypoints = nil
		end
	end

	local waypoints = brain.waypoints
	if not waypoints or brain.waypointIndex > #waypoints then
		brain.humanoid:MoveTo(goal) -- pas de chemin trouvé : on tente tout droit
		return
	end
	local waypoint = waypoints[brain.waypointIndex]
	local flat = Vector3.new(waypoint.Position.X - brain.root.Position.X, 0, waypoint.Position.Z - brain.root.Position.Z)
	if flat.Magnitude < WAYPOINT_REACHED and brain.waypointIndex < #waypoints then
		brain.waypointIndex += 1
		waypoint = waypoints[brain.waypointIndex]
	end
	if waypoint.Action == Enum.PathWaypointAction.Jump then
		brain.humanoid.Jump = true
	end
	brain.humanoid:MoveTo(waypoint.Position)
end

-- Se déplace vers la cible : tout droit si la voie est libre, sinon par le chemin calculé.
-- Bloqué trop longtemps : saute et force un nouveau chemin.
function EnemyAI.moveToward(brain: Brain, targetRoot: BasePart)
	local now = os.clock()
	local position = brain.root.Position
	if (position - brain.lastProgressPosition).Magnitude > 1 then
		brain.lastProgressPosition = position
		brain.lastProgressAt = now
	elseif now - brain.lastProgressAt > STUCK_TIME then
		brain.humanoid.Jump = true
		brain.waypoints = nil
		brain.lastProgressAt = now
		followPath(brain, targetRoot.Position)
		return
	end

	if hasClearLine(brain, targetRoot) then
		brain.waypoints = nil
		brain.humanoid:MoveTo(targetRoot.Position)
	else
		followPath(brain, targetRoot.Position)
	end
end

-- Un pas de comportement normal : poursuivre la cible, ou la frapper si elle est à portée.
function EnemyAI.chaseStep(brain: Brain, target: Humanoid?, targetRoot: BasePart?, distance: number)
	local humanoid, root, config = brain.humanoid, brain.root, brain.config
	-- La cible est revérifiée à chaque pas : un boss peut la garder d'un pas à l'autre,
	-- et le joueur a pu rentrer au Nexus entre-temps.
	if target and targetRoot and not EnemyAI.isValidTarget(target, targetRoot, root.Position) then
		target, targetRoot = nil, nil
	end
	local stepAt = os.clock()
	if stepAt - brain.lastStepAt > STEP_GAP then
		resetRescue(brain) -- de retour d'une attaque spéciale : on recompte à partir d'ici
	end
	brain.lastStepAt = stepAt
	if target and targetRoot then
		if distance <= config.attackRange then
			humanoid:MoveTo(root.Position) -- au contact : on s'arrête
			brain.lastProgressAt = os.clock() -- immobile, mais pas bloqué
			resetRescue(brain)
			local now = os.clock()
			if now - brain.lastAttack >= config.attackCooldown then
				brain.lastAttack = now
				CombatService.damageHumanoid(target, config.damage * brain.damageMultiplier)
			end
		elseif not rescueIfStuck(brain) then
			EnemyAI.moveToward(brain, targetRoot)
		end
	else
		humanoid:MoveTo(root.Position) -- personne à poursuivre
		brain.lastProgressAt = os.clock()
		resetRescue(brain)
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
