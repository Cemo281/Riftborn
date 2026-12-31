--!strict
--[[
	SwordAnimations

	Joue les coups des armes, la garde (arme en main), et déclenche les effets et les sons de la lame.
	Réglages par arme : Shared/Data/Swings. Animations faites par tools/combo_epee_r15.py et combo_katana_r15.py.

	Les effets partent quand l'Animator d'un personnage joue un des coups : chaque client les voit
	donc aussi sur les autres joueurs. Ils suivent la position de lecture, pas l'horloge : l'arrêt
	sur image d'un coup qui touche (EffectsController) ne les décale pas.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Data.Animations)
local Swings = require(ReplicatedStorage.Shared.Data.Swings)
local PackEffects = require(script.Parent.PackEffects)
local SlashEffects = require(script.Parent.SlashEffects)

local SwordAnimations = {}

local FADE_IN = 0.05
local FADE_OUT = 0.15
local STANCE_FADE = 0.2
-- Choc au sol d'une arme simple : poussière et onde grise là où tombe la pointe.
local SLAM_REACH = 4.2 -- studs devant le joueur
local SLAM_DUST_SCALE = 0.7
local SLAM_SHAKE, SLAM_SHAKE_TIME = 0.25, 0.2

-- Un même ID peut arriver écrit « rbxassetid://123 » ou « …asset/?id=123 » : on garde le numéro.
local function assetNumber(id: string): string
	return string.match(id, "%d+$") or id
end

type Known = { look: Swings.Look, swing: Swings.Swing, finisher: boolean }
local swingById: { [string]: Known } = {}
for _, set in Swings do
	for index, swing in set.hits do
		swingById[assetNumber(swing.animation)] = { look = set.look, swing = swing, finisher = index == #set.hits }
	end
end

-- Pistes ------------------------------------------------------------------------------------

-- Pistes déjà chargées, par Animator puis par ID. On retire l'Animator quand il est détruit.
local loadedTracks: { [Animator]: { [string]: AnimationTrack } } = {}
local playingTrack: { [Animator]: AnimationTrack } = {}
local playToken: { [Animator]: number } = {}

local function getAnimator(character: Model): Animator?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid:FindFirstChildOfClass("Animator")
end

local function getTrack(animator: Animator, id: string, priority: Enum.AnimationPriority, looped: boolean): AnimationTrack
	local tracks = loadedTracks[animator]
	if not tracks then
		tracks = {}
		loadedTracks[animator] = tracks
		animator.Destroying:Connect(function()
			loadedTracks[animator] = nil
			playingTrack[animator] = nil
			playToken[animator] = nil
		end)
	end
	local track = tracks[id]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		track = animator:LoadAnimation(animation)
		track.Priority = priority
		track.Looped = looped
		tracks[id] = track
	end
	return track
end

-- Charge les coups d'avance : le premier part sans attendre.
function SwordAnimations.prepare(character: Model, weaponId: string)
	local set, animator = Swings[weaponId], getAnimator(character)
	if set and animator then
		for _, swing in set.hits do
			getTrack(animator, swing.animation, Enum.AnimationPriority.Action, false)
		end
	end
end

-- Joue le coup `index` de l'arme. nil = arme sans coup configuré.
function SwordAnimations.play(character: Model, weaponId: string, index: number): Swings.Swing?
	local set, animator = Swings[weaponId], getAnimator(character)
	if not (set and animator) then
		return nil
	end
	local swing = set.hits[(index - 1) % #set.hits + 1]
	local track = getTrack(animator, swing.animation, Enum.AnimationPriority.Action, false)

	-- Deux coups de même priorité se mélangeraient : on coupe le précédent.
	local previous = playingTrack[animator]
	if previous and previous ~= track then
		previous:Stop(FADE_IN)
	end
	playingTrack[animator] = track
	local token = (playToken[animator] or 0) + 1
	playToken[animator] = token
	track:Play(FADE_IN)

	-- Le clip finit par un retour en garde : marcher le coupe, pour ne pas glisser jambes figées.
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	task.spawn(function()
		while track.IsPlaying and playToken[animator] == token do
			local position = track.TimePosition
			if position >= swing.length - FADE_OUT or (position >= swing.link and humanoid.MoveDirection.Magnitude > 0.1) then
				track:Stop(FADE_OUT)
				break
			end
			RunService.Heartbeat:Wait()
		end
	end)
	return swing
end

-- Garde ------------------------------------------------------------------------------------

-- « toolnone » du script Animate : bras tendu à l'horizontale quand un outil est en main.
-- Même priorité (Idle) que la garde : on la coupe pour qu'elles ne se mélangent pas.
local ROBLOX_TOOL_NONE: { [string]: boolean } = { ["182393478"] = true, ["507768375"] = true } -- R6, R15
local stanceOn: { [Animator]: string } = {} -- ID de la pose de repos en cours
local stanceWatched: { [Animator]: boolean } = {}

local function isToolNone(track: AnimationTrack): boolean
	return ROBLOX_TOOL_NONE[assetNumber(track.Animation and track.Animation.AnimationId or "")] == true
end

-- Met la garde de l'arme en main, ou la retire (nil : arme rangée).
function SwordAnimations.setStance(character: Model, weaponId: string?)
	local animator = getAnimator(character)
	if not animator then
		return
	end
	local set = weaponId and Swings[weaponId]
	local id = if weaponId then (set and set.stance or Animations.Combat.stance) else nil
	local before = stanceOn[animator]
	if before and before ~= id then
		getTrack(animator, before, Enum.AnimationPriority.Idle, true):Stop(STANCE_FADE)
	end
	if not id then
		stanceOn[animator] = nil
		return
	end
	stanceOn[animator] = id
	local track = getTrack(animator, id, Enum.AnimationPriority.Idle, true)
	if not stanceWatched[animator] then
		stanceWatched[animator] = true
		animator.AnimationPlayed:Connect(function(played)
			if stanceOn[animator] and isToolNone(played) then
				played:Stop(STANCE_FADE)
			end
		end)
		animator.Destroying:Connect(function()
			stanceOn[animator] = nil
			stanceWatched[animator] = nil
		end)
	end
	for _, playing in animator:GetPlayingAnimationTracks() do
		if isToolNone(playing) then
			playing:Stop(STANCE_FADE)
		end
	end
	-- Une piste en train de s'éteindre (fondu de Stop) compte encore comme « IsPlaying » :
	-- si la garde vient d'être retirée, on la relance quand même.
	if not (before == id and track.IsPlaying) then
		track:Play(STANCE_FADE)
	end
end

-- Effets et sons ----------------------------------------------------------------------------

-- Un Sound par personnage et par ID, gardé dans la racine.
local function getSound(root: Instance, clip: Swings.Clip): Sound
	local name = "Arme" .. assetNumber(clip.id)
	local sound = root:FindFirstChild(name) :: Sound?
	if sound then
		return sound
	end
	local new = Instance.new("Sound")
	new.Name = name
	new.SoundId = clip.id
	new.Volume = clip.volume
	new.RollOffMaxDistance = 120
	new.Parent = root
	return new
end

local function playSound(character: Model, clip: Swings.Clip)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		local sound = getSound(root, clip)
		sound.Volume = clip.volume -- le même son sert à plusieurs coups
		sound.PlaybackSpeed = (clip.speed or 1) * (0.95 + math.random() * 0.1) -- légère variation pour ne pas lasser
		sound:Play()
	end
end

-- Attend que la lecture atteigne `position` ; false si le coup est coupé avant.
local function reach(track: AnimationTrack, position: number): boolean
	while track.IsPlaying and track.TimePosition < position do
		RunService.PreRender:Wait()
	end
	return track.IsPlaying
end

local function onAnimationPlayed(character: Model, track: AnimationTrack)
	local known = track.Animation and swingById[assetNumber(track.Animation.AnimationId)]
	if not known then
		return
	end
	local swing = known.swing
	-- Le souffle part assez tôt pour être au plus fort au milieu de la traînée.
	if not reach(track, (swing.trail[1] + swing.trail[2]) / 2 - (swing.sound.peak or 0) / (swing.sound.speed or 1)) then
		return
	end
	playSound(character, swing.sound)
	if not reach(track, swing.trail[1]) then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool then
		return
	end
	SlashEffects.start(character, tool, swing.trail[2] - swing.trail[1], known.finisher, known.look)
	if swing.slam and reach(track, swing.trail[2]) then
		for _, clip in swing.slam do
			playSound(character, clip)
		end
		if known.look.rich then
			PackEffects.slam(character)
		else
			SlashEffects.groundBurst(character, SLAM_DUST_SCALE, SLAM_REACH)
			PackEffects.shake(character, SLAM_SHAKE, SLAM_SHAKE_TIME)
		end
	end
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if animator and animator:IsA("Animator") then
		animator.AnimationPlayed:Connect(function(track)
			onAnimationPlayed(character, track)
		end)
	end
	-- Sons créés d'avance : un Sound tout neuf met 0,3 s à démarrer, le premier coup serait en retard.
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root then
		for _, known in swingById do
			getSound(root, known.swing.sound)
			for _, clip in known.swing.slam or {} do
				getSound(root, clip)
			end
		end
	end
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

function SwordAnimations.init()
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	task.spawn(function()
		local sounds: { Instance } = {}
		local function add(clip: Swings.Clip)
			local sound = Instance.new("Sound")
			sound.SoundId = clip.id
			table.insert(sounds, sound)
		end
		for _, set in Swings do
			for _, clip in set.look.impact do
				add(clip)
			end
			for _, swing in set.hits do
				add(swing.sound)
				for _, clip in swing.slam or {} do
					add(clip)
				end
			end
		end
		ContentProvider:PreloadAsync(sounds)
	end)
end

return SwordAnimations
