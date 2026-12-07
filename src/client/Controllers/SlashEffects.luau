--!strict
--[[
	SlashEffects

	Effets « tranchants » de l'épée pendant un coup, vus par chaque client sur chaque personnage :
	- deux traînées sur la lame : un fil blanc très lumineux près du tranchant (court, net)
	  et une lueur violette sur toute la lame qui s'amincit en s'effaçant (forme de croissant) ;
	- un éclat en étoile à la pointe au début du coup ;
	- des traits d'air fins, lâchés par la pointe dans le sens de la lame quand elle va vite.
	SwordAnimations appelle start() pendant la fenêtre de traînée de chaque coup.
]]

local RunService = game:GetService("RunService")

local SlashEffects = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

-- Couleurs (thème violet de la traînée d'origine)
local EDGE_COLOR = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(215, 185, 255))
local GLOW_COLOR = ColorSequence.new(Color3.fromRGB(175, 110, 255), Color3.fromRGB(70, 20, 140))

-- Traits d'air : seulement quand la pointe va vite (studs/s), au plus STREAKS_PER_FRAME par image.
local STREAK_MIN_SPEED = 25
local STREAKS_PER_FRAME = 2

type Blade = {
	edge: Trail,
	glow: Trail,
	tip: Attachment,
	glint: ParticleEmitter,
	token: number, -- coup en cours : un coup plus récent annule l'arrêt prévu du précédent
}

local blades: { [BasePart]: Blade } = {}

-- Un seul émetteur de traits d'air dans le monde, déplacé à la pointe avant chaque Emit().
local streakAttachment: Attachment? = nil
local streakEmitter: ParticleEmitter? = nil

local function getStreakEmitter(): (Attachment, ParticleEmitter)
	if streakAttachment and streakEmitter and streakAttachment.Parent then
		return streakAttachment, streakEmitter
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "SlashStreaks"
	attachment.Parent = workspace.Terrain

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Streaks"
	emitter.Enabled = false
	emitter.Texture = SPARKLE
	emitter.Color = EDGE_COLOR
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	-- Particule étirée dans le sens de sa vitesse : un trait fin.
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Squash = NumberSequence.new(2.5)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.1, 0.18)
	emitter.Speed = NumberRange.new(10, 18)
	emitter.SpreadAngle = Vector2.new(6, 6)
	emitter.Drag = 8
	emitter.Parent = attachment

	streakAttachment = attachment
	streakEmitter = emitter
	return attachment, emitter
end

-- Crée (une fois par arme) les traînées et l'éclat le long de la lame : l'axe le plus long
-- de la poignée « Handle », de la garde jusqu'à la pointe (côté +).
local function getBlade(handle: BasePart): Blade
	local existing = blades[handle]
	if existing then
		return existing
	end

	local size = handle.Size
	local axis = if size.Z >= size.X and size.Z >= size.Y
		then Vector3.zAxis
		elseif size.Y >= size.X then Vector3.yAxis
		else Vector3.xAxis
	local length = size:Dot(axis)

	local function attach(name: string, at: number): Attachment
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.Position = axis * (length * at)
		attachment.Parent = handle
		return attachment
	end
	local base = attach("SlashBase", -0.15)
	local middle = attach("SlashEdge", 0.22)
	local tip = attach("SlashTip", 0.5)

	-- Lueur : toute la lame, s'amincit vers la queue (croissant).
	local glow = Instance.new("Trail")
	glow.Name = "SlashGlow"
	glow.Attachment0 = base
	glow.Attachment1 = tip
	glow.Color = GLOW_COLOR
	glow.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.5, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	glow.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	glow.Lifetime = 0.2
	glow.MinLength = 0
	glow.LightEmission = 0.35 -- moins additive : le violet reste visible sur un fond clair
	glow.LightInfluence = 0
	glow.FaceCamera = false
	glow.Enabled = false
	glow.Parent = handle

	-- Tranchant : fil blanc près de la pointe, plus court et plus net.
	local edge = Instance.new("Trail")
	edge.Name = "SlashEdgeTrail"
	edge.Attachment0 = middle
	edge.Attachment1 = tip
	edge.Color = EDGE_COLOR
	edge.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.35, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	edge.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	edge.Lifetime = 0.12
	edge.MinLength = 0
	edge.LightEmission = 1
	edge.LightInfluence = 0
	edge.FaceCamera = false
	edge.Enabled = false
	edge.Parent = handle

	-- Éclat en étoile à la pointe.
	local glint = Instance.new("ParticleEmitter")
	glint.Name = "SlashGlint"
	glint.Enabled = false
	glint.Texture = SPARKLE
	glint.Color = EDGE_COLOR
	glint.LightEmission = 1
	glint.LightInfluence = 0
	glint.LockedToPart = true
	glint.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(0.3, 2.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	glint.Transparency = NumberSequence.new(0, 1)
	glint.Rotation = NumberRange.new(0, 90)
	glint.Lifetime = NumberRange.new(0.18)
	glint.Speed = NumberRange.new(0)
	glint.Parent = tip

	local blade: Blade = { edge = edge, glow = glow, tip = tip, glint = glint, token = 0 }
	blades[handle] = blade
	handle.Destroying:Connect(function()
		blades[handle] = nil
	end)
	return blade
end

-- Allume les effets de l'épée `tool` pendant `duration` secondes.
function SlashEffects.start(tool: Tool, duration: number)
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		return
	end
	local blade = getBlade(handle)
	blade.token += 1
	local token = blade.token

	blade.glow.Enabled = true
	blade.edge.Enabled = true
	blade.glint:Emit(1)

	-- Traits d'air : on suit la pointe image par image pour connaître sa vitesse.
	local attachment, emitter = getStreakEmitter()
	local lastTip = blade.tip.WorldPosition
	local elapsed = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= duration or blade.token ~= token or not handle.Parent then
			connection:Disconnect()
			if blade.token == token then
				blade.glow.Enabled = false
				blade.edge.Enabled = false
			end
			return
		end
		local tipPosition = blade.tip.WorldPosition
		local delta = tipPosition - lastTip
		lastTip = tipPosition
		if dt <= 0 or delta.Magnitude / dt < STREAK_MIN_SPEED then
			return
		end
		-- Un émetteur dans un Attachment tire selon l'axe Y de l'Attachment : on l'oriente
		-- dans le sens de la lame.
		attachment.WorldCFrame = CFrame.lookAlong(tipPosition, delta.Unit) * CFrame.Angles(-math.pi / 2, 0, 0)
		emitter:Emit(STREAKS_PER_FRAME)
	end)
end

return SlashEffects
