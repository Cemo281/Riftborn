--!strict
--[[
	MovementController

	Mouvements du joueur : course (sprint), double saut et esquive (dash).
	Le client possède la physique de son personnage : il applique lui-même le saut et l'élan.
	Pour l'esquive, il prévient le serveur, qui valide le cooldown et rend le personnage invincible un court instant.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Movement = require(ReplicatedStorage.Shared.Data.Movement)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local LocomotionAnimations = require(script.Parent.LocomotionAnimations)

local player = Players.LocalPlayer

-- Réglages (à ajuster au test du ressenti, T2b.8)
local DOUBLE_JUMP_DELAY = 0.15 -- secondes minimum en l'air avant le 2e saut
local HELD_REPEAT_GAP = 0.1 -- JumpRequest se répète à chaque image tant que la touche est tenue : un écart plus court = même appui
local DOUBLE_JUMP_POWER = 1 -- force du 2e saut, en fraction du saut normal
local DASH_SPEED = 70 -- studs par seconde pendant l'esquive
local DASH_DURATION = 0.18 -- secondes : 70 × 0,18 ≈ 12 studs
local DASH_KEY = Enum.KeyCode.Q
local DASH_GAMEPAD = Enum.KeyCode.ButtonB
local DEFAULT_DASH_COOLDOWN = 1 -- utilisé seulement si le serveur n'a pas encore donné le sien
local SPRINT_KEYS = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL3 }

local MovementController = {}

local dashRequest: RemoteEvent
local lastDash = -math.huge

-- État du double saut pour le personnage actuel.
local humanoid: Humanoid? = nil
local airborneSince = 0
local doubleJumpUsed = false
local lastJumpRequest = 0

-- Le cooldown vient du serveur (attribut du joueur) : une seule valeur de référence.
local function dashCooldown(): number
	local value = player:GetAttribute("DashCooldown")
	return if typeof(value) == "number" then value else DEFAULT_DASH_COOLDOWN
end

----------------------------------------------------------------------
-- Course (sprint)
----------------------------------------------------------------------

-- Clavier et manette : on court tant que la touche est tenue.
-- Mobile : le bouton à l'écran active ou coupe la course.
local sprinting = false
local sprintButton: Instance? = nil

local function applySprint()
	local h = humanoid
	if h then
		h.WalkSpeed = if sprinting then Movement.runSpeed else Movement.walkSpeed
	end
	local button = sprintButton
	if button and button:IsA("ImageButton") then
		button.ImageColor3 = if sprinting then Color3.fromRGB(255, 200, 90) else Color3.new(1, 1, 1)
	end
end

local function onSprintAction(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if input.UserInputType == Enum.UserInputType.Touch then
		if state == Enum.UserInputState.Begin then
			sprinting = not sprinting
			applySprint()
		end
	elseif state == Enum.UserInputState.Begin then
		sprinting = true
		applySprint()
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		sprinting = false
		applySprint()
	end
	-- Sink : Shift ne déclenche pas aussi le verrouillage de la souris (« Shift Lock »).
	return Enum.ContextActionResult.Sink
end

----------------------------------------------------------------------
-- Double saut
----------------------------------------------------------------------

local function isAirborne(h: Humanoid): boolean
	local state = h:GetState()
	return state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping
end

-- Vitesse verticale d'un saut normal, d'après les réglages du Humanoid.
local function jumpVelocity(h: Humanoid): number
	if h.UseJumpPower then
		return h.JumpPower
	end
	return math.sqrt(2 * workspace.Gravity * h.JumpHeight)
end

-- JumpRequest : touche Espace, bouton de saut mobile ou manette.
local function onJumpRequest()
	-- Un appui tenu (clavier ou bouton mobile) ne doit pas déclencher le 2e saut tout seul.
	local now = os.clock()
	local isNewPress = now - lastJumpRequest > HELD_REPEAT_GAP
	lastJumpRequest = now
	if not isNewPress then
		return
	end

	local h = humanoid
	if not h or h.Health <= 0 or doubleJumpUsed or not isAirborne(h) then
		return
	end
	if now - airborneSince < DOUBLE_JUMP_DELAY then
		return
	end
	local root = h.RootPart
	if not root then
		return
	end
	doubleJumpUsed = true
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, jumpVelocity(h) * DOUBLE_JUMP_POWER, velocity.Z)
	h:ChangeState(Enum.HumanoidStateType.Jumping)
end

local function onStateChanged(_old: Enum.HumanoidStateType, new: Enum.HumanoidStateType)
	if new == Enum.HumanoidStateType.Jumping or new == Enum.HumanoidStateType.Freefall then
		-- On ne remet le compteur à zéro qu'en quittant le sol (pas au 2e saut).
		if not doubleJumpUsed and airborneSince == 0 then
			airborneSince = os.clock()
		end
	elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running
		or new == Enum.HumanoidStateType.Swimming or new == Enum.HumanoidStateType.Climbing then
		doubleJumpUsed = false
		airborneSince = 0
	end
end

----------------------------------------------------------------------
-- Esquive
----------------------------------------------------------------------

-- Petit affichage du cooldown : une barre qui se remplit en bas de l'écran.
local cooldownFill: Frame? = nil
local cooldownLabel: TextLabel? = nil

local function createCooldownGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DashCooldown"
	gui.ResetOnSpawn = false

	local back = Instance.new("Frame")
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.new(0.5, 0, 1, -90)
	back.Size = UDim2.fromOffset(120, 18)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	back.BackgroundTransparency = 0.3
	back.BorderSizePixel = 0
	back.Parent = gui
	Instance.new("UICorner").Parent = back

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(90, 170, 255)
	fill.BorderSizePixel = 0
	fill.Parent = back
	Instance.new("UICorner").Parent = fill

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = if UserInputService.TouchEnabled then "Esquive" else "Esquive [Q]"
	label.ZIndex = 2
	label.Parent = back

	gui.Parent = player:WaitForChild("PlayerGui")
	cooldownFill = fill
	cooldownLabel = label
end

local function updateCooldownGui()
	local fill, label = cooldownFill, cooldownLabel
	if not fill or not label then
		return
	end
	local cooldown = dashCooldown()
	local ratio = math.clamp((os.clock() - lastDash) / cooldown, 0, 1)
	fill.Size = UDim2.fromScale(ratio, 1)
	fill.BackgroundTransparency = if ratio < 1 then 0.5 else 0
	label.TextTransparency = if ratio < 1 then 0.4 else 0
end

local function tryDash()
	local h = humanoid
	if not h or h.Health <= 0 then
		return
	end
	local root = h.RootPart
	if not root then
		return
	end
	-- Le client attend aussi le cooldown : pas d'élan que le serveur refuserait.
	local now = os.clock()
	if now - lastDash < dashCooldown() then
		return
	end
	lastDash = now
	dashRequest:FireServer()

	-- Direction : celle du mouvement, sinon devant soi. Toujours à l'horizontale.
	local direction = h.MoveDirection
	if direction.Magnitude < 0.1 then
		direction = root.CFrame.LookVector
	end
	direction = Vector3.new(direction.X, 0, direction.Z)
	if direction.Magnitude < 0.01 then
		return
	end
	direction = direction.Unit

	-- LinearVelocity dans le plan horizontal : la gravité reste libre, les murs arrêtent le joueur.
	local attachment = Instance.new("Attachment")
	attachment.Name = "DashAttachment"
	attachment.Parent = root

	local mover = Instance.new("LinearVelocity")
	mover.Name = "DashVelocity"
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	mover.PrimaryTangentAxis = Vector3.xAxis
	mover.SecondaryTangentAxis = Vector3.zAxis
	mover.PlaneVelocity = Vector2.new(direction.X, direction.Z) * DASH_SPEED
	mover.MaxForce = math.huge
	mover.Parent = root

	task.delay(DASH_DURATION, function()
		mover:Destroy()
		attachment:Destroy()
	end)
end

local function onDashAction(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		tryDash()
	end
	return Enum.ContextActionResult.Sink
end

----------------------------------------------------------------------

local function onCharacterAdded(character: Model)
	local h = character:WaitForChild("Humanoid") :: Humanoid
	humanoid = h
	doubleJumpUsed = false
	airborneSince = 0
	h.StateChanged:Connect(onStateChanged)
	applySprint()
end

function MovementController.init()
	dashRequest = Remotes.get("DashRequest")

	UserInputService.JumpRequest:Connect(onJumpRequest)

	-- Q au clavier, B à la manette, et un bouton à l'écran sur mobile.
	ContextActionService:BindAction("Dash", onDashAction, true, DASH_KEY, DASH_GAMEPAD)
	ContextActionService:SetTitle("Dash", "Esquive")
	ContextActionService:SetPosition("Dash", UDim2.new(1, -170, 1, -90))

	-- Shift ou L3, et un bouton à l'écran sur mobile. Priorité haute : passe avant le Shift Lock.
	ContextActionService:BindActionAtPriority("Sprint", onSprintAction, true, Enum.ContextActionPriority.High.Value, table.unpack(SPRINT_KEYS))
	ContextActionService:SetTitle("Sprint", "Course")
	ContextActionService:SetPosition("Sprint", UDim2.new(1, -240, 1, -150))
	sprintButton = ContextActionService:GetButton("Sprint")
	LocomotionAnimations.init()

	createCooldownGui()
	RunService.RenderStepped:Connect(updateCooldownGui)

	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

return MovementController
