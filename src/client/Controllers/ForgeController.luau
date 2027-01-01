--!strict
--[[
	ForgeController

	Écran de la forge, style « Enseignes » sans panneau : à gauche les armes en cases, au centre celle
	qu'on a choisie, en grand, ses dix niveaux dessous. Deux onglets : « Améliorer » montre
	l'inventaire du joueur, « Fabriquer » les armes qu'il n'a pas encore.

	Ouvert par StationController depuis le comptoir. Fermeture : F, Échap, B, « Fermer », ou en
	s'éloignant.
	Pour l'instant une vitrine : pas encore de matériaux, de recettes ni de service côté serveur
	(jalon M4). Aucun coût n'est affiché et le bouton dit « Bientôt ».
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UiStyle = require(script.Parent:WaitForChild("UiStyle"))
local ScreenKit = require(script.Parent:WaitForChild("ScreenKit"))
local WeaponBarController = require(script.Parent:WaitForChild("WeaponBarController"))
local Fists = require(ReplicatedStorage.Shared.Data.Fists)
local Rarities = require(ReplicatedStorage.Shared.Data.Rarities)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local ForgeController = {}

local Neon = UiStyle.Neon
local new = UiStyle.new
local line = ScreenKit.line
local player = Players.LocalPlayer
local WHITE = Color3.new(1, 1, 1)

local OPEN_KEY = Enum.KeyCode.F -- la touche de l'invite du comptoir
local CLOSE_KEYS = { Enum.KeyCode.Escape, Enum.KeyCode.ButtonB }
local LEVELS = 10
local HOME = UDim2.fromScale(0.5, 0.5)

-- Onglets : amélioration (renforcer), fabrication.
type Mode = "Ameliorer" | "Fabriquer"
-- `list` : titre des cases, objets que l'on possède ou plans.
local TABS: { { mode: Mode, text: string, kanji: string, list: string, listKanji: string } } = {
	{ mode = "Ameliorer", text = "Améliorer", kanji = "強化", list = "Inventaire", listKanji = UiStyle.Kanji.Inventaire },
	{ mode = "Fabriquer", text = "Fabriquer", kanji = "製作", list = "Plans", listKanji = "設計図" },
}
local MATERIALS = {
	{ picto = "fer", name = "Fer de faille", color = ScreenKit.TEXT },
	{ picto = "cristal", name = "Cristal", color = Neon.Combat },
	{ picto = "or", name = "Or", color = Neon.Gold },
}
-- Dessin d'une arme que le joueur n'a pas : son modèle n'existe que sur le serveur.
local PICTOS: { [string]: string } = { Epee = "epee", Katana = "katana", Lance = "lance" }

-- Places en pixels dans `size`, mis à l'échelle de l'écran. Au toucher : plus serré, donc plus gros.
type Layout = {
	size: Vector2,
	title: Vector2,
	tabs: { Vector2 },
	blade: Vector2, -- centre de l'arme
	bladeSize: Vector2,
	list: Vector2, -- cases des armes, sur deux colonnes
	listSize: Vector2, -- au-delà, on fait défiler
	cell: number,
	levels: Vector2,
	levelsSize: Vector2,
	name: Vector2,
	damage: Vector2,
	materials: { Vector2 },
	button: Vector2,
	buttonSize: Vector2,
	footer: number,
}
local DESKTOP: Layout = {
	size = Vector2.new(1100, 600),
	title = Vector2.new(10, 4),
	tabs = { Vector2.new(298, 14), Vector2.new(498, 14) },
	list = Vector2.new(6, 84),
	listSize = Vector2.new(212, 326),
	cell = 92,
	blade = Vector2.new(672, 222),
	bladeSize = Vector2.new(840, 220),
	levels = Vector2.new(320, 352),
	levelsSize = Vector2.new(700, 16),
	name = Vector2.new(10, 428),
	damage = Vector2.new(296, 428),
	materials = { Vector2.new(420, 428), Vector2.new(586, 428), Vector2.new(716, 428) },
	button = Vector2.new(864, 426),
	buttonSize = Vector2.new(236, 60),
	footer = 552,
}
local TOUCH: Layout = {
	size = Vector2.new(800, 450),
	title = Vector2.new(8, 60), -- sous les boutons de Roblox
	tabs = { Vector2.new(290, 8), Vector2.new(480, 8) },
	list = Vector2.new(4, 106),
	listSize = Vector2.new(164, 190),
	cell = 68,
	blade = Vector2.new(486, 160),
	bladeSize = Vector2.new(600, 156),
	levels = Vector2.new(240, 258),
	levelsSize = Vector2.new(480, 14),
	name = Vector2.new(8, 302),
	damage = Vector2.new(330, 302),
	materials = { Vector2.new(8, 382), Vector2.new(190, 382), Vector2.new(330, 382) },
	button = Vector2.new(580, 300),
	buttonSize = Vector2.new(212, 58),
	footer = 392,
}

type Entry = { id: string, tool: Tool? }

-- Armes de l'onglet : celles du joueur, ou les autres ; de la plus commune à la plus rare.
local function listWeapons(mode: Mode): { Entry }
	local owned: { [string]: Tool } = {}
	for _, place in { player.Character, player:FindFirstChildOfClass("Backpack") } :: { any } do
		for _, child in place:GetChildren() do
			local id = child:IsA("Tool") and child:GetAttribute("WeaponId")
			if id then
				owned[id] = child
			end
		end
	end
	local entries: { Entry } = {}
	for id in Weapons do
		if id ~= Fists.WEAPON_ID and (owned[id] ~= nil) == (mode == "Ameliorer") then
			table.insert(entries, { id = id, tool = owned[id] })
		end
	end
	table.sort(entries, function(a, b)
		local first, second = Rarities[Weapons[a.id].rarity].order, Rarities[Weapons[b.id].rarity].order
		return if first == second then a.id < b.id else first < second
	end)
	return entries
end

-- Les dix niveaux : des morceaux penchés dans une même bande. Renvoie la mise en place.
local function buildLevels(parent: Instance): (size: Vector2) -> ()
	local group = new("CanvasGroup", { Name = "Niveaux", BackgroundTransparency = 1, ZIndex = 4 }, parent)
	local pieces: { Frame } = {}
	for index = 1, LEVELS do
		pieces[index] = new("Frame", {
			Name = "Niveau" .. index,
			BackgroundColor3 = Neon.Track,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = 19.3, -- la pente des barres (0,35)
		}, group)
	end
	return function(size)
		group.Size = UDim2.fromOffset(size.X, size.Y)
		local step = (size.X - size.Y * 0.35) / LEVELS
		for index, piece in pieces do
			piece.Position = UDim2.new(0, size.Y * 0.175 + step * (index - 0.5), 0.5, 0)
			piece.Size = UDim2.fromOffset((step - 7) * 0.944, size.Y * 4 + step)
		end
	end
end

-- Case d'une arme, aux bouts de travers. Renvoie le bouton et de quoi montrer si elle est choisie.
local function buildCell(parent: Instance, entry: Entry, size: number, onClick: () -> ()): (TextButton, (chosen: boolean) -> ())
	local button = new("TextButton", {
		Name = entry.id,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
	}, parent)
	local edge, sizeEdge = ScreenKit.slanted(button, 0, 1)
	local inside, sizeInside = ScreenKit.slanted(button, 2, 2)
	sizeEdge(Vector2.new(size, size))
	sizeInside(Vector2.new(size, size))
	local config = Weapons[entry.id]
	local color = UiStyle.Rarity[config.rarity] or UiStyle.Rarity.Commun
	local picture = new("Frame", {
		Name = "Image",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.92, 0.92),
		ZIndex = 3,
	}, button)
	if entry.tool then
		WeaponBarController.drawWeapon(picture, entry.tool, color, 45, 0.84)
	else
		UiStyle.barePicto(picture, PICTOS[entry.id] or "epee", color:Lerp(Neon.Off, 0.4), size * 0.7, UDim2.fromScale(0.5, 0.5))
	end
	local chosen, hovered = false, false
	local function paint()
		edge.BackgroundColor3 = if chosen then Neon.Action elseif hovered then WHITE else Neon.Track
		inside.BackgroundColor3 = if chosen then Neon.Night:Lerp(Neon.Action, 0.18) else Neon.Night
	end
	ScreenKit.onHover(button, function(on)
		hovered = on
		paint()
	end)
	button.Activated:Connect(onClick)
	paint()
	return button, function(value)
		chosen = value
		paint()
	end
end

export type Options = {
	counter: BasePart,
	maxDistance: number,
	onClose: () -> (), -- appelé une fois, quelle que soit la fermeture
}

-- Ouvre l'écran et renvoie de quoi le fermer ; nil s'il ne peut pas s'ouvrir maintenant.
function ForgeController.open(options: Options): ((instant: boolean?) -> ())?
	if not ScreenKit.canOpen() then
		return nil
	end
	ScreenKit.setCurrent("Forge")
	local screen = new("ScreenGui", {
		Name = "EcranForge",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, -- jusqu'en haut, mais pas sous l'encoche
		DisplayOrder = 9,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ClipToDeviceSafeArea = false,
	})
	local veil = ScreenKit.veil(screen)
	local panel = new("CanvasGroup", {
		Name = "Forge",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = HOME,
		ZIndex = 2,
	}, screen)
	local scale = new("UIScale", {}, panel)
	local connections: { RBXScriptConnection } = {}
	local openedAt = os.clock()

	local closed = false
	local function close(instant: boolean?)
		if closed then
			return
		end
		closed = true
		for _, connection in connections do
			connection:Disconnect()
		end
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(screen) then
			GuiService.SelectedObject = nil
		end
		ScreenKit.setCurrent(nil)
		options.onClose()
		if instant then
			screen:Destroy()
			return
		end
		veil.Active = false
		TweenService:Create(veil, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play()
		UiStyle.slideOut(panel, Vector2.new(0, 24), 0.15, function()
			screen:Destroy()
		end)
	end

	local mode: Mode = "Ameliorer"
	local entries: { Entry } = {}
	local current = 1
	local layout = DESKTOP
	local show: () -> ()
	local fill: () -> ()

	-- En-tête : titre et onglets.
	local title = UiStyle.title(panel, "Forge", {
		Size = UDim2.fromOffset(220, 44),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { gradient = UiStyle.Gradients.Enseigne, glow = Neon.Frame })
	local tabs: { { button: TextButton, paint: (hovered: boolean) -> () } } = {}
	for index, info in TABS do
		local button = new("TextButton", {
			Name = "Onglet" .. info.mode,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.fromOffset(170, 44),
			ZIndex = 5,
		}, panel)
		local row, label, kanji = ScreenKit.lineWithKanji(button, info.text, info.kanji, 18, WHITE, Neon.FrameLight)
		row.Position = UDim2.fromOffset(0, 8)
		local mark = new("Frame", {
			Name = "Trait",
			BackgroundColor3 = Neon.Action,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 36),
			Size = UDim2.new(1, -18, 0, 3),
			ZIndex = 5,
		}, button)
		local function paint(hovered: boolean)
			local on = mode == info.mode
			label.TextColor3 = if on or hovered then WHITE else Neon.Soft
			kanji.TextColor3 = if on or hovered then Neon.FrameLight else Neon.Off
			mark.Visible = on
		end
		ScreenKit.onHover(button, paint)
		button.Activated:Connect(function()
			if mode ~= info.mode then
				mode = info.mode
				current = 1
				fill()
			end
		end)
		tabs[index] = { button = button, paint = paint }
	end

	-- Cases des armes.
	local caption: Frame? = nil -- refait à chaque onglet : un texte qui s'allonge est parfois coupé
	local list = new("ScrollingFrame", {
		Name = "Armes",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = Neon.Frame,
		ZIndex = 5,
	}, panel)
	local grid = new("UIGridLayout", { SortOrder = Enum.SortOrder.LayoutOrder, CellPadding = UDim2.fromOffset(8, 10) }, list)
	local cells: { { button: TextButton, choose: (chosen: boolean) -> () } } = {}

	-- L'arme choisie, et le kanji de la forge derrière elle.
	local sign = UiStyle.text(panel, UiStyle.Kanji.Forge, {
		Name = "Kanji",
		FontFace = UiStyle.Fonts.Kanji,
		TextColor3 = Neon.Frame,
		TextTransparency = 0.75,
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextScaled = false,
		TextSize = 100, -- le plus grand que Roblox accepte ; signScale l'agrandit
		Size = UDim2.fromOffset(220, 110),
		ZIndex = 1,
	})
	local signScale = new("UIScale", {}, sign)
	local blade = new("Frame", {
		Name = "Arme",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3,
	}, panel)

	-- Niveaux. Aucune arme n'a encore de niveau : tout est à +0.
	local levels = new("Frame", { Name = "Echelle", BackgroundTransparency = 1, ZIndex = 4 }, panel)
	local sizeLevels = buildLevels(levels)
	line(levels, "+0", 24, Neon.Action, {
		Name = "Actuel",
		AutomaticSize = Enum.AutomaticSize.None, -- sinon le chiffre est coupé
		Size = UDim2.fromOffset(70, 28),
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(0, -16, 0.5, 0),
	})
	line(levels, "+" .. LEVELS, 17, Neon.Off, {
		Name = "Maximum",
		AutomaticSize = Enum.AutomaticSize.None,
		Size = UDim2.fromOffset(70, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(1, 14, 0.5, 0),
	})

	-- Bas : nom et rareté, dégâts, matériaux, bouton.
	local name = UiStyle.title(panel, "", {
		Name = "NomArme",
		Size = UDim2.fromOffset(250, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { gradient = UiStyle.Gradients.Enseigne, glow = Neon.Frame })
	local rarity = line(panel, "", 15, WHITE, { Name = "Rarete" })
	local damage = new("Frame", { Name = "Degats", BackgroundTransparency = 1, Size = UDim2.fromOffset(100, 56), ZIndex = 4 }, panel)
	line(damage, "Dégâts", 16, ScreenKit.TEXT, { FontFace = UiStyle.Fonts.Body })
	local damageValue = line(damage, "", 24, WHITE, { Name = "Valeur", Position = UDim2.fromOffset(0, 24) })
	local materials: { Frame } = {}
	for index, info in MATERIALS do
		local root = new("Frame", { Name = info.picto, BackgroundTransparency = 1, Size = UDim2.fromOffset(150, 50), ZIndex = 4 }, panel)
		UiStyle.barePicto(root, info.picto, info.color, 54, UDim2.fromOffset(24, 25))
		line(root, info.name, 16, ScreenKit.TEXT, {
			FontFace = UiStyle.Fonts.Body,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(56, 25),
		})
		materials[index] = root
	end
	local action = new("Frame", { Name = "Action", BackgroundTransparency = 1, ZIndex = 4 }, panel)
	local plate, sizePlate = ScreenKit.slanted(action, 0, 4)
	plate.BackgroundColor3 = Neon.Track
	UiStyle.title(action, "Bientôt", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.8, 0, 0, 22),
		TextColor3 = Neon.Soft,
		ZIndex = 5,
	}, false)

	local leave = new("TextButton", {
		Name = "Fermer",
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(130, 44),
		ZIndex = 5,
	}, panel)
	local leaveText = line(leave, "Fermer", 16, WHITE, { AnchorPoint = Vector2.new(1, 0.5) })
	ScreenKit.onHover(leave, function(on)
		leaveText.TextColor3 = if on then Neon.Combat else WHITE
	end)
	leave.Activated:Connect(function()
		close(false)
	end)
	local key = UiStyle.keyBadge(leave, Neon.FrameLight)
	local badge = key.Parent :: Frame
	badge.Position = UDim2.new(1, -16, 0.5, 0)

	-- Refait les cases : changement d'onglet ou de taille.
	function fill()
		entries = listWeapons(mode)
		current = math.clamp(current, 1, math.max(#entries, 1))
		for index, info in TABS do
			tabs[index].paint(false)
			if info.mode == mode then
				if caption then
					caption:Destroy()
				end
				local row = ScreenKit.lineWithKanji(panel, info.list, info.listKanji, 15, ScreenKit.TEXT, Neon.FrameLight)
				row.Position = UDim2.fromOffset(layout.list.X + 4, layout.list.Y)
				caption = row
			end
		end
		for _, cell in cells do
			cell.button:Destroy()
		end
		table.clear(cells)
		for index, entry in entries do
			local button, choose = buildCell(list, entry, layout.cell, function()
				if current ~= index then
					current = index
					show()
				end
			end)
			button.LayoutOrder = index
			cells[index] = { button = button, choose = choose }
		end
		show()
	end

	-- Montre l'arme choisie.
	function show()
		for index, cell in cells do
			cell.choose(index == current)
		end
		blade:ClearAllChildren()
		local entry = entries[current]
		for _, object in { name, rarity, damage, action, levels, table.unpack(materials) } :: { GuiObject } do
			object.Visible = entry ~= nil
		end
		levels.Visible = entry ~= nil and mode == "Ameliorer"
		if not entry then
			line(blade, if mode == "Fabriquer" then "Tu as déjà toutes les armes" else "Aucune arme sur toi", 20, Neon.Soft, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
			})
			return
		end
		local config = Weapons[entry.id]
		local color = UiStyle.Rarity[config.rarity] or UiStyle.Rarity.Commun
		name.Text = UiStyle.upper(config.displayName)
		rarity.Text = Rarities[config.rarity].displayName .. (if entry.tool then "" else " · plan à trouver")
		rarity.TextColor3 = color
		damageValue.Text = tostring(config.baseDamage)
		if entry.tool then
			WeaponBarController.drawWeapon(blade, entry.tool, color, 90, 1.08 * layout.bladeSize.Y / layout.bladeSize.X)
		else
			UiStyle.barePicto(blade, PICTOS[entry.id] or "epee", color:Lerp(Neon.Off, 0.4), layout.bladeSize.Y, UDim2.fromScale(0.5, 0.5))
		end
	end

	local function fit()
		scale.Scale = ScreenKit.fit(screen, layout.size, layout == TOUCH)
	end
	local function place()
		local kind = UserInputService.PreferredInput
		layout = if kind == Enum.PreferredInput.Touch then TOUCH else DESKTOP
		local function at(object: GuiObject, position: Vector2)
			object.Position = UDim2.fromOffset(position.X, position.Y)
		end
		panel.Size = UDim2.fromOffset(layout.size.X, layout.size.Y)
		at(title, layout.title)
		for index, tab in tabs do
			at(tab.button, layout.tabs[index])
		end
		at(sign, layout.blade)
		signScale.Scale = layout.bladeSize.Y / 155 -- plus grand, les bords du kanji se voient en pixels
		at(blade, layout.blade)
		blade.Size = UDim2.fromOffset(layout.bladeSize.X, layout.bladeSize.Y)
		at(list, layout.list + Vector2.new(0, 28))
		list.Size = UDim2.fromOffset(layout.listSize.X, layout.listSize.Y - 28)
		grid.CellSize = UDim2.fromOffset(layout.cell, layout.cell)
		at(levels, layout.levels)
		levels.Size = UDim2.fromOffset(layout.levelsSize.X, layout.levelsSize.Y)
		sizeLevels(layout.levelsSize)
		at(name, layout.name)
		at(rarity, layout.name + Vector2.new(2, 40))
		at(damage, layout.damage)
		for index, material in materials do
			at(material, layout.materials[index])
		end
		at(action, layout.button)
		action.Size = UDim2.fromOffset(layout.buttonSize.X, layout.buttonSize.Y)
		sizePlate(layout.buttonSize)
		leave.Position = UDim2.new(1, 0, 0, layout.footer)
		badge.Visible = kind ~= Enum.PreferredInput.Touch
		key.Text = if kind == Enum.PreferredInput.Gamepad then "B" else UiStyle.keyName(OPEN_KEY)
		leaveText.Position = UDim2.new(1, if badge.Visible then -42 else -8, 0.5, 0)
		fit()
		fill()
		if kind == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = if cells[current] then cells[current].button else tabs[1].button
		end
	end

	table.insert(connections, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place))
	table.insert(connections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			-- B et Échap sont souvent déjà traités par le jeu : on ferme quand même. L'appui sur F qui
			-- vient d'ouvrir l'écran ne doit pas le refermer.
			local pressedOpen = input.KeyCode == OPEN_KEY and not processed and os.clock() - openedAt > 0.3
			if pressedOpen or table.find(CLOSE_KEYS, input.KeyCode) then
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
				not options.counter.Parent
				or player:GetAttribute("TitreFerme") ~= true
				or not (root and root:IsA("BasePart"))
				or (root.Position - options.counter.Position).Magnitude > options.maxDistance
			then
				close(false)
			end
		end)
	)

	screen.Parent = player:WaitForChild("PlayerGui")
	place()
	TweenService:Create(veil, TweenInfo.new(0.15), { BackgroundTransparency = 0 }):Play()
	UiStyle.slideIn(panel, Vector2.new(0, 24))
	return close
end

return ForgeController
