--!strict
--[[
	WeaponBarController

	Barre d'armes en bas à gauche, à la place de celle de Roblox : les armes en 3D, sans cadre, la
	touche à la couleur de leur rareté. En main : plus grande, liseré vif, son nom et sa rareté
	au-dessus ; rangée : estompée. Touches 1 à 5, L1 / R1 à la manette, ou toucher.
	Rappuyer sur l'arme en main la range (combat à mains nues).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local InputActions = require(script.Parent:WaitForChild("InputActions"))
local UiStyle = require(script.Parent:WaitForChild("UiStyle"))
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local WeaponBarController = {}

local new = UiStyle.new
local player = Players.LocalPlayer

local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five }
local SIZE = 78 -- case d'une arme rangée
local SIZE_ACTIVE = 102 -- case de l'arme en main
local GAP = 16

type Slot = { tool: Tool, root: TextButton, badge: TextLabel }

local bar: Frame
local nameBox: Frame
local nameTitle: TextLabel
local nameRarity: TextLabel
local nameLine: Frame
local shade: Frame -- zone de l'ombre douce : les armes, et le nom au-dessus
local showName = true
local slots: { Slot } = {} -- dans l'ordre où les armes sont arrivées
local showKeys = true

-- Vraie place d'une pièce, d'après sa soudure à la poignée : dans le sac, Roblox n'applique pas les
-- soudures et les pièces peuvent être décalées (le manche du katana).
local function weldedCFrame(part: BasePart, handle: BasePart): CFrame
	for _, joint in part:GetChildren() do
		if joint:IsA("JointInstance") then
			if joint.Part0 == handle and joint.Part1 == part then
				return handle.CFrame * joint.C0 * joint.C1:Inverse()
			elseif joint.Part0 == part and joint.Part1 == handle then
				return handle.CFrame * joint.C1 * joint.C0:Inverse()
			end
		end
	end
	return part.CFrame
end

-- Photo 3D de l'arme, vue par sa face la plus large. `angle` : entre la lame et le haut de l'image
-- (45 = en diagonale, 90 = couchée, pointe à droite) ; `height` : hauteur visible, en longueurs d'arme.
function WeaponBarController.drawWeapon(parent: Instance, tool: Tool, color: Color3, angle: number, height: number)
	local view = new("ViewportFrame", {
		Name = "Arme",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Ambient = Color3.fromRGB(190, 190, 205),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.4, -0.6, -1),
		ZIndex = 3,
	}, parent)
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		return
	end
	local model = Instance.new("Model")
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local copy = part:Clone()
			for _, child in copy:GetDescendants() do
				if not (child:IsA("DataModelMesh") or child:IsA("SurfaceAppearance") or child:IsA("Decal")) then
					child:Destroy()
				end
			end
			copy.Anchored = true
			copy.CFrame = weldedCFrame(part, handle)
			copy.Parent = model
		end
	end
	if #model:GetChildren() == 0 then
		model:Destroy()
		return
	end
	-- Boîte alignée sur la poignée, pour que ses axes suivent la lame.
	model.WorldPivot = handle.CFrame
	local box, size = model:GetBoundingBox()
	local axes = {
		{ size.X, box.RightVector },
		{ size.Y, box.UpVector },
		{ size.Z, box.LookVector },
	}
	table.sort(axes, function(a, b)
		return a[1] < b[1]
	end)
	-- La plus fine, toutes pièces additionnées : une garde ronde rend la boîte aussi large des deux
	-- côtés, et l'arme serait vue tantôt à plat, tantôt par la tranche.
	local function thickness(axis: Vector3): number
		local total = 0
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				local along = part.CFrame:VectorToObjectSpace(axis)
				total += math.abs(along.X) * part.Size.X + math.abs(along.Y) * part.Size.Y + math.abs(along.Z) * part.Size.Z
			end
		end
		return total
	end
	local first, second = axes[1][2] :: Vector3, axes[2][2] :: Vector3
	local face = if thickness(first) <= thickness(second) then first else second
	local blade = axes[3][2] :: Vector3 -- la plus longue
	local length = axes[3][1] :: number
	-- La lame part de la main vers le centre de l'arme.
	local hand = (handle.CFrame * tool.Grip).Position
	if (box.Position - hand):Dot(blade) < 0 then
		blade = -blade
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	local distance = length * height / 2 / math.tan(math.rad(10))
	local up = CFrame.fromAxisAngle(face, math.rad(angle)):VectorToWorldSpace(blade)
	camera.CFrame = CFrame.lookAt(box.Position + face * distance, box.Position, up)
	camera.Parent = view
	view.CurrentCamera = camera
	model.Parent = view

	-- Liseré néon : la silhouette de l'arme, décalée de chaque côté derrière elle.
	for _, offset in { Vector2.new(-2, 0), Vector2.new(2, 0), Vector2.new(0, -2), Vector2.new(0, 2) } do
		local rim = view:Clone()
		rim.Name = "Lisere"
		rim.Position = UDim2.fromOffset(offset.X, offset.Y)
		rim.ZIndex = 2
		rim.Ambient = Color3.new(1, 1, 1)
		rim.ImageColor3 = color
		rim.CurrentCamera = rim:FindFirstChildOfClass("Camera")
		for _, part in rim:GetDescendants() do
			if part:IsA("SurfaceAppearance") or part:IsA("Decal") then
				part:Destroy()
			elseif part:IsA("SpecialMesh") then
				part.TextureId = ""
			elseif part:IsA("BasePart") then
				part.Color = Color3.new(1, 1, 1)
				part.Material = Enum.Material.Neon
				if part:IsA("MeshPart") then
					part.TextureID = ""
				end
			end
		end
		rim.Parent = parent
	end
end

local function isWeapon(child: Instance): boolean
	return child:IsA("Tool") and child:GetAttribute("WeaponId") ~= nil
end

local function currentHumanoid(): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function toggle(slot: Slot?)
	local humanoid = currentHumanoid()
	if not (slot and humanoid) or player:GetAttribute("TitreFerme") ~= true then
		return
	end
	if slot.tool.Parent == player.Character then
		humanoid:UnequipTools()
	else
		humanoid:EquipTool(slot.tool)
	end
end

local function cycle(step: number)
	if #slots == 0 then
		return
	end
	local current = if step > 0 then 0 else 1
	for index, slot in slots do
		if slot.tool.Parent == player.Character then
			current = index
		end
	end
	local target = slots[(current - 1 + step) % #slots + 1]
	if target.tool.Parent ~= player.Character then
		toggle(target)
	end
end

local refresh: () -> ()

local function addSlot(tool: Tool)
	local root = new("TextButton", {
		Name = tool.Name,
		Text = "",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
	}, bar)
	local config = Weapons[tool:GetAttribute("WeaponId") :: string]
	local color = config and UiStyle.Rarity[config.rarity] or UiStyle.Rarity.Commun
	local slot: Slot = {
		tool = tool,
		root = root,
		badge = UiStyle.keyBadge(root, color),
	}
	-- Les pièces de l'arme arrivent parfois après elle : on dessine quand leur nombre ne bouge plus.
	task.spawn(function()
		local known = -1
		while root.Parent do
			local count = #tool:GetDescendants()
			if count == known and tool:FindFirstChild("Handle") then
				WeaponBarController.drawWeapon(root, tool, color, 45, 0.84)
				refresh()
				return
			end
			known = count
			task.wait(0.2)
		end
	end)
	root.Activated:Connect(function()
		toggle(slot)
	end)
	table.insert(slots, slot)
end

function refresh()
	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	for index = #slots, 1, -1 do
		local parent = slots[index].tool.Parent
		if parent == nil or (parent ~= character and parent ~= backpack) then
			slots[index].root:Destroy()
			table.remove(slots, index)
		end
	end
	for _, place in { character, backpack } do
		for _, child in (place :: Instance):GetChildren() do
			if isWeapon(child) then
				local known = false
				for _, slot in slots do
					known = known or slot.tool == child
				end
				if not known then
					addSlot(child :: Tool)
				end
			end
		end
	end
	local held: Slot? = nil
	local width = -GAP
	for index, slot in slots do
		local active = slot.tool.Parent == character
		held = if active then slot else held
		local size = if active then SIZE_ACTIVE else SIZE
		width += size + GAP
		slot.root.LayoutOrder = index
		slot.root.Size = UDim2.fromOffset(size, size)
		for _, view in slot.root:GetChildren() do
			if view:IsA("ViewportFrame") then
				view.ImageTransparency = if active then 0 elseif view.Name == "Lisere" then 0.35 else 0
			end
		end
		slot.badge.Text = tostring(index)
		local badge = slot.badge.Parent :: Frame
		badge.Visible = showKeys and index <= #KEYS
	end
	local config = held and Weapons[held.tool:GetAttribute("WeaponId") :: string]
	nameBox.Visible = showName and config ~= nil
	shade.Visible = #slots > 0
	shade.Size = if nameBox.Visible
		then UDim2.fromOffset(math.max(width, 250), SIZE_ACTIVE + 62)
		else UDim2.fromOffset(width, SIZE)
	if config then
		local color = UiStyle.Rarity[config.rarity] or UiStyle.Rarity.Commun
		nameTitle.Text = UiStyle.upper(config.displayName)
		nameRarity.Text = UiStyle.upper(config.rarity)
		nameRarity.TextColor3 = color
		nameLine.BackgroundColor3 = color
	end
end

function WeaponBarController.init()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)

	local screen = new("ScreenGui", {
		Name = "BarreArmes",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 4,
	})
	shade = new("Frame", { Name = "Fond", BackgroundTransparency = 1, Visible = false, ZIndex = 0 }, screen)
	UiStyle.fitScale(shade)
	UiStyle.softShadow(shade)
	bar = new("Frame", {
		Name = "Armes",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(600, SIZE_ACTIVE),
	}, screen)
	local list = new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, GAP),
	}, bar)
	UiStyle.fitScale(bar)

	-- Nom de l'arme en main, sa rareté dessous.
	nameBox = new("Frame", {
		Name = "NomArme",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 36, 1, -28),
		Size = UDim2.fromOffset(320, SIZE_ACTIVE + 62),
		Visible = false,
	}, screen)
	UiStyle.fitScale(nameBox)
	nameTitle = UiStyle.title(nameBox, "", {
		Size = UDim2.new(1, 0, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { gradient = UiStyle.Gradients.Enseigne, glow = UiStyle.Neon.Frame })
	nameRarity = UiStyle.text(nameBox, "", {
		FontFace = UiStyle.Fonts.Label,
		TextScaled = false,
		TextSize = 14,
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.fromOffset(2, 36),
		Size = UDim2.fromOffset(0, 16),
	})
	UiStyle.outline(nameRarity)
	nameLine = new("Frame", {
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 55),
		Size = UDim2.fromOffset(250, 2),
	}, nameBox)
	new("UIGradient", { Transparency = NumberSequence.new(0, 1) }, nameLine)

	local queued = false
	local function queue()
		if not queued then
			queued = true
			task.defer(function()
				queued = false
				refresh()
			end)
		end
	end
	local function watch(place: Instance)
		place.ChildAdded:Connect(queue)
		place.ChildRemoved:Connect(queue)
		queue()
	end
	-- Le sac est remplacé à chaque réapparition, comme le personnage.
	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then
			watch(child)
		end
	end)
	player.CharacterAdded:Connect(watch)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		watch(backpack)
	end
	if player.Character then
		watch(player.Character)
	end

	UiStyle.onInputKind(function(kind)
		-- Au toucher, le bas est pris par le joystick, la vie et les boutons : les armes vont à droite,
		-- sous « Rentrer au Nexus », pour ne pas couvrir le combat.
		local touch = kind == Enum.PreferredInput.Touch
		showKeys = kind == Enum.PreferredInput.KeyboardAndMouse
		showName = not touch -- pas la place sur un téléphone
		bar.AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(0, 1)
		bar.Position = if touch then UDim2.new(1, -16, 0, 56) else UDim2.new(0, 32, 1, -28)
		shade.AnchorPoint = bar.AnchorPoint
		shade.Position = bar.Position
		list.VerticalAlignment = if touch then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Bottom
		list.HorizontalAlignment = if touch then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left
		queue()
	end)

	for index, key in KEYS do
		InputActions.bind("Arme" .. index, { key }, function()
			toggle(slots[index])
		end)
	end
	InputActions.bind("ArmeSuivante", { Enum.KeyCode.ButtonR1 }, function()
		cycle(1)
	end)
	InputActions.bind("ArmePrecedente", { Enum.KeyCode.ButtonL1 }, function()
		cycle(-1)
	end)

	screen.Parent = player:WaitForChild("PlayerGui")
end

return WeaponBarController
