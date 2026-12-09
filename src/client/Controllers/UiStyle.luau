--!strict
--[[
	UiStyle

	Style commun de toutes les interfaces (docs/NEXUS.md § 7.1) : futuriste, apocalyptique
	et animé, tout en bleu électrique et violet. Le rouge est réservé aux dégâts et alertes.

	Ce module ne crée rien tout seul : les controllers l'appellent pour fabriquer
	panneaux, titres, boutons et effets (grésillement, balayage, apparition en glissé).

	Cadres anguleux : Roblox ne sait faire que des coins arrondis. Un cadre « à coins coupés »
	est donc dessiné en pièces (bandes + 4 coins en triangle), voir cutFill.
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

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

-- Habillage néon d'un titre : dégradé chrome dans les lettres, double halo qui vacille
-- parfois comme un vieux tube, reflets rose et cyan décalés de chaque côté.
-- Halo et reflets sont des copies posées à côté du titre (même parent, juste derrière) :
-- une copie enfant passerait devant lui. Elles suivent toutes ses propriétés.
function UiStyle.neon(label: TextLabel, options: NeonOptions?)
	local o: NeonOptions = options or {}
	new("UIGradient", { Name = "Chrome", Rotation = 90, Color = o.gradient or UiStyle.Gradients.Chrome }, label)

	type Layer = { label: TextLabel, alpha: number, dx: number, stroke: UIStroke?, strokeScale: number, halo: boolean }
	local layers: { Layer } = {}
	local function layer(color: Color3?, alpha: number, dx: number, strokeScale: number, strokeAlpha: number): Layer
		local copy = new("TextLabel", { Name = "Neon", BackgroundTransparency = 1 })
		local stroke: UIStroke? = nil
		if strokeScale > 0 then
			stroke = new("UIStroke", { Transparency = strokeAlpha, LineJoinMode = Enum.LineJoinMode.Round }, copy)
		end
		local entry = { label = copy, alpha = alpha, dx = dx, stroke = stroke, strokeScale = strokeScale, halo = color == nil }
		if color then
			copy.TextColor3 = color
		end
		table.insert(layers, entry)
		return entry
	end
	local wide = layer(nil, 0.9, 0, 0.12, 0.88) -- halo large
	layer(nil, 0.65, 0, 0.045, 0.7) -- halo serré
	local pink = layer(UiStyle.Colors.Pink, 0.3, -1, 0, 0) -- reflet rose à gauche
	local cyan = layer(UiStyle.Colors.Cyan, 0.3, 1, 0, 0) -- reflet cyan à droite

	local flicker = 1 -- 1 = allumé ; plus bas, le halo s'éteint un instant
	local function sync()
		local height = label.AbsoluteSize.Y
		local shift = math.clamp(math.round(height * 0.05), 1, 4)
		local glow = o.glow or label.TextColor3:Lerp(UiStyle.Colors.Violet, 0.45)
		-- Petit texte (boutons, badges) : pas de grand halo, reflets plus légers, sinon il devient flou.
		local small = height < 34
		wide.alpha = if small then 1 else 0.9
		pink.alpha = if small then 0.6 else 0.3
		cyan.alpha = pink.alpha
		for _, entry in layers do
			local copy = entry.label
			copy.Text = label.Text
			copy.FontFace = label.FontFace
			copy.TextScaled = label.TextScaled
			copy.TextSize = label.TextSize
			copy.TextXAlignment = label.TextXAlignment
			copy.TextYAlignment = label.TextYAlignment
			copy.AnchorPoint = label.AnchorPoint
			copy.Size = label.Size
			copy.Rotation = label.Rotation
			copy.Visible = label.Visible
			copy.ZIndex = label.ZIndex - 1
			copy.Position = label.Position + UDim2.fromOffset(entry.dx * shift, 0)
			local lit = if entry.halo then flicker else 1
			copy.TextTransparency = 1 - (1 - entry.alpha) * (1 - label.TextTransparency) * lit
			if entry.halo then
				copy.TextColor3 = glow
			end
			if entry.stroke then
				entry.stroke.Color = glow
				entry.stroke.Thickness = math.max(1, height * entry.strokeScale)
			end
			copy.Parent = label.Parent
		end
	end
	label.Changed:Connect(sync)
	sync()

	local alive = true
	label.Destroying:Once(function()
		alive = false
		for _, entry in layers do
			entry.label:Destroy()
		end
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

-- Texte de titre (Sarpanch très gras et penché, en capitales serrées, habillé en néon).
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
-- 2 px, en bleu et en violet, apparaissent pendant 2 images. S'arrête quand le texte disparaît.
function UiStyle.glitch(label: TextLabel, minDelay: number?, maxDelay: number?)
	local function ghost(color: Color3): TextLabel
		local copy = label:Clone()
		copy.Name = "Gresillement"
		copy.TextColor3 = color
		copy.TextTransparency = 0.25
		copy.ZIndex = label.ZIndex - 1
		copy.Visible = false
		copy.Parent = label.Parent
		return copy
	end
	local blue = ghost(UiStyle.Colors.Blue)
	local violet = ghost(UiStyle.Colors.Violet)
	local rng = Random.new()
	task.spawn(function()
		while label.Parent do
			task.wait(rng:NextNumber(minDelay or 3, maxDelay or 6))
			if not label.Parent then
				break
			end
			-- 2 ou 3 secousses très courtes, comme un écran abîmé.
			for _ = 1, rng:NextInteger(2, 3) do
				blue.Text, violet.Text = label.Text, label.Text
				blue.Size, violet.Size = label.Size, label.Size
				blue.AnchorPoint, violet.AnchorPoint = label.AnchorPoint, label.AnchorPoint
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
		end
		blue:Destroy()
		violet:Destroy()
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

return UiStyle
