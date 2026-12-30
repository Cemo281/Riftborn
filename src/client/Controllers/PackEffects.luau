--!strict
--[[
	PackEffects

	Effets tirés de la banque ReplicatedStorage.VFX (pack gratuit vérifié, sans aucun script ;
	voir docs/ARCHITECTURE.md). Un effet du pack est copié, posé à l'endroit voulu, recoloré
	aux couleurs de l'épée (Data/Vfx), puis on lâche UNE bouffée de chaque émetteur (:Emit).
	Rien ne tourne en boucle : la copie est détruite quand la dernière particule a disparu.

	Utilisé par SwordAnimations pour les coups 3 et 4 du combo :
	- rise : tranche montante (« Slash Genshin Pack ») : les demi-cercles sont posés dans le plan du coup,
	  centrés sur l'épaule et de la taille de l'arc de la pointe ; l'onde et les éclats au milieu de l'arc.
	- slam : coup final abattu (choc au sol de « GiganticCrush » + gros impact de « BasicHit »).
	Chaque client joue l'effet sur chaque personnage : les autres joueurs le voient aussi.
	Si la banque manque (place sans le pack), les fonctions ne font rien.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Vfx = require(ReplicatedStorage.Shared.Data.Vfx)

local PackEffects = {}

local COLORS = Vfx.colors
local NAMES = Vfx.pack

-- Sans « EmitCount » dans le pack, le nombre de particules d'une bouffée vient du débit de l'émetteur.
local RATE_TO_BURST = 0.1
local MAX_BURST = 30

local RISE_OFFSET = CFrame.new(0, 0.8, -3) -- devant la poitrine, là où la lame remonte
local SLAM_DISTANCE = 3.5 -- studs devant la racine : là où la pointe touche le sol
local GROUND_RAY = 8
local LIGHT_FADE = 0.3

-- Secousse de caméra (joueur qui frappe seulement) : décalage maximal en studs, durée en secondes
local RISE_SHAKE, RISE_SHAKE_TIME = 0.15, 0.15
local SLAM_SHAKE, SLAM_SHAKE_TIME = 0.45, 0.3

local function bank(): Instance?
	return ReplicatedStorage:FindFirstChild("VFX")
end

-- Pièce invisible et ancrée qui porte une copie d'effet ; rien ne la touche.
local function holder(cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = "PackEffect"
	part.Size = Vector3.one
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CFrame = cframe
	return part
end

-- Couleurs de l'épée à la place de celles du pack (orange, jaune…), en gardant la variété :
-- les émetteurs clairs prennent le cœur blanc, les autres la lueur bleutée.
local function recolor(emitter: ParticleEmitter)
	local first = emitter.Color.Keypoints[1].Value
	local light = (first.R + first.G + first.B) / 3 > 0.85
	emitter.Color = if light
		then ColorSequence.new(COLORS.core, COLORS.glow)
		else ColorSequence.new(COLORS.glow, COLORS.spark)
end

-- Lâche une bouffée de chaque émetteur sous `root`, puis détruit `container` à la fin.
local function burst(root: Instance, container: Instance, scale: number?)
	local longest = 0
	for _, item in root:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Enabled = false
			recolor(item)
			if scale and scale ~= 1 then
				local points = {}
				for _, point in item.Size.Keypoints do
					table.insert(points, NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale))
				end
				item.Size = NumberSequence.new(points)
			end
			local count = item:GetAttribute("EmitCount")
			local n = if typeof(count) == "number"
				then count
				else math.clamp(math.round(item.Rate * RATE_TO_BURST), 1, MAX_BURST)
			item:Emit(n)
			longest = math.max(longest, item.Lifetime.Max)
		elseif item:IsA("PointLight") then
			item.Color = COLORS.glow
			TweenService:Create(item, TweenInfo.new(LIGHT_FADE), { Brightness = 0 }):Play()
		end
	end
	Debris:AddItem(container, longest + 0.5)
end

-- Sol sous `position` (le décor seulement, pas les personnages), sinon nil.
local function groundBelow(position: Vector3, ignore: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local result = workspace:Raycast(position, Vector3.new(0, -GROUND_RAY, 0), params)
	return result and result.Position
end

-- Secoue la caméra du joueur local si `character` est le sien (décalage de caméra du Humanoid, qui s'amortit).
local shakeToken = 0
function PackEffects.shake(character: Model, strength: number, duration: number)
	if character ~= Players.LocalPlayer.Character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	shakeToken += 1
	local token = shakeToken
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - start) / duration
		if token ~= shakeToken or t >= 1 or not humanoid.Parent then
			connection:Disconnect()
			if token == shakeToken and humanoid.Parent then
				humanoid.CameraOffset = Vector3.zero
			end
			return
		end
		local amp = strength * (1 - t) ^ 2
		humanoid.CameraOffset = Vector3.new((math.random() * 2 - 1) * amp, (math.random() * 2 - 1) * amp, 0)
	end)
end

-- Pointe de la lame (monde) : bout de l'axe le plus long de la poignée, côté +, comme SlashEffects.
local function bladeTip(handle: BasePart): Vector3
	local size = handle.Size
	local axis = if size.Z >= size.X and size.Z >= size.Y
		then Vector3.zAxis
		elseif size.Y >= size.X then Vector3.yAxis
		else Vector3.xAxis
	return handle.CFrame:PointToWorldSpace(axis * size:Dot(axis) / 2)
end

-- Demi-cercles du pack posés dans le plan du coup. Une particule « VelocityPerpendicular » est à plat
-- face à sa vitesse ; sa partie brillante est vers le bas du monde à Rotation 0, et tourne dans le sens
-- des aiguilles d'une montre vue de face (mesuré dans Studio). On vise le milieu de l'arc de la pointe.
local function alignHalo(emitter: ParticleEmitter, normal: Vector3, bright: Vector3, diameter: number)
	local down = -Vector3.yAxis
	down = down - normal * down:Dot(normal)
	if down.Magnitude < 1e-3 then
		down = Vector3.xAxis - normal * normal.X -- plan horizontal : n'importe quelle référence dans le plan
	end
	down = down.Unit
	local angle = math.deg(math.atan2(down:Cross(bright):Dot(-normal), down:Dot(bright)))
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.SpreadAngle = Vector2.zero
	emitter.Rotation = NumberRange.new(angle)
	emitter.RotSpeed = NumberRange.new(0)
	emitter.LockedToPart = true
	-- taille : la plus grande valeur de la courbe du pack devient le diamètre de l'arc
	local biggest = 0
	for _, point in emitter.Size.Keypoints do
		biggest = math.max(biggest, point.Value)
	end
	if biggest > 0 then
		local k = diameter / biggest
		local points = {}
		for _, point in emitter.Size.Keypoints do
			table.insert(points, NumberSequenceKeypoint.new(point.Time, point.Value * k, point.Envelope * k))
		end
		emitter.Size = NumberSequence.new(points)
	end
end

-- Tranche montante : on suit la pointe pendant la tranche (`duration` secondes), puis les demi-cercles
-- sortent dans le plan du coup, centrés sur l'épaule et de la taille de l'arc ; l'onde et les éclats
-- sortent au milieu de l'arc.
function PackEffects.rise(character: Model, tool: Tool, duration: number)
	local handle = tool:FindFirstChild("Handle")
	local arm = character:FindFirstChild("Right Arm") or character:FindFirstChild("RightUpperArm") -- R6 ou R15
	local source = bank()
	local model = source and source:FindFirstChild(NAMES.rise)
	local attachment = model and model:FindFirstChild("ParticleA", true)
	if not (handle and handle:IsA("BasePart") and arm and arm:IsA("BasePart") and attachment and attachment:IsA("Attachment")) then
		return
	end

	local points = { bladeTip(handle) }
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if not handle.Parent then
			connection:Disconnect()
			return
		end
		table.insert(points, bladeTip(handle))
		if os.clock() - start < duration then
			return
		end
		connection:Disconnect()

		local first, middle, last = points[1], points[math.ceil(#points / 2)], points[#points]
		local normal = (middle - first):Cross(last - middle)
		local center = arm.CFrame:PointToWorldSpace(Vector3.new(0, arm.Size.Y / 2, 0)) -- épaule
		local part: Part
		if normal.Magnitude < 1e-3 then
			-- la pointe n'a presque pas bougé : effet simple devant le personnage
			part = holder(character:GetPivot() * RISE_OFFSET)
			local copy = attachment:Clone()
			copy.Parent = part
		else
			normal = normal.Unit
			local toMiddle = middle - center
			toMiddle -= normal * toMiddle:Dot(normal)
			local radius = math.max(toMiddle.Magnitude, 1)
			part = holder(CFrame.new(center))
			local halo = Instance.new("Attachment")
			halo.Name = "Halo"
			halo.Parent = part
			halo.WorldCFrame = CFrame.lookAlong(center, normal)
			local flash = Instance.new("Attachment")
			flash.Name = "Flash"
			flash.Parent = part
			flash.WorldPosition = center + toMiddle
			for _, emitter in attachment:GetChildren() do
				if emitter:IsA("ParticleEmitter") then
					local copy = emitter:Clone()
					if copy.Name == "half circle" then
						alignHalo(copy, normal, toMiddle.Unit, radius * 2.3)
						copy.Parent = halo
					else
						copy.Parent = flash
					end
				end
			end
		end
		part.Parent = workspace
		burst(part, part)
		PackEffects.shake(character, RISE_SHAKE, RISE_SHAKE_TIME)
	end)
end

-- Coup final : choc au sol là où la pointe arrive, et gros impact au même endroit.
function PackEffects.slam(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	local source = bank()
	local crush = source and source:FindFirstChild(NAMES.slam)
	local hit = source and source:FindFirstChild(NAMES.slamHit)
	local big = hit and hit:FindFirstChild("AttachmentBig")
	if not (root and root:IsA("BasePart") and crush and crush:IsA("BasePart")) then
		return
	end
	local ahead = root.CFrame * Vector3.new(0, 0, -SLAM_DISTANCE)
	local ground = groundBelow(ahead, { character, workspace.CurrentCamera })
		or (ahead - Vector3.new(0, 3, 0))
	local yaw = CFrame.lookAlong(ground, root.CFrame.LookVector * Vector3.new(1, 0, 1))

	-- Le choc garde l'orientation qu'il a dans le pack (pièce retournée, attachements tournés).
	local shock = crush:Clone()
	shock.Anchored = true
	shock.Transparency = 1
	shock.CanCollide = false
	shock.CanQuery = false
	shock.CanTouch = false
	shock.CFrame = yaw * crush.CFrame.Rotation
	shock.Parent = workspace
	burst(shock, shock)
	PackEffects.shake(character, SLAM_SHAKE, SLAM_SHAKE_TIME)

	if big and big:IsA("Attachment") then
		local part = holder(yaw + Vector3.new(0, 0.5, 0))
		local copy = big:Clone()
		copy.Parent = part
		part.Parent = workspace
		burst(copy, part)
	end
end

return PackEffects
