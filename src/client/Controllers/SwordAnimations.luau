--!strict
--[[
	SwordAnimations

	Les 3 coups du combo d'épée (R6) et la traînée de la lame.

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
	La lame de l'épée part du poing, perpendiculaire au bras, vers l'avant du bras.
]]

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Data.Animations)

local SwordAnimations = {}

type Poses = { [string]: CFrame }
type Key = { time: number, poses: Poses, ease: string? }
export type Swing = {
	name: string,
	keys: { Key },
	length: number, -- fin de la pose tenue (secondes) : on relâche ensuite en fondu
	trail: { number }, -- fenêtre de la traînée : { début, fin } en secondes
}

local function p(x: number, y: number, z: number, rx: number, ry: number, rz: number): CFrame
	return CFrame.new(x, y, z) * CFrame.fromEulerAnglesYXZ(math.rad(rx), math.rad(ry), math.rad(rz))
end
local function r(rx: number, ry: number, rz: number): CFrame
	return p(0, 0, 0, rx, ry, rz)
end

-- Rythme (vidéo de référence) : préparation courte, coup en 1 ou 2 images, arrêt ~0,13 s sur la pose.
local SWINGS: { Swing } = {
	-- Coup 1 : horizontal, de droite à gauche, le corps pivote de droite à gauche.
	{
		name = "swing1",
		length = 0.3,
		trail = { 0.08, 0.22 },
		keys = {
			{ time = 0, poses = {
				Torso = p(0, -0.3, 0, -10, -35, 0), Head = r(0, 20, 0),
				["Right Arm"] = r(0, -45, 95), ["Left Arm"] = r(40, 0, -30),
				["Right Leg"] = r(-20, 20, 10), ["Left Leg"] = r(25, 20, -10),
			} },
			{ time = 0.1, poses = {
				Torso = p(0, -0.35, 0, -10, -45, 0), Head = r(0, 25, 0),
				["Right Arm"] = r(0, -60, 95), ["Left Arm"] = r(45, 0, -30),
				["Right Leg"] = r(-20, 25, 10), ["Left Leg"] = r(25, 25, -10),
			} },
			{ time = 0.17, ease = "CubicV2", poses = {
				Torso = p(0, -0.45, 0, -15, 45, 0), Head = r(0, -30, 0),
				["Right Arm"] = r(0, 95, 90), ["Left Arm"] = r(-30, 0, -50),
				["Right Leg"] = r(-25, -25, 15), ["Left Leg"] = r(30, -25, -15),
			} },
			{ time = 0.3, poses = {
				Torso = p(0, -0.45, 0, -15, 50, 0), Head = r(0, -30, 0),
				["Right Arm"] = r(0, 100, 88), ["Left Arm"] = r(-30, 0, -50),
				["Right Leg"] = r(-25, -30, 15), ["Left Leg"] = r(30, -30, -15),
			} },
		},
	},
	-- Coup 2 : diagonale vers le bas, du haut à gauche vers le bas à droite (revers).
	{
		name = "swing2",
		length = 0.3,
		trail = { 0.08, 0.22 },
		keys = {
			{ time = 0, poses = {
				Torso = p(0, -0.2, 0, 5, 35, 8), Head = r(0, -25, 0),
				["Right Arm"] = r(0, 90, 120), ["Left Arm"] = r(20, 0, -40),
				["Right Leg"] = r(15, -20, 10), ["Left Leg"] = r(-20, -20, -10),
			} },
			{ time = 0.1, poses = {
				Torso = p(0, -0.2, 0, 5, 45, 8), Head = r(0, -30, 0),
				["Right Arm"] = r(0, 100, 125), ["Left Arm"] = r(25, 0, -40),
				["Right Leg"] = r(15, -25, 10), ["Left Leg"] = r(-20, -25, -10),
			} },
			{ time = 0.17, ease = "CubicV2", poses = {
				Torso = p(0, -0.55, 0, -20, -40, -10), Head = r(0, 30, 0),
				["Right Arm"] = r(0, 35, 60), ["Left Arm"] = r(-20, 0, -60),
				["Right Leg"] = r(35, 25, 15), ["Left Leg"] = r(-25, 25, -10),
			} },
			{ time = 0.3, poses = {
				Torso = p(0, -0.6, 0, -22, -45, -10), Head = r(0, 30, 0),
				["Right Arm"] = r(0, 30, 58), ["Left Arm"] = r(-20, 0, -60),
				["Right Leg"] = r(35, 28, 15), ["Left Leg"] = r(-25, 28, -10),
			} },
		},
	},
	-- Coup 3 (final) : par-dessus la tête. La préparation dure le tour sur soi-même
	-- du CombatController (0,25 s), puis l'épée s'abat, le corps plonge en avant.
	{
		name = "swing3",
		length = 0.4,
		trail = { 0.17, 0.32 },
		keys = {
			{ time = 0, poses = {
				Torso = p(0, -0.1, 0, 15, 0, 0), Head = r(-10, 0, 0),
				["Right Arm"] = r(170, 0, 10), ["Left Arm"] = r(165, 0, -10),
				["Right Leg"] = r(-10, 0, 8), ["Left Leg"] = r(10, 0, -8),
			} },
			{ time = 0.18, poses = {
				Torso = p(0, -0.15, 0, 20, 0, 0), Head = r(-10, 0, 0),
				["Right Arm"] = r(180, 0, 5), ["Left Arm"] = r(175, 0, -5),
				["Right Leg"] = r(-12, 0, 8), ["Left Leg"] = r(12, 0, -8),
			} },
			{ time = 0.25, ease = "CubicV2", poses = {
				Torso = p(0, -0.75, -0.2, -35, 0, 0), Head = r(20, 0, 0),
				["Right Arm"] = r(45, 0, 5), ["Left Arm"] = r(40, 0, -15),
				["Right Leg"] = r(10, 0, 10), ["Left Leg"] = r(60, 0, -10),
			} },
			{ time = 0.4, poses = {
				Torso = p(0, -0.8, -0.2, -38, 0, 0), Head = r(22, 0, 0),
				["Right Arm"] = r(40, 0, 5), ["Left Arm"] = r(38, 0, -15),
				["Right Leg"] = r(10, 0, 10), ["Left Leg"] = r(62, 0, -10),
			} },
		},
	},
}
SwordAnimations.SWINGS = SWINGS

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

-- Construit la KeyframeSequence d'un coup (aussi utilisée pour publier l'animation).
function SwordAnimations.buildSequence(index: number): KeyframeSequence
	local swing = SWINGS[index]
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = swing.name
	sequence.Loop = false
	sequence.Priority = Enum.AnimationPriority.Action
	for _, key in swing.keys do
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
	local published = (Animations.Combat :: { [string]: string })[SWINGS[index].name]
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

-- Joue le coup `index` sur le personnage. false = pas d'animation disponible (garder celle de Roblox).
function SwordAnimations.play(character: Model, index: number): boolean
	local swing = SWINGS[index]
	local animator = getAnimator(character)
	local id = swing and animator and animationId(index)
	if not (animator and id) then
		return false
	end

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
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		tracks[index] = track
	end

	-- Deux coups de même priorité se mélangeraient : on coupe le précédent.
	local previous = playingTrack[animator]
	if previous and previous ~= track then
		previous:Stop(FADE_IN)
	end
	playingTrack[animator] = track
	track:Play(FADE_IN)
	local thisTrack = track
	task.delay(swing.length, function()
		if playingTrack[animator] == thisTrack then
			thisTrack:Stop(FADE_OUT)
		end
	end)
	return true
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
	local window = SWINGS[index].trail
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
	for index, swing in SWINGS do
		local published = (Animations.Combat :: { [string]: string })[swing.name]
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
