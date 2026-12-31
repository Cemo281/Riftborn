--!strict
--[[
	HudController

	Interface de jeu, dans le style commun (UiStyle, docs/NEXUS.md § 7.3), aussi simple
	qu'avant :
	- en haut au centre : VAGUE 7 dans un petit cadre anguleux, et dessous « 12 ennemis »
	  ou « Vague suivante dans 4 » ;
	- défaite : grand MISSION ÉCHOUÉE en rouge, la vague atteinte et « Retour au Nexus… » ;
	- en haut à droite, pendant la mission : « Rentrer au Nexus », puis confirmation (Oui / Non) ;
	  le client envoie seulement la demande (ReturnToNexus), le serveur décide ;
	- barre de PV au-dessus des ennemis ;
	- en bas au centre, au-dessus de l'esquive (partout, Nexus compris) : niveau en police FAILLE, barre d'XP et or,
	  mis à jour par `PlayerDataChanged` ; le niveau qui monte fait gonfler le chiffre et
	  annonce « NIVEAU SUPÉRIEUR ».

	Le HUD des vagues est caché au Nexus : il s'affiche quand l'attribut `Zone` du joueur vaut
	"Mission", ou, sans attribut (avant les portails de mission), dès qu'une partie est en cours.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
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

	-- « Rentrer au Nexus » : un bouton, puis une confirmation pour éviter un clic par erreur.
	local returnRemote = Remotes.get("ReturnToNexus")
	local back = new("Frame", {
		Name = "Rentrer",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 10),
		Size = UDim2.fromOffset(250, 64),
		Visible = false,
	}, screen)
	local ask = UiStyle.button(back, "Rentrer au Nexus", function() end, {
		Name = "Demander",
		Size = UDim2.fromScale(1, 1),
	})
	local confirm = new("Frame", {
		Name = "Confirmer",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, back)
	UiStyle.text(confirm, "Quitter la mission ?", {
		FontFace = UiStyle.Fonts.BodyBold,
		TextColor3 = Colors.Pink,
		TextStrokeTransparency = 0.5,
		TextStrokeColor3 = Colors.Void,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 26),
		Size = UDim2.new(1, 0, 0, 22),
	})
	local function showConfirm(on: boolean)
		ask.root.Visible = not on
		confirm.Visible = on
	end
	UiStyle.button(confirm, "Oui", function()
		showConfirm(false)
		returnRemote:FireServer()
	end, {
		Name = "Oui",
		Size = UDim2.new(0.5, -4, 1, 0),
	})
	UiStyle.button(confirm, "Non", function()
		showConfirm(false)
	end, {
		Name = "Non",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.5, -4, 1, 0),
	})
	ask.root.Activated:Connect(function()
		showConfirm(true)
	end)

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
				info.Text = ("Vague suivante dans %d"):format(secondsLeft)
				info.TextColor3 = Colors.Cyan
			else
				local left = ReplicatedStorage:GetAttribute("EnemiesLeft") or 0
				info.Text = if left == 1 then "1 ennemi" else ("%d ennemis"):format(left)
				info.TextColor3 = Colors.Text
			end
		end

		-- « Rentrer au Nexus » : pendant la pause et le combat, mort ou vivant.
		local wantBack = visible and (state == "Pause" or state == "Combat")
		if wantBack ~= backShown then
			backShown = wantBack
			back.Visible = wantBack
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
-- Progression : niveau, barre d'XP et or, en bas au centre de l'écran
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

local function createProgressionHud()
	local screen = new("ScreenGui", {
		Name = "ProgressionHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 4,
		Enabled = false, -- montré quand l'écran titre est fermé et les données arrivées
	})

	-- Au-dessus de la barre d'outils de Roblox (bas de l'écran) et de la barre d'esquive
	-- (MovementController, entre 90 et 108 px du bas).
	local root = new("Frame", {
		Name = "Progression",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -116),
		Size = UDim2.fromOffset(400, 58),
	}, screen)

	-- Niveau : petit cadre anguleux à gauche, chiffre en police FAILLE.
	local levelBox, levelContent = UiStyle.panel(root, {
		name = "Niveau",
		size = UDim2.fromOffset(74, 58),
		cut = 10,
		border = Colors.Violet,
	})
	UiStyle.text(levelContent, "NIV.", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 5),
		Size = UDim2.new(1, -16, 0, 12),
		FontFace = UiStyle.Fonts.BodyBold,
		TextColor3 = Colors.Muted,
	})
	local levelScale = new("UIScale", { Scale = 1 })
	local levelLabel = UiStyle.title(levelContent, "1", {
		Name = "Valeur",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 7),
		Size = UDim2.new(1, -14, 0, 28),
	}, { glow = Colors.Violet })
	levelScale.Parent = levelContent

	-- Barre d'XP et or, à droite du niveau.
	local right = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(84, 0),
		Size = UDim2.new(1, -84, 1, 0),
	}, root)

	local xpText = UiStyle.text(right, "", {
		Name = "XP",
		Position = UDim2.fromOffset(2, 6),
		Size = UDim2.new(0.6, 0, 0, 16),
		FontFace = UiStyle.Fonts.BodyBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.5,
		TextStrokeColor3 = Colors.Void,
	})

	local goldText = UiStyle.text(right, "0", {
		Name = "Or",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 4),
		Size = UDim2.new(0.4, -24, 0, 19),
		FontFace = UiStyle.Fonts.BodyBold,
		TextColor3 = Color3.fromHex("FFC94D"),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextStrokeTransparency = 0.4,
		TextStrokeColor3 = Colors.Void,
	})
	-- Pièce : un losange doré à droite du montant.
	UiStyle.diamond(right, 10, Color3.fromHex("FFC94D"), { Position = UDim2.new(1, -8, 0, 14) })

	local barBack = new("Frame", {
		Name = "BarreXP",
		BackgroundColor3 = Colors.Void,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, 0, 0, 14),
	}, right)
	new("UIStroke", { Color = Colors.Cyan, Thickness = 1, Transparency = 0.35 }, barBack)
	local barFill = new("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
	}, barBack)
	new("UIGradient", { Color = ColorSequence.new(Colors.Violet, Colors.Cyan) }, barFill)
	-- Reflet clair en haut de la barre, comme un tube.
	new("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.75,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 3),
	}, barFill)

	-- Annonce « NIVEAU SUPÉRIEUR » au-dessus de la barre.
	local banner = UiStyle.title(screen, "Niveau supérieur", {
		Name = "NiveauSuperieur",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -184),
		Size = UDim2.fromOffset(360, 34),
		Visible = false,
	}, { gradient = UiStyle.Gradients.Sunset, glow = Colors.Pink })

	screen.Parent = player:WaitForChild("PlayerGui")

	local shownLevel: number? = nil
	local shownRatio = 0 -- remplissage voulu de la barre d'XP
	local bannerToken = 0

	local function levelUp()
		-- Le chiffre gonfle puis revient, le cadre flashe, l'annonce glisse puis s'efface.
		levelScale.Scale = 1.7
		TweenService:Create(levelScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
		local fill = levelBox:FindFirstChild("Fond")
		if fill then
			UiStyle.setFill(fill, Colors.Magenta, 0)
			task.delay(0.12, function()
				UiStyle.setFill(fill, Colors.Void, UiStyle.PANEL_TRANSPARENCY)
			end)
		end
		bannerToken += 1
		local token = bannerToken
		banner.Position = UDim2.new(0.5, 0, 1, -184)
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
			xpText.Text = "XP MAX"
			ratio = 1
		else
			local needed = xpForLevel(level)
			xpText.Text = ("%s / %s XP"):format(formatNumber(xp), formatNumber(needed))
			ratio = if needed > 0 then math.clamp(xp / needed, 0, 1) else 0
		end

		shownRatio = ratio
		if shownLevel and level > shownLevel then
			-- La barre finit de se remplir, puis repart du début du nouveau niveau.
			TweenService:Create(barFill, TweenInfo.new(0.18), { Size = UDim2.fromScale(1, 1) }):Play()
			task.delay(0.2, function()
				barFill.Size = UDim2.fromScale(0, 1)
				-- La valeur du moment : un autre ennemi a pu mourir entre-temps.
				TweenService:Create(barFill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
					Size = UDim2.fromScale(shownRatio, 1),
				}):Play()
			end)
			levelUp()
		else
			TweenService:Create(barFill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
				Size = UDim2.fromScale(ratio, 1),
			}):Play()
		end
		shownLevel = level
	end

	local received = false
	local function updateVisible()
		screen.Enabled = received and player:GetAttribute("TitreFerme") == true
	end
	player:GetAttributeChangedSignal("TitreFerme"):Connect(updateVisible)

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
