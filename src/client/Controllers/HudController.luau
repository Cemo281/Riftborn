--!strict
--[[
	HudController

	Interface de combat, style « Enseignes » (UiStyle, docs/NEXUS.md § 7.3) :
	- en haut au centre : enseigne VAGUE 7 avec le nombre d'ennemis restants, ou le compte à
	  rebours avant la vague suivante ; dessous, le nom et la vie du boss s'il y en a un ;
	- en bas au centre, partout (Nexus compris) : niveau, vie, XP et or. La vie remplace la barre
	  de Roblox ; XP et or arrivent par `PlayerDataChanged` ; le niveau qui monte fait gonfler le
	  chiffre et annonce « NIVEAU SUPÉRIEUR » ; les gains (+XP, +or) défilent au-dessus ;
	- en haut à droite, pendant la mission : « Rentrer au Nexus », puis confirmation (Oui / Non) ;
	  le client envoie seulement la demande (ReturnToNexus), le serveur décide ;
	- barre de PV au-dessus des ennemis ;
	- défaite : grand MISSION ÉCHOUÉE en rouge, la vague atteinte et « Retour au Nexus… ».

	Le HUD des vagues est caché au Nexus : il s'affiche quand l'attribut `Zone` du joueur vaut
	"Mission", ou, sans attribut (avant les portails de mission), dès qu'une partie est en cours.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local HudController = {}

local Colors = UiStyle.Colors
local Neon = UiStyle.Neon
local new = UiStyle.new
local player = Players.LocalPlayer
local WAVE_FRAME_IMAGE = "rbxassetid://113779675373694"

-- Ajoute un nom et une barre de PV au-dessus de la tête d'un ennemi.
-- L'interface n'existe que chez ce joueur : le serveur ne la voit pas.
local function addHealthBar(model: Instance)
	if not model:IsA("Model") then
		return
	end
	-- Un ennemi apparu loin n'a pas encore son corps chez ce joueur (streaming) : on attend qu'il
	-- arrive, sans limite de temps, tant que l'ennemi existe.
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local head = model:FindFirstChild("Head")
	while model.Parent and not (humanoid and head) do
		task.wait(0.25)
		humanoid = model:FindFirstChildOfClass("Humanoid")
		head = model:FindFirstChild("Head")
	end
	if not (humanoid and head and head:IsA("BasePart")) or not model.Parent or model:FindFirstChild("HealthBar") then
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
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, background)

	-- Traînée blanche qui rattrape la barre rouge : on voit ce que le coup vient d'enlever.
	local trail = new("Frame", {
		BackgroundColor3 = Colors.Text,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, background)
	local fill = new("Frame", {
		BackgroundColor3 = Neon.Life,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, background)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, trail)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)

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

-- Barre du boss, sous l'enseigne de la vague : suit le premier boss vivant.
local function createBossBar(parent: Instance)
	local holder = new("Frame", {
		Name = "Boss",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 98),
		Size = UDim2.fromOffset(354, 32),
		Visible = false,
	}, parent)
	local bar = UiStyle.bar(holder, Neon.Life, 342, 30, {
		Name = "Vie",
		Position = UDim2.fromOffset(6, 1),
	})
	local name = UiStyle.text(holder, "", {
		Name = "Nom",
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = Color3.new(1, 1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -28, 0, 20),
		ZIndex = 6,
	})
	new("UIStroke", { Color = Neon.Night, Thickness = 2, Transparency = 0.2 }, name)

	local bosses: { [Humanoid]: string } = {}
	local shown: Humanoid? = nil
	local shownHealth = 0
	local function update()
		local before = shown
		if not (shown and bosses[shown] and shown.Health > 0) then
			shown = nil
			for humanoid in bosses do
				if humanoid.Health > 0 then
					shown = humanoid
					break
				end
			end
			if shown then
				name.Text = UiStyle.upper(bosses[shown])
			end
		end
		holder.Visible = shown ~= nil
		if shown then
			local ratio = shown.Health / shown.MaxHealth
			if shown ~= before then
				bar.set(ratio)
			elseif shown.Health < shownHealth then
				bar.hit(ratio)
			else
				bar.set(ratio, TweenInfo.new(0.2))
			end
			shownHealth = shown.Health
		end
	end
	local function watch(model: Instance)
		if not model:GetAttribute("IsBoss") then
			return
		end
		-- Le corps d'un ennemi lointain arrive parfois plus tard (streaming).
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		while model.Parent and not humanoid do
			task.wait(0.25)
			humanoid = model:FindFirstChildOfClass("Humanoid")
		end
		if not humanoid or not model.Parent then
			return
		end
		bosses[humanoid] = model.Name
		humanoid.HealthChanged:Connect(update)
		model.AncestryChanged:Connect(function()
			if not model.Parent then
				bosses[humanoid] = nil
				update()
			end
		end)
		update()
	end
	UiStyle.onChild(workspace, "Enemies", function(enemies)
		enemies.ChildAdded:Connect(watch)
		for _, model in enemies:GetChildren() do
			task.spawn(watch, model)
		end
	end)
end

local function createWaveHud()
	local screen = new("ScreenGui", {
		Name = "WaveHud",
		ResetOnSpawn = false, -- garde l'interface quand le joueur réapparaît
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
		-- Tout en haut, à la hauteur de la barre de Roblox (le centre y est libre).
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	})

	-- Bloc du haut : enseigne « VAGUE 7 | 12 » et barre du boss dessous.
	local top = new("Frame", {
		Name = "Haut",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromOffset(430, 130),
		Visible = false,
	}, screen)
	UiStyle.fitScale(top)
	local waveBox = new("Frame", {
		Name = "Vague",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(430, 92),
		BackgroundTransparency = 1,
	}, top)
	-- Cadre fendu en deux par la faille, avec son kanji 波. L'image dépasse pour la lueur.
	new("ImageLabel", {
		Name = "Cadre",
		BackgroundTransparency = 1,
		Image = WAVE_FRAME_IMAGE,
		Position = UDim2.fromOffset(-60, -46),
		Size = UDim2.fromOffset(550, 184),
	}, waveBox)
	local waveTitle = UiStyle.title(waveBox, "Vague", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 108, 0.5, 0),
		Size = UDim2.fromOffset(236, 38),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { gradient = UiStyle.Gradients.Enseigne, glow = Neon.Frame })
	-- Fond sombre sous le nombre : sans lui, la lumière de la fente le barre.
	local infoShade = new("Frame", {
		Name = "FondInfo",
		BackgroundColor3 = Color3.fromHex("0E0A22"),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -46, 0.5, 0),
		Size = UDim2.fromOffset(92, 30),
		ZIndex = 2,
	}, waveBox)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0),
			NumberSequenceKeypoint.new(0.75, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, infoShade)
	-- Combat : ennemis restants. Pause : secondes avant la vague suivante.
	local info = UiStyle.text(waveBox, "", {
		Name = "Info",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -46, 0.5, 0),
		Size = UDim2.fromOffset(66, 34),
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = Neon.Combat,
	})
	UiStyle.outline(info)
	createBossBar(top)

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

	-- « Rentrer au Nexus », sous le bouton Réglages : un bouton, puis une confirmation pour éviter un
	-- clic par erreur.
	local returnRemote = Remotes.get("ReturnToNexus")
	local back = new("Frame", {
		Name = "Rentrer",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 4),
		Size = UDim2.fromOffset(214, 168), -- le haut est la place de Réglages (TabsController)
		Visible = false,
	}, screen)
	UiStyle.fitScale(back)
	local function textButton(name: string, text: string, x: number, width: number, color: Color3, onClick: () -> ()): TextButton
		local button = new("TextButton", {
			Name = name,
			Text = "",
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Position = UDim2.fromOffset(x, 108),
			Size = UDim2.fromOffset(width, 60),
		}, back)
		local label = UiStyle.text(button, text, {
			Name = "Nom",
			FontFace = UiStyle.Fonts.Label,
			TextColor3 = color,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -10, 0, 22),
		})
		UiStyle.outline(label)
		local function hover(on: boolean)
			return function()
				label.TextColor3 = if on then Neon.Combat else color
			end
		end
		button.MouseEnter:Connect(hover(true))
		button.MouseLeave:Connect(hover(false))
		button.SelectionGained:Connect(hover(true))
		button.SelectionLost:Connect(hover(false))
		button.Activated:Connect(onClick)
		return button
	end
	local showConfirm: (on: boolean) -> ()
	local ask = textButton("Demander", "Rentrer au Nexus", 0, 214, Color3.new(1, 1, 1), function()
		showConfirm(true)
	end)
	local askLabel = ask:FindFirstChild("Nom") :: TextLabel
	askLabel.TextXAlignment = Enum.TextXAlignment.Right
	askLabel.Position = UDim2.new(0.5, -23, 0.5, 0)
	askLabel.Size = UDim2.new(1, -46, 0, 22)
	UiStyle.outline(UiStyle.kanji(ask, UiStyle.Kanji.Retour, 22, Neon.FrameLight, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0), -- sous le bouton Réglages
		Size = UDim2.fromOffset(28, 52),
	}))
	local yes = textButton("Oui", "Oui", 0, 102, Neon.Action, function()
		showConfirm(false)
		returnRemote:FireServer()
	end)
	local no = textButton("Non", "Non", 112, 102, Color3.new(1, 1, 1), function()
		showConfirm(false)
	end)
	local question = UiStyle.text(back, "Quitter la mission ?", {
		Name = "Question",
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromOffset(0, 176),
		Size = UDim2.new(1, 0, 0, 20),
	})
	new("UIStroke", { Color = Neon.Night, Thickness = 2, Transparency = 0.2 }, question)
	function showConfirm(on: boolean)
		ask.Visible = not on
		yes.Visible = on
		no.Visible = on
		question.Visible = on
	end
	showConfirm(false)

	screen.Parent = player:WaitForChild("PlayerGui")

	local backShown = false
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
				info.Text = ("%d s"):format(secondsLeft)
				info.TextColor3 = Neon.Action
			else
				local left = ReplicatedStorage:GetAttribute("EnemiesLeft") or 0
				info.Text = tostring(left)
				info.TextColor3 = Neon.Combat
			end
		end

		-- « Rentrer au Nexus » : pendant la pause et le combat, mort ou vivant.
		local wantBack = visible and (state == "Pause" or state == "Combat")
		if wantBack ~= backShown then
			backShown = wantBack
			back.Visible = wantBack
			-- La liste des joueurs de Roblox s'ouvre au même endroit et couvrirait le bouton.
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not wantBack)
			showConfirm(false)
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

----------------------------------------------------------------------
-- Joueur : niveau, vie, XP et or, en bas au centre de l'écran
----------------------------------------------------------------------

local MAX_LEVEL = 100

-- XP à gagner pour passer le niveau `level`. La courbe est dans Data/Progression (T3.4) ;
-- en attendant, même formule : arrondi(50 × n^1,5).
local function xpForLevel(level: number): number
	local progression = ReplicatedStorage.Shared.Data:FindFirstChild("Progression")
	local data: any = progression and require(progression :: ModuleScript)
	local fn = data and (data.xpForLevel or data.xpPourNiveau)
	if type(fn) == "function" then
		return fn(level)
	end
	return math.floor(50 * level ^ 1.5 + 0.5)
end

-- 12345 -> « 12 345 » (espace fine insécable entre les milliers).
local function formatNumber(value: number): string
	local digits = tostring(math.floor(math.max(0, value)))
	local groups = {}
	local first = #digits % 3
	if first > 0 then
		table.insert(groups, digits:sub(1, first))
	end
	for i = first + 1, #digits, 3 do
		table.insert(groups, digits:sub(i, i + 2))
	end
	return table.concat(groups, "\u{202F}")
end

-- Barre de vie : suit l'Humanoid du personnage actuel. Vie basse : attribut `VieBasse` du joueur
-- (seulement chez lui), lu ici pour le kanji et par AlertsController pour la lueur rouge.
local LOW_HEALTH = 0.25
local function followHealth(bar: UiStyle.Bar, label: TextLabel)
	local connections: { RBXScriptConnection } = {}
	local function follow(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not (humanoid and humanoid:IsA("Humanoid")) or player.Character ~= character then
			return
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		local lastHealth = 0
		local function update()
			local ratio = if humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
			player:SetAttribute("VieBasse", ratio > 0 and ratio < LOW_HEALTH)
			label.Text = ("%d/%d"):format(math.ceil(humanoid.Health), math.round(humanoid.MaxHealth))
			if humanoid.Health < lastHealth then
				bar.hit(ratio)
			else
				bar.set(ratio, TweenInfo.new(0.2, Enum.EasingStyle.Quad))
			end
			lastHealth = humanoid.Health
		end
		connections = {
			humanoid.HealthChanged:Connect(update),
			humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update),
		}
		update()
	end
	player.CharacterAdded:Connect(follow)
	if player.Character then
		task.spawn(follow, player.Character)
	end
end

local function createProgressionHud()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) -- la vie est dans notre enseigne

	local screen = new("ScreenGui", {
		Name = "ProgressionHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 4,
		Enabled = false, -- montré quand l'écran titre est fermé et les données arrivées
	})

	local root = new("Frame", {
		Name = "Progression",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -28),
		Size = UDim2.fromOffset(540, 90),
	}, screen)
	UiStyle.fitScale(root)
	-- Niveau : grand chiffre en police FAILLE, au milieu du kanji de la vie.
	local LEVEL_CENTER = UDim2.fromOffset(66, 42)
	local KANJI_TRANSPARENCY = 0.6 -- derrière le niveau, qui doit se lire d'abord
	local kanji = UiStyle.kanji(root, UiStyle.Kanji.Vie, 92, Neon.Frame, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = LEVEL_CENTER,
		Size = UDim2.fromOffset(120, 120),
		TextTransparency = KANJI_TRANSPARENCY,
		ZIndex = 1,
	})
	new("UIScale", { Scale = 1.25 }, kanji) -- le texte de Roblox s'arrête à 100 px
	local function kanjiColor(): Color3
		return if player:GetAttribute("VieBasse") then Neon.Life else Neon.Frame
	end
	player:GetAttributeChangedSignal("VieBasse"):Connect(function()
		TweenService:Create(kanji, TweenInfo.new(0.3), { TextColor3 = kanjiColor() }):Play()
	end)
	local levelBox = new("Frame", {
		Name = "Niveau",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = LEVEL_CENTER,
		Size = UDim2.fromOffset(110, 60),
	}, root)
	local levelScale = new("UIScale", { Scale = 1 }, levelBox)
	local levelLabel = UiStyle.title(levelBox, "1", {
		Name = "Valeur",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 0, 0, 54),
	}, { gradient = UiStyle.Gradients.Enseigne, glow = Neon.Frame })

	local healthBar = UiStyle.bar(root, Neon.Life, 280, 26, {
		Name = "Vie",
		Position = UDim2.fromOffset(136, 14),
	})
	local healthText = UiStyle.text(root, "", {
		Name = "VieTexte",
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(437, 19),
		Size = UDim2.fromOffset(98, 18),
	})
	UiStyle.outline(healthText)
	followHealth(healthBar, healthText)
	local xpBar = UiStyle.bar(root, Neon.Combat, 280, 12, {
		Name = "BarreXP",
		Position = UDim2.fromOffset(124, 55), -- dans le prolongement de la pente de la vie
	})
	UiStyle.barePicto(root, "or", Neon.Gold, 32, UDim2.fromOffset(448, 62))
	local goldText = UiStyle.text(root, "0", {
		Name = "Or",
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = Neon.Gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(466, 53),
		Size = UDim2.fromOffset(72, 18),
	})
	UiStyle.outline(goldText)

	-- Gains : « +12 XP  +5 » au-dessus de la barre. Un nouveau gain pousse l'ancien vers le haut.
	local gains = new("Frame", { Name = "Gains", BackgroundTransparency = 1, Position = UDim2.fromOffset(326, -30), Size = UDim2.fromOffset(170, 24) }, root)
	local lastGain: CanvasGroup? = nil
	local function showGain(xp: number, gold: number)
		if lastGain and lastGain.Parent then
			TweenService:Create(lastGain, TweenInfo.new(0.2), {
				Position = UDim2.fromOffset(0, -26),
				GroupTransparency = 0.5,
			}):Play()
		end
		for _, old in gains:GetChildren() do
			if old ~= lastGain then
				old:Destroy()
			end
		end
		local row = new("CanvasGroup", { Name = "Gain", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, gains)
		lastGain = row
		local function amount(text: string, color: Color3, x: number, width: number)
			UiStyle.outline(UiStyle.text(row, text, {
				FontFace = UiStyle.Fonts.Label,
				TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(x, 3),
				Size = UDim2.fromOffset(width, 18),
			}))
		end
		if xp > 0 then
			amount(("+%d XP"):format(xp), Neon.Combat, 2, 84)
		end
		if gold > 0 then
			UiStyle.barePicto(row, "or", Neon.Gold, 20, UDim2.fromOffset(100, 12))
			amount(("+%d"):format(gold), Neon.Gold, 114, 54)
		end
		UiStyle.slideIn(row, Vector2.new(0, 14), 0.2)
		task.delay(1.8, function()
			if row.Parent then
				TweenService:Create(row, TweenInfo.new(0.4), { GroupTransparency = 1 }):Play()
				task.wait(0.4)
				row:Destroy()
			end
		end)
	end

	-- Annonce « NIVEAU SUPÉRIEUR » au-dessus de la barre.
	local banner = UiStyle.title(screen, "Niveau supérieur", {
		Name = "NiveauSuperieur",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -190),
		Size = UDim2.fromOffset(360, 34),
		Visible = false,
	}, { gradient = UiStyle.Gradients.Enseigne, glow = Neon.Frame })

	screen.Parent = player:WaitForChild("PlayerGui")

	local shownLevel: number? = nil
	local shownXp, shownGold = 0, 0
	local shownRatio = 0 -- remplissage voulu de la barre d'XP
	local bannerToken = 0

	local function levelUp()
		-- Le chiffre gonfle puis revient, le kanji flashe, l'annonce glisse puis s'efface.
		levelScale.Scale = 1.7
		TweenService:Create(levelScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
		kanji.TextColor3 = Color3.new(1, 1, 1)
		kanji.TextTransparency = 0
		TweenService:Create(kanji, TweenInfo.new(0.6), {
			TextColor3 = kanjiColor(),
			TextTransparency = KANJI_TRANSPARENCY,
		}):Play()
		bannerToken += 1
		local token = bannerToken
		banner.Position = UDim2.new(0.5, 0, 1, -190)
		banner.TextTransparency = 0
		banner.Visible = true
		UiStyle.slideIn(banner, Vector2.new(0, 18), 0.35)
		task.delay(2.2, function()
			if token ~= bannerToken then
				return
			end
			local fade = TweenService:Create(banner, TweenInfo.new(0.5), { TextTransparency = 1 })
			fade.Completed:Once(function()
				if token == bannerToken then
					banner.Visible = false
				end
			end)
			fade:Play()
		end)
	end

	local function show(data: any)
		if type(data) ~= "table" then
			return
		end
		local level = tonumber(data.level) or 1
		local xp = tonumber(data.xp) or 0
		local gold = tonumber(data.gold) or 0

		levelLabel.Text = tostring(level)
		goldText.Text = formatNumber(gold)
		local ratio: number
		if level >= MAX_LEVEL then
			ratio = 1
		else
			local needed = xpForLevel(level)
			ratio = if needed > 0 then math.clamp(xp / needed, 0, 1) else 0
		end

		if shownLevel then
			local xpGain = xp - shownXp
			for passed = shownLevel, level - 1 do
				xpGain += xpForLevel(passed)
			end
			if xpGain > 0 or gold > shownGold then
				showGain(xpGain, gold - shownGold)
			end
		end
		shownXp, shownGold = xp, gold

		shownRatio = ratio
		if shownLevel and level > shownLevel then
			-- La barre finit de se remplir, puis repart du début du nouveau niveau.
			xpBar.set(1, TweenInfo.new(0.18))
			task.delay(0.2, function()
				xpBar.set(0)
				-- La valeur du moment : un autre ennemi a pu mourir entre-temps.
				xpBar.set(shownRatio, TweenInfo.new(0.35, Enum.EasingStyle.Quad))
			end)
			levelUp()
		else
			xpBar.set(ratio, TweenInfo.new(0.35, Enum.EasingStyle.Quad))
		end
		shownLevel = level
	end

	local received = false
	local function updateVisible()
		-- Caché aussi sous un écran qui prend toute la place (ScreenKit).
		screen.Enabled = received
			and player:GetAttribute("TitreFerme") == true
			and player:GetAttribute("EcranOuvert") == nil
	end
	player:GetAttributeChangedSignal("TitreFerme"):Connect(updateVisible)
	player:GetAttributeChangedSignal("EcranOuvert"):Connect(updateVisible)

	Remotes.get("PlayerDataChanged").OnClientEvent:Connect(function(data)
		received = true
		show(data)
		updateVisible()
	end)
end

function HudController.init()
	createWaveHud()
	createProgressionHud()

	local enemies = workspace:WaitForChild("Enemies")
	enemies.ChildAdded:Connect(addHealthBar)
	for _, model in enemies:GetChildren() do
		task.spawn(addHealthBar, model)
	end
end

return HudController
