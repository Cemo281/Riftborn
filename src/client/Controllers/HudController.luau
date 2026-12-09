--!strict
--[[
	HudController

	Interface de jeu, dans le style commun (UiStyle, docs/NEXUS.md § 7.3), aussi simple
	qu'avant :
	- en haut au centre : VAGUE 7 dans un petit cadre anguleux, et dessous « 12 ennemis »
	  ou « Vague suivante dans 4 » ;
	- défaite : grand MISSION ÉCHOUÉE en rouge, la vague atteinte et « Retour au Nexus… » ;
	- barre de PV au-dessus des ennemis.

	Le HUD des vagues est caché au Nexus : il s'affiche quand l'attribut `Zone` du joueur vaut
	"Mission", ou, sans attribut (avant les portails de mission), dès qu'une partie est en cours.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local HudController = {}

local Colors = UiStyle.Colors
local new = UiStyle.new
local player = Players.LocalPlayer

-- Ajoute un nom et une barre de PV au-dessus de la tête d'un ennemi.
-- L'interface n'existe que chez ce joueur : le serveur ne la voit pas.
local function addHealthBar(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local humanoid = model:WaitForChild("Humanoid", 5)
	local head = model:WaitForChild("Head", 5)
	if not (humanoid and humanoid:IsA("Humanoid") and head and head:IsA("BasePart")) then
		return
	end

	-- BillboardGui : une interface 2D accrochée à un objet 3D, toujours tournée vers la caméra.
	local gui = new("BillboardGui", {
		Name = "HealthBar",
		Adornee = head,
		Size = UDim2.fromOffset(124, 32),
		StudsOffset = Vector3.new(0, 2.5, 0),
		MaxDistance = 100,
		AlwaysOnTop = true,
		LightInfluence = 0,
	})

	UiStyle.text(gui, UiStyle.upper(model.Name), {
		Size = UDim2.fromScale(1, 0.5),
		FontFace = UiStyle.Fonts.BodyBold,
		TextStrokeTransparency = 0.4,
		TextStrokeColor3 = Colors.Void,
	})

	local background = new("Frame", {
		BackgroundColor3 = Colors.Void,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0, 0.62),
		Size = UDim2.fromScale(1, 0.3),
	}, gui)
	new("UIStroke", { Color = Colors.Cyan, Thickness = 1, Transparency = 0.35 }, background)

	-- Traînée blanche qui rattrape la barre rouge : on voit ce que le coup vient d'enlever.
	local trail = new("Frame", {
		BackgroundColor3 = Colors.Text,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, background)
	local fill = new("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, background)
	new("UIGradient", {
		Color = ColorSequence.new(Colors.Danger, Colors.Magenta),
	}, fill)

	local function update()
		local ratio = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
		fill.Size = UDim2.fromScale(ratio, 1)
		TweenService:Create(trail, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.15), {
			Size = UDim2.fromScale(ratio, 1),
		}):Play()
		gui.Enabled = ratio > 0 -- on cache la barre à la mort
	end
	humanoid.HealthChanged:Connect(update)
	update()

	gui.Parent = model -- détruit avec l'ennemi
end

-- Le HUD des vagues est-il visible pour ce joueur ?
local function waveHudVisible(state: any): boolean
	local zone = player:GetAttribute("Zone")
	if zone == nil then
		return state == "Pause" or state == "Combat" or state == "Defaite"
	end
	return zone == "Mission" and state ~= "Attente"
end

local function createWaveHud()
	local screen = new("ScreenGui", {
		Name = "WaveHud",
		ResetOnSpawn = false, -- garde l'interface quand le joueur réapparaît
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
	})

	-- Bloc du haut : cadre « VAGUE 7 » et ligne d'information dessous.
	local top = new("Frame", {
		Name = "Haut",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(260, 84),
		Visible = false,
	}, screen)
	local waveBox, waveContent = UiStyle.panel(top, {
		name = "Vague",
		size = UDim2.fromOffset(210, 48),
		position = UDim2.fromScale(0.5, 0),
		anchor = Vector2.new(0.5, 0),
		cut = 11,
	})
	local waveTitle = UiStyle.title(waveContent, "Vague", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -28, 0, 22),
	})
	UiStyle.glitch(waveTitle, 6, 12)
	-- Petits losanges de part et d'autre du cadre.
	UiStyle.diamond(top, 6, Colors.Violet, { Position = UDim2.new(0.5, -118, 0, 24) })
	UiStyle.diamond(top, 6, Colors.Violet, { Position = UDim2.new(0.5, 118, 0, 24) })

	local info = UiStyle.text(top, "", {
		Name = "Info",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 54),
		Size = UDim2.new(1, 0, 0, 20),
		FontFace = UiStyle.Fonts.BodyBold,
		TextStrokeTransparency = 0.5,
		TextStrokeColor3 = Colors.Void,
	})

	-- Écran de défaite.
	local defeat = new("Frame", {
		Name = "Defaite",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, screen)
	-- Le voile remonte sous la barre de Roblox (le ScreenGui commence en dessous).
	local defeatShade = new("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, -80),
		Size = UDim2.new(1, 0, 1, 80),
	}, defeat)
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Colors.Void, Color3.fromRGB(60, 8, 24)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.5, 0.5),
			NumberSequenceKeypoint.new(1, 0.15),
		}),
	}, defeatShade)
	local defeatTitle = UiStyle.title(defeat, "Mission échouée", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.62, 0.09),
		TextColor3 = Colors.Danger,
	})
	new("UIStroke", { Color = Color3.fromRGB(120, 10, 40), Thickness = 3, Transparency = 0.3 }, defeatTitle)
	UiStyle.glitch(defeatTitle, 0.8, 2)
	local defeatWave = UiStyle.text(defeat, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.4, 0.04),
		FontFace = UiStyle.Fonts.BodyBold,
	})
	local defeatBack = UiStyle.text(defeat, "Retour au Nexus…", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.555),
		Size = UDim2.fromScale(0.4, 0.03),
		TextColor3 = Colors.Muted,
	})
	TweenService:Create(
		defeatBack,
		TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ TextTransparency = 0.6 }
	):Play()

	screen.Parent = player:WaitForChild("PlayerGui")

	local shownWave = -1
	local topShown = false
	local defeatShown = false

	local function update()
		local state = ReplicatedStorage:GetAttribute("WaveState")
		local wave = ReplicatedStorage:GetAttribute("Wave") or 0
		local visible = waveHudVisible(state)

		-- Bloc du haut : pendant la pause et le combat.
		local wantTop = visible and (state == "Pause" or state == "Combat")
		if wantTop ~= topShown then
			topShown = wantTop
			top.Visible = wantTop
			if wantTop then
				shownWave = -1 -- relance l'animation d'entrée
			end
		end
		if wantTop then
			if wave ~= shownWave then
				shownWave = wave
				waveTitle.Text = UiStyle.upper(("Vague %d"):format(wave))
				waveBox.Position = UDim2.fromScale(0.5, 0)
				UiStyle.slideIn(waveBox, Vector2.new(0, -20), 0.3)
			end
			if state == "Pause" then
				local endsAt = ReplicatedStorage:GetAttribute("WaveEndsAt") or 0
				local secondsLeft = math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
				info.Text = ("Vague suivante dans %d"):format(secondsLeft)
				info.TextColor3 = Colors.Cyan
			else
				local left = ReplicatedStorage:GetAttribute("EnemiesLeft") or 0
				info.Text = if left == 1 then "1 ennemi" else ("%d ennemis"):format(left)
				info.TextColor3 = Colors.Text
			end
		end

		-- Défaite.
		local wantDefeat = visible and state == "Defaite"
		if wantDefeat ~= defeatShown then
			defeatShown = wantDefeat
			defeat.Visible = wantDefeat
			if wantDefeat then
				defeatWave.Text = ("Vague atteinte : %d"):format(wave)
				defeatTitle.Position = UDim2.fromScale(0.5, 0.4)
				UiStyle.slideIn(defeatTitle, Vector2.new(0, -24), 0.4)
			end
		end
	end

	ReplicatedStorage.AttributeChanged:Connect(update)
	player:GetAttributeChangedSignal("Zone"):Connect(update)
	update()

	-- Compte à rebours : mis à jour 5 fois par seconde.
	task.spawn(function()
		while screen.Parent do
			if topShown then
				update()
			end
			task.wait(0.2)
		end
	end)
end

function HudController.init()
	createWaveHud()

	local enemies = workspace:WaitForChild("Enemies")
	enemies.ChildAdded:Connect(addHealthBar)
	for _, model in enemies:GetChildren() do
		task.spawn(addHealthBar, model)
	end
end

return HudController
