--!strict
--[[
	TrainingService

	Zone d'entraînement du Nexus (docs/NEXUS.md § 5.6) : des mannequins R6 aux emplacements
	`Nexus.Jeu.Entrainement.Mannequins` (Parts tournées vers l'allée).
	- On les frappe comme des ennemis (CombatService les touche et affiche les dégâts),
	  ils ne meurent jamais (PV remis au maximum) et ne bougent pas (racine ancrée).
	- Au-dessus de chacun : les dégâts des 5 dernières secondes (DPS).
	- Les mannequins « sparring » (emplacements dont le nom contient « sparring », un par cercle
	  d'esquive) frappent lentement, avec un signal visible, pour s'entraîner à l'esquive. Leurs coups
	  sont faibles et jamais mortels.
	- Défi « Esquive » (ChallengeService) : `setDuel` réserve un sparring à un joueur ; il enchaîne alors
	  des coups de plus en plus rapides et annonce chaque résultat.
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local CombatService = require(ServerScriptService.Services.CombatService)
local MovementService = require(ServerScriptService.Services.MovementService)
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

-- Duel (défi Esquive) : pause et signal raccourcissent à chaque coup. Au plus vite, un coup toutes les
-- 1,05 s : juste au-dessus du cooldown de l'esquive (1 s), donc toujours faisable.
local DUEL_PAUSE, DUEL_PAUSE_MIN, DUEL_PAUSE_STEP = 1.6, 0.6, 0.06
local DUEL_WINDUP_MIN, DUEL_WINDUP_STEP = 0.45, 0.03

local BODY_COLOR = Color3.fromHex("3B4252") -- métal sombre
local SPARRING_COLOR = Color3.fromHex("5A2FA8") -- violet
local CYAN = Color3.fromHex("5CE1FF")
local VIOLET = Color3.fromHex("8A3FFF")
local TEXT = Color3.fromHex("DCEBFF")

type Hit = { at: number, amount: number }
export type Duel = {
	player: Player,
	count: number, -- coups déjà lancés
	onResult: (dodged: boolean) -> (),
}
export type Dummy = {
	sparring: boolean,
	duel: Duel?,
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
		sparring = sparring,
		duel = nil,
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

-- Joueur vivant le plus proche du sparring, à portée (`only` : seulement ce joueur, en duel).
local function nearestPlayer(from: Vector3, only: Player?): (Humanoid?, BasePart?)
	local best: Humanoid?, bestRoot: BasePart? = nil, nil
	local bestDistance = SPARRING_RANGE
	for _, player in Players:GetPlayers() do
		if only and player ~= only then
			continue
		end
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
local function playersInStrike(center: Vector3): { [Player]: Humanoid }
	local found: { [Player]: Humanoid } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			local offset = root.Position - center
			if Vector3.new(offset.X, 0, offset.Z).Magnitude <= SPARRING_RADIUS and math.abs(offset.Y) <= 6 then
				found[player] = humanoid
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
		-- La pause est relue sans arrêt : un duel peut commencer pendant qu'il attend.
		local since = os.clock()
		repeat
			task.wait(0.05)
			local current = dummy.duel
			local pause = if current
				then math.max(DUEL_PAUSE_MIN, DUEL_PAUSE - DUEL_PAUSE_STEP * current.count)
				else SPARRING_INTERVAL
		until os.clock() - since >= pause
		local duel = dummy.duel
		local _, targetRoot = nearestPlayer(root.Position, duel and duel.player)
		if not targetRoot then
			continue
		end
		local windup = SPARRING_WINDUP
		if duel then
			windup = math.max(DUEL_WINDUP_MIN, SPARRING_WINDUP - DUEL_WINDUP_STEP * duel.count)
			duel.count += 1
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
		swingArm(model, true, windup * 0.8)
		local signalAt = os.clock()
		local aimed = duel ~= nil and playersInStrike(groundCenter)[duel.player] ~= nil
		task.wait(windup)

		-- Coup : faible et jamais mortel ; l'esquive (Invincible) l'évite.
		swingArm(model, false, 0.12)
		highlight:Destroy()
		disc:Destroy()
		Telegraph.burst(model, groundCenter, SPARRING_RADIUS, VIOLET)
		local struck = playersInStrike(groundCenter)
		if duel and dummy.duel == duel then
			local humanoid = struck[duel.player]
			local character = humanoid and humanoid.Parent
			if character and character:GetAttribute("Invincible") ~= true then
				duel.onResult(false)
			elseif aimed and MovementService.hasDashedSince(duel.player, signalAt) then
				duel.onResult(true) -- visé, et sorti par une esquive (reculer à pied ne compte pas)
			end
		end
		for _, humanoid in struck do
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

	local sparringCount = 0
	for _, slot in slots do
		local sparring = slot.Name:lower():find("sparring") ~= nil
		local dummy = createDummy(slot, sparring)
		if dummy then
			table.insert(dummies, dummy)
			if sparring then
				sparringCount += 1
				task.spawn(runSparring, dummy)
			end
		end
	end
	print(("[Entraînement] %d mannequin(s), dont %d sparring"):format(#dummies, sparringCount))

	while true do
		for _, dummy in dummies do
			updateDisplay(dummy)
		end
		task.wait(DISPLAY_INTERVAL)
	end
end

-- Mannequins de frappe (false) ou sparrings (true).
function TrainingService.getDummies(sparring: boolean): { Dummy }
	local found: { Dummy } = {}
	for _, dummy in dummies do
		if dummy.sparring == sparring then
			table.insert(found, dummy)
		end
	end
	return found
end

-- Réserve un sparring à un joueur (défi Esquive), ou le libère (nil).
function TrainingService.setDuel(dummy: Dummy, duel: Duel?)
	dummy.duel = duel
end

function TrainingService.init()
	folder = Instance.new("Folder")
	folder.Name = "Mannequins"
	folder.Parent = workspace
	task.spawn(setup) -- attend que le Nexus soit chargé sans bloquer les autres services
end

return TrainingService
