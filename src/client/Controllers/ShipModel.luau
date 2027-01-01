--!strict
--[[
	ShipModel

	Vaisseau de transport militaire : pièces de Data/ShipMeshes, collisions en blocs invisibles.
	Repère : origine au milieu du plancher de la soute, nez vers -Z, rampe vers +Z.
	La soute (12,4 x 13 studs) entoure le cercle de départ du Nexus.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShipAudio = require(script.Parent:WaitForChild("ShipAudio"))
local ShipMeshes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data"):WaitForChild("ShipMeshes"))

local ShipSounds = require(ReplicatedStorage.Shared.Data.ShipSounds)

local ShipModel = {}
ShipModel.__index = ShipModel

local FLAME = Color3.fromHex("5CE1FF")
local LAMP = Color3.fromHex("E8A05A")
local HULL_LIGHT = Color3.fromHex("DCE6FF")

local RAMP_SIZE = Vector3.new(12, 0.4, 9.4)
local RAMP_HINGE = CFrame.new(0, 0, 7)
local RAMP_OPEN = math.rad(34) -- posée du plancher au sol de la rue, 5 studs plus bas
local RAMP_CLOSED = math.rad(-90) -- relevée, elle ferme la soute
local LOAD_TRIES = 3

export type Ship = typeof(setmetatable(
	{} :: {
		model: Model,
		hull: { BasePart }, -- tout sauf la rampe
		hullOffsets: { CFrame },
		ramp: { BasePart },
		rampOffsets: { CFrame }, -- depuis la charnière
		solids: { BasePart },
		fading: { BasePart }, -- s'effacent quand le joueur est dans la soute
		flames: { BasePart },
		trails: { Trail },
		outline: Highlight,
		sounds: { [string]: Sound },
		open: number,
	},
	ShipModel
))

-- Pièces chargées une seule fois, puis copiées pour chaque vaisseau.
local pieces: { [number]: MeshPart } = {}

local function prepare(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
end

local function loadPiece(index: number): MeshPart?
	local data = ShipMeshes[index]
	for try = 1, LOAD_TRIES do
		if pieces[index] then
			return pieces[index]
		end
		local ok, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(data.mesh), {
				CollisionFidelity = Enum.CollisionFidelity.Box,
			})
		end)
		if ok then
			local part = result :: MeshPart
			prepare(part)
			part.Name = data.group
			part.Size = data.size
			part.Color = data.color
			part.Material = data.material
			pieces[index] = part
			return part
		elseif try == LOAD_TRIES then
			warn("[Vaisseau] pièce non chargée : " .. tostring(result))
		else
			task.wait(try)
		end
	end
	return nil
end

-- Chargées dès le lancement : le vaisseau est complet quand une scène commence.
for index in ShipMeshes do
	task.spawn(loadPiece, index)
end

function ShipModel.new(parent: Instance): Ship
	local model = Instance.new("Model")
	model.Name = "Vaisseau"
	local self: Ship = setmetatable({
		model = model,
		hull = {},
		hullOffsets = {},
		ramp = {},
		rampOffsets = {},
		solids = {},
		fading = {},
		flames = {},
		trails = {},
		outline = Instance.new("Highlight"),
		sounds = {},
		open = 1,
	}, ShipModel)

	local function add(part: BasePart, offset: CFrame, onRamp: boolean?)
		table.insert(if onRamp then self.ramp else self.hull, part)
		table.insert(if onRamp then self.rampOffsets else self.hullOffsets, offset)
		part.Parent = model
	end

	local function block(size: Vector3, offset: CFrame, onRamp: boolean?): Part
		local part = Instance.new("Part")
		prepare(part)
		part.Size = size
		part.Transparency = 1
		add(part, offset, onRamp)
		return part
	end

	local function light(position: Vector3, color: Color3, range: number, brightness: number)
		local item = Instance.new("PointLight")
		item.Color = color
		item.Range = range
		item.Brightness = brightness
		item.Parent = block(Vector3.one, CFrame.new(position))
	end

	-- Sons placés sur le vaisseau
	local speaker = block(Vector3.one, CFrame.new(0, 4, 0))
	for name, clip in ShipSounds do
		if clip.range and name ~= "landOther" then
			self.sounds[name] = ShipAudio.create(name, speaker)
		end
	end

	-- Liseré : la coque noire se détache du ciel de nuit
	self.outline.FillTransparency = 1
	self.outline.OutlineColor = FLAME
	self.outline.OutlineTransparency = 0.45
	self.outline.DepthMode = Enum.HighlightDepthMode.Occluded
	self.outline.Enabled = false
	self.outline.Parent = model

	-- Collisions : côtés, fond et rampe
	for _, side in { -1, 1 } do
		table.insert(self.solids, block(Vector3.new(0.6, 8, 14), CFrame.new(6.5 * side, 4, 0)))
	end
	table.insert(self.solids, block(Vector3.new(12.4, 8, 0.6), CFrame.new(0, 4, -6.8)))
	table.insert(self.solids, block(RAMP_SIZE, CFrame.new(0, 0, RAMP_SIZE.Z / 2), true))

	-- Lumières : soute, dessus de la coque (lisible la nuit), lueur des moteurs
	light(Vector3.new(0, 6.5, 0), LAMP, 18, 1.2)
	light(Vector3.new(0, 14, -13), HULL_LIGHT, 20, 0.5)
	light(Vector3.new(0, 14, 9), HULL_LIGHT, 20, 0.5)
	light(Vector3.zero, FLAME, 26, 0.7)

	-- Bandes sous le ventre : elles dessinent le vaisseau quand il passe au-dessus, la nuit
	for _, x in { -4, 4 } do
		local strip = block(Vector3.new(0.25, 0.15, 12), CFrame.new(x, -1.35, 0))
		strip.Color = FLAME
		strip.Material = Enum.Material.Neon
		strip.Transparency = 0
		strip.CastShadow = false
	end

	-- Flammes, sous les quatre nacelles
	for _, x in { -10.9, 10.9 } do
		for _, z in { -5.2, 5.2 } do
			local flame = block(Vector3.new(0.8, 2.6, 2.6), CFrame.new(x, 2.9, z) * CFrame.Angles(0, 0, math.rad(90)))
			flame.Shape = Enum.PartType.Cylinder
			flame.Color = FLAME
			flame.Material = Enum.Material.Neon
			flame.CastShadow = false
			table.insert(self.flames, flame)

			local trail = Instance.new("Trail")
			for index, side in { -1.2, 1.2 } do
				local edge = Instance.new("Attachment")
				edge.Position = Vector3.new(0, side, 0)
				edge.Parent = flame
				if index == 1 then
					trail.Attachment0 = edge
				else
					trail.Attachment1 = edge
				end
			end
			trail.Color = ColorSequence.new(Color3.new(1, 1, 1), FLAME)
			trail.Transparency = NumberSequence.new(0, 1)
			trail.WidthScale = NumberSequence.new(2, 0.4)
			trail.LightEmission = 1
			trail.LightInfluence = 0
			trail.Brightness = 5
			trail.FaceCamera = true
			trail.Lifetime = 0.5
			trail.Enabled = false
			trail.Parent = flame
			table.insert(self.trails, trail)
		end
	end

	model.Parent = parent
	self:place(CFrame.new(), 1)
	for index, data in ShipMeshes do
		task.spawn(function()
			local source = loadPiece(index)
			if not source or not model.Parent then
				return
			end
			local part = source:Clone()
			if data.group == "Murs" or data.group == "Toit" or data.group == "Rampe" then
				table.insert(self.fading, part)
			end
			add(part, CFrame.new(data.position), data.group == "Rampe")
			self:place(model:GetPivot(), self.open)
		end)
	end
	return self
end

-- Pose le vaisseau. `open` : rampe de 0 (fermée) à 1 (ouverte).
function ShipModel.place(self: Ship, frame: CFrame, open: number)
	self.open = open
	self.model.WorldPivot = frame
	local angle = RAMP_CLOSED + (RAMP_OPEN - RAMP_CLOSED) * math.clamp(open, 0, 1)
	local hinge = frame * RAMP_HINGE * CFrame.Angles(angle, 0, 0)
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	for index, part in self.hull do
		table.insert(parts, part)
		table.insert(frames, frame * self.hullOffsets[index])
	end
	for index, part in self.ramp do
		table.insert(parts, part)
		table.insert(frames, hinge * self.rampOffsets[index])
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Parois solides quand le vaisseau est posé (on y entre à pied), traversables en vol.
function ShipModel.setSolid(self: Ship, solid: boolean)
	for _, part in self.solids do
		part.CanCollide = solid
	end
end

-- Vu de l'intérieur : le toit et les parois s'effacent pour que la caméra voie le joueur.
function ShipModel.setInside(self: Ship, inside: boolean)
	for _, part in self.fading do
		part.LocalTransparencyModifier = if inside then 0.75 else 0
	end
end

-- Moteurs : 0 au ralenti, 1 à pleine puissance.
function ShipModel.setPower(self: Ship, power: number)
	for _, flame in self.flames do
		flame.Transparency = 0.6 - 0.6 * power
	end
	local engine = self.sounds.engine
	engine.Volume = ShipSounds.engine.volume * power
	engine.PlaybackSpeed = 0.75 + 0.3 * power
	if engine.Playing ~= (power > 0) then
		engine.Playing = power > 0
	end
end

-- Son joué une fois, depuis le vaisseau.
function ShipModel.playSound(self: Ship, name: string)
	self.sounds[name]:Play()
end

function ShipModel.setOutline(self: Ship, on: boolean)
	self.outline.Enabled = on
end

-- Traînées de lumière derrière les moteurs, pour les pointes de vitesse.
function ShipModel.setTrails(self: Ship, on: boolean)
	for _, trail in self.trails do
		if trail.Enabled ~= on then
			trail:Clear()
			trail.Enabled = on
		end
	end
end

function ShipModel.destroy(self: Ship)
	self.model:Destroy()
end

return ShipModel
