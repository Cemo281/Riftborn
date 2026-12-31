--!strict
--[[
	Telegraph

	Signaux visibles avant les attaques des boss (contour coloré, ligne et cercle au sol),
	et petites aides communes aux boss (trouver le sol, attendre en restant vivant).
	Ce n'est pas un comportement : aucune config ne le nomme dans `behavior`.
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local EnemyAI = require(ServerScriptService.Enemies.EnemyAI)

local Telegraph = {}

Telegraph.DANGER = Color3.fromRGB(255, 60, 40)
Telegraph.VORTEX = Color3.fromRGB(150, 70, 255)

-- Rayons qui ignorent les ennemis et les joueurs : on ne cherche que le décor solide
-- (une zone invisible ou un effet qu'on traverse n'arrête pas une charge).
local function sceneryParams(model: Model): RaycastParams
	local ignore: { Instance } = { model.Parent or model }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return params
end
Telegraph.sceneryParams = sceneryParams

-- Point du sol sous `position` (nil s'il n'y a que du vide).
function Telegraph.groundBelow(model: Model, position: Vector3, depth: number?): Vector3?
	local result = workspace:Raycast(position, Vector3.new(0, -(depth or 30), 0), sceneryParams(model))
	return result and result.Position
end

-- Attend `duration` secondes ; renvoie false si le boss meurt entre-temps.
function Telegraph.waitAlive(brain: EnemyAI.Brain, duration: number): boolean
	local endsAt = os.clock() + duration
	while os.clock() < endsAt do
		if not EnemyAI.isAlive(brain) then
			return false
		end
		task.wait(math.min(0.1, endsAt - os.clock()))
	end
	return EnemyAI.isAlive(brain)
end

-- Contour et teinte colorés sur tout le modèle.
function Telegraph.highlight(model: Model, color: Color3): Highlight
	local highlight = Instance.new("Highlight")
	highlight.Name = "Telegraph"
	highlight.FillColor = color
	highlight.FillTransparency = 0.55
	highlight.OutlineColor = color
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model
	return highlight
end

-- Partie de signal : ancrée, sans collision, ignorée par les rayons et les frappes.
local function signalPart(model: Model, color: Color3, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = "Telegraph"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Parent = model -- disparaît avec le boss
	return part
end

-- Bande au sol de `from` à `to` (positions au niveau du sol).
function Telegraph.groundLine(model: Model, from: Vector3, to: Vector3, width: number, color: Color3): Part
	local part = signalPart(model, color, 0.4)
	local length = (to - from).Magnitude
	part.Size = Vector3.new(width, 0.2, length)
	part.CFrame = CFrame.lookAt((from + to) / 2, to) + Vector3.new(0, 0.15, 0)
	return part
end

-- Disque au sol de rayon `radius`, centré sur `center` (position au niveau du sol).
function Telegraph.groundDisc(model: Model, center: Vector3, radius: number, color: Color3, transparency: number): Part
	local part = signalPart(model, color, transparency)
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.2, radius * 2, radius * 2)
	-- L'axe d'un cylindre est X : on le couche pour qu'il soit à plat.
	part.CFrame = CFrame.new(center + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	return part
end

-- Petit éclair d'impact : le disque grandit jusqu'à `radius` et s'efface.
function Telegraph.burst(model: Model, center: Vector3, radius: number, color: Color3)
	local part = Telegraph.groundDisc(model, center, radius * 0.3, color, 0.2)
	part.Parent = workspace -- survit au boss le temps de l'effet
	local tween = TweenService:Create(part, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.4, radius * 2, radius * 2),
		Transparency = 1,
	})
	tween.Completed:Once(function()
		part:Destroy()
	end)
	tween:Play()
end

return Telegraph
