--!strict
--[[
	TrainingService

	Zone d'entraînement du Nexus (docs/NEXUS.md § 5.6) : des mannequins R6 aux emplacements
	`Nexus.Jeu.Entrainement.Mannequins` (Parts tournées vers l'allée).
	- On les frappe comme des ennemis (CombatService les touche et affiche les dégâts),
	  ils ne meurent jamais (PV remis au maximum) et ne bougent pas (racine ancrée).
	- Au-dessus de chacun : les dégâts des 5 dernières secondes (DPS).
	- Le mannequin « sparring » (emplacement dont le nom contient « sparring », sinon celui le plus
	  proche du centre de `Entrainement.Zone` quand il y a 5 emplacements ou plus) frappe lentement,
	  avec un signal visible, pour s'entraîner à l'esquive. Ses coups sont faibles et jamais mortels.
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local CombatService = require(ServerScriptService.Services.CombatService)
local Telegraph = require(ServerScriptService.Enemies.Bosses.Telegraph)

local MAX_HEALTH = 1e6 -- les PV ne comptent pas : ils sont remis au maximum à chaque coup
local DPS_WINDOW = 5 -- secondes de dégâts prises en compte
local DISPLAY_INTERVAL = 0.25

-- Sparring
local SPARRING_INTERVAL = 3 -- secondes entre deux attaques
local SPARRING_WINDUP = 0.9 -- durée du signal avant le coup (assez long pour esquiver)
local SPARRING_RANGE = 14 -- distance à laquelle il remarque un joueur
local SPARRING_REACH = 4 -- centre de la zone de frappe, devant lui
local SPARRING_RADIUS = 6 -- rayon de la zone de frappe
local SPARRING_DAMAGE = 8 -- dégâts d'un coup (jamais mortel : le joueur garde au moins 1 PV)

local BODY_COLOR = Color3.fromHex("3B4252") -- métal sombre
local SPARRING_COLOR = Color3.fromHex("5A2FA8") -- violet
local CYAN = Color3.fromHex("5CE1FF")
local VIOLET = Color3.fromHex("8A3FFF")
local TEXT = Color3.fromHex("DCEBFF")

type Hit = { at: number, amount: number }
type Dummy = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	hits: { Hit },
	dpsLabel: TextLabel,
	totalLabel: TextLabel,
}

local TrainingService = {}

local dummies: { Dummy } = {}
local folder: Folder

-- Point du sol sous `position` (décor seulement).
local function groundY(position: Vector3): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignored: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignored, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true
	local result = workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), params)
	return result and result.Position.Y
end

-- Panneau des dégâts au-dessus de la tête.
local function createDisplay(model: Model, head: BasePart): (TextLabel, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Dps"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(160, 54)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false

	local dps = Instance.new("TextLabel")
	dps.Name = "Dps"
	dps.BackgroundTransparency = 1
	dps.Size = UDim2.new(1, 0, 0.6, 0)
	dps.FontFace = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
	dps.TextScaled = true
	dps.TextColor3 = CYAN
	dps.TextStrokeColor3 = Color3.fromHex("0B0618")
	dps.TextStrokeTransparency = 0.3
	dps.Text = "DPS 0"
	dps.Parent = gui

	local total = Instance.new("TextLabel")
	total.Name = "Total"
	total.BackgroundTransparency = 1
	total.Position = UDim2.fromScale(0, 0.6)
	total.Size = UDim2.new(1, 0, 0.4, 0)
	total.Font = Enum.Font.BuilderSans
	total.TextScaled = true
	total.TextColor3 = TEXT
	total.TextStrokeTransparency = 0.5
	total.Text = "5 s : 0"
	total.Parent = gui

	gui.Parent = model
	return dps, total
end

-- Construit un mannequin R6 sur un emplacement.
local function createDummy(slot: BasePart, sparring: boolean): Dummy?
	local description = Instance.new("HumanoidDescription")
	local color = if sparring then SPARRING_COLOR else BODY_COLOR
	local fields = description :: any
	for _, field in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
		fields[field] = color
	end
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R6)
	end)
	if not ok then
		warn("[Entraînement] mannequin impossible à créer : " .. tostring(rig))
		return nil
	end
	local model = rig :: Model
	model.Name = if sparring then "Sparring" else "Mannequin"
	-- Aucun script : le mannequin est piloté par ce service.
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		end
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = model:FindFirstChild("Head") :: BasePart
	humanoid.MaxHealth = MAX_HEALTH
	humanoid.Health = MAX_HEALTH
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)

	-- Debout sur le sol de l'emplacement, tourné comme lui (à plat).
	local floor = groundY(slot.Position) or (slot.Position.Y - slot.Size.Y / 2)
	local position = Vector3.new(slot.Position.X, floor + 3, slot.Position.Z)
	local look = slot.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	root.Anchored = true
	model.PrimaryPart = root -- le modèle de Roblox prend la tête comme repère : on le pose par la racine
	model:PivotTo(CFrame.lookAt(position, position + flat))
	model.Parent = folder

	local dpsLabel, totalLabel = createDisplay(model, head)
	local dummy: Dummy = {
		model = model,
		humanoid = humanoid,
		root = root,
		hits = {},
		dpsLabel = dpsLabel,
		totalLabel = totalLabel,
	}

	-- Chaque coup est noté puis les PV reviennent au maximum : il ne meurt jamais.
	humanoid.HealthChanged:Connect(function(health)
		local lost = humanoid.MaxHealth - health
		if lost > 0 then
			table.insert(dummy.hits, { at = os.clock(), amount = lost })
			humanoid.Health = humanoid.MaxHealth
		end
	end)
	return dummy
end

local function updateDisplay(dummy: Dummy)
	local now = os.clock()
	local hits = dummy.hits
	local total = 0
	local i = 1
	while i <= #hits do
		if now - hits[i].at > DPS_WINDOW then
			table.remove(hits, i)
		else
			total += hits[i].amount
			i += 1
		end
	end
	dummy.dpsLabel.Text = ("DPS %d"):format(math.round(total / DPS_WINDOW))
	dummy.totalLabel.Text = ("5 s : %d"):format(math.round(total))
end

-- Joueur vivant le plus proche du sparring, à portée.
local function nearestPlayer(from: Vector3): (Humanoid?, BasePart?)
	local best: Humanoid?, bestRoot: BasePart? = nil, nil
	local bestDistance = SPARRING_RANGE
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			local distance = (root.Position - from).Magnitude
			if distance < bestDistance then
				best, bestRoot, bestDistance = humanoid, root, distance
			end
		end
	end
	return best, bestRoot
end

-- Joueurs dans la zone de frappe (disque au sol devant le sparring).
local function playersInStrike(center: Vector3): { Humanoid }
	local found: { Humanoid } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			local offset = root.Position - center
			if Vector3.new(offset.X, 0, offset.Z).Magnitude <= SPARRING_RADIUS and math.abs(offset.Y) <= 6 then
				table.insert(found, humanoid)
			end
		end
	end
	return found
end

-- Bras droit levé (armer) puis abattu (frapper) : on tourne l'épaule, la racine reste ancrée.
local function swingArm(model: Model, raised: boolean, duration: number)
	local torso = model:FindFirstChild("Torso")
	local shoulder = torso and torso:FindFirstChild("Right Shoulder")
	if not (shoulder and shoulder:IsA("Motor6D")) then
		return
	end
	local base = shoulder:GetAttribute("BaseC0")
	if typeof(base) ~= "CFrame" then
		base = shoulder.C0
		shoulder:SetAttribute("BaseC0", base)
	end
	local goal = if raised then (base :: CFrame) * CFrame.Angles(0, 0, math.rad(150)) else base :: CFrame
	TweenService:Create(shoulder, TweenInfo.new(duration, Enum.EasingStyle.Quad), { C0 = goal }):Play()
end

-- Boucle du sparring : se tourner vers le joueur proche, signal, coup.
local function runSparring(dummy: Dummy)
	local model, root = dummy.model, dummy.root
	while model.Parent do
		task.wait(SPARRING_INTERVAL)
		local _, targetRoot = nearestPlayer(root.Position)
		if not targetRoot then
			continue
		end

		-- Face au joueur (à plat).
		local position = root.Position
		local toward = Vector3.new(targetRoot.Position.X, position.Y, targetRoot.Position.Z)
		if (toward - position).Magnitude > 0.1 then
			model:PivotTo(CFrame.lookAt(position, toward))
		end

		-- Signal : contour violet, disque au sol et bras qui se lève.
		local center = position + root.CFrame.LookVector * SPARRING_REACH
		local floor = groundY(center) or (position.Y - 3)
		local groundCenter = Vector3.new(center.X, floor, center.Z)
		local highlight = Telegraph.highlight(model, VIOLET)
		local disc = Telegraph.groundDisc(model, groundCenter, SPARRING_RADIUS, VIOLET, 0.6)
		swingArm(model, true, SPARRING_WINDUP * 0.8)
		task.wait(SPARRING_WINDUP)

		-- Coup : faible et jamais mortel ; l'esquive (Invincible) l'évite.
		swingArm(model, false, 0.12)
		highlight:Destroy()
		disc:Destroy()
		Telegraph.burst(model, groundCenter, SPARRING_RADIUS, VIOLET)
		for _, humanoid in playersInStrike(groundCenter) do
			local amount = math.min(SPARRING_DAMAGE, humanoid.Health - 1)
			if amount > 0 then
				CombatService.damageHumanoid(humanoid, amount)
			end
		end
	end
end

local function setup()
	local nexus = workspace:WaitForChild("Nexus")
	local entrainement = nexus:WaitForChild("Jeu"):WaitForChild("Entrainement")
	local slotsFolder = entrainement:WaitForChild("Mannequins")
	local zone = entrainement:FindFirstChild("Zone")

	local slots: { BasePart } = {}
	for _, slot in slotsFolder:GetChildren() do
		if slot:IsA("BasePart") then
			table.insert(slots, slot)
		end
	end
	if #slots == 0 then
		warn("[Entraînement] aucun emplacement dans Nexus.Jeu.Entrainement.Mannequins")
		return
	end

	-- Emplacement du sparring : nommé « Sparring », sinon le plus proche du centre de la zone.
	local sparringSlot: BasePart? = nil
	for _, slot in slots do
		if slot.Name:lower():find("sparring") then
			sparringSlot = slot
		end
	end
	if not sparringSlot and #slots >= 5 and zone and zone:IsA("BasePart") then
		local best = math.huge
		for _, slot in slots do
			local distance = (slot.Position - zone.Position).Magnitude
			if distance < best then
				best, sparringSlot = distance, slot
			end
		end
	end

	for _, slot in slots do
		local sparring = slot == sparringSlot
		local dummy = createDummy(slot, sparring)
		if dummy then
			table.insert(dummies, dummy)
			if sparring then
				task.spawn(runSparring, dummy)
			end
		end
	end
	print(("[Entraînement] %d mannequin(s)%s"):format(#dummies, if sparringSlot then ", dont 1 sparring" else ""))

	while true do
		for _, dummy in dummies do
			updateDisplay(dummy)
		end
		task.wait(DISPLAY_INTERVAL)
	end
end

function TrainingService.init()
	folder = Instance.new("Folder")
	folder.Name = "Mannequins"
	folder.Parent = workspace
	task.spawn(setup) -- attend que le Nexus soit chargé sans bloquer les autres services
end

return TrainingService
