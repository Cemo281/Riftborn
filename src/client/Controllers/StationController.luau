--!strict
--[[
	StationController

	Stands du Nexus (docs/NEXUS.md § 7.5), pour l'instant des coquilles.

	Sur le `Comptoir` de chaque stand (`Workspace.Nexus.Jeu.Stations.<id>`), une invite
	(ProximityPrompt créé côté client, touche F : E est réservée au pouvoir) ouvre la fenêtre
	du stand : en-tête avec le nom et une icône, onglets à gauche, contenu « Bientôt
	disponible » sur fond de grille. Fermeture : bouton X, Échap ou B, ou en s'éloignant.
	Une seule fenêtre ouverte à la fois.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local StationController = {}

local Colors = UiStyle.Colors
local new = UiStyle.new
local player = Players.LocalPlayer

local PROMPT_DISTANCE = 10
local CLOSE_DISTANCE = 16 -- au-delà, la fenêtre se ferme
local GRID_STEP = 32

type StationInfo = { title: string, tabs: { string }, icon: string }

local STATIONS: { [string]: StationInfo } = {
	Boutique = { title = "Boutique", tabs = { "Acheter" }, icon = "losange" },
	Forge = { title = "Forge", tabs = { "Fabriquer", "Améliorer" }, icon = "hexagone" },
	Dechetterie = { title = "Déchetterie", tabs = { "Vendre" }, icon = "carres" },
}

local screen: ScreenGui
local openWindow: { close: (instant: boolean?) -> (), station: string, counter: BasePart }? = nil

-- Petite icône dessinée (pas d'image à charger).
local function drawIcon(parent: Instance, kind: string)
	local holder = new("Frame", {
		Name = "Icone",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(30, 30),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 22, 0.5, 0),
		ZIndex = 4,
	}, parent)
	if kind == "hexagone" then
		UiStyle.hexagon(holder, UDim2.fromScale(1, 1), Colors.Cyan, 2)
		UiStyle.diamond(holder, 8, Colors.Blue, { Position = UDim2.fromScale(0.5, 0.5) })
	elseif kind == "carres" then
		for i, offset in { -5, 5 } do
			local square = new("Frame", {
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, offset, 0.5, -offset),
				Size = UDim2.fromOffset(16, 16),
				Rotation = if i == 1 then 0 else 15,
				ZIndex = 4,
			}, holder)
			new("UIStroke", { Color = if i == 1 then Colors.Cyan else Colors.Violet, Thickness = 2 }, square)
		end
	else
		local d = UiStyle.diamond(holder, 20, Colors.Void, { Position = UDim2.fromScale(0.5, 0.5) })
		new("UIStroke", { Color = Colors.Cyan, Thickness = 2 }, d)
		UiStyle.diamond(holder, 7, Colors.Blue, { Position = UDim2.fromScale(0.5, 0.5) })
	end
end

-- Croix de fermeture dessinée en deux traits.
local function closeButton(parent: Instance, onClose: () -> ()): TextButton
	local button = new("TextButton", {
		Name = "Fermer",
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(44, 44),
		ZIndex = 5,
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
			ZIndex = 6,
		}, button)
	end
	button.SelectionImageObject = new("Frame", { BackgroundTransparency = 1 })
	local function hover(on: boolean)
		UiStyle.setFill(fill, nil, if on then 0.4 else 0.85)
		UiStyle.setBorderColor(border, if on then Colors.Danger else Colors.MetalLight)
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
	button.Activated:Connect(onClose)
	return button
end

-- Fond de grille holographique (lignes fines).
local function drawGrid(parent: Instance)
	local grid = new("Frame", {
		Name = "Grille",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		ZIndex = 3,
	}, parent)
	for i = 1, 28 do
		new("Frame", {
			BackgroundColor3 = Colors.Blue,
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(i * GRID_STEP, 0),
			Size = UDim2.new(0, 1, 1, 0),
			ZIndex = 3,
		}, grid)
	end
	for i = 1, 18 do
		new("Frame", {
			BackgroundColor3 = Colors.Blue,
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, i * GRID_STEP),
			Size = UDim2.new(1, 0, 0, 1),
			ZIndex = 3,
		}, grid)
	end
	-- Lueur violette au centre de la grille.
	local glow = new("Frame", {
		BackgroundColor3 = Colors.Violet,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
	}, grid)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.86),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, glow)
end

local function openStation(id: string, counter: BasePart, prompt: ProximityPrompt)
	if openWindow then
		openWindow.close(true)
	end
	local info = STATIONS[id] or { title = id, tabs = { "Bientôt" }, icon = "losange" }

	-- Fenêtre centrale : 720 x 460 au plus, plus petite sur un petit écran.
	local window, content = UiStyle.panel(screen, {
		name = "Fenetre_" .. id,
		size = UDim2.fromScale(0.92, 0.84),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		cut = 22,
		transparency = 0.08,
	})
	new("UISizeConstraint", { MaxSize = Vector2.new(720, 460) }, window)

	-- En-tête.
	local header = new("Frame", {
		Name = "EnTete",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 64),
		ZIndex = 4,
	}, content)
	drawIcon(header, info.icon)
	local title = UiStyle.title(header, info.title, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 66, 0.5, 0),
		Size = UDim2.new(1, -150, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	UiStyle.glitch(title, 4, 8)
	local rule = new("Frame", {
		BackgroundColor3 = Colors.Cyan,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 22, 1, -1),
		Size = UDim2.new(1, -44, 0, 1),
		ZIndex = 4,
	}, header)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, rule)

	local closing = false
	local connections: { RBXScriptConnection } = {}
	local function close(instant: boolean?)
		if closing then
			return
		end
		closing = true
		for _, connection in connections do
			connection:Disconnect()
		end
		if openWindow and openWindow.station == id then
			openWindow = nil
		end
		prompt.Enabled = true
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(window) then
			GuiService.SelectedObject = nil
		end
		if instant then
			window:Destroy()
		else
			UiStyle.slideOut(window, Vector2.new(0, 20), 0.2, function()
				window:Destroy()
			end)
		end
	end
	local xButton = closeButton(header, function()
		close(false)
	end)

	-- Onglets à gauche.
	local tabColumn = new("Frame", {
		Name = "Onglets",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 18, 0, 80),
		Size = UDim2.new(0, 180, 1, -100),
		ZIndex = 4,
	}, content)
	new("UIListLayout", {
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabColumn)

	-- Contenu : grille et message.
	local body = new("Frame", {
		Name = "Contenu",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 214, 0, 80),
		Size = UDim2.new(1, -232, 1, -98),
		ZIndex = 3,
	}, content)
	local bodyBorder = UiStyle.cutBorder(body, Colors.Blue, 12, 1)
	bodyBorder.ZIndex = 3
	drawGrid(body)
	local soon = UiStyle.title(body, "Bientôt disponible", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.new(0.86, 0, 0, 30),
		TextColor3 = Colors.Text,
	})
	new("UIStroke", { Color = Colors.Violet, Thickness = 2, Transparency = 0.35 }, soon)
	UiStyle.glitch(soon, 2, 4)
	local tabLabel = UiStyle.text(body, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.58),
		Size = UDim2.new(0.86, 0, 0, 20),
		TextColor3 = Colors.Muted,
	})
	UiStyle.scanlines(body, 0, 3.5)

	type Tab = { button: TextButton, fill: Frame, border: Frame, label: TextLabel }
	local tabs: { Tab } = {}
	local function select(index: number)
		for i, tab in tabs do
			local on = i == index
			UiStyle.setFill(tab.fill, nil, if on then 0.35 else 0.85)
			UiStyle.setBorderColor(tab.border, if on then Colors.Cyan else Colors.Metal)
			tab.label.TextColor3 = if on then Colors.Text else Colors.Muted
		end
		tabLabel.Text = ("%s : ce stand ouvrira bientôt."):format(info.tabs[index])
	end
	for i, name in info.tabs do
		local button = new("TextButton", {
			Name = "Onglet_" .. name,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 52),
			ZIndex = 4,
		}, tabColumn)
		button.SelectionImageObject = new("Frame", { BackgroundTransparency = 1 })
		local fill = UiStyle.cutFill(button, Colors.Blue, 10, 0.85)
		local border = UiStyle.cutBorder(button, Colors.Metal, 10, 1.5)
		local label = UiStyle.text(button, UiStyle.upper(name), {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 18, 0.5, 0),
			Size = UDim2.new(1, -30, 0, 20),
			FontFace = UiStyle.Fonts.BodyBold,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 5,
		})
		button.Activated:Connect(function()
			select(i)
		end)
		button.SelectionGained:Connect(function()
			select(i)
		end)
		tabs[i] = { button = button, fill = fill, border = border, label = label }
	end
	select(1)

	-- Fermetures : Échap ou B, ou trop loin du comptoir.
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
				close(false)
			end
		end)
	)
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if
				not counter.Parent
				or not (root and root:IsA("BasePart"))
				or (root.Position - counter.Position).Magnitude > CLOSE_DISTANCE
			then
				close(false)
			end
		end)
	)

	prompt.Enabled = false
	openWindow = { close = close, station = id, counter = counter }
	UiStyle.slideIn(window, Vector2.new(0, 24), 0.25)
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = tabs[1] and tabs[1].button or xButton
	end
end

-- Pose l'invite sur un comptoir (et la repose s'il revient avec le streaming).
local function setupCounter(id: string, counter: Instance)
	if not counter:IsA("BasePart") or counter:FindFirstChild("InviteStand") then
		return
	end
	local info = STATIONS[id]
	local prompt = new("ProximityPrompt", {
		Name = "InviteStand",
		ActionText = "Ouvrir",
		ObjectText = if info then info.title else id,
		KeyboardKeyCode = Enum.KeyCode.F,
		GamepadKeyCode = Enum.KeyCode.ButtonX,
		HoldDuration = 0,
		MaxActivationDistance = PROMPT_DISTANCE,
		RequiresLineOfSight = false,
		Style = Enum.ProximityPromptStyle.Default,
	}, counter)
	prompt.Triggered:Connect(function()
		openStation(id, counter, prompt)
	end)
end

local function watchStation(station: Instance)
	local function onDescendant(descendant: Instance)
		if descendant.Name == "Comptoir" then
			setupCounter(station.Name, descendant)
		end
	end
	station.DescendantAdded:Connect(onDescendant)
	for _, descendant in station:GetDescendants() do
		onDescendant(descendant)
	end
end

function StationController.init()
	screen = new("ScreenGui", {
		Name = "Stands",
		ResetOnSpawn = false,
		DisplayOrder = 10,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))

	local onChild = UiStyle.onChild
	onChild(workspace, "Nexus", function(nexus)
		onChild(nexus, "Jeu", function(jeu)
			onChild(jeu, "Stations", function(stations)
				stations.ChildAdded:Connect(watchStation)
				for _, station in stations:GetChildren() do
					watchStation(station)
				end
			end)
		end)
	end)
end

return StationController
