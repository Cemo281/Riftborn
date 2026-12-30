--!strict
--[[
	LocomotionAnimations (T2b.10)

	Locomotion du joueur et essais R15 dans Studio.
	- Les poses sont écrites ici, en code : `build(nom)` construit la KeyframeSequence
	  (utilisée aussi dans Studio, par MCP, pour la vérifier puis la publier).
	- En jeu, le module joue ses pistes en priorité Movement, au-dessus de la marche
	  du script Animate (Core) : elles la remplacent sans toucher au script.
	- ID vide dans Data/Animations (section Locomotion) : dans Studio, la séquence est
	  enregistrée en local (rbxtemp://) pour les tests ; en jeu publié, on garde
	  l'animation de base de Roblox.
]]

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Data.Animations)
local Movement = require(ReplicatedStorage.Shared.Data.Movement)

local player = Players.LocalPlayer

-- Réglages
local MIN_MOVE_SPEED = 0.5 -- studs/s en dessous desquels on ne joue rien (Animate fait l'idle)
local FADE = 0.15 -- secondes de fondu entre marche, course et arrêt

-- Un membre : angle de balancier, angle vers l'intérieur, et décalage (membre « disloqué »).
type Limb = {
	swing: number, -- vers l'avant (+) ou l'arrière (-), en degrés, par rapport au buste
	inward: number, -- vers le milieu du corps (+) ou vers l'extérieur (-)
	forward: number, -- décalages en studs : vers l'avant
	up: number, -- vers le haut
	out: number, -- vers l'extérieur
}

type BodyPose = {
	lean: number, -- buste penché vers l'avant (degrés)
	roll: number, -- buste incliné sur le côté
	yaw: number, -- buste tourné (+ = épaule droite vers l'avant)
	bob: number, -- buste monté (+) ou baissé (-), en studs
	forward: number, -- buste avancé (+), en studs
	headUp: number, -- tête relevée (+)
	headYaw: number, -- tête tournée (+ = vers la gauche)
	rightArm: Limb,
	leftArm: Limb,
	rightLeg: Limb,
	leftLeg: Limb,
}

type Cycle = {
	duration: number, -- secondes pour deux pas
	speed: number, -- vitesse (studs/s) à laquelle la durée ci-dessus est juste
	pose: (phase: number) -> BodyPose, -- phase de 0 à 2π
	samples: number, -- poses clés par cycle (interpolation linéaire : la courbe est déjà échantillonnée)
}

local function limb(swing: number, inward: number?, forward: number?, up: number?, out: number?): Limb
	return { swing = swing, inward = inward or 0, forward = forward or 0, up = up or 0, out = out or 0 }
end

-- Marche (référence marche.mp4) : calme et souple, ~1 s pour deux pas,
-- bras qui se balancent peu, léger dandinement, jambes qui se croisent un peu.
local function walkPose(p: number): BodyPose
	local s = math.sin(p)
	return {
		lean = 3,
		roll = 4 * s,
		yaw = 5 * s,
		bob = 0.08 * math.cos(2 * p),
		forward = 0,
		headUp = 0,
		headYaw = -2.5 * s,
		rightArm = limb(-18 * s, 4),
		leftArm = limb(18 * s, 4),
		rightLeg = limb(28 * s, -3),
		leftLeg = limb(-28 * s, -3),
	}
end

-- Course (référence course.mp4, relevée image par image à 30 i/s : 9 images par pas, 18 par cycle).
-- Chaque tableau ci-dessous est une image de la vidéo, de la bascule (1re valeur) à l'appui (9e).
-- Angles « vus du sol » (0 = vertical, + = vers l'avant) ; le code ajoute l'inclinaison du buste.
-- Ce qui se passe pendant un pas :
--   - juste après la bascule, le buste est plus droit ; puis le corps se rebaisse et se penche ;
--   - la jambe arrière remonte au-dessus de l'horizontale, la jambe avant monte très haut devant ;
--   - à l'appui (fin du pas), le buste se redresse, puis tout bascule en 1 à 2 images.
local RUN_FRAMES = 9 -- images par pas
local RUN_LEAN = { 32, 40, 45, 47, 50, 50, 48, 45, 38 } -- buste
local RUN_BOB = { 0.1, 0, -0.1, -0.15, -0.2, -0.2, -0.15, -0.05, 0.05 } -- hauteur du corps (studs)
local RUN_LEG_FRONT = { -10, 10, 25, 38, 50, 60, 56, 45, 20 } -- jambe qui part devant
local RUN_LEG_BACK = { -15, -40, -85, -98, -88, -80, -75, -72, -65 } -- jambe qui part derrière
local RUN_ARM_FRONT = { 10, 80, 90, 92, 92, 92, 90, 85, 55 } -- bras devant (côté opposé à la jambe avant)
local RUN_ARM_BACK = { -15, -100, -112, -116, -118, -116, -112, -108, -80 } -- bras derrière, au-dessus du dos
-- Buste (avec tête et bras) descendu vers les jambes, le long de sa propre inclinaison, en studs.
-- Les jambes sont compensées : elles ne bougent pas, le corps est juste plus ramassé (comme la référence).
local TORSO_SINK = 0.4

local function concat(a: { number }, b: { number }): { number }
	local out = table.clone(a)
	table.move(b, 1, #b, #out + 1, out)
	return out
end

-- Un cycle = deux pas : pendant le 1er, la jambe droite part devant ; pendant le 2e, la gauche.
local RUN_CYCLE = {
	lean = concat(RUN_LEAN, RUN_LEAN),
	bob = concat(RUN_BOB, RUN_BOB),
	rightLeg = concat(RUN_LEG_FRONT, RUN_LEG_BACK),
	leftLeg = concat(RUN_LEG_BACK, RUN_LEG_FRONT),
	rightArm = concat(RUN_ARM_BACK, RUN_ARM_FRONT),
	leftArm = concat(RUN_ARM_FRONT, RUN_ARM_BACK),
}

-- Courbe lisse (Catmull-Rom) qui passe par chaque image ; u de 0 à #keys, en boucle.
local function smooth(keys: { number }, u: number): number
	local n = #keys
	local i = math.floor(u)
	local t = u - i
	local function k(j: number): number
		return keys[(j % n) + 1]
	end
	local p0, p1, p2, p3 = k(i - 1), k(i), k(i + 1), k(i + 2)
	return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t)
end

local function runPose(p: number): BodyPose
	local u = p / (2 * math.pi) * 2 * RUN_FRAMES
	local lean = smooth(RUN_CYCLE.lean, u)

	-- Membres « décollés » du corps (comme dans la référence) : décalages donnés par rapport au sol
	-- (vers l'avant, vers le haut, en studs), convertis dans le repère du buste penché.
	local function shifted(swing: number, inward: number, worldForward: number, worldUp: number, out: number): Limb
		local a = math.rad(lean)
		local forward = worldForward * math.cos(a) - worldUp * math.sin(a)
		local up = worldForward * math.sin(a) + worldUp * math.cos(a)
		return limb(swing, inward, forward, up, out)
	end
	local function leg(keys: { number }): Limb
		-- jambe avant : avancée sous le devant du buste ; jambe arrière : détachée derrière les hanches
		local angle = smooth(keys, u)
		local front = math.clamp((angle + 70) / 120, 0, 1)
		local back = 1 - front
		local l = shifted(lean + angle, 0, 0.5 * front - 0.6 * back, -0.15 * front + 0.1 * back, 0)
		l.up += TORSO_SINK -- compense la descente du buste : les jambes restent en place
		return l
	end
	local function arm(keys: { number }): Limb
		-- bras avant : à hauteur d'épaule, poussé loin devant ; bras arrière : flotte au-dessus du dos
		local angle = smooth(keys, u)
		local front = math.clamp((angle + 110) / 200, 0, 1)
		local back = 1 - front
		return shifted(lean + angle, 30 * front - 5,
			0.55 * front - 0.7 * back, 0.05 * front + 0.75 * back, -0.45 * front + 0.1 * back)
	end

	return {
		lean = lean,
		roll = 0,
		yaw = 0, -- buste de profil (une rotation envoie les bras en profondeur)
		bob = smooth(RUN_CYCLE.bob, u) - TORSO_SINK * math.cos(math.rad(lean)),
		forward = 0.15 - TORSO_SINK * math.sin(math.rad(lean)),
		headUp = lean + 3, -- la tête reste tournée vers l'avant
		headYaw = 0,
		rightArm = arm(RUN_CYCLE.rightArm),
		leftArm = arm(RUN_CYCLE.leftArm),
		rightLeg = leg(RUN_CYCLE.rightLeg),
		leftLeg = leg(RUN_CYCLE.leftLeg),
	}
end

local CYCLES: { [string]: Cycle } = {
	walk = { duration = 1.0, speed = Movement.walkSpeed, pose = walkPose, samples = 24 },
	-- Épée en main : même pas, le bras droit porte l'arme sans balancer (fichier publié ; pose de secours : la marche).
	walkSword = { duration = 1.0, speed = Movement.walkSpeed, pose = walkPose, samples = 24 },
	run = { duration = 0.6, speed = Movement.runSpeed, pose = runPose, samples = 36 }, -- 2 poses par image de la vidéo
}

----------------------------------------------------------------------
-- Construction des KeyframeSequence
----------------------------------------------------------------------

-- Transform de chaque Motor6D du R6, d'après les C0 des joints R6 :
-- - épaules et hanches : rotation Z = balancier (droite : + vers l'avant ; gauche : - vers l'avant),
--   rotation X (membre qui pend) et Y (membre levé) = vers le milieu du corps ; position : X = avant (droite) / arrière (gauche), Y = haut, Z = extérieur ;
-- - RootJoint et Neck : X = penché en avant, Y = incliné, Z = tourné ; position : Y = arrière, Z = haut.
local function limbCFrame(l: Limb, isRight: boolean): CFrame
	local r = math.rad
	local side = if isRight then 1 else -1
	-- « Vers le milieu » : autour de l'axe avant pour un membre qui pend, autour de l'axe vertical
	-- pour un membre levé à l'horizontale (sinon un bras tendu devant tournerait sur lui-même).
	return CFrame.new(side * l.forward, l.up, l.out)
		* CFrame.Angles(0, r(side * l.inward), 0)
		* CFrame.Angles(r(l.inward), 0, r(side * l.swing))
end

local function jointCFrames(b: BodyPose): { [string]: CFrame }
	local r = math.rad
	return {
		Torso = CFrame.new(0, -b.forward, b.bob) * CFrame.Angles(r(b.lean), r(b.roll), r(b.yaw)),
		Head = CFrame.Angles(r(-b.headUp), 0, r(b.headYaw)),
		["Right Arm"] = limbCFrame(b.rightArm, true),
		["Left Arm"] = limbCFrame(b.leftArm, false),
		["Right Leg"] = limbCFrame(b.rightLeg, true),
		["Left Leg"] = limbCFrame(b.leftLeg, false),
	}
end

local function makePose(name: string, cframe: CFrame, parent: Instance): Pose
	local pose = Instance.new("Pose")
	pose.Name = name
	pose.CFrame = cframe
	pose.EasingStyle = Enum.PoseEasingStyle.Linear
	pose.Parent = parent
	return pose
end

local LocomotionAnimations = {}

-- Construit la KeyframeSequence d'un cycle ("walk" ou "run"), en boucle, priorité Movement.
function LocomotionAnimations.build(name: string): KeyframeSequence
	local cycle = CYCLES[name]
	assert(cycle, "Animation de locomotion inconnue : " .. name)

	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = "Riftborn_" .. name
	sequence.Loop = true
	sequence.Priority = Enum.AnimationPriority.Movement

	for i = 0, cycle.samples do
		local t = i / cycle.samples
		local joints = jointCFrames(cycle.pose(t * 2 * math.pi))
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = t * cycle.duration
		local root = makePose("HumanoidRootPart", CFrame.identity, keyframe)
		local torso = makePose("Torso", joints.Torso, root)
		for _, limb in { "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" } do
			makePose(limb, joints[limb], torso)
		end
		keyframe.Parent = sequence
	end
	return sequence
end

-- ID à jouer : celui de la config, sinon une séquence locale dans Studio, sinon rien.
-- Séquences locales R15, sans changement des animations publiées.
local function studioClip(name: string): string?
	if not RunService:IsStudio() then
		return nil
	end
	local clip = ReplicatedStorage.Shared:FindFirstChild(name)
	if clip and clip:IsA("KeyframeSequence") then
		local ok, id = pcall(function()
			return KeyframeSequenceProvider:RegisterKeyframeSequence(clip)
		end)
		if ok then
			return id
		end
		warn("[LocomotionAnimations] Séquence indisponible", name, id)
	end
	return nil
end

local function animationId(name: string): string?
	local id = Animations.Locomotion[name]
	if id ~= "" then
		return id
	end
	if RunService:IsStudio() then
		local ok, tempId = pcall(function()
			return KeyframeSequenceProvider:RegisterKeyframeSequence(LocomotionAnimations.build(name))
		end)
		if ok then
			return tempId
		end
		warn("[LocomotionAnimations] Séquence locale impossible pour " .. name .. " : " .. tostring(tempId))
	end
	return nil
end

----------------------------------------------------------------------
-- Lecture en jeu
----------------------------------------------------------------------

local ids: { [string]: string } = {}
local tracks: { [string]: AnimationTrack } = {}
local current: string? = nil
local humanoid: Humanoid? = nil

local function setState(name: string?)
	if name == current then
		return
	end
	if current and tracks[current] then
		tracks[current]:Stop(FADE)
	end
	if name and tracks[name] then
		tracks[name]:Play(FADE)
	end
	current = name
end

local function isArmed(): boolean
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("WeaponId") ~= nil
end

local function idleState(): string?
	-- La garde de CombatController est prioritaire quand une arme est équipée.
	if not tracks.idle or isArmed() then
		return nil
	end
	return "idle"
end

local function update()
	local h = humanoid
	if not h or h.Health <= 0 or not h.RootPart then
		setState(nil)
		return
	end
	local state = h:GetState()
	local velocity = h.RootPart.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local onGround = state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.RunningNoPhysics
	if onGround and (h.MoveDirection.Magnitude < 0.1 or speed < MIN_MOVE_SPEED) then
		setState(idleState())
		return
	end
	if not onGround then
		setState(nil)
		return
	end

	-- Course si la vitesse demandée est celle de la course (réglée par MovementController).
	local name = if h.WalkSpeed >= Movement.runSpeed - 0.5 then "run" else "walk"
	if name == "walk" and tracks.walkSword and isArmed() then
		name = "walkSword"
	end
	setState(name)
	local track = tracks[name]
	if track then
		-- Les pas suivent la vitesse réelle (pente, ralentissement).
		track:AdjustSpeed(math.clamp(speed / CYCLES[name].speed, 0.5, 1.5))
	end
end

local function onCharacterAdded(character: Model)
	current = nil
	table.clear(tracks)
	local h = character:WaitForChild("Humanoid") :: Humanoid
	local animator = h:WaitForChild("Animator") :: Animator
	humanoid = h
	for name, id in ids do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = animator:LoadAnimation(animation)
		track.Priority = if name == "idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
		track.Looped = true
		tracks[name] = track
	end
end

function LocomotionAnimations.init()
	local idle = studioClip("ReposHybride")
	if idle then
		ids.idle = idle
	end
	for name in CYCLES do
		local id = animationId(name)
		if id then
			ids[name] = id
		end
	end
	if next(ids) == nil then
		return -- rien à jouer : on garde l'animation de base de Roblox
	end
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
	RunService.Heartbeat:Connect(update)
end

return LocomotionAnimations
