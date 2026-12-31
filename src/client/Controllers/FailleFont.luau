--!strict
--[[
	FailleFont

	Écrit un texte avec la police sur mesure FAILLE (lettres en images, voir
	tools/police_faille.py et FailleGlyphs). Roblox ne sait pas charger de police :
	chaque lettre est une ImageLabel découpée dans une planche.

	Un rendu = un cadre `Faille` qui contient, de l'arrière vers l'avant :
	  - le halo (planche floue, teinte du halo) ;
	  - deux reflets décalés, rose à gauche et cyan à droite ;
	  - les lettres, avec un dégradé (chrome, coucher de soleil…).
	Le texte s'ajuste au cadre comme TextScaled, centré en hauteur.

	Utilisé par UiStyle.neon : on ne l'appelle pas directement depuis les écrans.
]]

local Glyphs = require(script.Parent:WaitForChild("FailleGlyphs"))

local FailleFont = {}

local LINE = 12.4 -- hauteur de ligne en unités (capitale 10 + accents), pour l'ajustement
local MID = 5 -- milieu de la capitale (unités)
local PINK = Color3.fromHex("FF2E9A")
local CYAN = Color3.fromHex("5CE1FF")
local SMALL = 34 -- en dessous (pixels de haut) : pas de halo, reflets plus légers

type Rect = { number }
type Glyph = { adv: number, fill: Rect?, halo: Rect? }
local GLYPHS = Glyphs.glyphs :: { [string]: Glyph }

-- Vrai si toutes les lettres du texte existent dans la police.
function FailleFont.supports(text: string): boolean
	if text == "" then
		return false
	end
	for _, code in utf8.codes(text) do
		if not GLYPHS[utf8.char(code)] then
			return false
		end
	end
	return true
end

-- Le dégradé est donné sur la capitale (0 = haut, 1 = ligne de base) ; l'image d'une
-- lettre est plus haute (place des accents) : on recale les points du dégradé.
local function remap(seq: ColorSequence): ColorSequence
	local rect = (GLYPHS["A"].fill :: Rect)
	local top, height = rect[6], rect[8]
	local t0, t1 = (top - 10) / height, top / height
	local points = { ColorSequenceKeypoint.new(0, seq.Keypoints[1].Value) }
	for _, point in seq.Keypoints do
		local t = t0 + point.Time * (t1 - t0)
		if t > points[#points].Time + 1e-4 and t < 1 - 1e-4 then
			table.insert(points, ColorSequenceKeypoint.new(t, point.Value))
		end
	end
	table.insert(points, ColorSequenceKeypoint.new(1, seq.Keypoints[#seq.Keypoints].Value))
	return ColorSequence.new(points)
end

export type State = {
	text: string,
	color: Color3,
	transparency: number,
	glow: Color3,
	flicker: number, -- 1 = halo allumé ; plus bas, il s'éteint un instant
	align: Enum.TextXAlignment,
	zIndex: number,
}

export type Renderer = {
	holder: Frame,
	update: (state: State) -> (),
	destroy: () -> (),
}

type Piece = { image: ImageLabel, kind: string }

function FailleFont.new(gradient: ColorSequence): Renderer
	local holder = Instance.new("Frame")
	holder.Name = "Faille"
	holder.BackgroundTransparency = 1
	local colors = remap(gradient)
	local pieces: { Piece } = {}
	local layoutKey = ""

	local function image(kind: string, rect: Rect, x: number, y: number, scale: number): ImageLabel
		local label = Instance.new("ImageLabel")
		label.Name = kind
		label.BackgroundTransparency = 1
		label.Image = if kind == "Halo" then Glyphs.HALO_IMAGE else Glyphs.FILL_IMAGE
		label.ImageRectOffset = Vector2.new(rect[1], rect[2])
		label.ImageRectSize = Vector2.new(rect[3], rect[4])
		-- En fraction du cadre : AbsoluteSize compte déjà les UIScale des parents, des pixels
		-- seraient réduits une deuxième fois.
		local size = holder.AbsoluteSize
		label.Position = UDim2.fromScale((x + rect[5] * scale) / size.X, (y - (rect[6] - MID) * scale) / size.Y)
		label.Size = UDim2.fromScale(rect[7] * scale / size.X, rect[8] * scale / size.Y)
		if kind == "Lettre" then
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Color = colors
			g.Parent = label
		end
		label.Parent = holder
		table.insert(pieces, { image = label, kind = kind })
		return label
	end

	local function layout(state: State)
		local size = holder.AbsoluteSize
		local key = state.text .. "|" .. size.X .. "x" .. size.Y .. "|" .. state.align.Name
		if key == layoutKey then
			return
		end
		layoutKey = key
		for _, piece in pieces do
			piece.image:Destroy()
		end
		table.clear(pieces)
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local chars = {}
		local width = 0
		for _, code in utf8.codes(state.text) do
			local glyph = GLYPHS[utf8.char(code)]
			table.insert(chars, glyph)
			width += glyph.adv
		end
		width += Glyphs.GAP * (#chars - 1)
		local scale = math.min(size.Y / LINE, size.X / width)
		local x = if state.align == Enum.TextXAlignment.Left
			then 0
			elseif state.align == Enum.TextXAlignment.Right then size.X - width * scale
			else (size.X - width * scale) / 2
		local y = size.Y / 2
		local shift = math.clamp(math.round(scale * 0.25), 1, 4)
		local small = size.Y < SMALL
		-- couches dans l'ordre d'affichage : halo, reflets, lettres
		local pen = x
		for _, glyph in chars do
			if glyph.halo and not small then
				image("Halo", glyph.halo, pen, y, scale)
			end
			pen += (glyph.adv + Glyphs.GAP) * scale
		end
		for _, side in { { "Rose", -shift }, { "Cyan", shift } } do
			pen = x
			for _, glyph in chars do
				if glyph.fill then
					image(side[1] :: string, glyph.fill, pen + (side[2] :: number), y, scale)
				end
				pen += (glyph.adv + Glyphs.GAP) * scale
			end
		end
		pen = x
		for _, glyph in chars do
			if glyph.fill then
				image("Lettre", glyph.fill, pen, y, scale)
			end
			pen += (glyph.adv + Glyphs.GAP) * scale
		end
	end

	local current: State? = nil
	local function update(state: State)
		current = state
		layout(state)
		local small = holder.AbsoluteSize.Y < SMALL
		local visible = 1 - state.transparency
		for _, piece in pieces do
			local label = piece.image
			if piece.kind == "Halo" then
				label.ImageColor3 = state.glow
				label.ImageTransparency = 1 - 0.8 * visible * state.flicker
				label.ZIndex = state.zIndex
			elseif piece.kind == "Lettre" then
				label.ImageColor3 = state.color
				label.ImageTransparency = state.transparency
				label.ZIndex = state.zIndex + 1
			else
				label.ImageColor3 = if piece.kind == "Rose" then PINK else CYAN
				label.ImageTransparency = 1 - (if small then 0.45 else 0.7) * visible
				label.ZIndex = state.zIndex
			end
		end
	end
	-- La taille réelle n'est connue qu'une fois le cadre affiché : on refait la mise en page.
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if current then
			update(current)
		end
	end)

	return {
		holder = holder,
		update = update,
		destroy = function()
			holder:Destroy()
		end,
	}
end

return FailleFont
