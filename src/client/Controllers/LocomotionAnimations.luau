--!strict
--[[
	LocomotionAnimations (T2b.10)

	Animations R6 de marche et de course du joueur.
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
local SAMPLES = 24 -- poses clés par cycle (interpolation linéaire : la courbe est déjà échantillonnée)
local MIN_MOVE_SPEED = 0.5 -- studs/s en dessous desquels on ne joue rien (Animate fait l'idle)
local FADE = 0.15 -- secondes de fondu entre marche, course et arrêt
local DUST_LIFETIME = 0.5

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
}

local function limb(swing: number, inward: number?, forward: number?, up: number?, out: number?): Limb
	return { swing = swing, inward = inward or 0, forward = forward or 0, up = up or 0, out = out or 0 }
end

-- Sinus « appuyé » : reste plus longtemps près des extrêmes, passe vite au milieu (mouvement plus nerveux).
local function snap(x: number, power: number): number
	return math.sign(x) * math.abs(x) ^ power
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

-- Course (référence course.mp4) : sprint d'anime.
-- Buste penché à ~40°, tête relevée. Les angles « vus du sol » = angle du membre + inclinaison du buste.
-- Bras : ~90° devant (passe devant la poitrine, vers le milieu) et ~80° derrière.
-- Jambes : la jambe d'appui part loin derrière (pied qui pousse), l'autre revient sous le corps,
-- genou haut (jambe remontée et avancée). Les membres se décalent un peu : effet de vitesse.
-- Le corps décolle entre deux appuis (plus haut quand les jambes sont écartées).
local RUN_LEAN = 40
local function runPose(p: number): BodyPose
	local s = math.sin(p) -- +1 : jambe droite devant, bras gauche devant
	local f = snap(s, 0.6)
	local rightFront = math.max(f, 0) -- 0..1 : jambe droite devant
	local leftFront = math.max(-f, 0)
	local spread = math.abs(f)
	-- Bras un peu en retard sur les jambes : le haut du corps suit, plus fluide.
	local a = snap(math.sin(p - 0.35), 0.6)
	local rightArmFront = math.max(-a, 0)
	local leftArmFront = math.max(a, 0)

	local legCenter = -25 + RUN_LEAN -- jambes en moyenne vers l'arrière (pieds qui poussent)
	local armCenter = 5 + RUN_LEAN
	return {
		lean = RUN_LEAN + 4 * math.cos(2 * p), -- plonge un peu plus à chaque appui
		roll = 5 * s,
		yaw = -16 * a, -- les épaules suivent les bras
		bob = -0.15 + 0.05 * spread, -- pieds au sol au passage des jambes, en l'air entre deux appuis
		forward = 0.15,
		headUp = RUN_LEAN + 2,
		headYaw = 8 * a,
		-- bras : swing, vers le milieu quand il passe devant, avancé et remonté devant, reculé derrière
		rightArm = limb(armCenter - 88 * a, 30 * rightArmFront - 5, 0.35 * rightArmFront - 0.2 * leftArmFront, 0.25 * rightArmFront + 0.15 * leftArmFront, -0.45 * rightArmFront),
		leftArm = limb(armCenter + 88 * a, 30 * leftArmFront - 5, 0.35 * leftArmFront - 0.2 * rightArmFront, 0.25 * leftArmFront + 0.15 * rightArmFront, -0.45 * leftArmFront),
		-- jambes : devant = genou monté (remontée et avancée) ; derrière = tendue loin en arrière
		rightLeg = limb(legCenter + 55 * f, 0, 0.3 * rightFront - 0.15 * leftFront + 0.15, 0.45 * rightFront, 0),
		leftLeg = limb(legCenter - 55 * f, 0, 0.3 * leftFront - 0.15 * rightFront + 0.15, 0.45 * leftFront, 0),
	}
end

local CYCLES: { [string]: Cycle } = {
	walk = { duration = 1.0, speed = Movement.walkSpeed, pose = walkPose },
	run = { duration = 0.5, speed = Movement.runSpeed, pose = runPose },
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

	for i = 0, SAMPLES do
		local t = i / SAMPLES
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

-- Petit nuage de poussière aux pieds quand la course démarre.
local function dustPuff(root: BasePart)
	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, -2.8, 0.5)
	attachment.Parent = root

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(215, 205, 185))
	emitter.Transparency = NumberSequence.new(0.4, 1)
	emitter.Size = NumberSequence.new(0.6, 2)
	emitter.Lifetime = NumberRange.new(0.3, DUST_LIFETIME)
	emitter.Speed = NumberRange.new(4, 7)
	emitter.SpreadAngle = Vector2.new(70, 20)
	emitter.EmissionDirection = Enum.NormalId.Back
	emitter.Drag = 4
	emitter.Rate = 0
	emitter.Parent = attachment
	emitter:Emit(10)

	task.delay(DUST_LIFETIME + 0.1, function()
		attachment:Destroy()
	end)
end

local function setState(name: string?)
	if name == current then
		return
	end
	if current and tracks[current] then
		tracks[current]:Stop(FADE)
	end
	if name and tracks[name] then
		tracks[name]:Play(FADE)
		local h = humanoid
		if name == "run" and h and h.RootPart then
			dustPuff(h.RootPart)
		end
	end
	current = name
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
	if not onGround or h.MoveDirection.Magnitude < 0.1 or speed < MIN_MOVE_SPEED then
		setState(nil)
		return
	end

	-- Course si la vitesse demandée est celle de la course (réglée par MovementController).
	local name = if h.WalkSpeed >= Movement.runSpeed - 0.5 then "run" else "walk"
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
		track.Priority = Enum.AnimationPriority.Movement
		track.Looped = true
		tracks[name] = track
	end
end

function LocomotionAnimations.init()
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
