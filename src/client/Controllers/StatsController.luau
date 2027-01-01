--!strict
--[[
	StatsController

	Écran de répartition des points de stats et bouton de remise à zéro (T3.6).

	Ouverture : touche C (Select à la manette) ou l'onglet Stats à gauche (TabsController), qui
	montre les points libres. Fermeture : C, Échap, B ou « Fermer ».
	Style « Enseignes » (docs/NEXUS.md § 7.1), sans panneau : un pentagone montre la répartition des
	points, les stats sont autour. Le reste de l'interface est caché tant que l'écran est ouvert.
	Les chiffres viennent des attributs du joueur posés par le serveur (ProgressionService) :
	`Level`, `Points`, `Stat_<Id>`. Le client ne fait que demander (AllocateStat, ResetStats) ;
	le serveur vérifie tout.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Progression = require(ReplicatedStorage.Shared.Data.Progression)
local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local StatsController = {}

local Neon = UiStyle.Neon
local new = UiStyle.new
local player = Players.LocalPlayer
local WHITE = Color3.new(1, 1, 1)
local TEXT = Color3.fromHex("C9D2EE")

local OPEN_KEY = Enum.KeyCode.C
local OPEN_GAMEPAD = Enum.KeyCode.ButtonSelect
local CLOSE_KEYS = { Enum.KeyCode.Escape, Enum.KeyCode.ButtonB }
-- Interface cachée tant que l'écran est ouvert (HudController s'occupe de la vie lui-même).
local HIDDEN = { "WaveHud", "DashCooldown", "BarreArmes", "Reglages", "Onglets" }

-- Kanji de chaque stat : force, corps, vitesse, esprit, énergie.
local KANJI = { Force = "力", Vitalite = "体", Agilite = "速", Esprit = "心", Energie = "気" }
-- Une couleur par stat, pour les reconnaître d'un coup d'œil.
local COLORS = {
	Force = Neon.Action,
	Vitalite = Neon.Life,
	Agilite = Neon.Combat,
	Esprit = Neon.FrameLight,
	Energie = Color3.fromHex("7DF0A0"),
}
local RESET_KANJI = "初期化" -- remise à l'état de départ

-- Places en pixels dans `size`, le tout mis à l'échelle de l'écran. Au toucher : plus serré, donc
-- plus gros à l'écran, avec des boutons à la taille du doigt.
type Layout = {
	size: Vector2,
	title: Vector2,
	center: Vector2, -- du pentagone
	radius: number,
	button: Vector2,
	stats: { [string]: Vector2 },
	footer: number,
}
local DESKTOP: Layout = {
	size = Vector2.new(1100, 600),
	title = Vector2.new(8, 4),
	center = Vector2.new(550, 316),
	radius = 168,
	button = Vector2.new(56, 36),
	stats = {
		Force = Vector2.new(335, 8),
		Vitalite = Vector2.new(742, 196),
		Agilite = Vector2.new(680, 434),
		Esprit = Vector2.new(110, 434),
		Energie = Vector2.new(50, 196),
	},
	footer = 560,
}
local TOUCH: Layout = {
	size = Vector2.new(800, 450),
	title = Vector2.new(8, 64), -- sous les boutons de Roblox
	center = Vector2.new(400, 238),
	radius = 122,
	button = Vector2.new(62, 48),
	stats = {
		Force = Vector2.new(190, 6),
		Vitalite = Vector2.new(540, 108),
		Agilite = Vector2.new(508, 272),
		Esprit = Vector2.new(24, 300),
		Energie = Vector2.new(0, 176),
	},
	footer = 406,
}

local RADIUS = 168 -- le pentagone est dessiné à cette taille, puis mis à l'échelle
local FULL_POINTS = 30 -- points au bord du pentagone ; au-delà, le bord suit la stat la plus haute
local EMPTY = 0.14 -- une stat à 0 garde un bout de forme, sinon elle disparaît
local SHAPE_TIME = 0.35

local allocateStat: RemoteEvent
local resetStats: RemoteEvent

local screen: ScreenGui
local veil: Frame
local panel: CanvasGroup
local isOpen = false
local hidden: { ScreenGui } = {}
local firstButton: () -> GuiObject? -- bouton choisi à l'ouverture à la manette

-- Mises à jour de l'affichage, appelées à chaque changement d'attribut.
local refreshers: { () -> () } = {}
-- Mises en place, appelées quand on passe du clavier au toucher.
local placers: { (layout: Layout) -> () } = {}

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
	local value = Progression.statEffect(info.id, points)
	local text = info.effect:format(formatNumber(value))
	if info.cap and value >= info.cap then
		text ..= " (max)"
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

local function hideOthers()
	for _, name in HIDDEN do
		local gui = screen.Parent and screen.Parent:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and gui.Enabled then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
end

-- Pas pendant l'écran titre ni une scène du vaisseau, qui cachent aussi l'interface : elle
-- revient quand ils sont finis.
local function restoreOthers()
	if isOpen or player:GetAttribute("TitreFerme") ~= true then
		return
	end
	for _, gui in hidden do
		gui.Enabled = true
	end
	table.clear(hidden)
end

local HOME = UDim2.fromScale(0.5, 0.5)
local function setOpen(open: boolean)
	if open == isOpen then
		return
	end
	-- Pas pendant l'écran titre, ni sur l'écran de défaite.
	if open and (player:GetAttribute("TitreFerme") ~= true or ReplicatedStorage:GetAttribute("WaveState") == "Defaite") then
		return
	end
	isOpen = open
	player:SetAttribute("EcranOuvert", if open then "Stats" else nil)
	if open then
		hideOthers()
		screen.Enabled = true
		refresh()
		panel.Position = HOME
		UiStyle.slideIn(panel, Vector2.new(0, 24))
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = firstButton()
		end
	else
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(screen) then
			GuiService.SelectedObject = nil
		end
		restoreOthers()
		UiStyle.slideOut(panel, Vector2.new(0, 24), 0.15, function()
			if not isOpen then
				screen.Enabled = false
			end
		end)
	end
	TweenService:Create(veil, TweenInfo.new(0.15), { BackgroundTransparency = if open then 0 else 1 }):Play()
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

-- Texte d'une ligne, aussi large que ses lettres.
local function line(parent: Instance, text: string, size: number, color: Color3, props: { [string]: any }?): TextLabel
	local options: { [string]: any } = {
		FontFace = UiStyle.Fonts.Label,
		TextScaled = false,
		TextSize = size,
		TextColor3 = color,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size + 4),
	}
	for key, value in props or {} do
		options[key] = value
	end
	local label = UiStyle.text(parent, text, options)
	UiStyle.outline(label)
	return label
end

-- Un mot et son kanji, côte à côte. Renvoie la ligne et le mot.
local function lineWithKanji(parent: Instance, text: string, kanji: string, size: number, color: Color3, tint: Color3): (Frame, TextLabel)
	local row = new("Frame", {
		Name = "Ligne",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size + 4),
		ZIndex = 4,
	}, parent)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
	}, row)
	local label = line(row, text, size, color, { Name = "Nom", LayoutOrder = 1 })
	line(row, kanji, size, tint, { Name = "Kanji", FontFace = UiStyle.Fonts.Kanji, LayoutOrder = 2 })
	return row, label
end

-- Survol à la souris et choix à la manette, même effet.
local function onHover(button: GuiButton, callback: (on: boolean) -> ())
	button.SelectionImageObject = new("Frame", { BackgroundTransparency = 1 })
	for signal, on in { MouseEnter = true, MouseLeave = false, SelectionGained = true, SelectionLost = false } do
		(button :: any)[signal]:Connect(function()
			callback(on)
		end)
	end
end

-- Forme aux bouts de travers, comme la barre de vie : une bande penchée que le cadre recoupe.
local SLOPE = 0.35
local function slanted(parent: Instance, inset: number, zIndex: number): Frame
	local group = new("CanvasGroup", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, inset),
		Size = UDim2.new(1, 0, 1, -2 * inset),
		ZIndex = zIndex,
	}, parent)
	local strip = new("Frame", {
		Name = "Bande",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = math.deg(math.atan(SLOPE)),
	}, group)
	table.insert(placers, function(layout)
		local lean = math.atan(SLOPE)
		strip.Size = UDim2.fromOffset((layout.button.X - layout.button.Y * SLOPE - 2 * inset) * math.cos(lean), 120)
	end)
	return strip
end

-- Bouton +1 / +5 : ambre quand il y a assez de points, éteint sinon.
local function addButton(parent: Instance, name: string, text: string, onActivate: () -> ()): (TextButton, (enabled: boolean) -> ())
	local button = new("TextButton", {
		Name = name,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
	}, parent)
	local edge = slanted(button, 0, 5)
	local inside = slanted(button, 2, 6)
	local label = UiStyle.text(button, text, {
		FontFace = UiStyle.Fonts.Label,
		TextScaled = false,
		TextSize = 17,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 7,
	})
	local enabled, hovered = true, false
	local function paint()
		local color = if enabled then Neon.Action else Neon.Track
		local full = enabled and hovered
		edge.BackgroundColor3 = color
		inside.BackgroundColor3 = if full then color else Neon.Night
		label.TextColor3 = if full then Neon.Night elseif enabled then color else Neon.Off
	end
	onHover(button, function(on)
		hovered = on
		paint()
	end)
	button.Activated:Connect(function()
		if enabled then
			onActivate()
		end
	end)
	paint()
	return button, function(value: boolean)
		enabled = value
		paint()
	end
end

-- Une stat autour du pentagone : icône, nom, effet, points et boutons. Sans effet dans le jeu
-- pour l'instant (perPoint = 0), elle est éteinte et sans boutons : on n'y perd pas ses points.
local function buildStat(info: Progression.StatInfo): TextButton?
	local active = info.perPoint > 0
	local root = new("Frame", {
		Name = info.id,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(260, 104),
		ZIndex = 4,
	}, panel)
	local color = COLORS[info.id]
	local picto = UiStyle.barePicto(root, info.id:lower(), if active then color else color:Lerp(Neon.Off, 0.65), 66, UDim2.fromOffset(28, 28));
	(picto:FindFirstChild("Coeur") :: ImageLabel).Visible = active
	local name = lineWithKanji(
		root,
		UiStyle.upper(info.displayName),
		KANJI[info.id],
		18,
		if active then WHITE else Neon.Off,
		if active then Neon.FrameLight else Neon.Off
	)
	name.Position = UDim2.fromOffset(68, 2)
	local effect = line(root, "", 16, if active then TEXT else Neon.Off, {
		Name = "Effet",
		FontFace = UiStyle.Fonts.Body,
		Position = UDim2.fromOffset(68, 27),
	})
	-- Pas en FAILLE : à cette taille, son 0 barré se lit comme un 6.
	local value = line(root, "0", 26, if active then WHITE else Neon.Off, {
		Name = "Valeur",
		AnchorPoint = Vector2.new(0, 0.5),
		AutomaticSize = Enum.AutomaticSize.None, -- sinon un nombre qui s'allonge est coupé
		Size = UDim2.fromOffset(70, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	local plusOne: TextButton?, setOne: ((boolean) -> ())?
	local plusFive: TextButton?, setFive: ((boolean) -> ())?
	if active then
		plusOne, setOne = addButton(root, "Plus1", "+1", function()
			allocateStat:FireServer(info.id, 1)
		end)
		plusFive, setFive = addButton(root, "Plus5", "+5", function()
			allocateStat:FireServer(info.id, 5)
		end)
	end

	table.insert(placers, function(layout)
		local place = layout.stats[info.id]
		root.Position = UDim2.fromOffset(place.X, place.Y)
		-- Force, au-dessus du pentagone : tout sur une ligne.
		local top = info.id == "Force"
		local x = if top then 274 else 68
		local y = if top then 26 else 54 + layout.button.Y / 2
		value.Position = UDim2.fromOffset(x, y)
		for index, button in { plusOne, plusFive } :: { any } do
			button.Size = UDim2.fromOffset(layout.button.X, layout.button.Y)
			button.Position = UDim2.fromOffset(x + 62 + (index - 1) * (layout.button.X + 4), y - layout.button.Y / 2)
		end
	end)
	table.insert(refreshers, function()
		local points = getNumber("Stat_" .. info.id)
		local free = getNumber("Points")
		value.Text = tostring(points)
		value.Visible = active or points > 0
		effect.Text = effectText(info, points)
		if setOne and setFive then
			setOne(free >= 1)
			setFive(free >= 5)
		end
	end)
	return plusOne
end

-- Sommet numéro `index` (1 = en haut, puis dans le sens des aiguilles) à `distance` du centre.
local function corner(index: number, distance: number): Vector2
	local angle = math.rad(-90 + 72 * (index - 1))
	return Vector2.new(math.cos(angle), math.sin(angle)) * distance
end

-- Contour à cinq côtés : un trait par côté. Renvoie de quoi le déplacer.
local function outline(parent: Instance, color: Color3, width: number, transparency: number, zIndex: number): (points: { Vector2 }) -> ()
	local sides: { Frame } = {}
	for index = 1, 5 do
		sides[index] = new("Frame", {
			Name = "Cote",
			BackgroundColor3 = color,
			BackgroundTransparency = transparency,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = zIndex,
		}, parent)
		UiStyle.corner(sides[index], width / 2)
	end
	return function(points)
		for index, side in sides do
			local from, to = points[index], points[index % 5 + 1]
			local middle, along = (from + to) / 2, to - from
			side.Position = UDim2.new(0.5, middle.X, 0.5, middle.Y)
			side.Size = UDim2.fromOffset(along.Magnitude + width, width)
			side.Rotation = math.deg(math.atan2(along.Y, along.X))
		end
	end
end

-- Intérieur du contour : Roblox ne sait pas remplir un polygone, on le fait en lignes de quelques
-- pixels. Elles se chevauchent, opaques, et c'est le groupe qui est transparent.
local ROW = 3
local function filling(parent: Instance, color: Color3, transparency: number, zIndex: number): (points: { Vector2 }) -> ()
	local group = new("CanvasGroup", {
		Name = "Fond",
		BackgroundTransparency = 1,
		GroupTransparency = transparency,
		Size = UDim2.fromScale(1, 1),
		ZIndex = zIndex,
	}, parent)
	local rows: { Frame } = {}
	return function(points)
		local used = 0
		for y = -RADIUS, RADIUS, ROW do
			local cuts: { number } = {}
			for index = 1, 5 do
				local from, to = points[index], points[index % 5 + 1]
				if (from.Y <= y) ~= (to.Y <= y) then
					table.insert(cuts, from.X + (y - from.Y) / (to.Y - from.Y) * (to.X - from.X))
				end
			end
			table.sort(cuts)
			for index = 1, #cuts - 1, 2 do
				used += 1
				local row = rows[used]
				if not row then
					row = new("Frame", { BackgroundColor3 = color, BorderSizePixel = 0 }, group)
					rows[used] = row
				end
				row.Visible = true
				row.Position = UDim2.new(0.5, cuts[index], 0.5, y - 1)
				row.Size = UDim2.fromOffset(cuts[index + 1] - cuts[index], ROW + 1)
			end
		end
		for index = used + 1, #rows do
			rows[index].Visible = false
		end
	end
end

local function buildPentagon()
	local root = new("Frame", {
		Name = "Pentagone",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(2 * RADIUS + 20, 2 * RADIUS + 20),
		ZIndex = 2,
	}, panel)
	local scale = new("UIScale", {}, root)
	table.insert(placers, function(layout)
		root.Position = UDim2.fromOffset(layout.center.X, layout.center.Y)
		scale.Scale = layout.radius / RADIUS
	end)

	local function regular(ratio: number): { Vector2 }
		local points = {}
		for index = 1, 5 do
			points[index] = corner(index, RADIUS * ratio)
		end
		return points
	end
	filling(root, Neon.Night, 0.4, 1)(regular(1))
	UiStyle.text(root, UiStyle.Kanji.Stats, {
		Name = "Kanji",
		FontFace = UiStyle.Fonts.Kanji,
		TextColor3 = Neon.Frame,
		TextTransparency = 0.8,
		TextScaled = false,
		TextSize = 100,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	})
	outline(root, Neon.Frame, 1, 0.7, 2)(regular(1 / 3))
	outline(root, Neon.Frame, 1, 0.7, 2)(regular(2 / 3))
	outline(root, Neon.Frame, 7, 0.85, 2)(regular(1))
	outline(root, Neon.Frame, 2, 0, 3)(regular(1))
	for index = 1, 5 do
		local middle = corner(index, RADIUS / 2)
		new("Frame", {
			Name = "Rayon",
			BackgroundColor3 = Neon.Frame,
			BackgroundTransparency = 0.7,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, middle.X, 0.5, middle.Y),
			Size = UDim2.fromOffset(RADIUS, 1),
			Rotation = -90 + 72 * (index - 1),
			ZIndex = 2,
		}, root)
	end

	-- La forme du joueur : elle glisse vers ses nouvelles valeurs.
	local fill = filling(root, Neon.Combat, 0.7, 4)
	local halo = outline(root, Neon.Combat, 9, 0.82, 5)
	local edge = outline(root, Neon.Combat, 3, 0, 6)
	local shown = table.create(5, EMPTY)
	local function draw()
		local points = {}
		for index, ratio in shown do
			points[index] = corner(index, RADIUS * ratio)
		end
		fill(points)
		halo(points)
		edge(points)
	end
	draw()
	local running: thread? = nil
	table.insert(refreshers, function()
		if not isOpen then
			return
		end
		local full = FULL_POINTS
		for _, info in Progression.STATS do
			full = math.max(full, getNumber("Stat_" .. info.id))
		end
		local from, to = table.clone(shown), {}
		for index, info in Progression.STATS do
			to[index] = EMPTY + (1 - EMPTY) * getNumber("Stat_" .. info.id) / full
		end
		if running then
			task.cancel(running)
		end
		running = task.spawn(function()
			local start = os.clock()
			local progress = 0
			while progress < 1 do
				task.wait()
				progress = math.min(1, (os.clock() - start) / SHAPE_TIME)
				local eased = 1 - (1 - progress) ^ 3
				for index = 1, 5 do
					shown[index] = from[index] + (to[index] - from[index]) * eased
				end
				draw()
			end
			running = nil
		end)
	end)
end

-- Titre et niveau à gauche, points à dépenser à droite.
local function buildHeader()
	local title = UiStyle.title(panel, "Stats", {
		Size = UDim2.fromOffset(180, 44),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { gradient = UiStyle.Gradients.Enseigne, glow = Neon.Frame })
	local level = line(panel, "", 15, Neon.Combat, { Name = "Niveau" })
	table.insert(placers, function(layout)
		title.Position = UDim2.fromOffset(layout.title.X, layout.title.Y)
		level.Position = UDim2.fromOffset(layout.title.X + 2, layout.title.Y + 54)
	end)
	local free = line(panel, "0", 44, Neon.Action, {
		Name = "PointsLibres",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 2),
		AutomaticSize = Enum.AutomaticSize.None,
		Size = UDim2.fromOffset(160, 48),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local caption = line(panel, "", 15, Neon.Action, {
		Name = "PointsTexte",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 58),
	})
	table.insert(refreshers, function()
		local points = getNumber("Points")
		level.Text = ("NIVEAU %d"):format(math.max(getNumber("Level"), 1))
		free.Text = tostring(points)
		free.TextColor3 = if points > 0 then Neon.Action else Neon.Off
		caption.Text = if points > 1 then "points à dépenser" else "point à dépenser"
		caption.TextColor3 = if points > 0 then Neon.Action else Neon.Off
	end)
end

-- Bas de l'écran : « Remettre à zéro », avec confirmation, et « Fermer ».
local function buildFooter()
	local footer = new("Frame", { Name = "Bas", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44), ZIndex = 4 }, panel)
	table.insert(placers, function(layout)
		footer.Position = UDim2.fromOffset(0, layout.footer)
	end)
	-- Bouton fait d'un texte seul ; `x` est le centre, en pixels depuis le milieu.
	local function textButton(name: string, x: number, width: number, color: Color3, build: (button: TextButton) -> TextLabel, onClick: () -> ()): (TextButton, (on: boolean) -> ())
		local button = new("TextButton", {
			Name = name,
			Text = "",
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, x, 0, 0),
			Size = UDim2.new(0, width, 1, 0),
			ZIndex = 4,
		}, footer)
		local label = build(button)
		local enabled = true
		onHover(button, function(on)
			label.TextColor3 = if not enabled then Neon.Off elseif on then Neon.Combat else color
		end)
		button.Activated:Connect(function()
			if enabled then
				onClick()
			end
		end)
		return button, function(on)
			enabled = on
			label.TextColor3 = if on then color else Neon.Off
		end
	end
	local function word(text: string): (TextButton) -> TextLabel
		return function(button)
			return line(button, text, 16, WHITE, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		end
	end

	local showConfirm: (on: boolean) -> ()
	local ask, setAsk = textButton("Remettre", 0, 250, WHITE, function(button)
		local row, label = lineWithKanji(button, "Remettre à zéro", RESET_KANJI, 16, WHITE, Neon.FrameLight)
		row.AnchorPoint = Vector2.new(0.5, 0.5)
		row.Position = UDim2.fromScale(0.5, 0.5)
		return label
	end, function()
		showConfirm(true)
	end)
	local question = line(footer, "Rendre tous les points ?", 16, WHITE, {
		Name = "Question",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(0.5, 50, 0.5, 0),
	})
	local yes = textButton("Oui", 90, 70, Neon.Action, word("Oui"), function()
		resetStats:FireServer()
		showConfirm(false)
	end)
	yes:FindFirstChildOfClass("TextLabel").TextColor3 = Neon.Action
	local no = textButton("Non", 164, 70, WHITE, word("Non"), function()
		showConfirm(false)
	end)
	function showConfirm(on: boolean)
		local changed = question.Visible ~= on
		ask.Visible = not on
		question.Visible = on
		yes.Visible = on
		no.Visible = on
		if changed and isOpen and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = if on then no else ask
		end
	end
	showConfirm(false)

	local close = textButton("Fermer", 0, 130, WHITE, word("Fermer"), function()
		setOpen(false)
	end)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	local key = UiStyle.keyBadge(close, Neon.FrameLight)
	local badge = key.Parent :: Frame
	badge.Position = UDim2.new(1, -16, 0.5, 0)
	UiStyle.onInputKind(function(kind)
		badge.Visible = kind ~= Enum.PreferredInput.Touch
		key.Text = if kind == Enum.PreferredInput.Gamepad then "B" else UiStyle.keyName(OPEN_KEY)
	end)

	table.insert(refreshers, function()
		local spent = 0
		for _, info in Progression.STATS do
			spent += getNumber("Stat_" .. info.id)
		end
		setAsk(spent > 0)
		if spent == 0 then
			showConfirm(false)
		end
	end)
	screen:GetPropertyChangedSignal("Enabled"):Connect(function()
		showConfirm(false)
		-- Une scène du vaisseau rallume tout ce qu'elle a caché, même si l'écran s'est fermé entre-temps.
		if screen.Enabled and not isOpen then
			screen.Enabled = false
		end
	end)
	return close
end

local function build()
	-- Voile sur tout l'écran, plus léger sur les côtés ; il arrête les clics vers le jeu.
	veil = new("Frame", {
		Name = "Voile",
		Active = true,
		BackgroundColor3 = Neon.Night,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 300, 1, 300), -- dépasse sous l'encoche et la barre de Roblox
	}, screen)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(0.35, 0.1),
			NumberSequenceKeypoint.new(0.65, 0.1),
			NumberSequenceKeypoint.new(1, 0.4),
		}),
	}, veil)
	panel = new("CanvasGroup", {
		Name = "Stats",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = HOME,
		ZIndex = 2,
	}, screen)
	local scale = new("UIScale", {}, panel)

	buildHeader()
	buildPentagon()
	local firstPlus: TextButton? = nil
	for _, info in Progression.STATS do
		local plus = buildStat(info)
		firstPlus = firstPlus or plus
	end
	local close = buildFooter()
	function firstButton()
		return if getNumber("Points") > 0 then firstPlus else close
	end

	local layout = DESKTOP
	local function fit()
		local space = screen.AbsoluteSize
		scale.Scale = math.clamp(math.min((space.X - 12) / layout.size.X, (space.Y - (if layout == TOUCH then 8 else 60)) / layout.size.Y), 0.4, 1.2)
	end
	UiStyle.onInputKind(function(kind)
		layout = if kind == Enum.PreferredInput.Touch then TOUCH else DESKTOP
		panel.Size = UDim2.fromOffset(layout.size.X, layout.size.Y)
		for _, place in placers do
			place(layout)
		end
		fit()
	end)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

----------------------------------------------------------------------

function StatsController.init()
	allocateStat = Remotes.get("AllocateStat")
	resetStats = Remotes.get("ResetStats")

	screen = new("ScreenGui", {
		Name = "EcranStats",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, -- jusqu'en haut, mais pas sous l'encoche
		DisplayOrder = 9,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ClipToDeviceSafeArea = false,
		Enabled = false,
	}, player:WaitForChild("PlayerGui"))
	build()

	local function updateTitle()
		if player:GetAttribute("TitreFerme") ~= true then
			setOpen(false)
		end
		restoreOthers()
	end
	player:GetAttributeChangedSignal("TitreFerme"):Connect(updateTitle)
	updateTitle()
	ReplicatedStorage:GetAttributeChangedSignal("WaveState"):Connect(function()
		if ReplicatedStorage:GetAttribute("WaveState") == "Defaite" then
			setOpen(false)
		end
	end)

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
		elseif input.KeyCode == OPEN_GAMEPAD then
			-- Roblox s'en sert aussi pour choisir un bouton de l'écran : on passe après lui.
			StatsController.toggle()
			task.defer(function()
				GuiService.SelectedObject = if isOpen then firstButton() else nil
			end)
		elseif not processed and input.KeyCode == OPEN_KEY then
			StatsController.toggle()
		end
	end)
end

return StatsController
