--!strict
--[[
	SlashArc

	Traînée « buggée » des armes très rapides (look.dark dans Data/Swings), appelée par SlashEffects.
	Une Trail de Roblox n'a qu'un point par image : une lame qui balaie 90° en trois images y dessine
	un éventail cassé. Ici, l'arc est recalculé entre deux images et découpé en petites tranches :
	- chaque tranche a trois couches : une bande de couleur, un fil clair côté pointe, un bord sombre
	  à l'intérieur qui s'efface en dernier ;
	- le croissant est fin au début, plein au milieu, fin à la fin, et s'amincit en s'effaçant ;
	- le bug : toutes les GLITCH_STEP secondes, quelques tranches sautent le long de la lame ou s'éteignent,
	  et de petits rectangles clignotent dans le sillage.
	Tout est local et réutilisé d'un coup à l'autre.
]]

local RunService = game:GetService("RunService")

local Swings = require(game:GetService("ReplicatedStorage").Shared.Data.Swings)

local SlashArc = {}

local STEP_ANGLE = math.rad(7) -- ouverture d'une tranche
local MAX_STEPS = 24 -- par image
local OVERLAP = 1.06 -- les tranches se recouvrent un peu : pas de fente entre elles

local EDGE_WIDTH = 0.16 -- fil clair, studs
local DARK_WIDTH = 0.8 -- bord sombre, studs
local DARK_LIFE = 1.45 -- durée du sombre par rapport à la couleur

local GLITCH_STEP = 0.03
local GLITCH_CHANCE = 0.2 -- part des tranches décalées à chaque tirage
local BLINK_CHANCE = 0.07 -- part des tranches éteintes à chaque tirage
local GLITCH_SHIFT = 0.75 -- studs, au plus

local SHARDS_PER_STEP = 3
local SHARD_LIFE = 0.14

type Slice = {
	a: Attachment, b: Attachment, -- bande de couleur
	ea: Attachment, eb: Attachment, -- fil clair
	da: Attachment, db: Attachment, -- bord sombre
	color: Beam, edge: Beam, dark: Beam,
	from: CFrame, to: CFrame, -- position au centre de la bande, Y le long de la lame
	width: number, scale: number,
	born: number, life: number,
	nextGlitch: number, shift: number, hidden: boolean,
}
type Shard = { part: BasePart, born: number, hop: Vector3 }

local freeSlices: { Slice } = {}
local liveSlices: { Slice } = {}
local freeShards: { Shard } = {}
local liveShards: { Shard } = {}
local folder: Folder? = nil
local updating: RBXScriptConnection? = nil
local swingToken: { [BasePart]: number } = {}

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local new = Instance.new("Folder")
	new.Name = "SlashShards"
	new.Parent = workspace.CurrentCamera -- local à ce client, ignoré par le reste du jeu
	folder = new
	return new
end

local function newBeam(zOffset: number, emission: number): (Beam, Attachment, Attachment)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Name, b.Name = "SlashArcA", "SlashArcB"
	a.Parent, b.Parent = workspace.Terrain, workspace.Terrain
	local beam = Instance.new("Beam")
	beam.Name = "SlashArc"
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Segments = 1
	beam.FaceCamera = false -- la largeur suit l'axe Y des attachments : la lame
	beam.LightInfluence = 0
	beam.LightEmission = emission
	beam.ZOffset = zOffset
	beam.Enabled = false
	beam.Parent = workspace.Terrain
	return beam, a, b
end

local function newSlice(): Slice
	local color, a, b = newBeam(0.05, 0.35)
	local edge, ea, eb = newBeam(0.1, 1)
	local dark, da, db = newBeam(0, 0)
	color.Brightness = 1.5
	return {
		a = a, b = b, ea = ea, eb = eb, da = da, db = db, color = color, edge = edge, dark = dark,
		from = CFrame.identity, to = CFrame.identity, width = 0, scale = 1, born = 0, life = 0,
		nextGlitch = 0, shift = 0, hidden = false,
	}
end

local function newShard(): Shard
	local part = Instance.new("Part")
	part.Name = "SlashShard"
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = getFolder()
	return { part = part, born = 0, hop = Vector3.zero }
end

local function setWidth(beam: Beam, width: number)
	beam.Width0, beam.Width1 = width, width
end

local function updateSlice(slice: Slice, now: number): boolean
	local age = (now - slice.born) / slice.life
	if age >= DARK_LIFE then
		slice.color.Enabled, slice.edge.Enabled, slice.dark.Enabled = false, false, false
		return false
	end
	if now >= slice.nextGlitch then
		slice.nextGlitch = now + GLITCH_STEP
		slice.shift = if math.random() < GLITCH_CHANCE then (math.random() * 2 - 1) * GLITCH_SHIFT * slice.scale else 0
		slice.hidden = math.random() < BLINK_CHANCE
	end

	-- La bande s'amincit vers la pointe : le bord intérieur rattrape le bord extérieur.
	local fade = math.clamp(age, 0, 1)
	local width = slice.width * (1 - 0.75 * fade)
	local outer = slice.width / 2 + slice.shift
	local middle = CFrame.new(0, outer - width / 2, 0)
	slice.a.WorldCFrame, slice.b.WorldCFrame = slice.from * middle, slice.to * middle
	setWidth(slice.color, width)
	slice.color.Transparency = NumberSequence.new(0.1 + 0.9 * fade * fade)
	slice.color.Enabled = age < 1 and not slice.hidden

	local rim = CFrame.new(0, outer, 0)
	slice.ea.WorldCFrame, slice.eb.WorldCFrame = slice.from * rim, slice.to * rim
	setWidth(slice.edge, EDGE_WIDTH * slice.scale * (1 - fade) * math.min(1, slice.width))
	slice.edge.Transparency = NumberSequence.new(0.7 * fade)
	slice.edge.Enabled = age < 0.7 and not slice.hidden

	local darkFade = age / DARK_LIFE
	local darkWidth = DARK_WIDTH * math.min(slice.scale, slice.width / 2) * (1 - 0.5 * darkFade)
	local inside = CFrame.new(0, outer - width - darkWidth * 0.3, 0)
	slice.da.WorldCFrame, slice.db.WorldCFrame = slice.from * inside, slice.to * inside
	setWidth(slice.dark, darkWidth)
	slice.dark.Transparency = NumberSequence.new(0.05 + 0.95 * darkFade * darkFade)
	slice.dark.Enabled = true
	return true
end

local function updateShard(shard: Shard, now: number): boolean
	local age = now - shard.born
	if age > SHARD_LIFE then
		shard.part.Transparency = 1
		return false
	end
	if age > SHARD_LIFE / 2 and shard.hop ~= Vector3.zero then
		shard.part.CFrame += shard.hop -- un seul saut sec, à mi-vie
		shard.hop = Vector3.zero
	end
	return true
end

-- Met à jour une liste et range les éléments finis dans la réserve.
local function sweep<T>(live: { T }, free: { T }, update: (T, number) -> boolean, now: number)
	for i = #live, 1, -1 do
		if not update(live[i], now) then
			table.insert(free, live[i])
			live[i] = live[#live]
			live[#live] = nil
		end
	end
end

local function ensureUpdating()
	if updating then
		return
	end
	updating = RunService.PreRender:Connect(function()
		local now = os.clock()
		sweep(liveSlices, freeSlices, updateSlice, now)
		sweep(liveShards, freeShards, updateShard, now)
		if #liveSlices == 0 and #liveShards == 0 and updating then
			updating:Disconnect()
			updating = nil
		end
	end)
end

local function spawnShards(position: Vector3, blade: Vector3, width: number, look: Swings.Look, now: number)
	local camera = workspace.CurrentCamera.CFrame
	for _ = 1, SHARDS_PER_STEP do
		local shard = table.remove(freeShards) or newShard()
		local part = shard.part
		part.Size = Vector3.new(0.2 + math.random() * 0.9, 0.05 + math.random() * 0.14, 0.05)
		part.Color = if look.dark and math.random() < 0.4 then look.dark else look.color
		-- À plat face à la caméra : des morceaux d'image cassée, pas des débris.
		part.CFrame = camera.Rotation + (position + blade * (math.random() - 0.5) * width * 1.6)
		part.Transparency = 0
		shard.hop = camera.RightVector * (if math.random() < 0.5 then -1 else 1) * (0.3 + math.random() * 0.6)
		shard.born = now
		table.insert(liveShards, shard)
	end
end

-- Dessine l'arc de `handle` pendant `duration` secondes. `axis` : direction de la lame dans la poignée ;
-- `center` : milieu de la bande sur cet axe ; `width` : largeur au plus fort du coup.
function SlashArc.start(handle: BasePart, axis: Vector3, center: number, width: number, scale: number, duration: number, look: Swings.Look)
	local dark = look.dark or Color3.new()
	local edgeColor = look.color:Lerp(Color3.new(1, 1, 1), 0.65)
	local token = (swingToken[handle] or 0) + 1
	if not swingToken[handle] then
		handle.Destroying:Once(function()
			swingToken[handle] = nil
		end)
	end
	swingToken[handle] = token

	local start = os.clock()
	local previous = handle.CFrame
	local previousProgress = 0
	local nextShards = 0
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		if swingToken[handle] ~= token or not handle:IsDescendantOf(workspace) then
			connection:Disconnect()
			return
		end
		local now = os.clock()
		local progress = math.min((now - start) / duration, 1)
		local current = handle.CFrame
		local from, to = previous:VectorToWorldSpace(axis), current:VectorToWorldSpace(axis)
		local angle = math.acos(math.clamp(from:Dot(to), -1, 1))
		local steps = math.clamp(math.ceil(angle / STEP_ANGLE), 1, MAX_STEPS)

		local function pose(t: number): (Vector3, Vector3)
			local cframe = previous:Lerp(current, t)
			return cframe:PointToWorldSpace(axis * center), cframe:VectorToWorldSpace(axis)
		end
		local p0, d0 = pose(0)
		for i = 1, steps do
			local p1, d1 = pose(i / steps)
			local along = p1 - p0
			if along.Magnitude > 0.02 then
				local p = previousProgress + (progress - previousProgress) * (i - 0.5) / steps
				local slice = table.remove(freeSlices) or newSlice()
				local extra = along * (OVERLAP - 1)
				-- X : sens du mouvement ; Y : la lame.
				slice.from = CFrame.fromMatrix(p0 - extra, along.Unit, d0)
				slice.to = CFrame.fromMatrix(p1 + extra, along.Unit, d1)
				slice.width = width * math.sin(math.pi * math.clamp(p, 0.04, 0.96)) ^ 0.7
				slice.scale = scale
				-- Les tranches d'une même image naissent l'une après l'autre : le croissant s'efface de la queue vers la lame.
				slice.born = now - (1 - i / steps) * 0.016
				slice.life = look.lifetime
				slice.nextGlitch = 0
				slice.color.Color = ColorSequence.new(look.color)
				slice.edge.Color = ColorSequence.new(edgeColor)
				slice.dark.Color = ColorSequence.new(dark)
				table.insert(liveSlices, slice)
			end
			p0, d0 = p1, d1
		end
		if now >= nextShards then
			nextShards = now + GLITCH_STEP
			spawnShards(p0, d0, width, look, now)
		end
		ensureUpdating()
		previous, previousProgress = current, progress
		if progress >= 1 then
			connection:Disconnect()
		end
	end)
end

return SlashArc
