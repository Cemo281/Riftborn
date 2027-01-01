--!strict
--[[
	UiStyle

	Style commun de toutes les interfaces (docs/NEXUS.md § 7.1) : futuriste, apocalyptique
	et animé, tout en bleu électrique et violet. Le rouge est réservé aux dégâts et alertes.

	Ce module ne crée rien tout seul : les controllers l'appellent pour fabriquer
	panneaux, titres, boutons et effets (grésillement, balayage, apparition en glissé).

	Depuis le 2026-12-31, le style est « Enseignes » (en bas du fichier : sign, band, picto, bar).
	Combat et menu l'utilisent ; les autres écrans gardent les coins coupés en attendant d'y passer.

	Cadres anguleux : Roblox ne sait faire que des coins arrondis. Un cadre « à coins coupés »
	est donc dessiné en pièces (bandes + 4 coins en triangle), voir cutFill.
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local FailleFont = require(script.Parent:WaitForChild("FailleFont"))

local UiStyle = {}

UiStyle.Colors = {
	Void = Color3.fromHex("0B0618"), -- fond des panneaux, noir violet
	Night = Color3.fromHex("1A0F3A"), -- violet nuit
	Metal = Color3.fromHex("3B4252"),
	MetalLight = Color3.fromHex("565E70"),
	Blue = Color3.fromHex("2E8BFF"), -- accent principal (boutons, sélection)
	Cyan = Color3.fromHex("5CE1FF"), -- bords, lueurs
	Violet = Color3.fromHex("8A3FFF"), -- faille, mission
	Magenta = Color3.fromHex("C04BFF"),
	Text = Color3.fromHex("DCEBFF"), -- blanc bleuté
	Muted = Color3.fromHex("8C93B0"),
	Danger = Color3.fromHex("FF3B5C"), -- dégâts, échec
	Pink = Color3.fromHex("FF2E9A"), -- néon rose (reflets des titres)
	Amber = Color3.fromHex("FF8A3D"), -- brume orangée (titre du jeu)
}

-- Dégradés des titres (UIGradient, multiplié par la couleur du texte). Effet chrome :
-- clair en haut, cassure nette au milieu, teinté rose-violet en bas.
UiStyle.Gradients = {
	Chrome = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.47, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(200, 165, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 130, 255)),
	}),
	-- Enseignes : blanc net, à peine violet en bas (pas de rose).
	Enseigne = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.55, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 190, 255)),
	}),
	-- Coucher de soleil dans la brume : blanc rosé, rose néon, orange (pour un texte blanc).
	Sunset = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 250)),
		ColorSequenceKeypoint.new(0.47, Color3.fromRGB(255, 120, 200)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 70, 150)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 70)),
	}),
}

-- Polices (à poser sur `FontFace`). Titres anguleux, très gras et penchés, façon néon
-- cyberpunk : Sarpanch, dont Roblox penche lui-même les lettres en italique.
-- Le texte courant reste en Builder Sans, droit et lisible.
local function family(name: string): string
	return "rbxasset://fonts/families/" .. name .. ".json"
end
UiStyle.Fonts = {
	Title = Font.new(family("Sarpanch"), Enum.FontWeight.Heavy, Enum.FontStyle.Italic),
	Body = Font.new(family("BuilderSans")),
	BodyBold = Font.new(family("Sarpanch"), Enum.FontWeight.Bold, Enum.FontStyle.Italic), -- petits textes en gras, chiffres
}

UiStyle.PANEL_TRANSPARENCY = 0.15
UiStyle.SLIDE_TIME = 0.25

local SQRT2 = math.sqrt(2)

-- Petite usine d'Instance : crée, règle les propriétés, range dans le parent.
function UiStyle.new(className: string, props: { [string]: any }?, parent: Instance?): any
	local instance = Instance.new(className)
	if props then
		for key, value in props do
			(instance :: any)[key] = value
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end
local new = UiStyle.new

-- Capitales, accents compris (string.upper ne connaît que l'ASCII).
local ACCENTS = {
	["à"] = "À", ["â"] = "Â", ["ä"] = "Ä", ["ç"] = "Ç", ["é"] = "É", ["è"] = "È", ["ê"] = "Ê",
	["ë"] = "Ë", ["î"] = "Î", ["ï"] = "Ï", ["ô"] = "Ô", ["ö"] = "Ö", ["ù"] = "Ù", ["û"] = "Û",
	["ü"] = "Ü", ["ÿ"] = "Ÿ", ["œ"] = "Œ", ["æ"] = "Æ",
}
function UiStyle.upper(text: string): string
	local out = {}
	for _, code in utf8.codes(text) do
		local char = utf8.char(code)
		table.insert(out, ACCENTS[char] or string.upper(char))
	end
	return table.concat(out)
end

-- Fond à coins coupés, de la taille de son parent. `cut` = taille de la coupe en pixels.
-- Pièces qui ne se chevauchent pas (bande du milieu, bandes du haut et du bas, et 4 coins
-- en triangle : un carré dont un dégradé à bord net efface la moitié en diagonale).
-- Marche aussi dans un BillboardGui, où la transparence d'un CanvasGroup n'est pas appliquée.
-- Couleur et transparence se changent avec UiStyle.setFill.
local TRIANGLE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 1),
	NumberSequenceKeypoint.new(0.5001, 0),
	NumberSequenceKeypoint.new(1, 0),
})
function UiStyle.cutFill(parent: Instance, color: Color3, cut: number, transparency: number?): Frame
	local holder = new("Frame", {
		Name = "Fond",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
	}, parent)
	local alpha = transparency or UiStyle.PANEL_TRANSPARENCY
	local function piece(position: UDim2, size: UDim2): Frame
		return new("Frame", {
			BackgroundColor3 = color,
			BackgroundTransparency = alpha,
			BorderSizePixel = 0,
			Position = position,
			Size = size,
			ZIndex = 0,
		}, holder)
	end
	piece(UDim2.new(0, 0, 0, cut), UDim2.new(1, 0, 1, -2 * cut)) -- milieu
	piece(UDim2.new(0, cut, 0, 0), UDim2.new(1, -2 * cut, 0, cut)) -- haut
	piece(UDim2.new(0, cut, 1, -cut), UDim2.new(1, -2 * cut, 0, cut)) -- bas
	-- Coins : le dégradé va du coin vers le centre du panneau ; la moitié côté coin disparaît.
	for _, corner in {
		{ 0, 0, 0, 0, 45 },
		{ 1, -cut, 0, 0, 135 },
		{ 0, 0, 1, -cut, -45 },
		{ 1, -cut, 1, -cut, -135 },
	} do
		local square = piece(UDim2.new(corner[1], corner[2], corner[3], corner[4]), UDim2.fromOffset(cut, cut))
		new("UIGradient", { Rotation = corner[5], Transparency = TRIANGLE }, square)
	end
	return holder
end

-- Change la couleur et/ou la transparence d'un fond fait par cutFill.
function UiStyle.setFill(fill: Instance, color: Color3?, transparency: number?)
	for _, piece in fill:GetChildren() do
		if piece:IsA("Frame") then
			if color then
				piece.BackgroundColor3 = color
			end
			if transparency then
				piece.BackgroundTransparency = transparency
			end
		end
	end
end

-- Contour fin à coins coupés (4 bords droits + 4 biseaux), avec une lueur douce derrière.
function UiStyle.cutBorder(parent: Instance, color: Color3, cut: number, thickness: number?): Frame
	local holder = new("Frame", {
		Name = "Bord",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, parent)
	local function lines(width: number, transparency: number)
		local function line(position: UDim2, size: UDim2, rotation: number?, anchor: Vector2?)
			new("Frame", {
				BackgroundColor3 = color,
				BackgroundTransparency = transparency,
				BorderSizePixel = 0,
				Position = position,
				Size = size,
				Rotation = rotation or 0,
				AnchorPoint = anchor or Vector2.zero,
				ZIndex = 2,
			}, holder)
		end
		local w = width
		line(UDim2.new(0, cut, 0, 0), UDim2.new(1, -2 * cut, 0, w)) -- haut
		line(UDim2.new(0, cut, 1, -w), UDim2.new(1, -2 * cut, 0, w)) -- bas
		line(UDim2.new(0, 0, 0, cut), UDim2.new(0, w, 1, -2 * cut)) -- gauche
		line(UDim2.new(1, -w, 0, cut), UDim2.new(0, w, 1, -2 * cut)) -- droite
		local length = cut * SQRT2 + w
		local half = cut / 2 + w / 4
		local center = Vector2.new(0.5, 0.5)
		line(UDim2.new(0, half, 0, half), UDim2.fromOffset(length, w), -45, center)
		line(UDim2.new(1, -half, 0, half), UDim2.fromOffset(length, w), 45, center)
		line(UDim2.new(0, half, 1, -half), UDim2.fromOffset(length, w), 45, center)
		line(UDim2.new(1, -half, 1, -half), UDim2.fromOffset(length, w), -45, center)
	end
	lines((thickness or 1.5) + 3, 0.82) -- lueur
	lines(thickness or 1.5, 0)
	return holder
end

-- Change la couleur d'un contour fait par cutBorder.
function UiStyle.setBorderColor(border: Instance, color: Color3)
	for _, line in border:GetChildren() do
		if line:IsA("Frame") then
			line.BackgroundColor3 = color
		end
	end
end

export type PanelOptions = {
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	cut: number?,
	fill: Color3?,
	border: Color3?,
	transparency: number?,
	name: string?,
}

-- Panneau complet : un CanvasGroup (pour les fondus) qui contient le fond, le contour
-- et un cadre `Contenu` où poser le texte.
function UiStyle.panel(parent: Instance?, options: PanelOptions?): (CanvasGroup, Frame)
	local o: PanelOptions = options or {}
	local cut = o.cut or 12
	local root = new("CanvasGroup", {
		Name = o.name or "Panneau",
		BackgroundTransparency = 1,
		Size = o.size or UDim2.fromOffset(300, 80),
		Position = o.position or UDim2.new(),
		AnchorPoint = o.anchor or Vector2.zero,
	})
	UiStyle.cutFill(root, o.fill or UiStyle.Colors.Void, cut, o.transparency)
	UiStyle.cutBorder(root, o.border or UiStyle.Colors.Cyan, cut)
	local content = new("Frame", {
		Name = "Contenu",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
	}, root)
	if parent then
		root.Parent = parent
	end
	return root, content
end

export type NeonOptions = {
	gradient: ColorSequence?, -- dégradé des lettres (défaut : Chrome)
	glow: Color3?, -- couleur du halo (défaut : couleur du texte tirée vers le violet)
}

-- Habillage néon d'un titre, écrit avec la police sur mesure FAILLE (FailleFont) :
-- dégradé dans les lettres, halo qui vacille parfois comme un vieux tube, reflets rose et
-- cyan. Le rendu est un cadre posé à côté du titre (même parent), qui suit sa position,
-- sa taille, son texte, sa couleur et sa transparence. Le texte Roblox du titre est caché
-- (MaxVisibleGraphemes = 0) mais reste la référence : les écrans changent label.Text.
-- Si la police n'a pas une lettre du texte, le titre reste en Sarpanch, avec le dégradé.
local renderers: { [TextLabel]: FailleFont.Renderer } = {}

function UiStyle.neon(label: TextLabel, options: NeonOptions?)
	local o: NeonOptions = options or {}
	local gradient = o.gradient or UiStyle.Gradients.Chrome
	local chrome = new("UIGradient", { Name = "Chrome", Rotation = 90, Color = gradient }, label)
	local renderer = FailleFont.new(gradient)
	renderers[label] = renderer
	local holder = renderer.holder

	local flicker = 1 -- 1 = allumé ; plus bas, le halo s'éteint un instant
	local function sync()
		local supported = FailleFont.supports(label.Text)
		label.MaxVisibleGraphemes = if supported then 0 else -1
		chrome.Enabled = not supported
		holder.AnchorPoint = label.AnchorPoint
		holder.Position = label.Position
		holder.Size = label.Size
		holder.Rotation = label.Rotation
		holder.ZIndex = label.ZIndex
		holder.Visible = supported and label.Visible
		holder.Parent = label.Parent
		if supported then
			renderer.update({
				text = label.Text,
				color = label.TextColor3,
				transparency = label.TextTransparency,
				glow = o.glow or label.TextColor3:Lerp(UiStyle.Colors.Violet, 0.45),
				flicker = flicker,
				align = label.TextXAlignment,
				zIndex = label.ZIndex,
			})
		end
	end
	label.Changed:Connect(sync)
	sync()

	local alive = true
	label.Destroying:Once(function()
		alive = false
		renderers[label] = nil
		renderer.destroy()
	end)
	-- Vacillement : toutes les 4 à 10 s, le halo s'éteint 1 à 3 fois très brièvement.
	task.spawn(function()
		local rng = Random.new()
		while alive do
			task.wait(rng:NextNumber(4, 10))
			for _ = 1, rng:NextInteger(1, 3) do
				if not alive then
					return
				end
				flicker = rng:NextNumber(0.1, 0.4)
				sync()
				task.wait(rng:NextNumber(0.03, 0.09))
				flicker = 1
				if alive then
					sync()
				end
				task.wait(rng:NextNumber(0.05, 0.15))
			end
		end
	end)
end

-- Texte de titre en capitales, écrit avec la police FAILLE et habillé en néon
-- (Sarpanch très gras et penché si la police n'a pas une des lettres).
-- `neon` règle l'habillage (dégradé, halo) ; `false` pour un titre sans habillage.
function UiStyle.title(parent: Instance?, text: string, props: { [string]: any }?, neon: (NeonOptions | false)?): TextLabel
	local label = new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = UiStyle.Fonts.Title,
		Text = UiStyle.upper(text),
		TextColor3 = UiStyle.Colors.Text,
		TextScaled = true,
		ZIndex = 4,
	})
	if props then
		for key, value in props do
			(label :: any)[key] = value
		end
	end
	if neon ~= false then
		UiStyle.neon(label, neon or nil)
	end
	if parent then
		label.Parent = parent
	end
	return label
end

-- Texte courant (lisible).
function UiStyle.text(parent: Instance?, text: string, props: { [string]: any }?): TextLabel
	local label = new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = UiStyle.Fonts.Body,
		Text = text,
		TextColor3 = UiStyle.Colors.Text,
		TextScaled = true,
		ZIndex = 4,
	})
	if props then
		for key, value in props do
			(label :: any)[key] = value
		end
	end
	if parent then
		label.Parent = parent
	end
	return label
end

-- Grésillement (titres seulement) : toutes les 3 à 6 s, deux copies du texte décalées de
-- 2 à 4 px, en bleu et en violet, apparaissent pendant 2 images. S'arrête quand le texte
-- disparaît. Les copies sont faites à chaque secousse, d'après le texte du moment
-- (lettres FAILLE si le titre est écrit avec, sinon le texte Roblox).
function UiStyle.glitch(label: TextLabel, minDelay: number?, maxDelay: number?)
	local function ghost(color: Color3): GuiObject
		local renderer = renderers[label]
		local copy: GuiObject
		if renderer and renderer.holder.Visible then
			copy = renderer.holder:Clone()
			for _, item in copy:GetDescendants() do
				if item:IsA("UIGradient") then
					item:Destroy()
				elseif item:IsA("ImageLabel") then
					if item.Name == "Lettre" then
						item.ImageColor3 = color
						item.ImageTransparency = 0.25
						item.ZIndex = label.ZIndex - 1
					else
						item.Visible = false
					end
				end
			end
		else
			local text = label:Clone()
			text.TextColor3 = color
			text.TextTransparency = 0.25
			text.MaxVisibleGraphemes = -1
			local chrome = text:FindFirstChild("Chrome")
			if chrome then
				chrome:Destroy()
			end
			copy = text
		end
		copy.Name = "Gresillement"
		copy.ZIndex = label.ZIndex - 1
		copy.Visible = false
		copy.Parent = label.Parent
		return copy
	end
	local rng = Random.new()
	task.spawn(function()
		while label.Parent do
			task.wait(rng:NextNumber(minDelay or 3, maxDelay or 6))
			if not label.Parent then
				break
			end
			local blue = ghost(UiStyle.Colors.Blue)
			local violet = ghost(UiStyle.Colors.Violet)
			-- 2 ou 3 secousses très courtes, comme un écran abîmé.
			for _ = 1, rng:NextInteger(2, 3) do
				local dx = rng:NextInteger(2, 4)
				blue.Position = label.Position + UDim2.fromOffset(-dx, rng:NextInteger(-1, 1))
				violet.Position = label.Position + UDim2.fromOffset(dx, rng:NextInteger(-1, 1))
				blue.Visible, violet.Visible = label.Visible, label.Visible
				local offset = rng:NextInteger(-2, 2)
				local base = label.Position
				label.Position = base + UDim2.fromOffset(offset, 0)
				RunService.RenderStepped:Wait()
				RunService.RenderStepped:Wait()
				label.Position = base
				blue.Visible, violet.Visible = false, false
				task.wait(rng:NextNumber(0.04, 0.12))
			end
			blue:Destroy()
			violet:Destroy()
		end
	end)
end

-- Lignes de balayage : des lignes fines et fixes très discrètes, plus une bande claire
-- qui descend lentement. `lineCount` = nombre de lignes fixes (0 pour n'avoir que la bande).
function UiStyle.scanlines(parent: GuiObject, lineCount: number?, period: number?): Frame
	local holder = new("Frame", {
		Name = "Balayage",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		ZIndex = 5,
	}, parent)
	local count = lineCount or 0
	for i = 1, count do
		new("Frame", {
			BackgroundColor3 = UiStyle.Colors.Cyan,
			BackgroundTransparency = 0.95,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0, (i - 0.5) / count),
			Size = UDim2.new(1, 0, 0, 1),
			ZIndex = 5,
		}, holder)
	end
	local band = new("Frame", {
		BackgroundColor3 = UiStyle.Colors.Cyan,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 0.12),
		Position = UDim2.fromScale(0, -0.12),
		ZIndex = 5,
	}, holder)
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.93),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, band)
	local tween = TweenService:Create(
		band,
		TweenInfo.new(period or 4, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Position = UDim2.fromScale(0, 1) }
	)
	tween:Play()
	return holder
end

-- Apparition en glissé : l'objet part de `from` (décalage en pixels) et transparent.
function UiStyle.slideIn(object: GuiObject, from: Vector2?, duration: number?)
	local target = object.Position
	local shift = from or Vector2.new(0, -16)
	object.Position = target + UDim2.fromOffset(shift.X, shift.Y)
	local info = TweenInfo.new(duration or UiStyle.SLIDE_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	TweenService:Create(object, info, { Position = target }):Play()
	if object:IsA("CanvasGroup") then
		object.GroupTransparency = 1
		TweenService:Create(object, info, { GroupTransparency = 0 }):Play()
	end
end

-- Disparition : glisse et s'efface, puis appelle `done` (si donné).
function UiStyle.slideOut(object: GuiObject, to: Vector2?, duration: number?, done: (() -> ())?)
	local shift = to or Vector2.new(0, -16)
	local info = TweenInfo.new(duration or UiStyle.SLIDE_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	local tween = TweenService:Create(object, info, { Position = object.Position + UDim2.fromOffset(shift.X, shift.Y) })
	if object:IsA("CanvasGroup") then
		TweenService:Create(object, info, { GroupTransparency = 1 }):Play()
	end
	if done then
		tween.Completed:Once(done)
	end
	tween:Play()
end

-- Losange (carré tourné de 45°).
function UiStyle.diamond(parent: Instance, size: number, color: Color3, props: { [string]: any }?): Frame
	local frame = new("Frame", {
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Rotation = 45,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		ZIndex = 4,
	})
	if props then
		for key, value in props do
			(frame :: any)[key] = value
		end
	end
	frame.Parent = parent
	return frame
end

-- Hexagone en contour (6 traits), centré dans un cadre de la taille demandée.
-- `size` peut être en pixels (nombre) ou en UDim2. Retourne le cadre, qu'on peut faire tourner.
function UiStyle.hexagon(parent: Instance, size: UDim2, color: Color3, thickness: number?): Frame
	local holder = new("Frame", {
		Name = "Hexagone",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = size,
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		ZIndex = 4,
	}, parent)
	-- Côté d'un hexagone inscrit dans un cercle de rayon 0,5 : 0,5 ; apothème : 0,433.
	for i = 0, 5 do
		local angle = math.rad(60 * i)
		new("Frame", {
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5 + 0.433 * math.cos(angle), 0.5 + 0.433 * math.sin(angle)),
			Size = UDim2.new(0.5, 0, 0, thickness or 2),
			Rotation = 60 * i + 90,
			ZIndex = 4,
		}, holder)
	end
	return holder
end

-- Petites fissures lumineuses (zigzag de traits fins), pour l'usure des grands écrans.
-- Les points sont en fractions d'un carré de la largeur du parent, centré en hauteur
-- (sinon les traits ne se suivraient plus sur un écran large).
function UiStyle.crack(parent: Instance, start: Vector2, segments: number, step: number, color: Color3, seed: number?): Frame
	local holder = new("Frame", {
		Name = "Fissure",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromScale(1, 1),
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
		ZIndex = 1,
	}, parent)
	local rng = Random.new(seed or 1)
	-- `start` est donné en fraction de l'écran : la hauteur est ramenée dans le carré
	-- (écran 16/9 : la hauteur visible fait 0,5625 fois la largeur).
	local point = Vector2.new(start.X, 0.5 + (start.Y - 0.5) * 0.5625)
	local heading = rng:NextNumber(0, math.pi * 2)
	for _ = 1, segments do
		heading += rng:NextNumber(-0.9, 0.9)
		local length = step * rng:NextNumber(0.6, 1.3)
		local nextPoint = point + Vector2.new(math.cos(heading), math.sin(heading)) * length
		local middle = (point + nextPoint) / 2
		new("Frame", {
			BackgroundColor3 = color,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(middle.X, middle.Y),
			Size = UDim2.new(length, 0, 0, 3),
			SizeConstraint = Enum.SizeConstraint.RelativeXX,
			Rotation = math.deg(heading),
			ZIndex = 1,
		}, holder)
		point = nextPoint
	end
	return holder
end

export type Button = {
	root: TextButton,
	label: TextLabel,
	setEnabled: (enabled: boolean) -> (),
}

-- Gros bouton (64 px de haut au moins) : coins coupés, pulsation douce, s'illumine au
-- survol et à la sélection manette, s'enfonce au clic.
function UiStyle.button(parent: Instance?, text: string, onActivate: () -> (), props: { [string]: any }?): Button
	local root = new("TextButton", {
		Name = "Bouton",
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(320, 72),
		Selectable = true,
		ZIndex = 4,
	})
	if props then
		for key, value in props do
			(root :: any)[key] = value
		end
	end
	new("UISizeConstraint", { MinSize = Vector2.new(120, 64) }, root)
	local scale = new("UIScale", { Scale = 1 }, root)
	local fill = UiStyle.cutFill(root, UiStyle.Colors.Blue, 14, 0.55)
	local border = UiStyle.cutBorder(root, UiStyle.Colors.Cyan, 14, 2)
	local label = UiStyle.title(root, text, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -40, 0.42, 0),
		ZIndex = 5,
	})
	-- Le contour sélectionné par défaut de Roblox est remplacé par notre lueur.
	root.SelectionImageObject = new("Frame", { BackgroundTransparency = 1 })

	local hovered = false
	local enabled = true
	local quick = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local function refresh()
		UiStyle.setFill(fill, nil, if not enabled then 0.85 elseif hovered then 0.2 else 0.55)
		UiStyle.setBorderColor(border, if hovered then UiStyle.Colors.Text else UiStyle.Colors.Cyan)
	end

	-- Pulsation : la lueur du contour respire doucement.
	local alive = true
	root.Destroying:Once(function()
		alive = false
	end)
	task.spawn(function()
		local t = 0
		while alive do
			t += RunService.RenderStepped:Wait()
			if not hovered and enabled then
				UiStyle.setFill(fill, nil, 0.55 - 0.12 * (0.5 + 0.5 * math.sin(t * 3)))
			end
		end
	end)

	root.MouseEnter:Connect(function()
		hovered = true
		refresh()
	end)
	root.MouseLeave:Connect(function()
		hovered = false
		refresh()
	end)
	root.SelectionGained:Connect(function()
		hovered = true
		refresh()
	end)
	root.SelectionLost:Connect(function()
		hovered = false
		refresh()
	end)
	root.MouseButton1Down:Connect(function()
		TweenService:Create(scale, quick, { Scale = 0.94 }):Play()
	end)
	local function release()
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	root.MouseButton1Up:Connect(release)
	root.MouseLeave:Connect(release)
	root.Activated:Connect(function()
		if enabled then
			scale.Scale = 0.94
			release()
			onActivate()
		end
	end)

	if parent then
		root.Parent = parent
	end
	return {
		root = root,
		label = label,
		setEnabled = function(value: boolean)
			enabled = value
			root.Active = value
			refresh()
		end,
	}
end

-- Voile plein écran (fondus au noir, flashs).
function UiStyle.overlay(parent: Instance, color: Color3, transparency: number, zIndex: number?): Frame
	return new("Frame", {
		Name = "Voile",
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = zIndex or 50,
	}, parent)
end

-- Appelle `callback` sur l'enfant `name` de `parent` dès qu'il existe (maintenant ou plus tard),
-- sans l'avertissement « attente infinie » de WaitForChild.
function UiStyle.onChild(parent: Instance, name: string, callback: (Instance) -> ())
	local done = false
	local function try(child: Instance)
		if not done and child.Name == name then
			done = true
			callback(child)
		end
	end
	local existing = parent:FindFirstChild(name)
	if existing then
		try(existing)
		return
	end
	local connection: RBXScriptConnection
	connection = parent.ChildAdded:Connect(function(child)
		try(child)
		if done then
			connection:Disconnect()
		end
	end)
end

----------------------------------------------------------------------
-- Style « Enseignes » (docs/NEXUS.md § 7.1) : enseignes au néon du Nexus. Cadre violet
-- arrondi, bandeau plein avec un kanji qui dit la fonction du panneau, action en ambre.
----------------------------------------------------------------------

UiStyle.Neon = {
	Frame = Color3.fromHex("9D7BFF"), -- cadres et bandeaux
	FrameLight = Color3.fromHex("B79BFF"),
	Action = Color3.fromHex("FFB347"), -- bouton principal
	Combat = Color3.fromHex("5CE1FF"), -- esquive, XP, compteurs
	Life = Color3.fromHex("FF6B6B"),
	Gold = Color3.fromHex("FFD23F"), -- or, pastilles
	Night = Color3.fromHex("0A1024"), -- fond des panneaux
	Track = Color3.fromHex("2E3654"), -- fond des barres
	Soft = Color3.fromHex("AEB9DA"),
	Off = Color3.fromHex("6C789E"),
}
UiStyle.Rarity = {
	Commun = Color3.fromHex("C8C8C8"),
	Rare = Color3.fromHex("468CFF"),
	["Épique"] = Color3.fromHex("AA50FF"),
	["Légendaire"] = Color3.fromHex("FFAA28"),
	Mythique = Color3.fromHex("FF3C5A"),
}
UiStyle.Fonts.Label = Font.new(family("BuilderExtended"), Enum.FontWeight.Bold)
UiStyle.Fonts.Kanji = Font.new(family("BuilderSans"), Enum.FontWeight.Bold)

-- Kanji des panneaux : chacun est le mot juste pour la fonction, jamais un décor au hasard.
UiStyle.Kanji = {
	Vague = "波", -- vague (aussi vague d'assaut)
	Vie = "命", -- la vie
	Stats = "能力", -- capacités
	Inventaire = "所持品", -- objets que l'on possède
	Boutique = "店", -- magasin
	Forge = "鍛冶", -- travail du forgeron
	Missions = "任務", -- mission
	Codex = "図鑑", -- encyclopédie illustrée
	Reglages = "設定", -- réglages
	Retour = "帰還", -- retour à la base
}

-- Pictogrammes : planche de 8 × 5 cases de 128 px, deux cases par picto (tube, puis cœur blanc).
local PICTOS_IMAGE = "rbxassetid://118522480869567"
local PICTOS = {
	"agilite", "cristal", "echo", "energie", "epee", "esprit", "esquive", "essence",
	"fer", "feu", "force", "katana", "lance", "or", "vitalite", "contrat",
	"engrenage",
}
function UiStyle.picto(parent: Instance, name: string, color: Color3, props: { [string]: any }?): ImageLabel
	local index = assert(table.find(PICTOS, name), "Pictogramme inconnu : " .. name) - 1
	local function layer(cell: number, tint: Color3): ImageLabel
		return new("ImageLabel", {
			Name = name,
			BackgroundTransparency = 1,
			Image = PICTOS_IMAGE,
			ImageColor3 = tint,
			ImageRectOffset = Vector2.new(cell % 8, cell // 8) * 128,
			ImageRectSize = Vector2.new(128, 128),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
		})
	end
	local tube = layer(index * 2, color)
	for key, value in props or {} do
		(tube :: any)[key] = value
	end
	local core = layer(index * 2 + 1, Color3.new(1, 1, 1))
	core.Name = "Coeur"
	core.ZIndex = tube.ZIndex
	core.Parent = tube
	tube.Parent = parent
	return tube
end

-- Contour nuit : garde un texte lisible sans cadre derrière lui.
function UiStyle.outline(label: TextLabel)
	new("UIStroke", { Color = UiStyle.Neon.Night, Thickness = 2, Transparency = 0.1 }, label)
end

-- Pictogramme sans cadre : son ombre nuit, plus large, le détache d'un décor clair.
function UiStyle.barePicto(parent: Instance, name: string, color: Color3, size: number, center: UDim2): ImageLabel
	local shadow = UiStyle.picto(parent, name, UiStyle.Neon.Night, {
		Name = "Ombre",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = center,
		Size = UDim2.fromOffset(size * 1.15, size * 1.15),
		ZIndex = 3,
	});
	(shadow:FindFirstChild("Coeur") :: ImageLabel).ImageColor3 = UiStyle.Neon.Night
	return UiStyle.picto(parent, name, color, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = center,
		Size = UDim2.fromOffset(size, size),
	})
end

-- Ombre douce derrière un groupe sans cadre : couvre `parent` et se fond autour de lui.
local SHADOW_IMAGE = "rbxassetid://97178255960144" -- bloc blanc flou, 256 px ; son bord est à 64 px
local SHADOW_SCALE = 0.85
function UiStyle.softShadow(parent: Instance): ImageLabel
	local spread = 90 * SHADOW_SCALE -- le fondu commence un peu à l'intérieur du groupe
	return new("ImageLabel", {
		Name = "OmbreDouce",
		BackgroundTransparency = 1,
		Image = SHADOW_IMAGE,
		ImageColor3 = UiStyle.Colors.Void,
		ImageTransparency = 0.5,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(120, 120, 136, 136),
		SliceScale = SHADOW_SCALE,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, spread, 1, spread),
		ZIndex = 0,
	}, parent)
end

function UiStyle.corner(parent: Instance, radius: number)
	new("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

export type Sign = {
	stroke: UIStroke,
	setColor: (color: Color3) -> (),
}

-- Habille un cadre ou un bouton en enseigne : fond nuit, coins arrondis, tube et halo.
function UiStyle.sign(target: GuiObject, radius: number, color: Color3?, thickness: number?): Sign
	target.BackgroundColor3 = UiStyle.Neon.Night
	target.BackgroundTransparency = 0.06
	target.BorderSizePixel = 0
	UiStyle.corner(target, radius)
	local width = thickness or 2.5
	local function tube(parent: Instance, size: number, transparency: number): UIStroke
		return new("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = color or UiStyle.Neon.Frame,
			Thickness = size,
			Transparency = transparency,
		}, parent)
	end
	local stroke = tube(target, width, 0)
	local halo = new("Frame", { Name = "Halo", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0 }, target)
	UiStyle.corner(halo, radius)
	local glow = tube(halo, width + 5, 0.82)
	return {
		stroke = stroke,
		setColor = function(value: Color3)
			stroke.Color = value
			glow.Color = value
		end,
	}
end

-- Kanji empilés de haut en bas, un par ligne.
function UiStyle.kanji(parent: Instance, text: string, size: number, color: Color3, props: { [string]: any }?): TextLabel
	local lines = {}
	for _, code in utf8.codes(text) do
		table.insert(lines, utf8.char(code))
	end
	local options: { [string]: any } = {
		Name = "Kanji",
		FontFace = UiStyle.Fonts.Kanji,
		TextScaled = false,
		TextSize = size,
		TextColor3 = color,
		Size = UDim2.fromScale(1, 1),
	}
	for key, value in props or {} do
		options[key] = value
	end
	return UiStyle.text(parent, table.concat(lines, "\n"), options)
end

-- Bandeau violet à gauche d'une enseigne : arrondi à gauche, droit à droite.
function UiStyle.band(parent: Instance, text: string, width: number, radius: number, size: number): Frame
	local band = new("Frame", {
		Name = "Bandeau",
		BackgroundColor3 = UiStyle.Neon.Frame,
		BorderSizePixel = 0,
		Size = UDim2.new(0, width, 1, 0),
	}, parent)
	UiStyle.corner(band, radius)
	new("Frame", {
		BackgroundColor3 = UiStyle.Neon.Frame,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.5, 1),
	}, band)
	UiStyle.kanji(band, text, size, UiStyle.Neon.Night)
	return band
end

-- Barre aux bouts de travers, taille `width` × `height` en pixels (la pente dépasse un peu de chaque
-- côté). Une bande penchée est un cadre tourné, plus haut que la barre, que le CanvasGroup recoupe en
-- haut et en bas ; un dégradé à bord net enlève les coins haut gauche et bas droit.
-- set : va au remplissage voulu (0 à 1), d'un coup ou avec un TweenInfo.
-- hit : coup reçu, la partie perdue devient claire puis se vide vers la gauche.
export type Bar = {
	holder: Frame,
	set: (ratio: number, info: TweenInfo?) -> (),
	hit: (ratio: number) -> (),
}
local SLOPE = 0.35 -- décalage en X par pixel de hauteur
local LEAN = math.atan(SLOPE)
local OUTLINE = 2
local TRAIL_COLOR = Color3.fromHex("FFE3DC")
local TRAIL = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.22)
function UiStyle.bar(parent: Instance, color: Color3, width: number, height: number, props: { [string]: any }): Bar
	local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(width, height), ZIndex = 4 })
	for key, value in props do
		(holder :: any)[key] = value
	end

	-- Calque de la forme de la barre, agrandi de `grow` pixels. Le dégradé est sur un calque
	-- carré : sur une barre allongée, Roblox le raccourcit à la hauteur de la barre et il
	-- effacerait presque tout.
	local function layer(name: string, grow: number, zIndex: number): CanvasGroup
		local h = height + 2 * grow
		local lean = h * SLOPE
		local w = width + 2 * grow + lean
		local group = new("CanvasGroup", {
			Name = name,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(w, w),
			ZIndex = zIndex,
		}, holder)
		if height >= 20 then -- trop fine, la barre garde ses pointes
			local cut = h * 0.42
			local angle = math.atan(1 + SLOPE)
			local kept = (w * math.cos(angle) + h * math.sin(angle)) / 2 - (cut + lean) * math.cos(angle)
			local edge = 0.5 - kept * math.max(math.cos(angle), math.sin(angle)) / w
			new("UIGradient", {
				Rotation = math.deg(angle),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(edge, 1),
					NumberSequenceKeypoint.new(edge + 0.001, 0),
					NumberSequenceKeypoint.new(1 - edge - 0.001, 0),
					NumberSequenceKeypoint.new(1 - edge, 1),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}, group)
		end
		return new("CanvasGroup", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(w, h),
		}, group)
	end
	local tall = (height + width * math.sin(LEAN)) / math.cos(LEAN) + 20
	-- Place d'une bande penchée qui va de `from` à `to`, en pixels le long de la barre.
	local function span(from: number, to: number): { [string]: any }
		return {
			Position = UDim2.new(0.5, (from + to - width) / 2, 0.5, 0),
			Size = UDim2.fromOffset(math.max(0, to - from) * math.cos(LEAN), tall),
		}
	end
	local function strip(group: CanvasGroup, name: string, stripColor: Color3, from: number, to: number): Frame
		local frame = new("Frame", {
			Name = name,
			BackgroundColor3 = stripColor,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = math.deg(LEAN),
		}, group)
		for key, value in span(from, to) do
			(frame :: any)[key] = value
		end
		return frame
	end

	strip(layer("Contour", OUTLINE, 1), "Fond", UiStyle.Neon.Night, -OUTLINE, width + OUTLINE)
	local body = layer("Barre", 0, 2)
	strip(body, "Fond", UiStyle.Neon.Track, 0, width)
	local trail = strip(body, "Perdu", TRAIL_COLOR, 0, 0)
	local fill = strip(body, "Rempli", color, 0, 0)
	-- Reflet clair en haut du remplissage.
	local shine = new("Frame", {
		Name = "Reflet",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.65,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(height * SLOPE, math.round(height * 0.12)),
		Size = UDim2.fromOffset(0, math.max(1, math.round(height * 0.07))),
		ZIndex = 2,
	}, body)
	holder.Parent = parent

	local current = 0
	local running: { Tween } = {}
	local trailTween: Tween? = nil
	local function setTrail(to: number)
		if trailTween then
			trailTween:Cancel()
			trailTween = nil
		end
		for key, value in span(0, to) do
			(trail :: any)[key] = value
		end
	end
	local function set(ratio: number, info: TweenInfo?)
		for _, tween in running do
			tween:Cancel()
		end
		running = {}
		if not info then
			setTrail(0)
		end
		current = math.clamp(ratio, 0, 1)
		local goals: { [Instance]: { [string]: any } } = {
			[fill] = span(0, width * current),
			[shine] = { Size = UDim2.new(0, width * current, 0, shine.Size.Y.Offset) },
		}
		for object, goal in goals do
			if info then
				local tween = TweenService:Create(object, info, goal)
				table.insert(running, tween)
				tween:Play()
			else
				for key, value in goal do
					(object :: any)[key] = value
				end
			end
		end
	end
	local function hit(ratio: number)
		-- Coups rapprochés : la partie claire part de là où elle en était.
		local from = math.max(width * current, trail.Size.X.Offset / math.cos(LEAN))
		set(ratio)
		setTrail(from)
		local tween = TweenService:Create(trail, TRAIL, span(0, width * current))
		trailTween = tween
		tween:Play()
	end
	return { holder = holder, set = set, hit = hit }
end

-- Pastille de touche, au coin bas droit d'une case.
function UiStyle.keyBadge(parent: Instance, color: Color3): TextLabel
	local badge = new("Frame", {
		Name = "Touche",
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -8, 1, -6),
		Size = UDim2.fromOffset(28, 26),
		ZIndex = 8,
	}, parent)
	UiStyle.corner(badge, 8)
	return UiStyle.text(badge, "", {
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = UiStyle.Neon.Night,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -4, 0, 17),
		ZIndex = 9,
	})
end

-- Garde une interface à la bonne taille sur tous les écrans (maquettes faites en 1600 × 900).
function UiStyle.fitScale(parent: Instance): UIScale
	local scale = new("UIScale", {}, parent)
	local camera = workspace.CurrentCamera
	local function fit()
		local size = camera.ViewportSize
		scale.Scale = math.clamp(math.min(size.X / 1500, size.Y / 840), 0.58, 1.2) -- plus petit, on ne lit plus
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
	return scale
end

-- Appelle `callback` maintenant, puis à chaque changement de clavier / manette / tactile.
function UiStyle.onInputKind(callback: (kind: Enum.PreferredInput) -> ())
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		callback(UserInputService.PreferredInput)
	end)
	callback(UserInputService.PreferredInput)
end

-- Nom de la touche tel qu'il est écrit sur le clavier du joueur (Q devient A en AZERTY).
function UiStyle.keyName(key: Enum.KeyCode): string
	local name = UserInputService:GetStringForKeyCode(key)
	return if name ~= "" then name else key.Name
end

return UiStyle
