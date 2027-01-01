--!strict
--[[
	ShipController

	Le vaisseau de transport, côté joueur (le serveur n'en connaît que les horaires, Data/Ship) :
	- Au Nexus, un vaisseau est posé sur le cercle de chaque mission ouverte. Quand le serveur écrit
	  `Envol` (heure serveur) sur le portail, il ferme sa rampe, décolle et s'en va, chez tout le
	  monde. Un autre vient se poser ensuite.
	- Ses passagers (attribut `EnVol` du joueur) sont cachés ; eux voient le départ de l'extérieur,
	  puis l'écran de traversée.
	- En mission, quand le serveur écrit `Largage` sur le joueur, sa scène de largage démarre : le
	  vaisseau passe au-dessus de la place et le personnage saute. Le serveur l'a déjà posé au sol :
	  si la scène est passée ou échoue, il est à sa place.
	Pendant une scène, `TitreFerme` est faux : HUD caché, attaques et esquive coupées.

	Vaisseau : ShipModel. Arche du portail masquée ici, sans son.
]]

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Data.Animations)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local ShipTimes = require(ReplicatedStorage.Shared.Data.Ship)
local ShipModel = require(script.Parent:WaitForChild("ShipModel"))
local TravelController = require(script.Parent:WaitForChild("TravelController"))
local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local ShipController = {}

local player = Players.LocalPlayer

-- Départ (secondes depuis `Envol`)
local RAMP_TIME = 1 -- la rampe se ferme
local LIFT_END = 3.2 -- fin de la montée
local LIFT_HEIGHT = 45
local TURN_START, TURN_END = 1.8, 3.4 -- demi-tour, nez vers la ville
local FLY_START = 3 -- il file au-dessus de la rue
local FLY_DISTANCE = 190
local FLY_CLIMB = 25
local VEIL_AT = 4.8 -- l'écran de traversée arrive
local VEIL_FADE = 0.4 -- il est alors opaque
local LIGHT_TIME = 2.8 -- temps minimum donné aux lumières derrière l'écran (le reste se fait pendant l'approche)
local LAND_TIME = 2.6 -- descente du vaisseau suivant

-- Largage (secondes depuis le début de la scène)
local APPROACH = 2.4
local HOVER_END = 3.4
local JUMP_AT = 2.7
local SHIP_HEIGHT = 74 -- au-dessus du sol ; un plafond invisible ferme la map à 85 studs
local JUMP_HEIGHT = 68
local APPROACH_DISTANCE = 130
local HOVER_AHEAD = 19 -- il s'arrête en avant du point de saut : la rampe ne cache pas le saut
local FALL_START = 20 -- studs par seconde au moment du saut
local FALL_GRAVITY = 46 -- la chute accélère : le sol est atteint en 1,3 s, durée de l'animation
local FALL_MAX = 90
local LAND_HOLD = 0.9 -- la caméra reste le temps qu'il se relève
local SHAKE_TIME, SHAKE_SIZE = 0.3, 0.5 -- secousse de la caméra à l'impact
local FALL_LIMIT = 4 -- au-delà, on pose le personnage au sol
local SCENE_WAIT = 12 -- attente au plus du personnage et de la fin de l'écran titre

local function smooth(value: number, from: number, to: number): number
	local x = math.clamp((value - from) / (to - from), 0, 1)
	return x * x * (3 - 2 * x)
end

local function getRoot(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

----------------------------------------------------------------------
-- Personnages cachés (passagers, ou groupe avant le saut)
----------------------------------------------------------------------

local boardedAt: { [Player]: number } = {}
local hideGroup = false
local hidden: { [Player]: boolean } = {}

local function setCharacterHidden(who: Player, value: boolean)
	if not who.Character then
		return
	end
	for _, item in who.Character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			(item :: any).LocalTransparencyModifier = if value then 1 else 0
		end
	end
end

local function updateHidden()
	for _, who in Players:GetPlayers() do
		if who:GetAttribute("EnVol") ~= nil then
			boardedAt[who] = boardedAt[who] or os.clock()
		else
			boardedAt[who] = nil
		end
		local boarded = boardedAt[who]
		local value = hideGroup or (boarded ~= nil and os.clock() - boarded >= RAMP_TIME)
		if value or hidden[who] then
			setCharacterHidden(who, value)
			hidden[who] = if value then true else nil
		end
	end
end

----------------------------------------------------------------------
-- Scènes : caméra, bouton Passer
----------------------------------------------------------------------

local skipScreen: ScreenGui
local skipAction: InputAction
local onSkip: (() -> ())? = nil

local function createSkip()
	skipScreen = UiStyle.new("ScreenGui", {
		Name = "PasserScene",
		ResetOnSpawn = false,
		DisplayOrder = 50, -- sous l'écran de traversée
		Enabled = false,
	})
	UiStyle.button(skipScreen, "Passer", function()
		if onSkip then
			onSkip()
		end
	end, {
		Name = "Passer",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(180, 56),
	})
	skipScreen.Parent = player:WaitForChild("PlayerGui")

	local context = Instance.new("InputContext")
	context.Name = "SceneVaisseau"
	context.Enabled = false
	skipAction = Instance.new("InputAction")
	skipAction.Name = "Passer"
	for _, key in { Enum.KeyCode.Return, Enum.KeyCode.ButtonA } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = skipAction
	end
	skipAction.Parent = context
	context.Parent = skipScreen
	skipAction.Pressed:Connect(function()
		if onSkip then
			onSkip()
		end
	end)
	skipScreen:GetPropertyChangedSignal("Enabled"):Connect(function()
		context.Enabled = skipScreen.Enabled
	end)
end

-- Joue une scène image par image : `step(t)` place la caméra et renvoie false à la fin.
-- `focus` : endroit que le moteur affiche en priorité.
-- Bloque jusque-là. Renvoie true si le joueur l'a passée.
local function playScene(focus: CFrame, step: (t: number, camera: Camera) -> boolean): boolean
	local camera = workspace.CurrentCamera
	local skipped, done = false, false
	onSkip = function()
		skipped = true
	end
	-- Seuls restent le bouton Passer et l'écran de traversée.
	local covered: { ScreenGui } = {}
	for _, gui in player:WaitForChild("PlayerGui"):GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and gui ~= skipScreen and gui.Name ~= "Traversee" then
			gui.Enabled = false
			table.insert(covered, gui)
		end
	end
	player:SetAttribute("TitreFerme", false)
	skipScreen.Enabled = true
	local start = os.clock()
	RunService:BindToRenderStep("SceneVaisseau", Enum.RenderPriority.Camera.Value + 1, function()
		if done then
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.Focus = focus
		local ok, again = pcall(step, os.clock() - start, camera)
		if not ok then
			warn("[Vaisseau] scène interrompue : " .. tostring(again))
		end
		done = not ok or not again
	end)
	while not done and not skipped do
		task.wait()
	end
	RunService:UnbindFromRenderStep("SceneVaisseau")
	onSkip = nil
	skipScreen.Enabled = false
	for _, gui in covered do
		gui.Enabled = true
	end
	return skipped
end

-- Roblox met environ 5 s à calculer les lumières d'un endroit où la caméra arrive : on l'envoie sur la
-- place de la mission dès que l'écran de traversée cache tout, sinon elles s'allument après la chute.
local warmSince: number? = nil
local function warmUpLights()
	GuiService:SetGameplayPausedNotificationEnabled(false) -- notre écran couvre déjà le chargement
	for _, mission in Missions do
		local map = not mission.sealed and workspace:FindFirstChild(mission.map)
		local jeu = map and map:FindFirstChild("Jeu")
		local spawnPoint = jeu and jeu:FindFirstChild("PlayerSpawn")
		if spawnPoint and spawnPoint:IsA("BasePart") then
			local camera = workspace.CurrentCamera
			local target = spawnPoint.Position
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = CFrame.lookAt(target - spawnPoint.CFrame.LookVector * 15 + Vector3.new(0, 14, 0), target)
			camera.Focus = spawnPoint.CFrame
			warmSince = warmSince or os.clock()
			return
		end
	end
end

local function endScene()
	GuiService:SetGameplayPausedNotificationEnabled(true)
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	player:SetAttribute("TitreFerme", true)
end

----------------------------------------------------------------------
-- Départ du Nexus
----------------------------------------------------------------------

type Dock = { model: Model, home: CFrame, ship: ShipModel.Ship, flying: boolean }
local docks: { [string]: Dock } = {}
local dropping = false

-- Place du vaisseau `t` secondes après l'envol.
local function departFrame(home: CFrame, t: number): CFrame
	local lift = smooth(t, RAMP_TIME, LIFT_END) * LIFT_HEIGHT
	local yaw = smooth(t, TURN_START, TURN_END) * math.pi
	local fly = math.max(0, t - FLY_START) / (ShipTimes.DEPART_TIME - FLY_START)
	local forward = fly * fly * FLY_DISTANCE
	local pitch = math.rad(-10) * smooth(t, FLY_START, FLY_START + 0.8)
	return home
		* CFrame.new(0, lift + fly * fly * FLY_CLIMB, forward)
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(pitch, 0, 0)
end

local function flyAway(dock: Dock, since: number)
	local ship = dock.ship
	dock.flying = true
	ship:setInside(false)
	ship:setSolid(false)
	local landAt = ShipTimes.RETURN_TIME - LAND_TIME
	while true do
		local t = workspace:GetServerTimeNow() - since
		if t >= ShipTimes.RETURN_TIME then
			break
		elseif t < landAt then
			ship:place(departFrame(dock.home, t), 1 - smooth(t, 0, RAMP_TIME))
			ship:setPower(smooth(t, 0.4, 1.4))
		else
			local landing = smooth(t, landAt, ShipTimes.RETURN_TIME - 0.6)
			local height = (1 - landing) * 90
			ship:place(
				dock.home * CFrame.new(0, height, 0),
				smooth(t, ShipTimes.RETURN_TIME - 0.7, ShipTimes.RETURN_TIME)
			)
			ship:setPower(1 - landing)
		end
		RunService.RenderStepped:Wait()
	end
	ship:place(dock.home, 1)
	ship:setPower(0)
	ship:setSolid(true)
	dock.flying = false
end

local function updateInside()
	local root = getRoot()
	for _, dock in docks do
		if not dock.flying then
			local at = if root then dock.home:PointToObjectSpace(root.Position) else Vector3.new(0, 100, 0)
			dock.ship:setInside(math.abs(at.X) < 6.5 and math.abs(at.Z) < 8 and at.Y > 0 and at.Y < 8)
		end
	end
end

local function playDepart(dock: Dock)
	local home = dock.home
	local eye = (home * CFrame.new(13, 3, 36)).Position
	playScene(home, function(t, camera)
		local target = (departFrame(home, t) * CFrame.new(0, 4, 0)).Position
		-- La caméra recule un peu et lève les yeux : le vaisseau lui passe au-dessus.
		local position = eye + home:VectorToWorldSpace(Vector3.new(0, 0, 6 * smooth(t, 0, 3)))
		camera.CFrame = CFrame.lookAt(position, target)
		return t < VEIL_AT and player:GetAttribute("EnVol") ~= nil
	end)
	if player:GetAttribute("EnVol") ~= nil then
		TravelController.setVeil("Aller")
		task.wait(VEIL_FADE)
		warmUpLights()
	end
	while player:GetAttribute("EnVol") ~= nil do
		task.wait(0.1)
	end
	-- Débarqué : largage tout de suite (même serveur), ou départ raté.
	task.wait(0.3)
	if not dropping then
		endScene()
		TravelController.setVeil(nil)
	end
end

-- L'arche du portail laisse la place au vaisseau (masquée chez le joueur seulement).
local function hideArch(id: string)
	local nexus = workspace:WaitForChild("Nexus")
	local arches = nexus:WaitForChild("Decor"):WaitForChild("Portes", 30)
	local arch = arches and arches:WaitForChild(id, 30)
	if not arch then
		return
	end
	local function hide(item: Instance)
		if item:IsA("BasePart") then
			item.Transparency = 1
			item.CanCollide = false
		elseif item:IsA("ParticleEmitter") or item:IsA("Light") or item:IsA("Beam") or item:IsA("SurfaceGui") then
			(item :: any).Enabled = false
		elseif item:IsA("Decal") then
			item.Transparency = 1
		end
	end
	for _, item in arch:GetDescendants() do
		hide(item)
	end
	arch.DescendantAdded:Connect(hide)
end

-- La barrière de la terrasse passe devant la rampe : on la raccourcit (chez le joueur seulement).
local function clearEntrance(home: CFrame)
	local gates = workspace.Nexus:FindFirstChild("Decor") and workspace.Nexus.Decor:FindFirstChild("Portes")
	if not gates then
		return
	end
	local entrance = home * CFrame.new(0, 1.7, 6.5)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { gates }
	for _, item in workspace:GetPartBoundsInBox(entrance, Vector3.new(13, 2.4, 3), params) do
		local length = math.max(item.Size.X, item.Size.Z)
		if length < 14 then
			item.Transparency = 1
			item.CanCollide = false
			continue
		end
		-- Longue pièce : on garde le côté qui dépasse, jusqu'au bord de la rampe.
		local axis = if item.Size.X > item.Size.Z then Vector3.xAxis else Vector3.zAxis
		local middle = home:PointToObjectSpace(item.Position).X
		local sign = if middle < 0 then -1 else 1
		local far = math.abs(middle) + length / 2
		local kept = far - 7
		if kept < length and kept > 0 then
			local shift = home:VectorToWorldSpace(Vector3.new(sign * (7 + kept / 2 - math.abs(middle)), 0, 0))
			item.Size += axis * (kept - length)
			item.CFrame += shift
		end
	end
end

local function setupDock(id: string)
	local portals = workspace:WaitForChild("Nexus"):WaitForChild("Jeu"):WaitForChild("Portails")
	local model = portals:WaitForChild(id) :: Model
	local zone = model:WaitForChild("Zone") :: BasePart
	local panel = model:WaitForChild("Panneau") :: BasePart
	task.spawn(hideArch, id)

	-- Posé sur le cercle, nez vers le panneau, rampe vers l'escalier.
	local height = if zone:IsA("Part") and zone.Shape == Enum.PartType.Cylinder then zone.Size.X else zone.Size.Y
	local base = zone.Position - Vector3.new(0, height / 2, 0)
	local home = CFrame.lookAt(base, Vector3.new(panel.Position.X, base.Y, panel.Position.Z))
	task.spawn(function()
		while true do -- le décor arrive (ou revient) avec le streaming
			clearEntrance(home)
			task.wait(1)
		end
	end)
	local ship = ShipModel.new(workspace)
	ship:place(home, 1)
	ship:setPower(0)
	ship:setSolid(true)
	local dock: Dock = { model = model, home = home, ship = ship, flying = false }
	docks[id] = dock

	model:GetAttributeChangedSignal("Envol"):Connect(function()
		local since = model:GetAttribute("Envol")
		if type(since) == "number" then
			flyAway(dock, since)
		end
	end)
end

----------------------------------------------------------------------
-- Largage
----------------------------------------------------------------------

-- Animation du largage, prête à jouer ; nil tant qu'elle n'est pas publiée.
local function loadTrack(humanoid: Humanoid, id: string): AnimationTrack?
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if id == "" or not animator then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action4
	track.Looped = false
	return track
end

-- Impact au sol : poussière chassée en couronne, et quelques éclats qui sautent.
local function landingDust(position: Vector3)
	local base = Instance.new("Part")
	base.Shape = Enum.PartType.Cylinder
	base.Size = Vector3.new(0.4, 4, 4)
	base.CFrame = CFrame.new(position + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	base.Transparency = 1
	base.Anchored = true
	base.CanCollide = false
	base.CanTouch = false
	base.CanQuery = false

	local dust = Instance.new("ParticleEmitter")
	dust.Enabled = false
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Shape = Enum.ParticleEmitterShape.Cylinder
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	dust.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	dust.EmissionDirection = Enum.NormalId.Right
	dust.Color = ColorSequence.new(Color3.fromHex("A79C93"), Color3.fromHex("6F6A72"))
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(0.3, 3.4),
		NumberSequenceKeypoint.new(1, 5),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.4, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = NumberRange.new(0.6, 1.1)
	dust.Speed = NumberRange.new(14, 24)
	dust.Drag = 5
	dust.Acceleration = Vector3.new(0, 2, 0)
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-40, 40)
	dust.LightInfluence = 1
	dust.Parent = base
	base.Parent = workspace
	dust:Emit(34)

	for index = 1, 7 do
		local angle = index / 7 * math.pi * 2 + math.random() * 0.6
		local chip = Instance.new("Part")
		chip.Size = Vector3.one * (0.2 + math.random() * 0.25)
		chip.Color = Color3.fromHex("4A464E")
		chip.Material = Enum.Material.Slate
		chip.CanCollide = false
		chip.CanTouch = false
		chip.CanQuery = false
		chip.Position = position + Vector3.new(math.cos(angle) * 1.8, 0.4, math.sin(angle) * 1.8)
		chip.AssemblyLinearVelocity =
			Vector3.new(math.cos(angle) * 14, 20 + math.random() * 14, math.sin(angle) * 14)
		chip.AssemblyAngularVelocity = Vector3.new(12, 9, 15)
		chip.Parent = base
	end
	Debris:AddItem(base, 1.4)
end

local function playDrop()
	TravelController.setVeil("Largage")
	local limit = os.clock() + SCENE_WAIT
	-- `TitreFerme` peut être faux à cause de notre scène de départ : on ne regarde que l'écran titre.
	local gui = player:WaitForChild("PlayerGui")
	while os.clock() < limit and (not getRoot() or gui:FindFirstChild("EcranTitre")) do
		if not gui:FindFirstChild("EcranTitre") then
			warmUpLights() -- l'écran titre a sa propre caméra
		end
		task.wait(0.1)
	end
	task.wait(0.4) -- le temps que le serveur pose le personnage à sa place
	local root = getRoot()
	local humanoid = root and (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or gui:FindFirstChild("EcranTitre") then
		TravelController.setVeil(nil)
		if not gui:FindFirstChild("EcranTitre") then
			endScene()
		end
		return
	end

	local ground = root.CFrame
	local center = ground.Position
	local look = Vector3.new(ground.LookVector.X, 0, ground.LookVector.Z).Unit
	local axis = CFrame.lookAt(center, center + look) -- nez du vaisseau vers l'avant de la place
	local ship = ShipModel.new(workspace)
	local wasAnchored = root.Anchored
	root.Anchored = true
	hideGroup = true

	local jumped = false
	local jumpedAt = 0
	local landedAt: number? = nil
	local fallTrack = loadTrack(humanoid, Animations.Drop.fall)
	local landTrack = loadTrack(humanoid, Animations.Drop.land)
	local standing = root.Size.Y / 2 + humanoid.HipHeight -- hauteur de la racine, debout
	local lowest, lowestAt = math.huge, 0
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { root.Parent :: Instance, ship.model }

	-- Chute qui accélère ; le joueur peut se diriger.
	local fall = RunService.PreSimulation:Connect(function()
		if jumped and not landedAt and root.Parent then
			local v = root.AssemblyLinearVelocity
			local speed = math.min(FALL_MAX, FALL_START + FALL_GRAVITY * (os.clock() - jumpedAt))
			root.AssemblyLinearVelocity = Vector3.new(v.X, -speed, v.Z)
		end
	end)

	local function shipFrame(t: number): (CFrame, number)
		local back = 1 - math.clamp(t / APPROACH, 0, 1)
		local away = math.max(0, t - HOVER_END)
		local z = APPROACH_DISTANCE * back ^ 1.6 - HOVER_AHEAD - 45 * away * away
		return axis * CFrame.new(0, SHIP_HEIGHT + 4 * away * away, z), smooth(t, 1.6, APPROACH)
	end

	while os.clock() - (warmSince or 0) < LIGHT_TIME do
		task.wait()
	end

	local started = false
	playScene(ground, function(t, camera)
		if not started then
			started = true
			TravelController.setVeil(nil)
		end
		if not root.Parent or humanoid.Health <= 0 then
			return false
		end
		local frame, open = shipFrame(t)
		ship:place(frame, open)
		ship:setPower(1)

		if t >= JUMP_AT and not jumped then
			jumped = true
			jumpedAt = os.clock()
			hideGroup = false
			root.CFrame = ground + Vector3.new(0, JUMP_HEIGHT, 0)
			root.Anchored = false
			if fallTrack then
				fallTrack:Play(0)
			end
		end
		-- Une piste finie se coupe seule : on fige sa dernière pose en attendant le sol.
		if fallTrack and fallTrack.IsPlaying and fallTrack.Length > 0 and not landedAt then
			if fallTrack.TimePosition >= fallTrack.Length - 0.05 then
				fallTrack:AdjustSpeed(0)
			end
		end
		if not jumped then
			-- Vue 1 : sous la trajectoire, le vaisseau arrive de face puis ralentit.
			local eye = (axis * CFrame.new(15, SHIP_HEIGHT - 16, 34)).Position
			camera.CFrame = CFrame.lookAt(eye, frame.Position + Vector3.new(0, 3, 0))
			return true
		end
		-- Vue 2 : derrière le personnage qui tombe, la place en dessous.
		local position = root.Position
		local eye = position - look * 15 + Vector3.new(0, 11, 0)
		camera.CFrame = CFrame.lookAt(eye, position + look * 4)
		if not landedAt then
			-- Contact au ras du sol (une image de chute d'avance), puis posé juste dessus.
			local hit = workspace:Raycast(position, Vector3.new(0, -(standing + 1.5), 0), params)
			if position.Y < lowest - 0.2 then
				lowest, lowestAt = position.Y, t
			end
			-- Sol sous les pieds, ou posé sur un objet : il ne descend plus.
			if hit or t - lowestAt > 0.2 then
				landedAt = t
				root.AssemblyLinearVelocity = Vector3.zero
				if hit then
					root.CFrame += Vector3.new(0, hit.Position.Y + standing - position.Y, 0)
				end
				if landTrack then
					landTrack:Play(0.05)
				end
				if fallTrack then
					fallTrack:Stop(0.05)
				end
				landingDust(if hit then hit.Position else position - Vector3.new(0, 3, 0))
			elseif t > JUMP_AT + FALL_LIMIT then
				return false
			end
			return true
		end
		local since = t - landedAt
		if since < SHAKE_TIME then
			local force = SHAKE_SIZE * (1 - since / SHAKE_TIME) ^ 2
			camera.CFrame *= CFrame.new(math.sin(since * 90) * force * 0.5, math.cos(since * 75) * force, 0)
		end
		return since < if landTrack then LAND_HOLD else 0.5
	end)

	fall:Disconnect()
	if fallTrack then
		fallTrack:Stop(0.15)
	end
	if landTrack then
		landTrack:Stop(0.15)
	end
	hideGroup = false
	TravelController.setVeil(nil)
	if root.Parent then
		if not landedAt then
			root.CFrame = ground -- scène passée ou interrompue : retour au sol
			root.AssemblyLinearVelocity = Vector3.zero
		end
		root.Anchored = wasAnchored
	end
	endScene()
	-- Le vaisseau finit de s'éloigner.
	local leaveFrom = ship.model:GetPivot()
	local start = os.clock()
	while os.clock() - start < 1.5 do
		local x = os.clock() - start
		ship:place(leaveFrom * CFrame.new(0, 15 * x, -130 * x), 1 - x)
		RunService.RenderStepped:Wait()
	end
	ship:destroy()
end

----------------------------------------------------------------------

function ShipController.init()
	createSkip()
	for id, mission in Missions do
		if not mission.sealed then
			task.spawn(setupDock, id)
		end
	end
	RunService.RenderStepped:Connect(updateHidden)
	RunService.Heartbeat:Connect(updateInside)
	Players.PlayerRemoving:Connect(function(who)
		boardedAt[who] = nil
		hidden[who] = nil
	end)

	player:GetAttributeChangedSignal("EnVol"):Connect(function()
		local id = player:GetAttribute("EnVol")
		local dock = if type(id) == "string" then docks[id] else nil
		if dock then
			playDepart(dock)
		end
	end)

	local function onDrop()
		if player:GetAttribute("Largage") == nil or dropping then
			return
		end
		dropping = true
		local ok, err = pcall(playDrop)
		if not ok then
			warn("[Vaisseau] largage : " .. tostring(err))
			hideGroup = false
			TravelController.setVeil(nil)
			endScene()
		end
		dropping = false
		warmSince = nil
	end
	player:GetAttributeChangedSignal("Largage"):Connect(onDrop)
	task.spawn(onDrop)
end

return ShipController
