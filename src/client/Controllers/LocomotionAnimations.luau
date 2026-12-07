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
local RunWind = require(script.Parent.RunWind)

local player = Players.LocalPlayer

-- Réglages
local SAMPLES = 24 -- poses clés par cycle (interpolation linéaire : la courbe est déjà échantillonnée)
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

-- Course (référence course.mp4, relevée image par image à 30 i/s) : sprint d'anime.
-- Le cycle est fait de DEUX POSES, avec une bascule entre elles. Dans la référence, la bascule
-- dure 1 à 2 images ; trop brutal en jeu (retour du développeur) : elle prend ici ~40 % du pas,
-- pour qu'on voie le bras partir en avant et la jambe partir en arrière. Les bras suivent les
-- jambes avec un petit retard. Pendant une pose, les membres continuent de dériver lentement
-- (la jambe arrière part de plus en plus loin, la jambe avant descend vers le sol).
-- Angles « vus du sol » (0 = vertical, + = vers l'avant) ; le code ajoute l'inclinaison du buste.
--   buste ~45° ; jambe avant +18° → +46° ; jambe arrière −60° → −88° (presque à l'horizontale) ;
--   bras avant à l'horizontale (+80° → +95°), avancé devant la poitrine ;
--   bras arrière à l'horizontale, un peu au-dessus de l'épaule (−90° → −105°).
-- Le corps reste en l'air pendant les poses et ne descend qu'au moment de la bascule (appui).
local RUN_LEAN = 45
local SWITCH_SHARPNESS = 1.3 -- plus grand = bascule plus rapide entre les deux poses (3 = référence)
local ARM_LAG = 0.3 -- radians de phase : retard des bras sur les jambes

-- Mélange entre l'angle « derrière » et l'angle « devant », avec la dérive pendant la pose.
-- w : 0 = membre derrière, 1 = membre devant ; d : 0..1, avancement dans la pose.
local function held(w: number, d: number, back0: number, back1: number, front0: number, front1: number): number
	local back = back0 + (back1 - back0) * d
	local front = front0 + (front1 - front0) * d
	return back + (front - back) * w
end

-- Position dans le pas pour une phase : f (-1..1, qui est devant) et d (0..1, avancement dans la pose).
local function stride(p: number): (number, number)
	local f = math.tanh(SWITCH_SHARPNESS * math.sin(p)) / math.tanh(SWITCH_SHARPNESS)
	return f, (p % math.pi) / math.pi
end

local function runPose(p: number): BodyPose
	local f, d = stride(p) -- f > 0 : jambe droite devant, bras gauche devant
	local fa, da = stride(p - ARM_LAG) -- les bras suivent avec un petit retard
	local rightLegFront = (f + 1) / 2 -- 0..1
	local leftLegFront = 1 - rightLegFront
	local leftArmFront = (fa + 1) / 2 -- bras opposé à la jambe
	local rightArmFront = 1 - leftArmFront
	local hold = math.abs(f) -- 1 pendant une pose, 0 au moment de la bascule
	local lean = RUN_LEAN - 4 * (1 - hold) -- se redresse un peu à l'appui

	-- Membres « décollés » du corps (comme dans la référence) : décalages donnés par rapport au sol
	-- (vers l'avant, vers le haut, en studs), convertis dans le repère du buste penché.
	local function shifted(swing: number, inward: number, worldForward: number, worldUp: number, out: number): Limb
		local a = math.rad(lean)
		local forward = worldForward * math.cos(a) - worldUp * math.sin(a)
		local up = worldForward * math.sin(a) + worldUp * math.cos(a)
		return limb(swing, inward, forward, up, out)
	end
	local function leg(front: number): Limb
		-- jambe avant : avancée sous le devant du buste ; jambe arrière : détachée loin derrière les hanches
		local back = 1 - front
		return shifted(RUN_LEAN + held(front, d, -65, -98, 22, 54), 0,
			0.35 * front - 0.7 * back, -0.15 * front + 0.35 * back, 0)
	end
	local function arm(front: number): Limb
		-- bras avant : descendu à mi-poitrine et poussé loin devant ;
		-- bras arrière : flotte au-dessus des épaules, un peu en arrière
		local back = 1 - front
		return shifted(RUN_LEAN + held(front, da, -95, -112, 86, 104), 30 * front - 5,
			0.6 * front - 0.3 * back, -0.5 * front + 0.95 * back, -0.45 * front + 0.1 * back)
	end

	return {
		lean = lean,
		roll = 4 * f,
		yaw = 8 * fa, -- épaule du bras avant légèrement avancée
		bob = -0.2 + 0.25 * hold, -- en l'air pendant les poses, descend à l'appui
		forward = 0.15,
		headUp = RUN_LEAN + 3,
		headYaw = -4 * fa,
		rightArm = arm(rightArmFront),
		leftArm = arm(leftArmFront),
		rightLeg = leg(rightLegFront),
		leftLeg = leg(leftLegFront),
	}
end

local CYCLES: { [string]: Cycle } = {
	walk = { duration = 1.0, speed = Movement.walkSpeed, pose = walkPose },
	run = { duration = 0.6, speed = Movement.runSpeed, pose = runPose },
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
local lastRunPhase: number? = nil -- pour repérer chaque appui de la course

local function setState(name: string?)
	if name == current then
		return
	end
	if current and tracks[current] then
		tracks[current]:Stop(FADE)
	end
	if name and tracks[name] then
		tracks[name]:Play(FADE)
		lastRunPhase = nil
		local h = humanoid
		if name == "run" and h and h.RootPart then
			RunWind.burst(h.RootPart, true)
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
		-- Coup de vent à chaque appui : la course bascule aux phases 0 et 0,5 du cycle.
		if name == "run" and track.Length > 0 then
			local phase = track.TimePosition / track.Length
			local last = lastRunPhase
			if last and (phase < last or (last < 0.5 and phase >= 0.5)) then
				RunWind.burst(h.RootPart)
			end
			lastRunPhase = phase
		end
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
