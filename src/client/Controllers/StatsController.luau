--!strict
--[[
	StatsController

	Écran de répartition des points de stats et bouton de remise à zéro (T3.6).

	Ouverture : touche C (Select à la manette) ou le bouton « STATS » en bas à gauche, qui
	montre les points libres. Fermeture : C, Échap, B ou la croix.
	Les chiffres viennent des attributs du joueur posés par le serveur (ProgressionService) :
	`Level`, `Points`, `Stat_<Id>`. Le client ne fait que demander (AllocateStat, ResetStats) ;
	le serveur vérifie tout.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Progression = require(ReplicatedStorage.Shared.Data.Progression)
local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local StatsController = {}

local Colors = UiStyle.Colors
local new = UiStyle.new
local player = Players.LocalPlayer

local OPEN_KEYS = { Enum.KeyCode.C, Enum.KeyCode.ButtonSelect }
local CLOSE_KEYS = { Enum.KeyCode.Escape, Enum.KeyCode.ButtonB }
local PANEL_SIZE = Vector2.new(760, 600)
-- Un peu au-dessus du centre : le bas de l'écran garde la barre d'objets de Roblox
-- (au-dessus de toute interface, elle prendrait les clics du bas du panneau).
local PANEL_HOME = UDim2.new(0.5, 0, 0.5, -40)
local HOTBAR_MARGIN = 170 -- hauteur réservée en haut et en bas de l'écran (barre d'objets comprise)
local ROW_HEIGHT = 74

local allocateStat: RemoteEvent
local resetStats: RemoteEvent

local screen: ScreenGui
local panel: CanvasGroup
local hudButton: TextButton
local hudBadge: TextLabel
local isOpen = false

-- Mises à jour de l'affichage, appelées à chaque changement d'attribut.
local refreshers: { () -> () } = {}

local function getNumber(name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

-- Nombre à la française : 1,5 ; 12.
local function formatNumber(value: number): string
	if value % 1 == 0 then
		return tostring(value)
	end
	return (("%.1f"):format(value):gsub("%.", ","))
end

-- Effet en clair d'une stat pour ses points actuels.
local function effectText(info: Progression.StatInfo, points: number): string
	if info.perPoint == 0 then
		return info.effect
	end
	local text = info.effect:format(formatNumber(Progression.statEffect(info.id, points)))
	if info.cap then
		text ..= (" (max %s %%)"):format(formatNumber(info.cap))
	end
	return text
end

local function refresh()
	for _, update in refreshers do
		update()
	end
end

----------------------------------------------------------------------
-- Ouverture et fermeture
----------------------------------------------------------------------

local function setOpen(open: boolean)
	if open == isOpen then
		return
	end
	-- Pas pendant l'écran titre.
	if open and player:GetAttribute("TitreFerme") ~= true then
		return
	end
	isOpen = open
	if open then
		refresh()
		panel.Position = PANEL_HOME
		panel.Visible = true
		UiStyle.slideIn(panel, Vector2.new(0, 30))
	else
		UiStyle.slideOut(panel, Vector2.new(0, 30), nil, function()
			if not isOpen then
				panel.Visible = false
				panel.Position = PANEL_HOME
			end
		end)
	end
end

function StatsController.isOpen(): boolean
	return isOpen
end

function StatsController.toggle()
	setOpen(not isOpen)
end

----------------------------------------------------------------------
-- Construction
----------------------------------------------------------------------

-- Petit bouton à coins coupés (les +1 / +5 : plus petits que UiStyle.button, en ligne).
local function smallButton(parent: Instance, text: string, props: { [string]: any }, onActivate: () -> ())
	local button = new("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(76, 52),
		ZIndex = 5,
	})
	for key, value in props do
		(button :: any)[key] = value
	end
	local fill = UiStyle.cutFill(button, Colors.Blue, 10, 0.55)
	local border = UiStyle.cutBorder(button, Colors.Cyan, 10, 2)
	local label = UiStyle.text(button, text, {
		FontFace = UiStyle.Fonts.BodyBold,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -16, 0.55, 0),
		ZIndex = 6,
	})
	button.SelectionImageObject = new("Frame", { BackgroundTransparency = 1 })
	button.Parent = parent

	local enabled = true
	local hovered = false
	local function paint()
		UiStyle.setFill(fill, nil, if not enabled then 0.9 elseif hovered then 0.15 else 0.55)
		UiStyle.setBorderColor(border, if not enabled then Colors.Metal elseif hovered then Colors.Text else Colors.Cyan)
		label.TextTransparency = if enabled then 0 else 0.6
	end
	local function hover(on: boolean)
		hovered = on
		paint()
	end
	button.MouseEnter:Connect(function()
		hover(true)
	end)
	button.MouseLeave:Connect(function()
		hover(false)
	end)
	button.SelectionGained:Connect(function()
		hover(true)
	end)
	button.SelectionLost:Connect(function()
		hover(false)
	end)
	button.Activated:Connect(function()
		if enabled then
			onActivate()
		end
	end)
	return function(value: boolean)
		enabled = value
		button.Active = value
		paint()
	end
end

-- Une ligne : nom de la stat, points, effet en clair, boutons +1 et +5.
local function buildRow(parent: Instance, info: Progression.StatInfo, index: number)
	local row = new("Frame", {
		Name = info.id,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, (index - 1) * ROW_HEIGHT),
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT - 8),
		ZIndex = 4,
	}, parent)
	local active = info.perPoint > 0
	UiStyle.cutFill(row, if active then Colors.Night else Colors.Void, 10, 0.35)
	UiStyle.cutBorder(row, if active then Colors.Metal else Colors.Metal, 10, 1)
	-- Repère à gauche : cyan pour les stats actives, violet (faille) pour celles à venir.
	UiStyle.diamond(row, 10, if active then Colors.Cyan else Colors.Violet, {
		Position = UDim2.new(0, 22, 0.5, 0),
	})

	UiStyle.text(row, UiStyle.upper(info.displayName), {
		FontFace = UiStyle.Fonts.BodyBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.new(0, 40, 0, 8),
		Size = UDim2.new(0, 200, 0, 26),
		ZIndex = 5,
	})
	local effect = UiStyle.text(row, "", {
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if active then Colors.Cyan else Colors.Muted,
		Position = UDim2.new(0, 40, 0, 36),
		Size = UDim2.new(0, 340, 0, 20),
		ZIndex = 5,
	})
	local value = UiStyle.text(row, "0", {
		Name = "Valeur",
		FontFace = UiStyle.Fonts.BodyBold,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -196, 0.5, 0),
		Size = UDim2.fromOffset(90, 40),
		ZIndex = 5,
	})

	local setPlusOne = smallButton(row, "+1", {
		Name = "Plus1",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -96, 0.5, 0),
	}, function()
		allocateStat:FireServer(info.id, 1)
	end)
	local setPlusFive = smallButton(row, "+5", {
		Name = "Plus5",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
	}, function()
		allocateStat:FireServer(info.id, 5)
	end)

	table.insert(refreshers, function()
		local points = getNumber("Stat_" .. info.id)
		local free = getNumber("Points")
		value.Text = tostring(points)
		value.TextColor3 = if points > 0 then Colors.Text else Colors.Muted
		effect.Text = effectText(info, points)
		setPlusOne(free >= 1)
		setPlusFive(free >= 5)
	end)
end

-- Croix de fermeture (deux traits).
local function buildClose(parent: Instance)
	local button = new("TextButton", {
		Name = "Fermer",
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(44, 44),
		ZIndex = 6,
	}, parent)
	local fill = UiStyle.cutFill(button, Colors.Danger, 8, 0.85)
	local border = UiStyle.cutBorder(button, Colors.MetalLight, 8, 1.5)
	for _, angle in { 45, -45 } do
		new("Frame", {
			BackgroundColor3 = Colors.Text,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(20, 2),
			Rotation = angle,
			ZIndex = 7,
		}, button)
	end
	button.MouseEnter:Connect(function()
		UiStyle.setFill(fill, nil, 0.4)
		UiStyle.setBorderColor(border, Colors.Danger)
	end)
	button.MouseLeave:Connect(function()
		UiStyle.setFill(fill, nil, 0.85)
		UiStyle.setBorderColor(border, Colors.MetalLight)
	end)
	button.Activated:Connect(function()
		setOpen(false)
	end)
end

-- Bas de l'écran : « Remettre à zéro », puis confirmation (Oui / Non).
local function buildReset(parent: Instance)
	local footer = new("Frame", {
		Name = "Remise",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -20),
		Size = UDim2.new(1, -48, 0, 72),
		ZIndex = 4,
	}, parent)

	local ask = UiStyle.button(footer, "Remettre à zéro", function() end, {
		Name = "Remettre",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(380, 66),
	})

	local confirm = new("Frame", {
		Name = "Confirmer",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 4,
	}, footer)
	UiStyle.text(confirm, "Rendre tous les points ?", {
		FontFace = UiStyle.Fonts.BodyBold,
		TextColor3 = Colors.Pink,
		TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.new(0.42, 0, 0, 30),
		ZIndex = 5,
	})
	local function showConfirm(on: boolean)
		ask.root.Visible = not on
		confirm.Visible = on
	end
	UiStyle.button(confirm, "Oui", function()
		resetStats:FireServer()
		showConfirm(false)
	end, {
		Name = "Oui",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -170, 0.5, 0),
		Size = UDim2.fromOffset(150, 66),
	})
	UiStyle.button(confirm, "Non", function()
		showConfirm(false)
	end, {
		Name = "Non",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(150, 66),
	})
	ask.root.Activated:Connect(function()
		showConfirm(true)
	end)

	table.insert(refreshers, function()
		local spent = 0
		for _, info in Progression.STATS do
			spent += getNumber("Stat_" .. info.id)
		end
		ask.setEnabled(spent > 0)
		if spent == 0 then
			showConfirm(false)
		end
	end)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		showConfirm(false)
	end)
end

local function buildPanel()
	local root, content = UiStyle.panel(screen, {
		name = "Stats",
		size = UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y),
		position = PANEL_HOME,
		anchor = Vector2.new(0.5, 0.5),
		cut = 22,
		transparency = UiStyle.PANEL_TRANSPARENCY,
	})
	panel = root
	panel.Visible = false
	-- Plus petit sur les petits écrans (téléphone), sans descendre sur la barre d'objets.
	local scale = new("UIScale", {}, panel)
	local camera = workspace.CurrentCamera
	local function fit()
		local viewport = camera.ViewportSize
		scale.Scale = math.min(1, (viewport.Y - HOTBAR_MARGIN) / PANEL_SIZE.Y, (viewport.X - 40) / PANEL_SIZE.X)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()

	UiStyle.scanlines(content)

	-- En-tête : titre néon, niveau, points libres.
	local title = UiStyle.title(content, "Stats", {
		Position = UDim2.fromOffset(28, 18),
		Size = UDim2.fromOffset(260, 56),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	UiStyle.glitch(title)
	local level = UiStyle.text(content, "", {
		Name = "Niveau",
		FontFace = UiStyle.Fonts.BodyBold,
		TextColor3 = Colors.Cyan,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(30, 80),
		Size = UDim2.fromOffset(200, 26),
	})
	local free = UiStyle.text(content, "", {
		Name = "PointsLibres",
		FontFace = UiStyle.Fonts.BodyBold,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -76, 0, 80),
		Size = UDim2.fromOffset(320, 26),
	})
	-- Fissure de la faille sous l'en-tête.
	new("Frame", {
		BackgroundColor3 = Colors.Violet,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(28, 116),
		Size = UDim2.new(1, -56, 0, 2),
		ZIndex = 4,
	}, content)
	buildClose(content)

	table.insert(refreshers, function()
		level.Text = ("NIVEAU %d"):format(math.max(getNumber("Level"), 1))
		local points = getNumber("Points")
		free.Text = ("POINTS LIBRES : %d"):format(points)
		free.TextColor3 = if points > 0 then Colors.Pink else Colors.Muted
	end)

	local rows = new("Frame", {
		Name = "Lignes",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(24, 132),
		Size = UDim2.new(1, -48, 0, ROW_HEIGHT * #Progression.STATS),
		ZIndex = 4,
	}, content)
	for index, info in Progression.STATS do
		buildRow(rows, info, index)
	end

	buildReset(content)
end

-- Bouton du HUD (bas à gauche) : ouvre l'écran, pastille rose avec les points libres.
local function buildHudButton()
	hudButton = new("TextButton", {
		Name = "BoutonStats",
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -20),
		Size = UDim2.fromOffset(132, 52),
		Visible = false,
		ZIndex = 4,
	}, screen)
	local fill = UiStyle.cutFill(hudButton, Colors.Void, 10, 0.25)
	local border = UiStyle.cutBorder(hudButton, Colors.Cyan, 10, 2)
	UiStyle.text(hudButton, "STATS", {
		FontFace = UiStyle.Fonts.BodyBold,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.new(0, 72, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
	})
	UiStyle.text(hudButton, "[C]", {
		FontFace = UiStyle.Fonts.BodyBold,
		TextColor3 = Colors.Muted,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.new(0, 34, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})
	-- Pastille : nombre de points à dépenser (cachée à 0).
	local badge = new("Frame", {
		Name = "Pastille",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -2, 0, 2),
		Size = UDim2.fromOffset(30, 26),
		ZIndex = 6,
	}, hudButton)
	UiStyle.cutFill(badge, Colors.Pink, 6, 0)
	hudBadge = UiStyle.text(badge, "0", {
		FontFace = UiStyle.Fonts.BodyBold,
		TextColor3 = Colors.Void,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -6, 0, 18),
		ZIndex = 7,
	})
	hudButton.MouseEnter:Connect(function()
		UiStyle.setFill(fill, Colors.Blue, 0.3)
		UiStyle.setBorderColor(border, Colors.Text)
	end)
	hudButton.MouseLeave:Connect(function()
		UiStyle.setFill(fill, Colors.Void, 0.25)
		UiStyle.setBorderColor(border, Colors.Cyan)
	end)
	hudButton.Activated:Connect(StatsController.toggle)

	table.insert(refreshers, function()
		local points = getNumber("Points")
		badge.Visible = points > 0
		hudBadge.Text = tostring(points)
	end)
end

----------------------------------------------------------------------

function StatsController.init()
	allocateStat = Remotes.get("AllocateStat")
	resetStats = Remotes.get("ResetStats")

	screen = new("ScreenGui", {
		Name = "EcranStats",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	buildPanel()
	buildHudButton()

	-- Le bouton du HUD apparaît une fois l'écran titre fermé.
	local function updateTitle()
		hudButton.Visible = player:GetAttribute("TitreFerme") == true
		if not hudButton.Visible then
			setOpen(false)
		end
	end
	player:GetAttributeChangedSignal("TitreFerme"):Connect(updateTitle)
	updateTitle()

	player.AttributeChanged:Connect(function(name)
		if name == "Level" or name == "Points" or name:sub(1, 5) == "Stat_" then
			refresh()
		end
	end)
	refresh()

	UserInputService.InputBegan:Connect(function(input, processed)
		-- Avant `processed` : B sert aussi à l'esquive et Échap au menu de Roblox, qui les marquent
		-- comme déjà traités. L'écran ouvert doit se fermer quand même.
		if isOpen and table.find(CLOSE_KEYS, input.KeyCode) then
			setOpen(false)
		elseif not processed and table.find(OPEN_KEYS, input.KeyCode) then
			StatsController.toggle()
		end
	end)
end

return StatsController
