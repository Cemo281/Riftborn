--!strict
--[[
	EffectsController

	Effets visuels et sonores : nombres de dégâts et retours à l'impact
	(arrêt sur image, étincelles, entaille, son, tremblement de caméra).
	Tout est local au joueur qui frappe : le serveur lui envoie DamageDealt pour chaque cible touchée.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local player = Players.LocalPlayer

-- Nombres de dégâts
local NUMBER_DURATION = 0.8
local NUMBER_RISE = 3 -- studs


-- Arrêt sur image (hitstop) : les animations du joueur se figent un court instant.
local HITSTOP_DURATION = 0.06 -- secondes
local FINISHER_HITSTOP_DURATION = 0.11

-- Tremblement de caméra
local SHAKE_AMPLITUDE = 0.12 -- studs
local FINISHER_SHAKE_AMPLITUDE = 0.3
local SHAKE_DURATION = 0.15 -- secondes

-- Étincelles
local SPARK_COUNT = 10
local FINISHER_SPARK_COUNT = 22
local IMPACT_HEIGHT = -1.5 -- la position reçue est au-dessus de la cible : on redescend vers le torse
local PARTICLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

-- Entaille (trait fin à l'impact) : taille en studs et étirement (Squash > 0 = plus long, plus fin)
local CUT_SIZE = 1.7
local CUT_SQUASH = 1.6

-- Son d'impact (son de base de Roblox, toujours disponible)
local IMPACT_SOUND_ID = "rbxasset://sounds/impact_explosion_03.mp3"
local IMPACT_VOLUME = 0.35

-- Un coup qui touche plusieurs ennemis envoie plusieurs DamageDealt la même image :
-- l'arrêt sur image, le son et le tremblement ne se jouent qu'une fois par coup.
local SWING_GROUP_WINDOW = 0.05 -- secondes

local EffectsController = {}

local impactAttachment: Attachment
local sparkEmitter: ParticleEmitter
local flashEmitter: ParticleEmitter
local cutEmitter: ParticleEmitter
local impactSound: Sound
local lastSwingEffect = -math.huge

-- Tremblement en cours : on l'ajoute juste après la caméra et on le retire juste avant
-- sa mise à jour suivante, pour ne jamais perturber le script de caméra de Roblox.
local shakeEnd = 0
local shakeAmplitude = 0
local appliedShake = CFrame.identity

-- Un nombre de dégâts qui monte et s'efface au-dessus de la cible.
local function showDamageNumber(position: Vector3, amount: number, isFinisher: boolean)
	-- Point invisible dans le monde, auquel on accroche le texte.
	local anchor = Instance.new("Attachment")
	anchor.Parent = workspace.Terrain
	anchor.WorldPosition = position

	local gui = Instance.new("BillboardGui")
	gui.Adornee = anchor
	gui.Size = if isFinisher then UDim2.fromOffset(110, 55) else UDim2.fromOffset(80, 40)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = if isFinisher then Color3.fromRGB(255, 130, 40) else Color3.fromRGB(255, 215, 60)
	label.TextStrokeTransparency = 0
	label.Text = tostring(math.round(amount))
	label.Parent = gui

	-- Tween : fait évoluer une propriété en douceur dans le temps.
	local info = TweenInfo.new(NUMBER_DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local drift = (math.random() - 0.5) * 2 -- un peu de côté : les nombres ne se superposent pas
	TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(drift, NUMBER_RISE, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()

	-- Debris : détruit l'objet après un délai, sans bloquer le script.
	Debris:AddItem(anchor, NUMBER_DURATION + 0.1)
end

-- Un seul point d'émission réutilisé pour tous les impacts : Emit() lâche les particules
-- tout de suite, puis elles vivent seules dans le monde. Aucun objet n'est créé par coup.
local function createImpactEffects()
	impactAttachment = Instance.new("Attachment")
	impactAttachment.Name = "ImpactEffects"
	impactAttachment.Parent = workspace.Terrain

	sparkEmitter = Instance.new("ParticleEmitter")
	sparkEmitter.Name = "Sparks"
	sparkEmitter.Enabled = false
	sparkEmitter.Texture = PARTICLE_TEXTURE
	sparkEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 245, 200), Color3.fromRGB(255, 150, 40))
	sparkEmitter.LightEmission = 1
	sparkEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkEmitter.Transparency = NumberSequence.new(0, 1)
	sparkEmitter.Lifetime = NumberRange.new(0.15, 0.3)
	sparkEmitter.Speed = NumberRange.new(12, 22)
	sparkEmitter.SpreadAngle = Vector2.new(180, 180)
	sparkEmitter.Drag = 6
	sparkEmitter.Acceleration = Vector3.new(0, -20, 0)
	sparkEmitter.Parent = impactAttachment

	-- Éclair blanc très bref au point d'impact.
	flashEmitter = Instance.new("ParticleEmitter")
	flashEmitter.Name = "Flash"
	flashEmitter.Enabled = false
	flashEmitter.Texture = PARTICLE_TEXTURE
	flashEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	flashEmitter.LightEmission = 1
	flashEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.5),
		NumberSequenceKeypoint.new(1, 4),
	})
	flashEmitter.Transparency = NumberSequence.new(0.2, 1)
	flashEmitter.Lifetime = NumberRange.new(0.1)
	flashEmitter.Speed = NumberRange.new(0)
	flashEmitter.Parent = impactAttachment

	-- Entaille : un trait blanc fin et long en travers de la cible, qui s'ouvre puis s'efface.
	cutEmitter = Instance.new("ParticleEmitter")
	cutEmitter.Name = "Cut"
	cutEmitter.Enabled = false
	cutEmitter.Texture = PARTICLE_TEXTURE
	cutEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 160, 255))
	cutEmitter.LightEmission = 1
	cutEmitter.LightInfluence = 0
	cutEmitter.Squash = NumberSequence.new(CUT_SQUASH)
	cutEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, CUT_SIZE * 0.35),
		NumberSequenceKeypoint.new(0.25, CUT_SIZE),
		NumberSequenceKeypoint.new(1, CUT_SIZE * 1.1),
	})
	cutEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	cutEmitter.Lifetime = NumberRange.new(0.16)
	cutEmitter.Speed = NumberRange.new(0)
	cutEmitter.ZOffset = 1
	cutEmitter.Parent = impactAttachment

	impactSound = Instance.new("Sound")
	impactSound.Name = "ImpactSound"
	impactSound.SoundId = IMPACT_SOUND_ID
	impactSound.Volume = IMPACT_VOLUME
	impactSound.Parent = SoundService
end

local function emitSparks(position: Vector3, isFinisher: boolean)
	impactAttachment.WorldPosition = position + Vector3.new(0, IMPACT_HEIGHT, 0)
	sparkEmitter:Emit(if isFinisher then FINISHER_SPARK_COUNT else SPARK_COUNT)
	flashEmitter:Emit(1)
	-- Entaille en diagonale (sens au hasard) ; au coup final, une deuxième qui la croise.
	local angle = (if math.random() < 0.5 then 1 else -1) * math.random(30, 60)
	cutEmitter.Rotation = NumberRange.new(angle)
	cutEmitter:Emit(1)
	if isFinisher then
		cutEmitter.Rotation = NumberRange.new(angle + 90)
		cutEmitter:Emit(1)
	end
end

local function playImpactSound(isFinisher: boolean)
	-- Plus grave au coup final ; légère variation pour ne pas lasser.
	impactSound.PlaybackSpeed = (if isFinisher then 1.1 else 1.5) + (math.random() - 0.5) * 0.15
	SoundService:PlayLocalSound(impactSound)
end

-- Fige les animations du personnage du joueur, puis leur rend leur vitesse.
local function hitstop(duration: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end

	local frozen: { [AnimationTrack]: number } = {}
	for _, track in animator:GetPlayingAnimationTracks() do
		if track.Speed ~= 0 then
			frozen[track] = track.Speed
			track:AdjustSpeed(0)
		end
	end

	task.delay(duration, function()
		for track, speed in frozen do
			-- Si un autre script a changé la vitesse entre-temps, on n'y touche plus.
			if track.IsPlaying and track.Speed == 0 then
				track:AdjustSpeed(speed)
			end
		end
	end)
end

local function startShake(amplitude: number)
	local now = os.clock()
	shakeAmplitude = if now < shakeEnd then math.max(amplitude, shakeAmplitude) else amplitude
	shakeEnd = now + SHAKE_DURATION
end

local function removeShake()
	local camera = workspace.CurrentCamera
	if camera and appliedShake ~= CFrame.identity then
		camera.CFrame = camera.CFrame * appliedShake:Inverse()
	end
	appliedShake = CFrame.identity
end

local function applyShake()
	local camera = workspace.CurrentCamera
	local remaining = shakeEnd - os.clock()
	if not camera or remaining <= 0 then
		return
	end
	-- Amplitude qui décroît jusqu'à zéro à la fin du tremblement.
	local strength = shakeAmplitude * (remaining / SHAKE_DURATION)
	appliedShake = CFrame.new((math.random() - 0.5) * 2 * strength, (math.random() - 0.5) * 2 * strength, 0)
	camera.CFrame = camera.CFrame * appliedShake
end

-- Coup final du combo (effets plus forts) : le dernier coup de l'arme en main.
local function comboLength(): number?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local weapon = tool and Weapons[tool:GetAttribute("WeaponId") :: string]
	return weapon and #weapon.combo
end

-- DamageDealt(position, damage, comboIndex?) : comboIndex est facultatif (contrat D → E).
local function onDamageDealt(position: Vector3, damage: number, comboIndex: number?)
	local isFinisher = comboIndex ~= nil and comboIndex == comboLength()

	showDamageNumber(position, damage, isFinisher)
	emitSparks(position, isFinisher)

	local now = os.clock()
	if now - lastSwingEffect < SWING_GROUP_WINDOW then
		return -- même coup qui touche une autre cible : le reste est déjà joué
	end
	lastSwingEffect = now

	playImpactSound(isFinisher)
	hitstop(if isFinisher then FINISHER_HITSTOP_DURATION else HITSTOP_DURATION)
	startShake(if isFinisher then FINISHER_SHAKE_AMPLITUDE else SHAKE_AMPLITUDE)
end

function EffectsController.init()
	createImpactEffects()

	-- Juste avant la caméra : on retire le tremblement de l'image précédente ; juste après : on ajoute le nouveau.
	RunService:BindToRenderStep("ImpactShakeRemove", Enum.RenderPriority.Camera.Value - 1, removeShake)
	RunService:BindToRenderStep("ImpactShakeApply", Enum.RenderPriority.Camera.Value + 1, applyShake)

	Remotes.get("DamageDealt").OnClientEvent:Connect(onDamageDealt)
end

return EffectsController
