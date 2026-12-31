--!strict
--[[
	ShipModel

	Vaisseau de transport, version test en blocs simples (le vrai modèle viendra ensuite).
	Repère : origine au milieu du plancher de la soute, nez vers -Z, rampe vers +Z.
	La soute (12,4 x 13 studs) entoure le cercle de départ du Nexus.
]]

local ShipModel = {}
ShipModel.__index = ShipModel

local HULL = Color3.fromHex("59627A")
local PANEL = Color3.fromHex("78829A")
local DARK = Color3.fromHex("3B4252")
local GLASS = Color3.fromHex("5CE1FF")
local LED = Color3.fromHex("9D7BFF")
local LAMP = Color3.fromHex("E8A05A")

local RAMP_SIZE = Vector3.new(12, 0.4, 9.4)
local RAMP_HINGE = CFrame.new(0, 0, 7)
local RAMP_OPEN = math.rad(34) -- posée du plancher au sol de la rue, 5 studs plus bas
local RAMP_CLOSED = math.rad(-90) -- relevée, elle ferme la soute

export type Ship = typeof(setmetatable(
	{} :: {
		model: Model,
		ramp: BasePart,
		walls: { BasePart },
		flames: { BasePart },
		roof: { BasePart },
	},
	ShipModel
))

function ShipModel.new(parent: Instance): Ship
	local model = Instance.new("Model")
	model.Name = "VaisseauTest"
	local walls: { BasePart } = {}
	local flames: { BasePart } = {}

	local function part(class: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): BasePart
		local p = Instance.new(class) :: BasePart
		p.Size = size
		p.CFrame = frame
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Parent = model
		return p
	end
	local metal, neon = Enum.Material.SmoothPlastic, Enum.Material.Neon

	-- Soute
	local floor = part("Part", Vector3.new(13.6, 0.3, 14), CFrame.new(0, 0, 0), PANEL, Enum.Material.DiamondPlate)
	for _, side in { -1, 1 } do
		table.insert(walls, part("Part", Vector3.new(0.6, 8, 14), CFrame.new(6.5 * side, 4, 0), HULL, metal))
		part("Part", Vector3.new(0.7, 0.25, 14.05), CFrame.new(6.5 * side, 6.2, 0), LED, neon)
	end
	table.insert(walls, part("Part", Vector3.new(12.4, 8, 0.6), CFrame.new(0, 4, -6.8), HULL, metal))
	local roof = {
		part("Part", Vector3.new(13.6, 0.7, 14), CFrame.new(0, 8.3, 0), HULL, metal),
		part("Part", Vector3.new(7, 1.4, 12), CFrame.new(0, 9.3, 0), PANEL, metal),
	}
	local lamp = part("Part", Vector3.new(7, 0.15, 0.6), CFrame.new(0, 7.9, 0), LAMP, neon)
	local light = Instance.new("PointLight")
	light.Color = LAMP
	light.Range = 18
	light.Brightness = 1.2
	light.Parent = lamp

	-- Nez et cockpit
	part("Part", Vector3.new(11, 5, 5), CFrame.new(0, 2.8, -9.4), HULL, metal)
	part("WedgePart", Vector3.new(11, 3.2, 5), CFrame.new(0, 6.9, -9.4), GLASS, Enum.Material.Glass)
	part("WedgePart", Vector3.new(11, 5, 4), CFrame.new(0, 2.8, -13.9), PANEL, metal)
	part("Part", Vector3.new(9, 0.25, 0.3), CFrame.new(0, 0.7, -15.9), LED, neon)

	-- Moteurs : quatre nacelles, flamme dessous
	-- Projecteurs de coque : le vaisseau reste lisible la nuit
	for _, z in { -13, 9 } do
		local spot = part("Part", Vector3.new(1, 0.4, 1), CFrame.new(0, 11.5, z), LAMP, neon)
		local beam = Instance.new("PointLight")
		beam.Color = Color3.fromHex("DCE6FF")
		beam.Range = 20
		beam.Brightness = 0.5
		beam.Parent = spot
	end
	for _, side in { -1, 1 } do
		for _, z in { -5.5, 5 } do
			part("Part", Vector3.new(3.4, 1, 2), CFrame.new(8.2 * side, 7, z), PANEL, metal)
			local upright = CFrame.new(11 * side, 6.6, z) * CFrame.Angles(0, 0, math.rad(90))
			local pod = part("Part", Vector3.new(4, 4.2, 4.2), upright, HULL, metal) :: Part
			pod.Shape = Enum.PartType.Cylinder
			local below = CFrame.new(11 * side, 4.3, z) * CFrame.Angles(0, 0, math.rad(90))
			local flame = part("Part", Vector3.new(0.8, 3, 3), below, GLASS, neon) :: Part
			flame.Shape = Enum.PartType.Cylinder
			table.insert(flames, flame)
		end
		part(
			"Part",
			Vector3.new(0.5, 4.5, 4),
			CFrame.new(5 * side, 11, 5) * CFrame.Angles(0, 0, -0.35 * side),
			DARK,
			metal
		)
	end
	for _, piece in model:GetChildren() do
		if piece:IsA("BasePart") and piece.Color == DARK then
			table.insert(roof, piece) -- ailerons
		end
	end
	local glow = Instance.new("PointLight")
	glow.Color = GLASS
	glow.Range = 26
	glow.Brightness = 0.7
	glow.Parent = floor

	local ramp = part("Part", RAMP_SIZE, CFrame.new(), PANEL, Enum.Material.DiamondPlate)
	table.insert(walls, ramp)
	model.WorldPivot = CFrame.new()
	model.Parent = parent

	local self = setmetatable({ model = model, ramp = ramp, walls = walls, flames = flames, roof = roof }, ShipModel)
	self:place(CFrame.new(), 1)
	return self
end

-- Pose le vaisseau. `open` : rampe de 0 (fermée) à 1 (ouverte).
function ShipModel.place(self: Ship, frame: CFrame, open: number)
	self.model:PivotTo(frame)
	local angle = RAMP_CLOSED + (RAMP_OPEN - RAMP_CLOSED) * math.clamp(open, 0, 1)
	self.ramp.CFrame = frame * RAMP_HINGE * CFrame.Angles(angle, 0, 0) * CFrame.new(0, 0, RAMP_SIZE.Z / 2)
end

-- Parois solides quand le vaisseau est posé (on y entre à pied), traversables en vol.
function ShipModel.setSolid(self: Ship, solid: boolean)
	for _, wall in self.walls do
		wall.CanCollide = solid
	end
end

-- Vu de l'intérieur : le toit et les parois s'effacent pour que la caméra voie le joueur.
function ShipModel.setInside(self: Ship, inside: boolean)
	for _, list in { self.roof, self.walls } do
		for _, piece in list do
			piece.LocalTransparencyModifier = if inside then 0.75 else 0
		end
	end
end

-- Moteurs : 0 au ralenti, 1 à pleine puissance.
function ShipModel.setPower(self: Ship, power: number)
	for _, flame in self.flames do
		flame.Transparency = 0.6 - 0.6 * power
	end
end

function ShipModel.destroy(self: Ship)
	self.model:Destroy()
end

return ShipModel
