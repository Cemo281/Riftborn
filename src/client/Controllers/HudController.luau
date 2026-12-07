--!strict
--[[
	HudController

	Affiche l'interface de jeu : PV, numéro de vague, XP, niveau et or.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudController = {}

local BAR_COLOR_HIGH = Color3.fromRGB(90, 220, 90)
local BAR_COLOR_LOW = Color3.fromRGB(230, 60, 60)

-- Crée un cadre simple (fond ou remplissage de barre).
local function makeFrame(parent: Instance, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = frame
	return frame
end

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
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(120, 34)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.MaxDistance = 100
	gui.AlwaysOnTop = true

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.fromScale(1, 0.55)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextScaled = true
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0.3
	nameLabel.Text = model.Name
	nameLabel.Parent = gui

	local background = makeFrame(gui, Color3.fromRGB(30, 30, 30))
	background.Position = UDim2.fromScale(0, 0.62)
	background.Size = UDim2.fromScale(1, 0.38)

	local fill = makeFrame(background, BAR_COLOR_HIGH)
	fill.Size = UDim2.fromScale(1, 1)

	local function update()
		local ratio = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
		fill.Size = UDim2.fromScale(ratio, 1)
		fill.BackgroundColor3 = BAR_COLOR_LOW:Lerp(BAR_COLOR_HIGH, ratio)
		gui.Enabled = ratio > 0 -- on cache la barre à la mort
	end
	humanoid.HealthChanged:Connect(update)
	update()

	gui.Parent = model -- détruit avec l'ennemi
end

-- Texte de la vague en haut de l'écran, d'après les attributs publiés par WaveService.
local function createWaveHud()
	local screen = Instance.new("ScreenGui")
	screen.Name = "WaveHud"
	screen.ResetOnSpawn = false -- garde l'interface quand le joueur réapparaît

	local title = Instance.new("TextLabel")
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.new(0.5, 0, 0, 12)
	title.Size = UDim2.fromOffset(320, 44)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.4
	title.Parent = screen

	local subtitle = title:Clone()
	subtitle.Position = UDim2.new(0.5, 0, 0, 58)
	subtitle.Size = UDim2.fromOffset(320, 24)
	subtitle.Font = Enum.Font.GothamBold
	subtitle.TextColor3 = Color3.fromRGB(230, 230, 230)
	subtitle.Parent = screen

	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local function update()
		local state = ReplicatedStorage:GetAttribute("WaveState")
		local wave = ReplicatedStorage:GetAttribute("Wave") or 0
		if state == "Pause" then
			local endsAt = ReplicatedStorage:GetAttribute("WaveEndsAt") or 0
			local secondsLeft = math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
			title.Text = ("Vague %d"):format(wave)
			subtitle.Text = ("Commence dans %d s"):format(secondsLeft)
		elseif state == "Combat" then
			title.Text = ("Vague %d"):format(wave)
			subtitle.Text = ("Ennemis restants : %d"):format(ReplicatedStorage:GetAttribute("EnemiesLeft") or 0)
		elseif state == "Defaite" then
			title.Text = "Défaite"
			subtitle.Text = ("Vague atteinte : %d"):format(wave)
		else
			title.Text = "Riftborn"
			subtitle.Text = "En attente de joueurs…"
		end
	end

	-- Mise à jour 5 fois par seconde : suffit pour le compte à rebours.
	task.spawn(function()
		while screen.Parent do
			update()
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
