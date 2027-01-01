--!strict
--[[
	AlertsController

	Ce qui n'apparaît qu'au bon moment pendant le combat :
	- compteur de coups enchaînés, à droite : blanc, puis jaune, orange et rouge. Un trait montre le
	  temps qui reste pour continuer la série ;
	- lueur rouge au bord de l'écran quand la vie est basse (attribut `VieBasse`, posé par HudController) ;
	- annonce de vague au début du combat : simple d'habitude, une faille qui s'ouvre pour un boss.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UiStyle = require(script.Parent:WaitForChild("UiStyle"))
local Waves = require(ReplicatedStorage.Shared.Data.Waves)

local AlertsController = {}

local Neon = UiStyle.Neon
local new = UiStyle.new
local player = Players.LocalPlayer

local COMBO_TIME = 3 -- secondes sans toucher avant la fin de la série
local COMBO_MIN = 2 -- pas de compteur pour un seul coup
local SAME_HIT = 0.05 -- secondes : un coup qui touche plusieurs ennemis compte une fois
local COMBO_COLORS = {
	{ from = 50, color = Color3.fromHex("FF4A55") },
	{ from = 25, color = Color3.fromHex("FF9A3C") },
	{ from = 10, color = Color3.fromHex("FFD23F") },
	{ from = 0, color = Color3.new(1, 1, 1) },
}
local RIFT_IMAGE = "rbxassetid://133954394856305" -- la faille du ciel de la Ville envahie
local RIFT_SIZE = Vector2.new(750, 1500) -- l'image est debout : épaisseur, puis longueur
local RIFT_MIDDLE = -38 -- la fente passe un peu au-dessus du milieu de l'image

local function tween(object: Instance, duration: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local animation = TweenService:Create(object, TweenInfo.new(duration, style or Enum.EasingStyle.Quad), goal)
	animation:Play()
	return animation
end

local function createCombo(screen: ScreenGui)
	local root = new("CanvasGroup", {
		Name = "Coups",
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -24, 0.48, 0),
		Size = UDim2.fromOffset(230, 90),
	}, screen)
	UiStyle.fitScale(root)
	local numberBox = new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -72, 0, 40),
		Size = UDim2.fromOffset(150, 62),
	}, root)
	local pop = new("UIScale", {}, numberBox)
	local number = UiStyle.title(numberBox, "0", {
		Name = "Nombre",
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
	}, { gradient = UiStyle.Gradients.Enseigne })
	UiStyle.outline(UiStyle.text(root, "coups", {
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = Neon.Soft,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.new(1, -62, 0, 44),
		Size = UDim2.fromOffset(60, 20),
	}))
	local track = new("Frame", {
		Name = "Temps",
		BackgroundColor3 = Neon.Night,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 76),
		Size = UDim2.fromOffset(150, 3),
	}, root)
	local left = new("Frame", { BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, track)

	local count = 0
	local lastHit = 0
	Remotes.get("DamageDealt").OnClientEvent:Connect(function()
		local now = os.clock()
		if now - lastHit < SAME_HIT then
			return
		end
		count = if now - lastHit > COMBO_TIME then 1 else count + 1
		lastHit = now
		if count < COMBO_MIN then
			return
		end
		for _, step in COMBO_COLORS do
			if count >= step.from then
				number.TextColor3 = step.color
				left.BackgroundColor3 = step.color
				break
			end
		end
		number.Text = tostring(count)
		pop.Scale = 1.25
		tween(pop, 0.2, { Scale = 1 })
		tween(root, 0.1, { GroupTransparency = 0 })
		left.Size = UDim2.fromScale(1, 1)
		tween(left, COMBO_TIME, { Size = UDim2.fromScale(0, 1) }, Enum.EasingStyle.Linear)
		task.delay(COMBO_TIME, function()
			if lastHit == now then
				tween(root, 0.3, { GroupTransparency = 1 })
			end
		end)
	end)
end

local function createLowHealth(screen: ScreenGui)
	local glow = new("CanvasGroup", {
		Name = "VieBasse",
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
	}, screen)
	-- Un bord par côté : rouge au ras de l'écran, puis plus rien.
	for _, side in {
		{ Vector2.new(0, 0), UDim2.new(1, 0, 0, 70), 90 },
		{ Vector2.new(0, 1), UDim2.new(1, 0, 0, 70), -90 },
		{ Vector2.new(0, 0), UDim2.new(0, 70, 1, 0), 0 },
		{ Vector2.new(1, 0), UDim2.new(0, 70, 1, 0), 180 },
	} :: { { any } } do
		local anchor = side[1] :: Vector2
		local edge = new("Frame", {
			BackgroundColor3 = Color3.fromHex("C8142E"),
			BorderSizePixel = 0,
			AnchorPoint = anchor,
			Position = UDim2.fromScale(anchor.X, anchor.Y),
			Size = side[2],
		}, glow)
		new("UIGradient", {
			Rotation = side[3],
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.5),
				NumberSequenceKeypoint.new(0.4, 0.84),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}, edge)
	end

	local beat: Tween? = nil
	local function update()
		if beat then
			beat:Cancel()
			beat = nil
		end
		if player:GetAttribute("VieBasse") then
			glow.GroupTransparency = 0
			beat = TweenService:Create(
				glow,
				TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ GroupTransparency = 0.45 }
			);
			(beat :: Tween):Play()
		else
			tween(glow, 0.3, { GroupTransparency = 1 })
		end
	end
	player:GetAttributeChangedSignal("VieBasse"):Connect(update)
	update()
end

local function createWaveAlerts(screen: ScreenGui)
	local center = new("Frame", {
		Name = "Annonce",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(1500, 300),
	}, screen)
	UiStyle.fitScale(center)

	-- Vague simple : le numéro entre deux traits fins, le nombre d'ennemis dessous.
	local simple = new("CanvasGroup", {
		Name = "Simple",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, center)
	local simpleTitle = UiStyle.title(simple, "Vague", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromOffset(420, 68),
	}, { gradient = UiStyle.Gradients.Enseigne, glow = Neon.Frame })
	local simpleInfo = UiStyle.text(simple, "", {
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = Color3.new(1, 1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.58),
		Size = UDim2.fromOffset(300, 22),
	})
	UiStyle.outline(simpleInfo)
	for _, side in { -1, 1 } do
		local line = new("Frame", {
			BackgroundColor3 = Neon.FrameLight,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 0.5),
			Position = UDim2.new(0.5, side * 230, 0.4, 0),
			Size = UDim2.fromOffset(230, 3),
		}, simple)
		new("UIGradient", { Rotation = if side < 0 then 180 else 0, Transparency = NumberSequence.new(0, 1) }, line)
	end

	-- Vague de boss : la faille s'ouvre, montre la vague et le nom du boss, puis se referme.
	local veil = new("Frame", {
		Name = "Voile",
		BackgroundColor3 = UiStyle.Colors.Void,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
	}, screen)
	local boss = new("Frame", {
		Name = "Boss",
		BackgroundTransparency = 1,
		Rotation = -3,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, center)
	local rift = new("ImageLabel", {
		Name = "FailleOuverte",
		BackgroundTransparency = 1,
		Image = RIFT_IMAGE,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -RIFT_MIDDLE),
		Rotation = -90,
	}, boss)
	local bossTitle = UiStyle.title(boss, "Vague", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(620, 100),
	}, { gradient = UiStyle.Gradients.Enseigne, glow = UiStyle.Colors.Void })
	local bossName = UiStyle.text(center, "", {
		Name = "NomBoss",
		FontFace = UiStyle.Fonts.Label,
		TextColor3 = Color3.fromHex("FF8A8A"),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.94),
		Size = UDim2.fromOffset(700, 28),
		Visible = false,
	})
	UiStyle.outline(bossName)

	local token = 0
	local function hide()
		simple.Visible = false
		boss.Visible = false
		bossTitle.Visible = false
		bossName.Visible = false
		veil.BackgroundTransparency = 1
	end

	local function announceSimple(wave: number, mine: number)
		simpleTitle.Text = UiStyle.upper(("Vague %d"):format(wave))
		local enemies = ReplicatedStorage:GetAttribute("EnemiesLeft") or 0
		simpleInfo.Text = if enemies > 1 then ("%d ennemis"):format(enemies) else ""
		simple.GroupTransparency = 1
		simple.Visible = true
		simple.Position = UDim2.new()
		UiStyle.slideIn(simple, Vector2.new(0, -24), 0.3)
		tween(simple, 0.25, { GroupTransparency = 0 })
		task.wait(1.6)
		if token == mine then
			tween(simple, 0.35, { GroupTransparency = 1 })
			task.wait(0.35)
		end
	end

	local function announceBoss(wave: number, name: string, mine: number)
		local function size(open: number, length: number): UDim2
			return UDim2.fromOffset(RIFT_SIZE.X * open, RIFT_SIZE.Y * length)
		end
		bossTitle.Text = UiStyle.upper(("Vague %d"):format(wave))
		bossName.Text = UiStyle.upper(name)
		rift.Size = size(0.02, 0.2)
		boss.Visible = true
		tween(veil, 0.4, { BackgroundTransparency = 0.7 })
		tween(rift, 0.3, { Size = size(0.12, 0.85) }) -- une fissure court en travers de l'écran…
		task.wait(0.4)
		if token ~= mine then
			return
		end
		tween(rift, 0.4, { Size = size(1, 1) }, Enum.EasingStyle.Back) -- … puis s'ouvre
		task.wait(0.2)
		if token ~= mine then
			return
		end
		bossTitle.Visible = true
		bossName.Visible = true
		task.wait(1.7)
		if token ~= mine then
			return
		end
		bossTitle.Visible = false
		bossName.Visible = false
		tween(veil, 0.3, { BackgroundTransparency = 1 })
		tween(rift, 0.25, { Size = size(0.02, 0.7) })
		task.wait(0.25)
	end

	local announced = ""
	local function check()
		local state = ReplicatedStorage:GetAttribute("WaveState")
		local wave = ReplicatedStorage:GetAttribute("Wave") or 0
		local zone = player:GetAttribute("Zone")
		local key = ("%s %d"):format(tostring(state), wave)
		if key == announced or (zone ~= nil and zone ~= "Mission") then
			return
		end
		announced = key
		token += 1
		hide()
		if state ~= "Combat" then
			return
		end
		local mine = token
		task.spawn(function()
			local bossId = Waves.get(wave).boss
			local config = bossId and Enemies[bossId]
			if config then
				announceBoss(wave, config.displayName, mine)
			else
				announceSimple(wave, mine)
			end
			if token == mine then
				hide()
			end
		end)
	end
	-- Le serveur change plusieurs attributs d'un coup : on lit quand ils sont tous arrivés.
	local queued = false
	local function queue()
		if not queued then
			queued = true
			task.delay(0.1, function()
				queued = false
				check()
			end)
		end
	end
	ReplicatedStorage:GetAttributeChangedSignal("WaveState"):Connect(queue)
	ReplicatedStorage:GetAttributeChangedSignal("Wave"):Connect(queue)
	player:GetAttributeChangedSignal("Zone"):Connect(queue)
	queue()
end

function AlertsController.init()
	local screen = new("ScreenGui", {
		Name = "Alertes",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None, -- jusqu’aux bords, encoche comprise
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 3, -- sous le HUD
	})
	createLowHealth(screen)
	createWaveAlerts(screen)
	createCombo(screen)
	screen.Parent = player:WaitForChild("PlayerGui")
end

return AlertsController
