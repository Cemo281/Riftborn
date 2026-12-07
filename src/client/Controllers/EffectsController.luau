--!strict
--[[
	EffectsController

	Effets visuels et sonores : nombres de dégâts, impacts, sons.
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local NUMBER_DURATION = 0.8
local NUMBER_RISE = 3 -- studs

local EffectsController = {}

-- Un nombre de dégâts qui monte et s'efface au-dessus de la cible.
local function showDamageNumber(position: Vector3, amount: number)
	-- Point invisible dans le monde, auquel on accroche le texte.
	local anchor = Instance.new("Attachment")
	anchor.Parent = workspace.Terrain
	anchor.WorldPosition = position

	local gui = Instance.new("BillboardGui")
	gui.Adornee = anchor
	gui.Size = UDim2.fromOffset(80, 40)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 215, 60)
	label.TextStrokeTransparency = 0
	label.Text = tostring(math.round(amount))
	label.Parent = gui

	-- Tween : fait évoluer une propriété en douceur dans le temps.
	local info = TweenInfo.new(NUMBER_DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local drift = (math.random() - 0.5) * 2 -- un peu de côté : les nombres ne se superposent pas
	TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(drift, NUMBER_RISE, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()

	-- Debris : détruit l'objet après un délai, sans bloquer le script.
	Debris:AddItem(anchor, NUMBER_DURATION + 0.1)
end

function EffectsController.init()
	Remotes.get("DamageDealt").OnClientEvent:Connect(showDamageNumber)
end

return EffectsController
