--!strict
--[[
	SlashEffects

	Effets d'un coup d'épée (référence : combat/vfx-epee-tiktok.mp4), vus par chaque client sur chaque personnage :
	- un grand croissant blanc lumineux, plus grand que le personnage, dans le plan du coup :
	  une traînée qui dépasse loin de la pointe, dont la largeur grandit puis diminue pendant le coup
	  (le croissant s'affine aux deux bouts), avec un bord extérieur très brillant ;
	- deux anneaux de vent fins et transparents, plus loin que le croissant ;
	- au sol : une bouffée de poussière qui part sur les côtés et une onde qui s'élargit.
	SwordAnimations appelle start() pendant la fenêtre de traînée de chaque coup.
]]

local RunService = game:GetService("RunService")

local SlashEffects = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SHOCKWAVE = "rbxasset://textures/particles/explosion01_shockwave_main.dds"

local WHITE = Color3.fromRGB(255, 255, 255)
local COOL_WHITE = Color3.fromRGB(205, 220, 255)

-- Croissant, en studs le long de la lame à partir du centre de la poignée (pointe à +longueur/2).
local CRESCENT_CENTER = 1.2 -- au-delà de la pointe : centre de la bande du croissant
local CRESCENT_WIDTH = 4.2 -- largeur au milieu du coup
local RIM_WIDTH = 0.35 -- bord extérieur très brillant
local WIND_RADII = { 1.4, 2.6 } -- anneaux de vent, au-delà du bord du croissant
local WIND_WIDTH = 0.12
local FINISHER_SCALE = 1.3 -- dernier coup du combo : tout plus grand

-- Sol
local DUST_DIRECTIONS = 10
local GROUND_RAY = 8 -- studs sous la racine du personnage

type Band = { trail: Trail, a0: Attachment, a1: Attachment }
type Blade = {
	axis: Vector3, -- axe de la lame dans le repère de la poignée
	tipOffset: number, -- position de la pointe sur cet axe
	body: Band,
	rim: Band,
	winds: { Band },
	token: number, -- coup en cours : un coup plus récent reprend la main
}

local blades: { [BasePart]: Blade } = {}

local function newBand(handle: BasePart, name: string): Band
	local a0 = Instance.new("Attachment")
	a0.Name = name .. "0"
	a0.Parent = handle
	local a1 = Instance.new("Attachment")
	a1.Name = name .. "1"
	a1.Parent = handle
	local trail = Instance.new("Trail")
	trail.Name = name
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.MinLength = 0
	trail.FaceCamera = false
	trail.LightInfluence = 0
	trail.Enabled = false
	trail.Parent = handle
	return { trail = trail, a0 = a0, a1 = a1 }
end

local function getBlade(handle: BasePart): Blade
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

	-- Corps du croissant : blanc laiteux, lumineux, qui s'efface en s'amincissant.
	local body = newBand(handle, "SlashBody")
	body.trail.Color = ColorSequence.new(WHITE, COOL_WHITE)
	body.trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.45, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	body.trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.35),
	})
	body.trail.Lifetime = 0.24
	body.trail.LightEmission = 0.7

	-- Bord extérieur : fil blanc pur, le plus brillant.
	local rim = newBand(handle, "SlashRim")
	rim.trail.Color = ColorSequence.new(WHITE)
	rim.trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	rim.trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	rim.trail.Lifetime = 0.2
	rim.trail.LightEmission = 1

	-- Anneaux de vent : fins, transparents, un peu plus longs à disparaître.
	local winds = {}
	for i in WIND_RADII do
		local wind = newBand(handle, "SlashWind" .. i)
		wind.trail.Color = ColorSequence.new(COOL_WHITE)
		wind.trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		wind.trail.Lifetime = 0.32
		wind.trail.LightEmission = 0.5
		table.insert(winds, wind)
	end

	local blade: Blade = {
		axis = axis,
		tipOffset = length / 2,
		body = body,
		rim = rim,
		winds = winds,
		token = 0,
	}
	blades[handle] = blade
	handle.Destroying:Connect(function()
		blades[handle] = nil
	end)
	return blade
end

-- Place une bande entre deux distances (studs depuis le centre de la poignée, le long de la lame).
local function placeBand(blade: Blade, band: Band, from: number, to: number)
	band.a0.Position = blade.axis * from
	band.a1.Position = blade.axis * to
end

local function setEnabled(blade: Blade, on: boolean)
	blade.body.trail.Enabled = on
	blade.rim.trail.Enabled = on
	for _, wind in blade.winds do
		wind.trail.Enabled = on
	end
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

	-- Poussière : bouffées grises qui partent à plat sur les côtés et ralentissent.
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Enabled = false
	dust.Texture = SMOKE
	dust.Color = ColorSequence.new(Color3.fromRGB(215, 215, 220))
	dust.LightInfluence = 1
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(1, 4),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = NumberRange.new(0.5, 0.8)
	dust.Speed = NumberRange.new(9, 14)
	dust.SpreadAngle = Vector2.new(10, 10)
	dust.Drag = 5
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-60, 60)
	dust.Parent = attachment

	-- Onde : un anneau couché sur le sol qui s'élargit et s'efface.
	local wave = Instance.new("ParticleEmitter")
	wave.Name = "Wave"
	wave.Enabled = false
	wave.Texture = SHOCKWAVE
	wave.Color = ColorSequence.new(WHITE)
	wave.LightEmission = 0.4
	wave.LightInfluence = 0.5
	-- Perpendiculaire à sa vitesse : la particule, lancée vers le haut, se couche à plat.
	wave.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wave.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2),
		NumberSequenceKeypoint.new(1, 11),
	})
	wave.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	wave.Lifetime = NumberRange.new(0.4)
	wave.Speed = NumberRange.new(0.01)
	wave.SpreadAngle = Vector2.zero
	wave.Parent = attachment

	groundAttachment, dustEmitter, waveEmitter = attachment, dust, wave
	return attachment, dust, wave
end

local function groundBurst(character: Model, scale: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -GROUND_RAY, 0), params)
	if not hit then
		return -- en l'air : rien au sol
	end

	local attachment, dust, wave = getGroundEffects()
	local ground = hit.Position + Vector3.new(0, 0.1, 0)
	-- Un émetteur dans un Attachment tire selon l'axe Y de l'Attachment.
	attachment.WorldCFrame = CFrame.new(ground)
	wave.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2 * scale),
		NumberSequenceKeypoint.new(1, 11 * scale),
	})
	wave:Emit(1)
	for i = 1, DUST_DIRECTIONS do
		local angle = (i / DUST_DIRECTIONS) * 2 * math.pi
		-- Axe Y couché à l'horizontale, dans la direction voulue.
		attachment.WorldCFrame = CFrame.new(ground + Vector3.new(0, 0.6, 0))
			* CFrame.Angles(0, angle, 0)
			* CFrame.Angles(-math.pi / 2, 0, 0)
		dust:Emit(1)
	end
end

-- Coup -----------------------------------------------------------------------------------------

-- Allume les effets de l'épée `tool` portée par `character` pendant `duration` secondes.
-- isFinisher : dernier coup du combo, effets plus grands.
function SlashEffects.start(character: Model, tool: Tool, duration: number, isFinisher: boolean?)
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) or duration <= 0 then
		return
	end
	local blade = getBlade(handle)
	blade.token += 1
	local token = blade.token
	local scale = if isFinisher then FINISHER_SCALE else 1

	local center = blade.tipOffset + CRESCENT_CENTER * scale
	local maxWidth = CRESCENT_WIDTH * scale
	local function update(progress: number)
		-- Largeur en cloche : nulle au début et à la fin du coup, pleine au milieu.
		local width = maxWidth * math.sin(math.pi * math.clamp(progress, 0, 1))
		local inner, outer = center - width / 2, center + width / 2
		placeBand(blade, blade.body, inner, outer)
		placeBand(blade, blade.rim, math.max(outer - RIM_WIDTH, inner), outer)
		for i, wind in blade.winds do
			local radius = center + maxWidth / 2 + WIND_RADII[i] * scale
			placeBand(blade, wind, radius - WIND_WIDTH, radius)
		end
	end

	update(0)
	setEnabled(blade, true)
	groundBurst(character, scale)

	local elapsed = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if blade.token ~= token or not handle.Parent then
			connection:Disconnect()
			return
		end
		if elapsed >= duration then
			connection:Disconnect()
			update(1)
			setEnabled(blade, false)
			return
		end
		update(elapsed / duration)
	end)
end

return SlashEffects
