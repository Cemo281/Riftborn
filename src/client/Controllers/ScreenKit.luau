--!strict
--[[
	ScreenKit

	Pièces communes des écrans « Enseignes » qui prennent tout l'écran, sans panneau (Stats, Forge) :
	voile, textes d'une ligne, formes aux bouts de travers, échelle, et le reste de l'interface
	caché tant qu'un écran est ouvert.

	L'écran ouvert est dans l'attribut `EcranOuvert` du joueur ; un seul à la fois.
]]

local Players = game:GetService("Players")

local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local ScreenKit = {}

local Neon = UiStyle.Neon
local new = UiStyle.new
local player = Players.LocalPlayer

ScreenKit.TEXT = Color3.fromHex("C9D2EE")

-- Interface cachée tant qu'un écran est ouvert (HudController s'occupe de la vie lui-même).
local HIDDEN = { "WaveHud", "DashCooldown", "BarreArmes", "Reglages", "Onglets" }
local hidden: { ScreenGui } = {}

-- Pas pendant l'écran titre ni une scène du vaisseau, qui cachent aussi l'interface : elle
-- revient quand ils sont finis.
local function restoreOthers()
	if player:GetAttribute("EcranOuvert") ~= nil or player:GetAttribute("TitreFerme") ~= true then
		return
	end
	for _, gui in hidden do
		gui.Enabled = true
	end
	table.clear(hidden)
end
player:GetAttributeChangedSignal("TitreFerme"):Connect(restoreOthers)

-- Note l'écran ouvert et cache le reste ; `nil` : plus d'écran, le reste revient.
function ScreenKit.setCurrent(name: string?)
	player:SetAttribute("EcranOuvert", name)
	if name == nil then
		restoreOthers()
		return
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	for _, other in HIDDEN do
		local gui = playerGui and playerGui:FindFirstChild(other)
		if gui and gui:IsA("ScreenGui") and gui.Enabled then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
end

-- Un écran peut-il s'ouvrir ? Pas pendant l'écran titre, ni par-dessus un autre.
function ScreenKit.canOpen(): boolean
	return player:GetAttribute("TitreFerme") == true and player:GetAttribute("EcranOuvert") == nil
end

-- Voile sur tout l'écran, plus léger sur les côtés ; il arrête les clics vers le jeu.
function ScreenKit.veil(parent: Instance): Frame
	local veil = new("Frame", {
		Name = "Voile",
		Active = true,
		BackgroundColor3 = Neon.Night,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 300, 1, 300), -- dépasse sous l'encoche et la barre de Roblox
	}, parent)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(0.35, 0.1),
			NumberSequenceKeypoint.new(0.65, 0.1),
			NumberSequenceKeypoint.new(1, 0.4),
		}),
	}, veil)
	return veil
end

-- Échelle qui fait tenir un contenu de `size` pixels dans l'écran.
function ScreenKit.fit(screen: ScreenGui, size: Vector2, touch: boolean): number
	local space = screen.AbsoluteSize
	return math.clamp(math.min((space.X - 12) / size.X, (space.Y - (if touch then 8 else 60)) / size.Y), 0.4, 1.2)
end

-- Texte d'une ligne, aussi large que ses lettres.
function ScreenKit.line(parent: Instance, text: string, size: number, color: Color3, props: { [string]: any }?): TextLabel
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

-- Un mot et son kanji, côte à côte. Renvoie la ligne, le mot et le kanji.
function ScreenKit.lineWithKanji(parent: Instance, text: string, kanji: string, size: number, color: Color3, tint: Color3): (Frame, TextLabel, TextLabel)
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
	local label = ScreenKit.line(row, text, size, color, { Name = "Nom", LayoutOrder = 1 })
	local sign = ScreenKit.line(row, kanji, size, tint, { Name = "Kanji", FontFace = UiStyle.Fonts.Kanji, LayoutOrder = 2 })
	return row, label, sign
end

-- Survol à la souris et choix à la manette, même effet.
function ScreenKit.onHover(button: GuiButton, callback: (on: boolean) -> ())
	button.SelectionImageObject = new("Frame", { BackgroundTransparency = 1 })
	for signal, on in { MouseEnter = true, MouseLeave = false, SelectionGained = true, SelectionLost = false } do
		(button :: any)[signal]:Connect(function()
			callback(on)
		end)
	end
end

-- Forme aux bouts de travers, comme la barre de vie : une bande penchée que le cadre recoupe.
-- Renvoie la bande (sa couleur) et de quoi suivre la taille du parent.
local SLOPE = 0.35
function ScreenKit.slanted(parent: Instance, inset: number, zIndex: number): (Frame, (size: Vector2) -> ())
	local group = new("CanvasGroup", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, inset),
		Size = UDim2.new(1, 0, 1, -2 * inset),
		ZIndex = zIndex,
	}, parent)
	local lean = math.atan(SLOPE)
	local strip = new("Frame", {
		Name = "Bande",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = math.deg(lean),
	}, group)
	return strip, function(size)
		local width = size.X - size.Y * SLOPE - 2 * inset
		-- Assez haute pour que ses bouts, tournés, sortent toujours du cadre.
		strip.Size = UDim2.fromOffset(width * math.cos(lean), (size.Y + width * math.sin(lean)) / math.cos(lean) + 20)
	end
end

return ScreenKit
