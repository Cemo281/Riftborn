--!strict
--[[
	TabsController

	Onglets du joueur, toujours visibles à gauche de l'écran : Inventaire et Stats, Missions et Codex,
	puis Boutique. Réglages est en haut à droite. Pas de cadre : icône, kanji, nom. Un clic ouvre l'écran, un deuxième le ferme ; l'onglet de l'écran ouvert est en ambre.
	Au toucher, le bloc remonte en haut de l'écran (le joystick prend le bas).
	Un onglet sans écran est éteint et répond « Bientôt » : lui donner un `toggle` suffit à l'allumer.
]]

local Players = game:GetService("Players")

local StatsController = require(script.Parent:WaitForChild("StatsController"))
local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local TabsController = {}

local Neon = UiStyle.Neon
local new = UiStyle.new
local player = Players.LocalPlayer

type Entry = { name: string, kanji: string, picto: string, key: Enum.KeyCode?, toggle: (() -> ())? }
local ENTRIES: { Entry } = {
	{ name = "Inventaire", kanji = UiStyle.Kanji.Inventaire, picto = "katana" },
	{ name = "Stats", kanji = UiStyle.Kanji.Stats, picto = "force", key = Enum.KeyCode.C, toggle = StatsController.toggle },
	{ name = "Missions", kanji = UiStyle.Kanji.Missions, picto = "contrat" },
	{ name = "Codex", kanji = UiStyle.Kanji.Codex, picto = "echo" },
	{ name = "Boutique", kanji = UiStyle.Kanji.Boutique, picto = "cristal" },
}
local TAB = Vector2.new(104, 82)
local GAP = 10
local BLOCK = Vector2.new(2 * TAB.X + GAP, 3 * TAB.Y + 2 * GAP)

local keyLabels: { [TextLabel]: Enum.KeyCode } = {}

-- Pastille jaune des points de stats à répartir.
local function pointsBadge(parent: Instance)
	local badge = new("Frame", {
		Name = "Points",
		BackgroundColor3 = Neon.Gold,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(30, 30),
		ZIndex = 8,
	}, parent)
	UiStyle.corner(badge, 15)
	local label = UiStyle.text(badge, "", {
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = Neon.Night,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -6, 0, 16),
		ZIndex = 9,
	})
	local function refresh()
		local points = player:GetAttribute("Points")
		local count = if typeof(points) == "number" then points else 0
		badge.Visible = count > 0
		label.Text = tostring(count)
	end
	player:GetAttributeChangedSignal("Points"):Connect(refresh)
	refresh()
end

-- Onglet sans écran : « Bientôt » s'affiche un instant à chaque clic.
local function soon(root: TextButton, show: (on: boolean) -> ())
	local token = 0
	root.Activated:Connect(function()
		token += 1
		local mine = token
		show(true)
		task.delay(1.2, function()
			if mine == token then
				show(false)
			end
		end)
	end)
end

local function buildTab(parent: Instance, entry: Entry, index: number)
	local toggle = entry.toggle
	local color = if toggle then Neon.FrameLight else Neon.Soft
	-- Deux par ligne ; le dernier, seul sur la sienne, est centré.
	local x = if index == #ENTRIES and index % 2 == 1 then (BLOCK.X - TAB.X) / 2 else (index - 1) % 2 * (TAB.X + GAP)
	local root = new("TextButton", {
		Name = entry.name,
		Text = "",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = toggle ~= nil,
		Position = UDim2.fromOffset(x, (index - 1) // 2 * (TAB.Y + GAP)),
		Size = UDim2.fromOffset(TAB.X, TAB.Y),
	}, parent)
	local picto = UiStyle.barePicto(root, entry.picto, color, 66, UDim2.fromOffset(37, 31));
	(picto:FindFirstChild("Coeur") :: ImageLabel).Visible = toggle ~= nil
	local long = utf8.len(entry.kanji) :: number > 2
	local kanji = UiStyle.kanji(root, entry.kanji, if long then 16 else 22, color, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 5),
		Size = UDim2.fromOffset(28, 52),
	})
	local label = UiStyle.text(root, entry.name, {
		Name = "Nom",
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = if toggle then Color3.new(1, 1, 1) else Neon.Soft,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -5),
		Size = UDim2.new(1, 0, 0, 17),
	})
	UiStyle.outline(kanji)
	UiStyle.outline(label)

	if not toggle then
		soon(root, function(on)
			label.Text = if on then "Bientôt" else entry.name
		end)
		return
	end

	if entry.key then
		local key = UiStyle.keyBadge(root, Neon.FrameLight)
		keyLabels[key] = entry.key;
		(key.Parent :: Frame).Position = UDim2.new(1, -12, 1, -14) -- contre le nom
	end
	if entry.name == "Stats" then
		pointsBadge(root)
	end
	-- Ambre : écran ouvert. Blanc : survol.
	local hovered = false
	local function paint()
		local on = player:GetAttribute("EcranOuvert") == entry.name
		local tint = if on then Neon.Action elseif hovered then Color3.new(1, 1, 1) else color
		picto.ImageColor3 = tint
		kanji.TextColor3 = tint
		label.TextColor3 = if on then Neon.Action else Color3.new(1, 1, 1)
	end
	local function hover(on: boolean)
		return function()
			hovered = on
			paint()
		end
	end
	root.SelectionImageObject = new("Frame", { BackgroundTransparency = 1 })
	root.MouseEnter:Connect(hover(true))
	root.MouseLeave:Connect(hover(false))
	root.SelectionGained:Connect(hover(true))
	root.SelectionLost:Connect(hover(false))
	root.Activated:Connect(function()
		toggle()
	end)
	player:GetAttributeChangedSignal("EcranOuvert"):Connect(paint)
	paint()
end

-- Réglages : en haut à droite, à la hauteur de la barre de Roblox. « Rentrer au Nexus »
-- (HudController) vient juste dessous.
local function buildSettings(): TextButton
	local screen = new("ScreenGui", {
		Name = "Reglages",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 6,
	})
	local root = new("TextButton", {
		Name = "Réglages",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 4),
		BackgroundTransparency = 1,
	}, screen)
	UiStyle.fitScale(root)
	local picto = UiStyle.barePicto(root, "engrenage", Neon.FrameLight, 72, UDim2.fromScale(0.5, 0.5))
	local label = UiStyle.text(root, "Bientôt", {
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = Neon.Soft,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.84, 0, 0, 16),
		Visible = false,
	})
	UiStyle.outline(label)
	local shadow = root:FindFirstChild("Ombre") :: ImageLabel
	soon(root, function(on)
		picto.Visible = not on
		shadow.Visible = not on
		label.Visible = on
	end)
	screen.Parent = player:WaitForChild("PlayerGui")
	return root
end

function TabsController.init()
	local screen = new("ScreenGui", {
		Name = "Onglets",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 4,
	})
	local block = new("Frame", {
		Name = "Bloc",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(BLOCK.X, BLOCK.Y),
	}, screen)
	UiStyle.fitScale(block)
	local content = new("Frame", { Name = "Onglets", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, block)
	local zoom = new("UIScale", {}, content)
	UiStyle.softShadow(content)
	for index, entry in ENTRIES do
		buildTab(content, entry, index)
	end

	local settings = buildSettings()

	UiStyle.onInputKind(function(kind)
		local touch = kind == Enum.PreferredInput.Touch
		block.AnchorPoint = Vector2.new(0, if touch then 0 else 0.5)
		block.Position = if touch then UDim2.fromOffset(8, 4) else UDim2.new(0, 24, 0.5, -50) -- la barre d'armes est dessous
		zoom.Scale = if touch then 1.1 else 1 -- les noms restent lisibles sur un petit écran
		settings.Size = if touch then UDim2.fromOffset(96, 96) else UDim2.fromOffset(72, 72)
		for label, key in keyLabels do
			label.Text = UiStyle.keyName(key);
			(label.Parent :: Frame).Visible = kind == Enum.PreferredInput.KeyboardAndMouse
		end
	end)
	screen.Parent = player:WaitForChild("PlayerGui")
end

return TabsController
