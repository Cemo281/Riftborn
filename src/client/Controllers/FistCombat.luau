--!strict
--[[
	FistCombat

	Combo à mains nues : joue l'animation du coup, et allume les effets et les sons.
	Les effets partent quand l'Animator d'un personnage joue un des coups : chaque client les voit
	donc aussi sur les autres joueurs. Réglages : Shared/Data/Fists.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fists = require(ReplicatedStorage.Shared.Data.Fists)
local Vfx = require(ReplicatedStorage.Shared.Data.Vfx)

local FistCombat = {}

local FADE_IN = 0.05
local FADE_OUT = 0.2
local HOLD = 0.2 -- secondes : pose finale tenue, le temps d'enchaîner le coup suivant
local SOUND_VOLUME = 0.6
local RIFT = Color3.fromRGB(138, 63, 255) -- violet de la faille (coup final)
local GROUND_REACH = 2.35 -- studs devant le joueur : centre de l'onde au sol

type Burst = { emitter: ParticleEmitter, count: number }
type HitEffects = { trails: { Trail }, bursts: { Burst }, swing: Sound, impact: Sound }

local function assetNumber(id: string): string
	return string.match(id, "%d+$") or id
end

local indexById: { [string]: number } = {}
for index, hit in Fists.HITS do
	indexById[assetNumber(hit.animation)] = index
end

-- Construction des effets --------------------------------------------------------------------

-- Suite de clés temps, valeur, temps, valeur… ; `scale` multiplie les valeurs.
local function sequence(scale: number, ...: number): NumberSequence
	local values, keys = { ... }, {}
	for i = 1, #values, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(values[i], values[i + 1] * scale))
	end
	return NumberSequence.new(keys)
end

local function create(class: string, parent: Instance, props: { [string]: any }): any
	local instance = Instance.new(class)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function buildHit(character: Model, index: number): HitEffects?
	local hit = Fists.HITS[index]
	local hand = character:FindFirstChild(hit.hand)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (hand and root and root:IsA("BasePart") and humanoid) then
		return nil
	end
	local core = Vfx.colors.core
	local tint = if hit.finisher then RIFT else Vfx.colors.glow
	local size = hit.size
	local trails: { Trail }, bursts: { Burst } = {}, {}

	-- Traînée : lueur large et cœur blanc, chacun en deux rubans croisés.
	for _, layer in { { half = 0.62, life = 0.16, color = tint, alpha = 0.2 }, { half = 0.26, life = 0.1, color = core, alpha = 0 } } do
		for _, axis in { Vector3.xAxis, hit.side } do
			table.insert(trails, create("Trail", hand, {
				Name = "PoingTrainee",
				Enabled = false,
				MinLength = 0,
				LightEmission = 1,
				LightInfluence = 0,
				Lifetime = layer.life,
				Color = ColorSequence.new(layer.color),
				Transparency = sequence(1, 0, layer.alpha, 1, 1),
				WidthScale = sequence(1, 0, 1, 1, 0.1),
				Attachment0 = create("Attachment", hand, { Name = "PoingBord", Position = axis * -layer.half }),
				Attachment1 = create("Attachment", hand, { Name = "PoingBord", Position = axis * layer.half }),
			}))
		end
	end

	local function burst(parent: Instance, count: number, props: { [string]: any })
		local emitter = create("ParticleEmitter", parent, { Enabled = false, LightEmission = 1, LightInfluence = 0, Speed = NumberRange.new(0) })
		for key, value in props do
			emitter[key] = value
		end
		table.insert(bursts, { emitter = emitter, count = count })
	end

	-- Impact devant le poing : éclair, étoile, anneau, étincelles.
	local front = create("Attachment", hand, { Name = "PoingImpact", Position = Vector3.new(0, -0.9, 0) })
	burst(front, 1, {
		Texture = Vfx.texture("glow"), Size = sequence(size, 0, 1.2, 0.3, 3, 1, 3.4), Transparency = sequence(1, 0, 0, 1, 1),
		Lifetime = NumberRange.new(0.1), ZOffset = 2,
	})
	burst(front, 1, {
		Texture = Vfx.texture("impactStar"), Color = ColorSequence.new(core, tint), Size = sequence(size, 0, 2.2, 1, 5),
		Transparency = sequence(1, 0, 0, 0.5, 0.2, 1, 1), Rotation = NumberRange.new(0, 360), Lifetime = NumberRange.new(0.16), ZOffset = 1.5,
	})
	burst(front, 1, {
		Texture = Vfx.texture("ring"), Color = ColorSequence.new(tint), Size = sequence(size, 0, 0.8, 1, 5.5),
		Transparency = sequence(1, 0, 0.1, 1, 1), Lifetime = NumberRange.new(0.24), ZOffset = 1,
	})
	burst(front, if hit.finisher then 28 else 14, {
		Texture = Vfx.texture("spark"), Color = ColorSequence.new(core, tint), Orientation = Enum.ParticleOrientation.VelocityParallel,
		Size = sequence(math.sqrt(size), 0, 0.8, 1, 0), Squash = NumberSequence.new(1.2), Transparency = sequence(1, 0, 0, 1, 0.6),
		Lifetime = NumberRange.new(0.15, 0.36), Speed = NumberRange.new(16, 36), SpreadAngle = Vector2.new(180, 180), Drag = 7,
		Acceleration = Vector3.new(0, -35, 0),
	})

	-- Coup final : onde violette à plat sur le sol.
	if hit.finisher then
		local drop = root.Size.Y / 2 + humanoid.HipHeight - 0.1
		local ground = create("Attachment", root, { Name = "PoingSol", Position = Vector3.new(0, -drop, -GROUND_REACH) })
		for _, wave in {
			{ texture = "ring", life = 0.42, size = sequence(1, 0, 1, 0.3, 6, 1, 10), alpha = 0 },
			{ texture = "glow", life = 0.4, size = sequence(1, 0, 4, 1, 8), alpha = 0.3 },
		} do
			burst(ground, 1, {
				Texture = Vfx.texture(wave.texture), Color = ColorSequence.new(RIFT), Size = wave.size, Lifetime = NumberRange.new(wave.life),
				Transparency = sequence(1, 0, wave.alpha, 1, 1), Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				Speed = NumberRange.new(0.05), EmissionDirection = Enum.NormalId.Top,
			})
		end
	end

	local function sound(id: string): Sound
		return create("Sound", root, { Name = "PoingSon", SoundId = id, Volume = SOUND_VOLUME, RollOffMaxDistance = 120 })
	end
	return { trails = trails, bursts = bursts, swing = sound(hit.swingSound), impact = sound(hit.impactSound) }
end

-- Déclenchement ------------------------------------------------------------------------------

-- Suit la position de lecture (pas l'horloge) : l'arrêt sur image d'un coup qui touche
-- (EffectsController) retarde l'animation, et l'éclat doit rester sur le poing tendu.
local function playEffects(effects: HitEffects, index: number, track: AnimationTrack)
	local hit = Fists.HITS[index]
	local struck = false
	local deadline = os.clock() + hit.length + 1
	effects.swing:Play()
	while track.IsPlaying and os.clock() < deadline do
		local position = track.TimePosition
		local trailing = position >= hit.trail[1] and position < hit.trail[2]
		for _, trail in effects.trails do
			trail.Enabled = trailing
		end
		if not struck and position >= hit.impact then
			struck = true
			effects.impact:Play()
			for _, burst in effects.bursts do
				burst.emitter:Emit(burst.count)
			end
		end
		if struck and not trailing then
			break
		end
		RunService.PreRender:Wait()
	end
	for _, trail in effects.trails do
		trail.Enabled = false
	end
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if not (animator and animator:IsA("Animator")) then
		return
	end
	local built: { [number]: HitEffects } = {} -- construits au premier coup, détruits avec le personnage
	animator.AnimationPlayed:Connect(function(track)
		local index = track.Animation and indexById[assetNumber(track.Animation.AnimationId)]
		if not index then
			return
		end
		local effects = built[index] or buildHit(character, index)
		if effects then
			built[index] = effects
			playEffects(effects, index, track)
		end
	end)
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

-- Animation ----------------------------------------------------------------------------------

local tracks: { [Animator]: { [number]: AnimationTrack } } = {}
local current: { [Animator]: AnimationTrack } = {}
local swingCount: { [Animator]: number } = {}

local function getTrack(animator: Animator, index: number): AnimationTrack
	local loaded = tracks[animator]
	if not loaded then
		loaded = {}
		tracks[animator] = loaded
		animator.Destroying:Connect(function()
			tracks[animator] = nil
			current[animator] = nil
			swingCount[animator] = nil
		end)
	end
	if not loaded[index] then
		local animation = Instance.new("Animation")
		animation.AnimationId = Fists.HITS[index].animation
		local track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		loaded[index] = track
	end
	return loaded[index]
end

-- Charge les 4 coups d'avance : le premier coup part sans attendre.
function FistCombat.prepare(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for index in Fists.HITS do
			getTrack(animator, index)
		end
	end
end

-- Coupe le coup en cours (arme sortie).
function FistCombat.stop(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local track = animator and current[animator]
	if track then
		track:Stop(FADE_IN)
	end
end

function FistCombat.play(character: Model, index: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local track = getTrack(animator, index)
	local previous = current[animator]
	if previous and previous ~= track then
		previous:Stop(FADE_IN)
	end
	current[animator] = track
	local swing = (swingCount[animator] or 0) + 1
	swingCount[animator] = swing
	track:Play(FADE_IN)

	-- Pose finale tenue un instant : sinon le corps retombe entre deux clics.
	local last = Fists.HITS[index].length - 1 / 60
	task.spawn(function()
		while swingCount[animator] == swing and track.IsPlaying and track.TimePosition < last do
			task.wait()
		end
		if swingCount[animator] ~= swing or not track.IsPlaying then
			return
		end
		track:AdjustSpeed(0)
		task.wait(HOLD)
		if swingCount[animator] == swing then
			track:Stop(FADE_OUT)
		end
	end)
end

function FistCombat.init()
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	task.spawn(function()
		local sounds: { Instance } = {}
		for _, hit in Fists.HITS do
			for _, id in { hit.swingSound, hit.impactSound } do
				local sound = Instance.new("Sound")
				sound.SoundId = id
				table.insert(sounds, sound)
			end
		end
		ContentProvider:PreloadAsync(sounds)
	end)
end

return FistCombat
