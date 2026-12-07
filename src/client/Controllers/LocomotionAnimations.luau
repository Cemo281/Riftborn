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
local SAMPLES = 16 -- poses clés par cycle (interpolées en douceur entre elles)
local MIN_MOVE_SPEED = 0.5 -- studs/s en dessous desquels on ne joue rien (Animate fait l'idle)
local FADE = 0.15 -- secondes de fondu entre marche, course et arrêt
local DUST_LIFETIME = 0.5

type Angles = {
	lean: number, -- buste penché vers l'avant (degrés)
	roll: number, -- buste incliné sur le côté
	yaw: number, -- buste tourné (épaules qui suivent la foulée)
	bob: number, -- buste monté (+) ou baissé (-), en studs
	head: number, -- tête relevée (+)
	rightArm: number, -- bras vers l'avant (+) ou l'arrière (-)
	leftArm: number,
	rightLeg: number, -- jambe vers l'avant (+) ou l'arrière (-)
	leftLeg: number,
	legSpread: number, -- jambes écartées (+) ou croisées (-)
	armSpread: number, -- bras écartés du corps
}

type Cycle = {
	duration: number, -- secondes pour deux pas
	speed: number, -- vitesse (studs/s) à laquelle la durée ci-dessus est juste
	pose: (phase: number) -> Angles, -- phase de 0 à 2π
}

-- Marche (référence marche.mp4) : calme et souple, ~1 s pour deux pas,
-- bras qui se balancent peu, léger dandinement, jambes qui se croisent un peu.
local function walkPose(p: number): Angles
	local s = math.sin(p)
	return {
		lean = 3,
		roll = 4 * s,
		yaw = 5 * s,
		bob = 0.08 * math.cos(2 * p),
		head = 0,
		rightArm = -18 * s,
		leftArm = 18 * s,
		rightLeg = 28 * s,
		leftLeg = -28 * s,
		legSpread = -3,
		armSpread = 4,
	}
end

-- Course (référence course.mp4) : buste très penché, tête en avant mais relevée,
-- bras qui pompent fort, grandes foulées, ~0,5 s pour deux pas.
local function runPose(p: number): Angles
	local s = math.sin(p)
	return {
		lean = 32,
		roll = 0,
		yaw = 10 * s,
		-- buste plus bas en pleine foulée : les pieds restent près du sol
		bob = -0.425 + 0.325 * math.cos(2 * p),
		head = 30,
		-- Le buste penché envoie bras et jambes vers l'arrière : la base vers l'avant compense.
		-- Bras : ~60° devant, ~55° derrière (vus du sol) ; jambe montée plus haut devant.
		rightArm = 35 - 60 * s,
		leftArm = 35 + 60 * s,
		rightLeg = 32 + 50 * s + 10 * math.max(s, 0),
		leftLeg = 32 - 50 * s + 10 * math.max(-s, 0),
		legSpread = 0,
		armSpread = 8,
	}
end

local CYCLES: { [string]: Cycle } = {
	walk = { duration = 1.0, speed = Movement.walkSpeed, pose = walkPose },
	run = { duration = 0.5, speed = Movement.runSpeed, pose = runPose },
}

----------------------------------------------------------------------
-- Construction des KeyframeSequence
----------------------------------------------------------------------

-- Transform de chaque Motor6D du R6. Les axes viennent des C0 des joints R6 :
-- épaule et hanche droites : +Z = vers l'avant ; gauches : -Z = vers l'avant ;
-- RootJoint et Neck : +X = penché en avant, +Y = incliné, +Z = tourné.
local function jointCFrames(a: Angles): { [string]: CFrame }
	local r = math.rad
	return {
		Torso = CFrame.new(0, 0, a.bob) * CFrame.Angles(r(a.lean), r(a.roll), r(a.yaw)),
		Head = CFrame.Angles(r(-a.head), 0, r(-a.yaw * 0.5)),
		["Right Arm"] = CFrame.Angles(r(a.armSpread), 0, r(a.rightArm)),
		["Left Arm"] = CFrame.Angles(r(a.armSpread), 0, r(-a.leftArm)),
		["Right Leg"] = CFrame.Angles(r(a.legSpread), 0, r(a.rightLeg)),
		["Left Leg"] = CFrame.Angles(r(a.legSpread), 0, r(-a.leftLeg)),
	}
end

local function makePose(name: string, cframe: CFrame, parent: Instance): Pose
	local pose = Instance.new("Pose")
	pose.Name = name
	pose.CFrame = cframe
	pose.EasingStyle = Enum.PoseEasingStyle.Cubic
	pose.EasingDirection = Enum.PoseEasingDirection.InOut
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
