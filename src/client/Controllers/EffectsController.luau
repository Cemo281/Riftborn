--!strict
--[[
	EffectsController

	Effets visuels et sonores : nombres de dégâts et retours à l'impact
	(arrêt sur image, éclair, éclat en rayons, entaille, anneau, étincelles, son,
	tremblement de caméra, écran plus clair au coup final).
	Tout est local au joueur qui frappe : le serveur lui envoie DamageDealt pour chaque cible touchée.
]]

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Fists = require(ReplicatedStorage.Shared.Data.Fists)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Swings = require(ReplicatedStorage.Shared.Data.Swings)
local Vfx = require(ReplicatedStorage.Shared.Data.Vfx)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local player = Players.LocalPlayer
local COLORS = Vfx.colors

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

-- Impact : tailles en studs ; la position reçue est au-dessus de la cible, on redescend vers le torse
local IMPACT_HEIGHT = -1.5
local SPARK_COUNT = 14
local FINISHER_SPARK_COUNT = 30
local STAR_SIZE = 7
local CUT_SIZE = 7
local RING_SIZE = 8
local FINISHER_SCALE = 1.35
local FAST_SCALE = 0.45 -- arme très rapide (look.dark) : l'impact ne doit pas cacher la traînée

-- Coup final : écran un peu plus clair pendant un instant
local SCREEN_FLASH_BRIGHTNESS = 0.12
local SCREEN_FLASH_TIME = 0.12

-- Son d'impact (son de base de Roblox, toujours disponible)
local IMPACT_SOUND_ID = "rbxasset://sounds/impact_explosion_03.mp3"
local IMPACT_VOLUME = 0.35
local IMPACT_LEAD = 0.03 -- secondes gardées avant le plus fort du son (attaque naturelle)

-- Un coup qui touche plusieurs ennemis envoie plusieurs DamageDealt la même image :
-- l'arrêt sur image, le son et le tremblement ne se jouent qu'une fois par coup.
local SWING_GROUP_WINDOW = 0.05 -- secondes

local EffectsController = {}

local impactAttachment: Attachment
local sparkEmitter: ParticleEmitter
local dustEmitter: ParticleEmitter
local flashEmitter: ParticleEmitter
local starEmitter: ParticleEmitter
local cutEmitter: ParticleEmitter
local darkCutEmitter: ParticleEmitter
local ringEmitter: ParticleEmitter
local screenFlash: ColorCorrectionEffect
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
	label.FontFace = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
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
local function newEmitter(name: string, texture: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.Texture = texture
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Speed = NumberRange.new(0)
	emitter.Parent = impactAttachment
	return emitter
end

local function createImpactEffects()
	impactAttachment = Instance.new("Attachment")
	impactAttachment.Name = "ImpactEffects"
	impactAttachment.Parent = workspace.Terrain

	-- Éclair : lueur blanche qui gonfle et s'éteint très vite.
	flashEmitter = newEmitter("Flash", Vfx.texture("glow"))
	flashEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	flashEmitter.Lifetime = NumberRange.new(0.12)
	flashEmitter.ZOffset = 2

	-- Éclat en rayons : traits fins qui partent du point d'impact.
	starEmitter = newEmitter("Star", Vfx.texture("impactStar"))
	starEmitter.Color = ColorSequence.new(COLORS.core, COLORS.glow)
	starEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3),
		NumberSequenceKeypoint.new(1, STAR_SIZE),
	})
	starEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	starEmitter.Rotation = NumberRange.new(0, 360)
	starEmitter.Lifetime = NumberRange.new(0.14)
	starEmitter.ZOffset = 1.5

	-- Entaille : un croissant fin qui traverse la cible, s'ouvre et s'efface.
	cutEmitter = newEmitter("Cut", Vfx.texture("slashArc"))
	cutEmitter.Color = ColorSequence.new(COLORS.core, COLORS.glow)
	cutEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, CUT_SIZE * 0.6),
		NumberSequenceKeypoint.new(0.3, CUT_SIZE),
		NumberSequenceKeypoint.new(1, CUT_SIZE * 1.15),
	})
	cutEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.45, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	cutEmitter.Lifetime = NumberRange.new(0.2)
	cutEmitter.ZOffset = 2.5

	-- Ombre de l'entaille (armes avec look.dark) : même forme, sombre, un peu plus grande et plus lente.
	darkCutEmitter = newEmitter("DarkCut", Vfx.texture("slashArc"))
	darkCutEmitter.LightEmission = 0
	darkCutEmitter.Transparency = NumberSequence.new(0, 1)
	darkCutEmitter.Lifetime = NumberRange.new(0.28)
	darkCutEmitter.ZOffset = 2

	-- Anneau : une onde face à la caméra qui s'élargit.
	ringEmitter = newEmitter("Ring", Vfx.texture("ring"))
	ringEmitter.Color = ColorSequence.new(COLORS.spark)
	ringEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, RING_SIZE),
	})
	ringEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	ringEmitter.Lifetime = NumberRange.new(0.22)
	ringEmitter.ZOffset = 1

	-- Étincelles : traits étirés dans le sens de leur vitesse, qui ralentissent et retombent.
	sparkEmitter = newEmitter("Sparks", Vfx.texture("spark"))
	sparkEmitter.Color = ColorSequence.new(COLORS.core, COLORS.spark)
	sparkEmitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparkEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.1),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkEmitter.Squash = NumberSequence.new(1.2)
	sparkEmitter.Transparency = NumberSequence.new(0, 0.6)
	sparkEmitter.Lifetime = NumberRange.new(0.18, 0.35)
	sparkEmitter.Speed = NumberRange.new(28, 48)
	sparkEmitter.SpreadAngle = Vector2.new(180, 180)
	sparkEmitter.Drag = 7
	sparkEmitter.Acceleration = Vector3.new(0, -35, 0)

	-- Poussière : choc sourd d'une arme émoussée.
	dustEmitter = newEmitter("Dust", "rbxasset://textures/particles/smoke_main.dds")
	dustEmitter.Color = ColorSequence.new(COLORS.dust)
	dustEmitter.LightEmission = 0.2
	dustEmitter.LightInfluence = 1
	dustEmitter.Size = NumberSequence.new(0.8, 2.6)
	dustEmitter.Transparency = NumberSequence.new(0.45, 1)
	dustEmitter.Lifetime = NumberRange.new(0.25, 0.45)
	dustEmitter.Speed = NumberRange.new(5, 11)
	dustEmitter.SpreadAngle = Vector2.new(180, 180)
	dustEmitter.Drag = 5
	dustEmitter.Rotation = NumberRange.new(0, 360)

	-- Éclaircissement bref de l'écran au coup final.
	screenFlash = Instance.new("ColorCorrectionEffect")
	screenFlash.Name = "ImpactFlash"
	screenFlash.Enabled = false
	screenFlash.Parent = Lighting

	impactSound = Instance.new("Sound")
	impactSound.Name = "ImpactSound"
	impactSound.SoundId = IMPACT_SOUND_ID
	impactSound.Volume = IMPACT_VOLUME
	impactSound.Parent = SoundService
end

-- Couleurs et son de l'arme en main (nil : poings, ou arme sans réglage).
local function currentLook(): Swings.Look?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local set = tool and Swings[tool:GetAttribute("WeaponId") :: string]
	return set and set.look
end

local function emitImpact(position: Vector3, isFinisher: boolean)
	local look = currentLook()
	local spark = if look then look.spark else COLORS.spark
	local sparks = if isFinisher then FINISHER_SPARK_COUNT else SPARK_COUNT
	impactAttachment.WorldPosition = position + Vector3.new(0, IMPACT_HEIGHT, 0)
	local scale = if isFinisher then FINISHER_SCALE else 1
	if look and look.dark then
		scale *= FAST_SCALE
	end
	local cutSize = CUT_SIZE * (if look and look.dark then scale else 1)
	cutEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, cutSize * 0.6),
		NumberSequenceKeypoint.new(0.3, cutSize),
		NumberSequenceKeypoint.new(1, cutSize * 1.15),
	})
	if look and not look.cut then
		-- Arme émoussée : elle cogne, elle ne tranche pas. Moitié moins d'étincelles, et de la poussière.
		sparkEmitter.Color = ColorSequence.new(spark)
		sparkEmitter:Emit(sparks // 2)
		dustEmitter:Emit(if isFinisher then 10 else 5)
		if isFinisher then
			ringEmitter:Emit(1)
		end
		return
	end
	sparkEmitter.Color = ColorSequence.new(COLORS.core, spark)
	sparkEmitter:Emit(sparks)
	local tint = if look and look.dark
		then ColorSequence.new(look.color)
		else ColorSequence.new(COLORS.core, if look then look.spark else COLORS.glow)
	local flashScale = if look and look.dark then scale else 1
	flashEmitter.Color = ColorSequence.new(if look and look.dark then look.color else COLORS.core)
	flashEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.5 * flashScale),
		NumberSequenceKeypoint.new(0.3, 4.5 * flashScale),
		NumberSequenceKeypoint.new(1, 5 * flashScale),
	})
	flashEmitter:Emit(1)
	starEmitter.Color = tint
	cutEmitter.Color = tint
	ringEmitter.Color = ColorSequence.new(spark)
	starEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3 * scale),
		NumberSequenceKeypoint.new(1, STAR_SIZE * scale),
	})
	starEmitter:Emit(1)
	if isFinisher or not (look and look.dark) then
		ringEmitter:Emit(if isFinisher then 2 else 1)
	end
	-- Entaille en diagonale (sens au hasard) ; au coup final, une deuxième qui la croise.
	local angle = (if math.random() < 0.5 then 1 else -1) * math.random(25, 55)
	cutEmitter.Rotation = NumberRange.new(angle)
	cutEmitter:Emit(1)
	if look and look.dark then
		darkCutEmitter.Size = NumberSequence.new(cutSize * 0.8, cutSize * 1.4)
		darkCutEmitter.Color = ColorSequence.new(look.dark)
		darkCutEmitter.Rotation = NumberRange.new(angle + 8)
		darkCutEmitter:Emit(1)
	end
	if isFinisher then
		cutEmitter.Rotation = NumberRange.new(angle + 180 - 2 * angle)
		cutEmitter:Emit(1)
	end
end

-- Écran un peu plus clair et contrasté pendant un très court instant.
local function flashScreen()
	screenFlash.Brightness = SCREEN_FLASH_BRIGHTNESS
	screenFlash.Contrast = 0.15
	screenFlash.Enabled = true
	TweenService:Create(screenFlash, TweenInfo.new(SCREEN_FLASH_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
		Contrast = 0,
	}):Play()
end

-- Sons d'impact des armes (un Sound par ID), créés d'avance : un Sound tout neuf démarre en retard.
local weaponSounds: { [string]: Sound } = {}

local function createWeaponSounds()
	for _, set in Swings do
		for _, clip in set.look.impact do
			if not weaponSounds[clip.id] then
				local sound = Instance.new("Sound")
				sound.Name = "ImpactArme"
				sound.SoundId = clip.id
				sound.Volume = clip.volume
				sound.Parent = SoundService
				weaponSounds[clip.id] = sound
			end
		end
	end
end

local function playImpactSound(isFinisher: boolean, comboIndex: number?)
	-- Plus grave au coup final ; légère variation pour ne pas lasser.
	local variation = (math.random() - 0.5) * 0.15
	local look = currentLook()
	if not look then
		impactSound.PlaybackSpeed = (if isFinisher then 1.1 else 1.5) + variation
		SoundService:PlayLocalSound(impactSound)
		return
	end
	local clips = if look.impactPerHit then { look.impact[comboIndex or 1] or look.impact[1] } else look.impact
	for _, clip in clips do
		local sound = weaponSounds[clip.id]
		sound.PlaybackSpeed = (clip.speed or 1) * (if isFinisher then 0.92 else 1) + variation
		if clip.peak then
			-- Le coup a déjà touché : on saute le silence du début pour entendre le choc tout de suite.
			sound:Play()
			sound.TimePosition = math.max(clip.peak - IMPACT_LEAD, 0)
		else
			SoundService:PlayLocalSound(sound)
		end
	end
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

-- Coup final du combo (effets plus forts) : le dernier coup de l'arme en main (ou des poings).
local function comboLength(): number?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local weapon = Weapons[(if tool then tool:GetAttribute("WeaponId") else Fists.WEAPON_ID) :: string]
	return weapon and #weapon.combo
end

-- DamageDealt(position, damage, comboIndex?) : comboIndex est facultatif (contrat D → E).
local function onDamageDealt(position: Vector3, damage: number, comboIndex: number?)
	local isFinisher = comboIndex ~= nil and comboIndex == comboLength()

	showDamageNumber(position, damage, isFinisher)
	emitImpact(position, isFinisher)

	local now = os.clock()
	if now - lastSwingEffect < SWING_GROUP_WINDOW then
		return -- même coup qui touche une autre cible : le reste est déjà joué
	end
	lastSwingEffect = now

	playImpactSound(isFinisher, comboIndex)
	hitstop(if isFinisher then FINISHER_HITSTOP_DURATION else HITSTOP_DURATION)
	startShake(if isFinisher then FINISHER_SHAKE_AMPLITUDE else SHAKE_AMPLITUDE)
	if isFinisher then
		flashScreen()
	end
end

function EffectsController.init()
	createImpactEffects()
	createWeaponSounds()

	-- Juste avant la caméra : on retire le tremblement de l'image précédente ; juste après : on ajoute le nouveau.
	RunService:BindToRenderStep("ImpactShakeRemove", Enum.RenderPriority.Camera.Value - 1, removeShake)
	RunService:BindToRenderStep("ImpactShakeApply", Enum.RenderPriority.Camera.Value + 1, applyShake)

	Remotes.get("DamageDealt").OnClientEvent:Connect(onDamageDealt)
end

return EffectsController
