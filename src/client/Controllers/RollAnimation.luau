--!strict
--[[
	RollAnimation (T2b.12)

	Roulade avant en R6, jouée par MovementController pendant l'esquive.
	- Le geste est décrit par quelques poses clés (intention : plonger bras devant, se mettre en boule,
	  tourner d'un tour complet sur le buste, se réceptionner, se relever), puis lissé
	  (courbe cubique monotone) et échantillonné à 60 poses par seconde : la vitesse ne vient
	  que de l'écart entre les clés, et le tour complet ne prend jamais de raccourci.
	- `build()` construit la KeyframeSequence (vérifiée puis publiée depuis Studio,
	  voir tools/roulade_rbxmx.py) ; `export()` en donne les poses en chiffres pour ce script.
	- ID vide dans Data/Animations (section Roll) : dans Studio, séquence locale (rbxtemp://)
	  pour les tests ; en jeu publié, pas d'animation (l'esquive marche quand même).
]]

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Data.Animations)

local SAMPLE_RATE = 60 -- poses par seconde dans la séquence
local FADE_IN = 0.04
local FADE_OUT = 0.12

-- Une clé : temps (s) et pose. Angles en degrés, décalages en studs.
-- lean : buste basculé vers l'avant autour de son centre (360 = un tour complet)
-- bob : buste descendu (-) ; forward : buste avancé (+)
-- head : tête relevée (+) ou rentrée (-)
-- arm / leg : balancier par rapport au buste (+ = vers l'avant), droite et gauche
-- armIn : bras ramenés vers le milieu du corps (en boule, ils entourent les jambes)
type Key = {
	t: number,
	lean: number,
	bob: number,
	forward: number,
	head: number,
	armR: number,
	armL: number,
	armIn: number,
	legR: number,
	legL: number,
}

local function key(t, lean, bob, forward, head, armR, armL, armIn, legR, legL): Key
	return {
		t = t, lean = lean, bob = bob, forward = forward, head = head,
		armR = armR, armL = armL, armIn = armIn, legR = legR, legL = legL,
	}
end

-- Rappel : un membre pointe vers l'avant de (balancier - inclinaison du buste) par rapport à la verticale.
-- Référence : Riftborn-references/mouvement/roulade.mp4 (vers 3,8 s, vue de profil) :
-- appel, plongeon « superman » (corps à l'horizontale, bras tendus devant, jambes derrière, en l'air ~3 images),
-- mains puis tête au sol, demi-tour rapide en boule, sortie assise, relevé.
local KEYS: { Key } = {
	--  t     lean  bob    fwd   tête  brasD brasG  in   jambeD jambeG
	-- appel : petit accroupi, bras en arrière
	key(0.00, 12, -0.3, 0.0, 0, -25, -30, 0, 0, 0),
	-- envol : le corps bascule vers l'avant, les bras partent devant, les jambes poussent
	key(0.05, 50, -0.4, 0.2, 15, 150, 145, 0, -10, 5),
	-- plongeon : à l'horizontale, en l'air, bras tendus dans l'axe du corps, jambes tendues derrière, regard devant
	key(0.10, 88, -1.65, 0.3, 30, 178, 175, -5, 0, 5),
	key(0.15, 100, -1.95, 0.3, 20, 172, 170, -5, 5, 10),
	-- contact : mains au sol, la tête rentre, les jambes passent par-dessus
	key(0.20, 145, -2.0, 0.3, -30, 120, 118, 10, 45, 50),
	-- en boule : genoux à la poitrine, bras autour des jambes
	key(0.25, 225, -1.6, 0.2, -35, 72, 72, 25, 108, 110),
	key(0.30, 305, -1.4, 0.05, -30, 68, 68, 25, 104, 104),
	-- sortie assise : les jambes se déplient vers le sol
	key(0.35, 362, -0.85, 0.0, -8, 50, 45, 15, 70, 40),
	-- réception accroupie, une jambe devant, bras vers l'avant pour l'équilibre
	key(0.39, 380, -0.5, 0.0, 5, 30, 25, 5, 55, -5),
	-- relevé
	key(0.50, 360, 0, 0, 0, 0, 0, 0, 0, 0),
}
local FIELDS = { "lean", "bob", "forward", "head", "armR", "armL", "armIn", "legR", "legL" }
local DURATION = KEYS[#KEYS].t

----------------------------------------------------------------------
-- Courbe cubique monotone (Fritsch-Carlson, comme PCHIP) : passe par chaque clé,
-- sans dépasser entre deux clés.
----------------------------------------------------------------------

local function slopes(ts: { number }, ys: { number }): { number }
	local n = #ts
	local d = {}
	for i = 1, n - 1 do
		d[i] = (ys[i + 1] - ys[i]) / (ts[i + 1] - ts[i])
	end
	local m = {}
	m[1], m[n] = 0, 0 -- départ et arrivée sans à-coup
	for i = 2, n - 1 do
		if d[i - 1] * d[i] <= 0 then
			m[i] = 0
		else
			local h0, h1 = ts[i] - ts[i - 1], ts[i + 1] - ts[i]
			local w1, w2 = 2 * h1 + h0, h1 + 2 * h0
			m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
		end
	end
	return m
end

local CURVES: { [string]: { ys: { number }, ms: { number } } } = {}
local TIMES: { number } = {}
for i, k in KEYS do
	TIMES[i] = k.t
end
for _, field in FIELDS do
	local ys = {}
	for i, k in KEYS do
		ys[i] = (k :: any)[field]
	end
	CURVES[field] = { ys = ys, ms = slopes(TIMES, ys) }
end

local function sample(field: string, t: number): number
	local c = CURVES[field]
	local n = #TIMES
	if t <= TIMES[1] then
		return c.ys[1]
	elseif t >= TIMES[n] then
		return c.ys[n]
	end
	local i = 1
	while TIMES[i + 1] < t do
		i += 1
	end
	local h = TIMES[i + 1] - TIMES[i]
	local s = (t - TIMES[i]) / h
	local s2, s3 = s * s, s * s * s
	return (2 * s3 - 3 * s2 + 1) * c.ys[i] + (s3 - 2 * s2 + s) * h * c.ms[i]
		+ (-2 * s3 + 3 * s2) * c.ys[i + 1] + (s3 - s2) * h * c.ms[i + 1]
end

----------------------------------------------------------------------
-- Poses des Motor6D (mêmes conventions que LocomotionAnimations)
-- - RootJoint et Neck : rotation X = penché en avant ; position Y = arrière, Z = haut.
-- - Épaules et hanches : rotation Z = balancier (droite : + vers l'avant, gauche : -),
--   rotation X = vers le milieu du corps.
----------------------------------------------------------------------

local LIMBS = { "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }

local function limbCFrame(swing: number, inward: number, isRight: boolean): CFrame
	local r = math.rad
	local side = if isRight then 1 else -1
	return CFrame.Angles(0, r(side * inward), 0) * CFrame.Angles(r(inward), 0, r(side * swing))
end

-- Joints du R6 (C0, C1 de Roblox), et taille de chaque pièce : pour trouver le point le plus bas du corps.
local R6 = {
	Torso = { CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), Vector3.new(2, 2, 1) },
	Head = { CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), Vector3.new(1.25, 1.25, 1.25) },
	["Right Arm"] = { CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), Vector3.new(1, 2, 1) },
	["Left Arm"] = { CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), Vector3.new(1, 2, 1) },
	["Right Leg"] = { CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), Vector3.new(1, 2, 1) },
	["Left Leg"] = { CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), Vector3.new(1, 2, 1) },
}
local GROUND = -3 -- le sol, sous le centre de la racine (R6)
local CONTACT = 0.05 -- la boule appuie à peine dans le sol
local MAX_SINK = 0.1 -- hors de la boule : on tolère que les pieds rentrent un peu, pas plus
-- Pendant la boule (poids 1), le corps roule sur le sol ; entre deux, transition. Le plongeon, avant, reste en l'air.
local BALL_FROM, BALL_START, BALL_END, BALL_TO = 0.17, 0.21, 0.33, 0.37

-- Point le plus bas du corps (repère de la racine) pour une pose donnée.
local function lowestPoint(joints: { [string]: CFrame }): number
	local torso = R6.Torso[1] * joints.Torso * R6.Torso[2]:Inverse()
	local low = math.huge
	for name, joint in R6 do
		local cf = if name == "Torso" then torso else torso * joint[1] * joints[name] * joint[2]:Inverse()
		local half = joint[3] / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					low = math.min(low, (cf * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)).Y)
				end
			end
		end
	end
	return low
end

local function ballWeight(t: number): number
	if t <= BALL_FROM or t >= BALL_TO then
		return 0
	elseif t < BALL_START then
		return (t - BALL_FROM) / (BALL_START - BALL_FROM)
	elseif t > BALL_END then
		return (BALL_TO - t) / (BALL_TO - BALL_END)
	end
	return 1
end

-- Paramètres de la pose à l'instant t (mêmes champs que les clés ; bob calculé).
type Params = { [string]: number }

local function jointsOf(p: Params): { [string]: CFrame }
	return {
		Torso = CFrame.new(0, -p.forward, p.bob) * CFrame.Angles(math.rad(p.lean), 0, 0),
		Head = CFrame.Angles(math.rad(-p.head), 0, 0),
		["Right Arm"] = limbCFrame(p.armR, p.armIn, true),
		["Left Arm"] = limbCFrame(p.armL, p.armIn, false),
		["Right Leg"] = limbCFrame(p.legR, 0, true),
		["Left Leg"] = limbCFrame(p.legL, 0, false),
	}
end

local function paramsAt(t: number): Params
	local p: Params = {}
	for _, field in FIELDS do
		p[field] = sample(field, t)
	end
	-- Hauteur du buste : en boule, posé sur le sol ; sinon celle des clés, remontée si le corps s'enfonce.
	local keyed = p.bob
	p.bob = 0
	local onGround = GROUND - lowestPoint(jointsOf(p)) -- hauteur qui pose le point le plus bas sur le sol
	local bob = math.max(keyed, onGround - MAX_SINK)
	p.bob = bob + ballWeight(t) * (onGround - CONTACT - bob)
	return p
end

local function makePose(name: string, cframe: CFrame, parent: Instance): Pose
	local pose = Instance.new("Pose")
	pose.Name = name
	pose.CFrame = cframe
	pose.EasingStyle = Enum.PoseEasingStyle.Linear
	pose.Parent = parent
	return pose
end

local RollAnimation = {}

RollAnimation.DURATION = DURATION

-- Temps de chaque pose de la séquence.
local function sampleTimes(): { number }
	local count = math.ceil(DURATION * SAMPLE_RATE)
	local times = {}
	for i = 0, count do
		times[i + 1] = math.min(i / SAMPLE_RATE, DURATION)
	end
	return times
end

function RollAnimation.build(): KeyframeSequence
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = "Riftborn_roll"
	sequence.Loop = false
	sequence.Priority = Enum.AnimationPriority.Action4
	for _, t in sampleTimes() do
		local joints = jointsOf(paramsAt(t))
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = t
		local root = makePose("HumanoidRootPart", CFrame.identity, keyframe)
		local torso = makePose("Torso", joints.Torso, root)
		for _, limb in LIMBS do
			makePose(limb, joints[limb], torso)
		end
		keyframe.Parent = sequence
	end
	return sequence
end

-- Poses en chiffres, pour tools/roulade_rbxmx.py : une ligne par pose, { t, lean, bob, forward, head, armR, armL, armIn, legR, legL }.
function RollAnimation.export(): { { number } }
	local out = {}
	for _, t in sampleTimes() do
		local p = paramsAt(t)
		local row = { t }
		for _, field in FIELDS do
			table.insert(row, math.round(p[field] * 1e5) / 1e5)
		end
		table.insert(out, row)
	end
	return out
end

----------------------------------------------------------------------
-- Lecture en jeu
----------------------------------------------------------------------

local animationId: string? = nil
local track: AnimationTrack? = nil

local function resolveId(): string?
	local id = Animations.Roll.roll
	if id ~= "" then
		return id
	end
	if RunService:IsStudio() then
		local ok, tempId = pcall(function()
			return KeyframeSequenceProvider:RegisterKeyframeSequence(RollAnimation.build())
		end)
		if ok then
			return tempId
		end
		warn("[RollAnimation] Séquence locale impossible : " .. tostring(tempId))
	end
	return nil
end

function RollAnimation.init()
	animationId = resolveId()
end

-- À appeler à chaque nouveau personnage.
function RollAnimation.load(humanoid: Humanoid)
	track = nil
	local id = animationId
	if not id then
		return
	end
	local animator = humanoid:WaitForChild("Animator") :: Animator
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local loaded = animator:LoadAnimation(animation)
	loaded.Priority = Enum.AnimationPriority.Action4
	loaded.Looped = false
	track = loaded
end

-- Joue la roulade : plongeon, tour complet (fini vers 0,35 s, juste après l'élan), puis le relevé.
function RollAnimation.play()
	local t = track
	if t then
		t:Play(FADE_IN)
	end
end

function RollAnimation.stop()
	local t = track
	if t and t.IsPlaying then
		t:Stop(FADE_OUT)
	end
end

return RollAnimation
