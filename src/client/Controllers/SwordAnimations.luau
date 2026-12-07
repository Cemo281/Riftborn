--!strict
--[[
	SwordAnimations

	Les 3 coups du combo d'épée (R6), la garde (pose tenue quand l'épée est en main)
	et la traînée de la lame.

	- Coup publié (ID dans Data/Animations, section Combat) : chargé dans l'Animator du personnage,
	  donc vu par tous les joueurs.
	- ID "" : dans Studio, la séquence est construite ici et enregistrée pour un aperçu local ;
	  en jeu, play() renvoie false et le CombatController garde l'animation de Roblox.
	- Traînée : chaque client la crée sur l'arme de chaque personnage et l'allume quand l'Animator
	  de ce personnage joue un des coups. Les autres joueurs la voient donc aussi.

	Les poses sont écrites dans le repère de la pièce parente (le Torso pour les membres,
	la racine pour le Torso), en degrés, rotations appliquées Z puis X puis Y :
	- Torso : rx < 0 = penché en avant, ry > 0 = tourné à gauche, y < 0 = accroupi.
	- Bras : rx > 0 = levé vers l'avant (180 = au-dessus de la tête), rz = écarté sur le côté
	  (> 0 pour le bras droit, < 0 pour le gauche), ry = balayage horizontal (> 0 vers la gauche).
	- Jambes : rx > 0 = vers l'avant. Tête : ry > 0 = regarde à gauche.
	La lame de l'épée part du poing, perpendiculaire au bras.
	Les membres ont un petit décalage (x, y) : ils sont un peu décollés du corps, comme dans
	les animations R6 soignées. Coups et garde copiés de la vidéo de référence (combat/epee.mp4).
]]

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Data.Animations)

local SwordAnimations = {}

type Poses = { [string]: CFrame }
type Key = { time: number, poses: Poses, ease: string? }
export type Clip = {
	name: string, -- clé dans Data/Animations (section Combat)
	keys: { Key },
	length: number?, -- coups : fin de la pose tenue (secondes), on relâche ensuite en fondu
	trail: { number }?, -- coups : fenêtre de la traînée, { début, fin } en secondes
	looped: boolean?, -- garde : rejouée en boucle
	priority: string?, -- "Idle" pour la garde (la marche et la course passent par-dessus), sinon Action
}

local function p(x: number, y: number, z: number, rx: number, ry: number, rz: number): CFrame
	return CFrame.new(x, y, z) * CFrame.fromEulerAnglesYXZ(math.rad(rx), math.rad(ry), math.rad(rz))
end

-- Rythme (vidéo de référence) : préparation courte, coup en 1 ou 2 images, arrêt ~0,13 s sur la pose.
local CLIPS: { Clip } = {
	-- Coup 1 (vidéo, images 10 → 21) : l'épée monte derrière, le corps pivote vers la gauche,
	-- balaie à l'horizontale et finit accroupi, la lame basse.
	{
		name = "swing1",
		length = 0.4,
		trail = { 0.05, 0.25 },
		keys = {
			{ time = 0, poses = {
				Torso = p(0, -0.1, 0, -10, -145, 0), Head = p(0, 0.1, 0, 9, 30, 5),
				["Right Arm"] = p(0.3, -0.1, 0, 61, -151, -118), ["Left Arm"] = p(-0.3, -0.1, 0, 8, -35, -81),
				["Right Leg"] = p(0.15, -0.1, 0, -8, 145, -9), ["Left Leg"] = p(-0.15, -0.1, 0, 6, 55, 8),
			} },
			{ time = 0.1, poses = {
				Torso = p(0, -0.1, 0, -2, -6, -15), Head = p(0, 0.1, 0, 0, 6, 15),
				["Right Arm"] = p(0.3, -0.1, 0, -5, -84, -178), ["Left Arm"] = p(-0.3, -0.1, 0, 12, 3, -13),
				["Right Leg"] = p(0.15, -0.1, 0, 10, 12, 32), ["Left Leg"] = p(-0.15, -0.1, 0, 0, 6, 5),
			} },
			{ time = 0.133, poses = {
				Torso = p(0, -0.4, 0, -15, 90, 0), Head = p(0, 0.1, 0, 15, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 50, 0, 0), ["Left Arm"] = p(-0.3, -0.1, 0, -15, 0, 0),
				["Right Leg"] = p(0.15, -0.1, 0, -5, 0, 0), ["Left Leg"] = p(-0.15, -0.1, 0, 40, 0, 0),
			} },
			{ time = 0.233, ease = "CubicV2", poses = {
				Torso = p(0, -0.9, 0, -27, -154, -13), Head = p(0, 0.1, 0, 24, 16, 18),
				["Right Arm"] = p(0.3, -0.1, 0, 17, -123, -32), ["Left Arm"] = p(-0.3, -0.1, 0, 36, 67, 90),
				["Right Leg"] = p(0.15, -0.1, 0, 24, 117, 27), ["Left Leg"] = p(-0.15, -0.1, 0, 41, 34, 49),
			} },
			{ time = 0.4, poses = {
				Torso = p(0, -0.95, 0, -27, -154, -13), Head = p(0, 0.1, 0, 24, 16, 18),
				["Right Arm"] = p(0.3, -0.1, 0, 17, -123, -32), ["Left Arm"] = p(-0.3, -0.1, 0, 36, 67, 90),
				["Right Leg"] = p(0.15, -0.1, 0, 24, 117, 27), ["Left Leg"] = p(-0.15, -0.1, 0, 41, 34, 49),
			} },
		},
	},
	-- Coup 2 (images 25 → 37) : revers ; armé dans le dos, le bras traverse vers la droite
	-- et finit tendu, lame basse sur le côté.
	{
		name = "swing2",
		length = 0.45,
		trail = { 0.08, 0.28 },
		keys = {
			{ time = 0, poses = {
				Torso = p(0, -0.5, 0, -14, -180, 14), Head = p(0, 0.1, 0, 7, -3, -7),
				["Right Arm"] = p(0.3, -0.1, 0, 67, 103, 137), ["Left Arm"] = p(-0.3, -0.1, 0, 4, -11, -142),
				["Right Leg"] = p(0.15, -0.1, 0, 16, -3, 11), ["Left Leg"] = p(-0.15, -0.1, 0, 27, -9, -23),
			} },
			{ time = 0.133, poses = {
				Torso = p(0, -0.3, 0, -8, 105, -2), Head = p(0, 0.1, 0, 8, -15, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -1, 64, 103), ["Left Arm"] = p(-0.3, -0.1, 0, -24, -38, 38),
				["Right Leg"] = p(0.15, -0.1, 0, 18, -15, 0), ["Left Leg"] = p(-0.15, -0.1, 0, -4, -15, 0),
			} },
			{ time = 0.2, ease = "CubicV2", poses = {
				Torso = p(0, -0.4, 0, -10, -10, 2), Head = p(0, 0.1, 0, 9, -15, -4),
				["Right Arm"] = p(0.3, -0.1, 0, -34, -116, -88), ["Left Arm"] = p(-0.3, -0.1, 0, 10, 10, -100),
				["Right Leg"] = p(0.15, -0.1, 0, 20, 0, 0), ["Left Leg"] = p(-0.15, -0.1, 0, 2, 3, -20),
			} },
			{ time = 0.333, poses = {
				Torso = p(0, -0.45, 0, -8, -35, 0), Head = p(0, 0.1, 0, 8, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -34, -115, -81), ["Left Arm"] = p(-0.3, -0.1, 0, 22, -35, -48),
				["Right Leg"] = p(0.15, -0.1, 0, 18, 0, 2), ["Left Leg"] = p(-0.15, -0.1, 0, -7, 2, -9),
			} },
			{ time = 0.45, poses = {
				Torso = p(0, -0.5, 0, -8, -35, 0), Head = p(0, 0.1, 0, 8, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -34, -115, -81), ["Left Arm"] = p(-0.3, -0.1, 0, 22, -35, -48),
				["Right Leg"] = p(0.15, -0.1, 0, 18, 0, 2), ["Left Leg"] = p(-0.15, -0.1, 0, -7, 2, -9),
			} },
		},
	},
	-- Coup 3 (final, images 40 → 56) : lame levée en pivotant, armée derrière l'épaule, coup
	-- de face puis le corps continue de tourner et finit accroupi, lame basse.
	{
		name = "swing3",
		length = 0.5,
		trail = { 0.12, 0.35 },
		keys = {
			{ time = 0, poses = {
				Torso = p(0, -0.3, 0, -30, -90, 0), Head = p(0, 0.1, 0, 0, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 60, -138, 126), ["Left Arm"] = p(-0.3, -0.1, 0, 49, -8, -20),
				["Right Leg"] = p(0.15, -0.1, 0, 17, 2, -6), ["Left Leg"] = p(-0.15, -0.1, 0, 25, 2, -19),
			} },
			{ time = 0.133, poses = {
				Torso = p(0, -0.2, 0, 8, -90, 0), Head = p(0, 0.1, 0, -8, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -5, 177, -173), ["Left Arm"] = p(-0.3, -0.1, 0, 0, -90, -107),
				["Right Leg"] = p(0.15, -0.1, 0, -26, 0, 0), ["Left Leg"] = p(-0.15, -0.1, 0, 7, 0, 0),
			} },
			{ time = 0.233, poses = {
				Torso = p(0, -0.3, 0, 4, 0, 3), Head = p(0, 0.1, 0, -4, 0, -3),
				["Right Arm"] = p(0.3, -0.1, 0, -4, 0, 92), ["Left Arm"] = p(-0.3, -0.1, 0, 18, -16, -36),
				["Right Leg"] = p(0.15, -0.1, 0, 4, -1, -3), ["Left Leg"] = p(-0.15, -0.1, 0, -9, 1, -14),
			} },
			{ time = 0.3, ease = "CubicV2", poses = {
				Torso = p(0, -0.8, 0, -19, 170, 17), Head = p(0, 0.1, 0, 7, -6, -7),
				["Right Arm"] = p(0.3, -0.1, 0, -6, -71, 32), ["Left Arm"] = p(-0.3, -0.1, 0, 7, -16, -141),
				["Right Leg"] = p(0.15, -0.1, 0, 21, -96, -6), ["Left Leg"] = p(-0.15, -0.1, 0, 36, -21, -36),
			} },
			{ time = 0.5, poses = {
				Torso = p(0, -0.85, 0, -19, 170, 17), Head = p(0, 0.1, 0, 7, -6, -7),
				["Right Arm"] = p(0.3, -0.1, 0, -6, -71, 32), ["Left Arm"] = p(-0.3, -0.1, 0, 7, -16, -141),
				["Right Leg"] = p(0.15, -0.1, 0, 21, -96, -6), ["Left Leg"] = p(-0.15, -0.1, 0, 36, -21, -36),
			} },
		},
	},
	-- Garde (image 0 de la vidéo) : debout, jambes écartées, torse de trois quarts, bras gauche
	-- devant, bras droit un peu en arrière, la lame basse sur le côté. Les membres sont un peu
	-- décollés du corps (comme dans les animations R6 soignées). Respiration lente (2 s).
	{
		name = "stance",
		looped = true,
		priority = "Idle",
		keys = {
			{ time = 0, poses = {
				Torso = p(0, -0.15, 0, -8, -25, 0), Head = p(0, 0.1, 0, 0, 15, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -10, 20, 8), ["Left Arm"] = p(-0.3, -0.1, 0, 8, 45, -5),
				["Right Leg"] = p(0.15, 0, 0, 20, -30, 3), ["Left Leg"] = p(-0.15, 0, 0, -8, 45, -3),
			} },
			{ time = 1, poses = {
				Torso = p(0, -0.18, 0, -10, -25, 0), Head = p(0, 0.1, 0, -2, 15, 0),
				["Right Arm"] = p(0.32, -0.1, 0, -12, 20, 10), ["Left Arm"] = p(-0.32, -0.1, 0, 10, 45, -7),
				["Right Leg"] = p(0.15, 0, 0, 21, -30, 3), ["Left Leg"] = p(-0.15, 0, 0, -7, 45, -3),
			} },
			{ time = 2, poses = {
				Torso = p(0, -0.15, 0, -8, -25, 0), Head = p(0, 0.1, 0, 0, 15, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -10, 20, 8), ["Left Arm"] = p(-0.3, -0.1, 0, 8, 45, -5),
				["Right Leg"] = p(0.15, 0, 0, 20, -30, 3), ["Left Leg"] = p(-0.15, 0, 0, -8, 45, -3),
			} },
		},
	},
}
SwordAnimations.CLIPS = CLIPS
local STANCE = #CLIPS -- la garde est la dernière entrée ; les coups sont 1, 2, 3

local FADE_IN = 0.05
local FADE_OUT = 0.15

-- Rotation du C0 des Motor6D d'un R6 standard (pièce animée → rotation de son articulation).
local JOINT_ROTATION: { [string]: CFrame } = {
	Torso = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	Head = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	["Right Arm"] = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	["Right Leg"] = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	["Left Arm"] = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
	["Left Leg"] = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
}
local LIMBS = { "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }

-- Pose écrite dans le repère du parent → Transform du Motor6D (ce que stocke une Pose).
function SwordAnimations.toTransform(part: string, pose: CFrame): CFrame
	local rotation = JOINT_ROTATION[part]
	return rotation:Inverse() * pose * rotation
end

local function newPose(name: string, cframe: CFrame, ease: string?): Pose
	local pose = Instance.new("Pose")
	pose.Name = name
	pose.CFrame = cframe
	pose.EasingStyle = if ease then (Enum.PoseEasingStyle :: any)[ease] else Enum.PoseEasingStyle.Linear
	pose.EasingDirection = Enum.PoseEasingDirection.Out
	return pose
end

local function priorityOf(clip: Clip): Enum.AnimationPriority
	return if clip.priority == "Idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
end

-- Construit la KeyframeSequence d'une animation (aussi utilisée pour la publier).
function SwordAnimations.buildSequence(index: number): KeyframeSequence
	local clip = CLIPS[index]
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = clip.name
	sequence.Loop = clip.looped == true
	sequence.Priority = priorityOf(clip)
	for _, key in clip.keys do
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = key.time
		local root = newPose("HumanoidRootPart", CFrame.identity, key.ease)
		local torso = newPose("Torso", SwordAnimations.toTransform("Torso", key.poses.Torso), key.ease)
		for _, limb in LIMBS do
			newPose(limb, SwordAnimations.toTransform(limb, key.poses[limb]), key.ease).Parent = torso
		end
		torso.Parent = root
		root.Parent = keyframe
		keyframe.Parent = sequence
	end
	return sequence
end

-- ID à jouer pour un coup : publié, ou enregistré pour l'aperçu dans Studio, sinon nil.
local registeredIds: { [number]: string } = {}
local indexById: { [string]: number } = {} -- clé : normalizeId(id)

-- Un même ID peut arriver écrit « rbxassetid://123 » ou « …asset/?id=123 » : on garde le numéro.
local function normalizeId(id: string): string
	return string.match(id, "^rbxassetid://(%d+)$") or string.match(id, "[?&]id=(%d+)") or id
end

local function animationId(index: number): string?
	local published = (Animations.Combat :: { [string]: string })[CLIPS[index].name]
	if published and published ~= "" then
		return if string.find(published, "://") then published else "rbxassetid://" .. published
	end
	if not RunService:IsStudio() then
		return nil
	end
	if not registeredIds[index] then
		local ok, id = pcall(function()
			return KeyframeSequenceProvider:RegisterKeyframeSequence(SwordAnimations.buildSequence(index))
		end)
		if not ok then
			warn("[SwordAnimations] aperçu impossible :", id)
			return nil
		end
		registeredIds[index] = id
		indexById[normalizeId(id)] = index
	end
	return registeredIds[index]
end

-- Pistes déjà chargées, par Animator. On retire l'Animator quand il est détruit.
local loadedTracks: { [Animator]: { [number]: AnimationTrack } } = {}
local playingTrack: { [Animator]: AnimationTrack } = {}

local function getAnimator(character: Model): Animator?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid:FindFirstChildOfClass("Animator")
end

-- Piste chargée (une fois par Animator) pour l'animation `index`, ou nil si aucune n'est disponible.
local function getTrack(animator: Animator, index: number): AnimationTrack?
	local tracks = loadedTracks[animator]
	if not tracks then
		tracks = {}
		loadedTracks[animator] = tracks
		animator.Destroying:Connect(function()
			loadedTracks[animator] = nil
			playingTrack[animator] = nil
		end)
	end
	local track = tracks[index]
	if not track then
		local id = animationId(index)
		if not id then
			return nil
		end
		local clip = CLIPS[index]
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		track = animator:LoadAnimation(animation)
		track.Priority = priorityOf(clip)
		track.Looped = clip.looped == true
		tracks[index] = track
	end
	return track
end

-- Joue le coup `index` sur le personnage. false = pas d'animation disponible (garder celle de Roblox).
function SwordAnimations.play(character: Model, index: number): boolean
	local swing = CLIPS[index]
	local animator = getAnimator(character)
	local track = swing and index ~= STANCE and animator and getTrack(animator, index)
	if not (animator and track) then
		return false
	end

	-- Deux coups de même priorité se mélangeraient : on coupe le précédent.
	local previous = playingTrack[animator]
	if previous and previous ~= track then
		previous:Stop(FADE_IN)
	end
	playingTrack[animator] = track
	track:Play(FADE_IN)
	local thisTrack = track
	task.delay(swing.length or 0, function()
		if playingTrack[animator] == thisTrack then
			thisTrack:Stop(FADE_OUT)
		end
	end)
	return true
end

-- Garde ------------------------------------------------------------------------------------

-- « toolnone » du script Animate : bras tendu à l'horizontale quand un outil est en main.
-- Même priorité (Idle) que la garde : on la coupe pour qu'elles ne se mélangent pas.
local ROBLOX_TOOL_NONE = "182393478"
local STANCE_FADE = 0.2
local stanceOn: { [Animator]: boolean } = {}
local stanceWatched: { [Animator]: boolean } = {}

local function stopToolNone(animator: Animator)
	for _, track in animator:GetPlayingAnimationTracks() do
		if normalizeId(track.Animation and track.Animation.AnimationId or "") == ROBLOX_TOOL_NONE then
			track:Stop(STANCE_FADE)
		end
	end
end

-- Met ou retire la garde (épée en main / rangée). Sans animation disponible : rien ne change.
function SwordAnimations.setStance(character: Model, on: boolean)
	local animator = getAnimator(character)
	local track = animator and getTrack(animator, STANCE)
	if not (animator and track) then
		return
	end
	local wasOn = stanceOn[animator] == true
	stanceOn[animator] = on
	if not on then
		track:Stop(STANCE_FADE)
		return
	end
	if not stanceWatched[animator] then
		stanceWatched[animator] = true
		animator.AnimationPlayed:Connect(function(played)
			if stanceOn[animator] and normalizeId(played.Animation and played.Animation.AnimationId or "") == ROBLOX_TOOL_NONE then
				played:Stop(STANCE_FADE)
			end
		end)
		animator.Destroying:Connect(function()
			stanceOn[animator] = nil
			stanceWatched[animator] = nil
		end)
	end
	stopToolNone(animator)
	-- Une piste en train de s'éteindre (fondu de Stop) compte encore comme « IsPlaying » :
	-- si la garde vient d'être retirée, on la relance quand même.
	if not (wasOn and track.IsPlaying) then
		track:Play(STANCE_FADE)
	end
end

-- Traînée ---------------------------------------------------------------------------------

local TRAIL_NAME = "SwordTrail"

-- Crée (une fois) la traînée le long de la lame : l'axe le plus long de la poignée « Handle »,
-- de la garde jusqu'à la pointe (côté +).
local function getTrail(tool: Tool): Trail?
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		return nil
	end
	local existing = handle:FindFirstChild(TRAIL_NAME)
	if existing and existing:IsA("Trail") then
		return existing
	end

	local size = handle.Size
	local axis = if size.Z >= size.X and size.Z >= size.Y
		then Vector3.zAxis
		elseif size.Y >= size.X then Vector3.yAxis
		else Vector3.xAxis
	local length = size:Dot(axis)
	local base = Instance.new("Attachment")
	base.Name = TRAIL_NAME .. "Base"
	base.Position = axis * (-length * 0.15)
	base.Parent = handle
	local tip = Instance.new("Attachment")
	tip.Name = TRAIL_NAME .. "Tip"
	tip.Position = axis * (length * 0.5)
	tip.Parent = handle

	local trail = Instance.new("Trail")
	trail.Name = TRAIL_NAME
	trail.Attachment0 = base
	trail.Attachment1 = tip
	trail.Color = ColorSequence.new(Color3.fromRGB(150, 80, 255), Color3.fromRGB(45, 10, 90))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Lifetime = 0.18
	trail.MinLength = 0
	trail.LightEmission = 0.4
	trail.FaceCamera = false
	trail.Enabled = false
	trail.Parent = handle
	return trail
end

local function onAnimationPlayed(character: Model, track: AnimationTrack)
	local id = track.Animation and track.Animation.AnimationId
	local index = id and indexById[normalizeId(id)]
	if not index then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local trail = tool and getTrail(tool)
	if not trail then
		return
	end
	local window = CLIPS[index].trail
	if not window then
		return -- la garde n'a pas de traînée
	end
	local speed = if track.Speed > 0 then track.Speed else 1
	task.delay(window[1] / speed, function()
		if track.IsPlaying then
			trail.Enabled = true
			task.delay((window[2] - window[1]) / speed, function()
				trail.Enabled = false
			end)
		end
	end)
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if animator and animator:IsA("Animator") then
		animator.AnimationPlayed:Connect(function(track)
			onAnimationPlayed(character, track)
		end)
	end
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		task.spawn(watchCharacter, character)
	end)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

function SwordAnimations.init()
	-- Les ID publiés sont connus de tous les clients : la traînée suit aussi les autres joueurs.
	for index, clip in CLIPS do
		local published = (Animations.Combat :: { [string]: string })[clip.name]
		if published and published ~= "" then
			local id = animationId(index)
			if id then
				indexById[normalizeId(id)] = index
			end
		end
	end
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

return SwordAnimations
