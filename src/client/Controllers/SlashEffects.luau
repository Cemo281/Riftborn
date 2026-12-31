--!strict
--[[
	SlashEffects

	Effets d'un coup d'épée (référence : combat/vfx-epee-tiktok.mp4), vus par chaque client sur chaque personnage.
	Un coup se lit en trois temps :
	1. Éclat : une étoile brille à la pointe juste avant que la lame parte.
	2. Coupe : un grand croissant lumineux, plus grand que le personnage, suit la lame dans le plan du coup.
	   Quatre couches de traînées : lueur bleutée large et douce, cœur blanc plein, filets de vitesse
	   par-dessus, filets de vent plus loin. La largeur grandit puis diminue pendant
	   le coup : le croissant est pointu aux deux bouts. Des images fantômes de l'épée restent un instant
	   derrière elle (flou de vitesse) et de petites lueurs se détachent de la pointe.
	3. Sol : bouffée de poussière qui part sur les côtés et onde qui s'élargit.
	Le dernier coup du combo est plus grand ; pour le joueur lui-même, la caméra s'ouvre brièvement.
	Une arme simple (look.rich = false dans Data/Swings) n'a qu'une traînée mate et la poussière du coup final.
	Une arme très rapide (look.dark) a son propre croissant, qui « bugge » : voir SlashArc.
	SwordAnimations appelle start() pendant la fenêtre de traînée de chaque coup.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Swings = require(ReplicatedStorage.Shared.Data.Swings)
local Vfx = require(ReplicatedStorage.Shared.Data.Vfx)
local SlashArc = require(script.Parent.SlashArc)

local SlashEffects = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local COLORS = Vfx.colors

-- Croissant, en studs le long de la lame à partir de la pointe.
-- (centre et largeur : look.center et look.width)
local GLOW_EXTRA = 0.8 -- la lueur déborde de chaque côté du cœur
local WIND_OFFSET = 1.0 -- filets de vent : au-delà du bord extérieur
local WIND_WIDTH = 1.6
local FINISHER_SCALE = 1.3 -- dernier coup du combo : tout plus grand

-- Images fantômes de l'épée (retards en secondes, transparences)
local GHOST_DELAYS = { 0.018, 0.036, 0.054, 0.072 }
local GHOST_TRANSPARENCY = { 0.45, 0.6, 0.74, 0.86 }
local GHOST_FADE = 0.1 -- disparition après le coup

-- Caméra du joueur au coup final
local FOV_KICK = 5 -- degrés
local FOV_KICK_TIME = 0.06
local FOV_RETURN_TIME = 0.25

-- Sol
local DUST_DIRECTIONS = 12
local GROUND_RAY = 8 -- studs sous la racine du personnage

type Band = { trail: Trail, a0: Attachment, a1: Attachment }
type Blade = {
	handle: BasePart,
	axis: Vector3, -- axe de la lame dans le repère de la poignée
	tipOffset: number, -- position de la pointe sur cet axe
	glow: Band,
	core: Band,
	lines: Band,
	wind: Band,
	tip: Attachment,
	glint: ParticleEmitter,
	motes: ParticleEmitter,
	ghosts: { BasePart },
	token: number, -- coup en cours : un coup plus récent reprend la main
}

local blades: { [BasePart]: Blade } = {}
local ghostFolder: Folder? = nil

local function getGhostFolder(): Folder
	if ghostFolder and ghostFolder.Parent then
		return ghostFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "SlashGhosts"
	-- Sous la caméra : visible seulement par ce client, ignoré par le reste du jeu.
	folder.Parent = workspace.CurrentCamera
	ghostFolder = folder
	return folder
end

local function newBand(handle: BasePart, name: string, texture: string): Band
	local a0 = Instance.new("Attachment")
	a0.Name = name .. "0"
	a0.Parent = handle
	local a1 = Instance.new("Attachment")
	a1.Name = name .. "1"
	a1.Parent = handle
	local trail = Instance.new("Trail")
	trail.Name = name
	trail.Attachment0 = a0 -- bord intérieur
	trail.Attachment1 = a1 -- bord extérieur
	trail.Texture = Vfx.texture(texture)
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.MinLength = 0
	trail.FaceCamera = false
	trail.LightInfluence = 0
	trail.Enabled = false
	trail.Parent = handle
	return { trail = trail, a0 = a0, a1 = a1 }
end

-- Une copie de l'épée, blanche et lumineuse, pour les images fantômes.
local function makeGhost(handle: BasePart): BasePart
	local ghost = Instance.new("Part")
	ghost.Name = "SwordGhost"
	ghost.Size = handle.Size
	ghost.Color = COLORS.glow:Lerp(COLORS.core, 0.5)
	ghost.Material = Enum.Material.Neon
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanTouch = false
	ghost.CanQuery = false
	ghost.CastShadow = false
	ghost.Transparency = 1
	local mesh = handle:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		local copy = mesh:Clone()
		copy.TextureId = "" -- sans texture : la couleur Neon de la pièce se voit
		copy.Parent = ghost
	end
	ghost.Parent = getGhostFolder()
	return ghost
end

local function getBlade(handle: BasePart, look: Swings.Look): Blade
	local existing = blades[handle]
	if existing then
		return existing
	end

	-- La lame suit l'axe le plus long de la poignée, la pointe côté +.
	local size = handle.Size
	local axis = if size.Z >= size.X and size.Z >= size.Y
		then Vector3.zAxis
		elseif size.Y >= size.X then Vector3.yAxis
		else Vector3.xAxis
	local length = size:Dot(axis)

	-- Lueur : large, douce, bleutée.
	local glow = newBand(handle, "SlashGlow", "slashGlow")
	glow.trail.Color = ColorSequence.new(COLORS.glow)
	glow.trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	glow.trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.4),
	})
	glow.trail.Lifetime = 0.3
	glow.trail.LightEmission = 1

	-- Cœur : plein et blanc pour une belle arme, voile doux aux bords pour une arme simple.
	local core = newBand(handle, "SlashCore", if look.rich then "" else "slashGlow")
	core.trail.Color = ColorSequence.new(look.color, COLORS.glow:Lerp(look.color, 0.6))
	core.trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, look.transparency),
		NumberSequenceKeypoint.new(0.6, look.transparency + (1 - look.transparency) * 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	core.trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.25),
	})
	core.trail.Lifetime = look.lifetime
	core.trail.LightEmission = if look.rich then 1 else 0.3

	-- Filets de vitesse : par-dessus le cœur, un peu plus longs à s'effacer.
	local lines = newBand(handle, "SlashLines", "slashTrail")
	lines.trail.Color = ColorSequence.new(COLORS.core)
	lines.trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 0.6),
	})
	lines.trail.Lifetime = 0.28
	lines.trail.LightEmission = 1

	-- Vent : filets fins plus loin, qui durent un peu plus.
	local wind = newBand(handle, "SlashWind", "windLines")
	wind.trail.Color = ColorSequence.new(COLORS.spark)
	wind.trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	wind.trail.Lifetime = 0.3
	wind.trail.LightEmission = 0.8

	local tip = Instance.new("Attachment")
	tip.Name = "SlashTip"
	tip.Position = axis * (length / 2)
	tip.Parent = handle

	-- Éclat à la pointe juste avant la coupe.
	local glint = Instance.new("ParticleEmitter")
	glint.Name = "Glint"
	glint.Enabled = false
	glint.Texture = Vfx.texture("impactStar")
	glint.Color = ColorSequence.new(COLORS.core)
	glint.LightEmission = 1
	glint.LightInfluence = 0
	glint.LockedToPart = true
	glint.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.25, 1.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	glint.Transparency = NumberSequence.new(0, 1)
	glint.Rotation = NumberRange.new(0, 360)
	glint.RotSpeed = NumberRange.new(180)
	glint.Lifetime = NumberRange.new(0.2)
	glint.Speed = NumberRange.new(0)
	glint.ZOffset = 1
	glint.Parent = tip

	-- Petites lueurs qui se détachent de la pointe et flottent.
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "Motes"
	motes.Enabled = false
	motes.Texture = Vfx.texture("glow")
	motes.Color = ColorSequence.new(COLORS.core, COLORS.glow)
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Transparency = NumberSequence.new(0.1, 1)
	motes.Lifetime = NumberRange.new(0.25, 0.5)
	motes.Speed = NumberRange.new(1, 4)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Drag = 3
	motes.Rate = 90
	motes.Parent = tip

	local ghosts = {}
	if look.rich then
		for _ in GHOST_DELAYS do
			table.insert(ghosts, makeGhost(handle))
		end
	end

	local blade: Blade = {
		handle = handle,
		axis = axis,
		tipOffset = length / 2,
		glow = glow,
		core = core,
		lines = lines,
		wind = wind,
		tip = tip,
		glint = glint,
		motes = motes,
		ghosts = ghosts,
		token = 0,
	}
	blades[handle] = blade
	handle.Destroying:Connect(function()
		blades[handle] = nil
		for _, ghost in ghosts do
			ghost:Destroy()
		end
	end)
	return blade
end

-- Place une bande entre deux distances (studs depuis le centre de la poignée, le long de la lame).
local function placeBand(blade: Blade, band: Band, from: number, to: number)
	band.a0.Position = blade.axis * from
	band.a1.Position = blade.axis * to
end

local function setTrails(blade: Blade, on: boolean, rich: boolean)
	blade.core.trail.Enabled = on
	on = on and rich
	blade.glow.trail.Enabled = on
	blade.lines.trail.Enabled = on
	blade.wind.trail.Enabled = on
	blade.motes.Enabled = on
end

-- Effets au sol ------------------------------------------------------------------------------

local groundAttachment: Attachment? = nil
local dustEmitter: ParticleEmitter? = nil
local waveEmitter: ParticleEmitter? = nil

local function getGroundEffects(): (Attachment, ParticleEmitter, ParticleEmitter)
	if groundAttachment and dustEmitter and waveEmitter and groundAttachment.Parent then
		return groundAttachment, dustEmitter, waveEmitter
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "SlashGround"
	attachment.Parent = workspace.Terrain

	-- Poussière : bouffées qui partent à plat sur les côtés, ralentissent et grossissent.
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Enabled = false
	dust.Texture = SMOKE
	dust.Color = ColorSequence.new(COLORS.dust)
	dust.LightInfluence = 1
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 4.5),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = NumberRange.new(0.55, 0.9)
	dust.Speed = NumberRange.new(10, 16)
	dust.SpreadAngle = Vector2.new(12, 6)
	dust.Drag = 5
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-60, 60)
	dust.Parent = attachment

	-- Onde : un anneau couché sur le sol qui s'élargit et s'efface.
	local wave = Instance.new("ParticleEmitter")
	wave.Name = "Wave"
	wave.Enabled = false
	wave.Texture = Vfx.texture("ring")
	wave.Color = ColorSequence.new(COLORS.spark)
	wave.LightEmission = 0.6
	wave.LightInfluence = 0.3
	-- Perpendiculaire à sa vitesse : la particule, lancée vers le haut, se couche à plat.
	wave.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wave.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	wave.Lifetime = NumberRange.new(0.45)
	wave.Speed = NumberRange.new(0.01)
	wave.SpreadAngle = Vector2.zero
	wave.Parent = attachment

	groundAttachment, dustEmitter, waveEmitter = attachment, dust, wave
	return attachment, dust, wave
end

-- `ahead` : distance devant le personnage (là où la pointe touche le sol).
function SlashEffects.groundBurst(character: Model, scale: number, ahead: number?)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local origin = (root.CFrame * CFrame.new(0, 0, -(ahead or 0))).Position
	local hit = workspace:Raycast(origin, Vector3.new(0, -GROUND_RAY, 0), params)
	if not hit then
		return -- en l'air : rien au sol
	end

	local attachment, dust, wave = getGroundEffects()
	local ground = hit.Position + Vector3.new(0, 0.1, 0)
	-- Un émetteur dans un Attachment tire selon l'axe Y de l'Attachment.
	attachment.WorldCFrame = CFrame.new(ground)
	wave.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2 * scale),
		NumberSequenceKeypoint.new(1, 13 * scale),
	})
	wave:Emit(1)
	local offset = math.random() * 2 * math.pi
	for i = 1, DUST_DIRECTIONS do
		local angle = offset + (i / DUST_DIRECTIONS) * 2 * math.pi
		-- Axe Y couché à l'horizontale, dans la direction voulue.
		attachment.WorldCFrame = CFrame.new(ground + Vector3.new(0, 0.5, 0))
			* CFrame.Angles(0, angle, 0)
			* CFrame.Angles(-math.pi / 2, 0, 0)
		dust:Emit(1)
	end
end

-- Caméra : s'ouvre d'un coup puis revient (coup final du joueur lui-même).
local fovBase: number? = nil
local fovToken = 0

local function fovKick()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	fovToken += 1
	local token = fovToken
	local base = fovBase or camera.FieldOfView
	fovBase = base
	local out = TweenService:Create(camera, TweenInfo.new(FOV_KICK_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FieldOfView = base + FOV_KICK,
	})
	out:Play()
	out.Completed:Once(function()
		if fovToken ~= token then
			return
		end
		local back = TweenService:Create(camera, TweenInfo.new(FOV_RETURN_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			FieldOfView = base,
		})
		back:Play()
		back.Completed:Once(function()
			if fovToken == token then
				fovBase = nil
			end
		end)
	end)
end

-- Coup -----------------------------------------------------------------------------------------

-- Allume les effets de l'épée `tool` portée par `character` pendant `duration` secondes.
-- isFinisher : dernier coup du combo, effets plus grands.
function SlashEffects.start(character: Model, tool: Tool, duration: number, isFinisher: boolean, look: Swings.Look)
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) or duration <= 0 then
		return
	end
	local blade = getBlade(handle, look)
	blade.token += 1
	local token = blade.token
	local scale = if isFinisher then FINISHER_SCALE else 1

	local center = blade.tipOffset + look.center * scale
	local maxWidth = look.width * scale
	local function placeAll(progress: number)
		-- Largeur en cloche : nulle au début et à la fin du coup, pleine un peu avant le milieu.
		local p = math.clamp(progress, 0, 1)
		local width = maxWidth * math.sin(math.pi * p ^ 0.8)
		local inner, outer = center - width / 2, center + width / 2
		placeBand(blade, blade.core, inner, outer)
		placeBand(blade, blade.lines, inner - 0.3 * scale, outer + 0.3 * scale)
		placeBand(blade, blade.glow, inner - GLOW_EXTRA * width / maxWidth, outer + GLOW_EXTRA * width / maxWidth)
		local windIn = center + maxWidth / 2 + WIND_OFFSET * scale
		placeBand(blade, blade.wind, windIn, windIn + WIND_WIDTH * scale * (0.3 + 0.7 * width / maxWidth))
	end

	if look.dark then
		SlashArc.start(handle, blade.axis, center, maxWidth, scale, duration, look)
		if isFinisher and character == Players.LocalPlayer.Character then
			fovKick()
		end
		return
	end

	placeAll(0)
	setTrails(blade, true, look.rich)
	if look.rich then
		blade.glint:Emit(1)
		SlashEffects.groundBurst(character, scale)
	end
	if isFinisher and character == Players.LocalPlayer.Character then
		fovKick()
	end

	-- Images fantômes : historique des positions de l'épée, image par image.
	local history: { { time: number, cframe: CFrame } } = {}
	local start = os.clock()
	local ended = false
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = now - start
		if blade.token ~= token or not handle.Parent then
			connection:Disconnect()
			return -- un coup plus récent a repris les mêmes traînées et fantômes
		end
		if not ended and elapsed >= duration then
			ended = true
			placeAll(1)
			setTrails(blade, false, look.rich)
		elseif not ended then
			placeAll(elapsed / duration)
		end

		table.insert(history, { time = now, cframe = handle.CFrame })
		local fade = if ended then 1 - math.clamp((elapsed - duration) / GHOST_FADE, 0, 1) else 1
		for i, ghost in blade.ghosts do
			-- Position de l'épée il y a GHOST_DELAYS[i] secondes (la plus proche dans l'historique).
			local target = now - GHOST_DELAYS[i]
			local past: CFrame? = nil
			for j = #history, 1, -1 do
				if history[j].time <= target then
					past = history[j].cframe
					break
				end
			end
			if past and fade > 0 then
				ghost.CFrame = past
				ghost.Transparency = 1 - (1 - GHOST_TRANSPARENCY[i]) * fade
			else
				ghost.Transparency = 1
			end
		end
		if ended and fade <= 0 then
			connection:Disconnect()
		end
	end)
end

return SlashEffects
