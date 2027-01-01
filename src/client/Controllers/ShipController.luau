--!strict
--[[
	ShipController

	Le vaisseau de transport, côté joueur (le serveur n'en connaît que les horaires, Data/Ship) :
	- Au Nexus, un vaisseau est posé sur le cercle de chaque mission ouverte. Quand le serveur écrit
	  `Envol` (heure serveur) sur le portail, il ferme sa rampe, décolle et s'en va, chez tout le
	  monde. Un autre vient se poser ensuite.
	- Ses passagers (attribut `EnVol` du joueur) sont cachés ; eux voient le départ de l'extérieur,
	  puis l'écran de traversée.
	- En mission, quand le serveur écrit `Largage` sur le joueur, il prépare sa scène, puis le groupe
	  saute du même vaisseau, l'un après l'autre (DropService). Le serveur a déjà posé et ancré les
	  personnages au sol : chaque joueur calcule ici la même trajectoire pour tous. Si la scène est
	  passée ou échoue, chacun est à sa place.
	Pendant une scène, `TitreFerme` est faux : HUD caché, attaques et esquive coupées.

	Vaisseau : ShipModel. Sons : ShipAudio. Arche du portail masquée ici.
]]

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Data.Animations)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShipSounds = require(ReplicatedStorage.Shared.Data.ShipSounds)
local ShipTimes = require(ReplicatedStorage.Shared.Data.Ship)
local ShipAudio = require(script.Parent:WaitForChild("ShipAudio"))
local ShipModel = require(script.Parent:WaitForChild("ShipModel"))
local TravelController = require(script.Parent:WaitForChild("TravelController"))
local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local ShipController = {}

local player = Players.LocalPlayer

-- Départ (secondes depuis `Envol`)
local RAMP_TIME = 1 -- la rampe se ferme
local LIFT_START, LIFT_END = 0.6, 3.2
local LIFT_HEIGHT = 130 -- au-dessus des immeubles autour du quai (100 studs)
local PITCH_START, PITCH_END = 2.8, 3.5 -- le nez se lève vers le ciel
local PITCH = math.rad(62)
local BOOST_AT = 3.5 -- il file dans le ciel
local BOOST_DISTANCE = 1700 -- studs, une seconde après
local FLASH_AT = 4.0 -- il disparaît dans un éclat
local VEIL_AT = 4.35 -- l'écran de traversée arrive
local VEIL_FADE = 0.4 -- il est alors opaque
local LIGHT_TIME = 2.8 -- temps minimum donné aux lumières derrière l'écran (le reste se fait pendant l'approche)
local LAND_TIME = 2.6 -- descente du vaisseau suivant
-- Sons du départ : chacun part en avance pour que son moment fort tombe avec l'image.
local DEPART_SOUNDS = {
	{ at = 0, name = "rampClose" },
	{ at = 0.6, name = "takeoff" },
	{ at = 2.7, name = "boost" },
	{ at = ShipTimes.RETURN_TIME - 1.1, name = "rampLand" },
}

-- Largage (secondes depuis le début de la scène)
local ARRIVE_AT = 0.35 -- le temps que l'écran de traversée s'efface
local ARRIVE = 1.5 -- il a surgi du fond du ciel et freiné
local ARRIVE_SIDE = 0.45 -- il vient un peu de côté : on voit ses traînées
local ARRIVE_FROM = 1300
local TURN_START, TURN_END = 1.35, 2.35 -- demi-tour : l'arrière vers la place
local OPEN_START, OPEN_END = 1.85, 2.65
local OPEN = 0.8 -- rampe presque à plat : une piste d'élan
local RUN_SPEED = 18.75 -- studs par seconde
local JUMP_AT = 3.45 -- le premier saute ; les suivants, Ship.DROP_STAGGER après
local LEAVE_AFTER = 0.3 -- le vaisseau repart après le dernier saut
local LEAVE_SPEED = 260
local SHIP_HEIGHT = 120 -- au-dessus du sol, plus haut que les immeubles
local STOP_BEFORE = 41 -- il s'arrête avant le point de saut ; l'élan du personnage couvre le reste
local RUN_TO = 16 -- bout de la rampe (repère du vaisseau)
-- Places dans la soute (x, z), dans l'ordre du saut : les deux de devant, puis les deux du fond.
local SEATS = { Vector2.new(-2.6, 2), Vector2.new(2.6, 2), Vector2.new(-2.6, -2.5), Vector2.new(2.6, -2.5) }
local SEAT_ALONE = Vector2.new(0, 1)
-- Après son saut, la caméra passe derrière le personnage ; un peu plus tard s'il en reste à sauter.
local REAR_VIEW, REAR_VIEW_MAX = 0.6, 0.95
local FALL_START = -12 -- studs par seconde : il saute d'abord vers le haut
local FALL_GRAVITY = 80
local FALL_MAX = 140
local LAND_HOLD = 0.9 -- la caméra reste le temps qu'il se relève
local SHAKE_TIME, SHAKE_SIZE = 0.3, 0.5 -- secousse de la caméra à l'impact
local RELEASE_EARLY = 0.25 -- on rend la main au serveur un peu avant la fin : sa réponse met un instant
local START_WAIT = ShipTimes.DROP_GROUP_WAIT + 4 -- attente au plus du départ du groupe
local SCENE_WAIT = 12 -- attente au plus du personnage et de la fin de l'écran titre

local function smooth(value: number, from: number, to: number): number
	local x = math.clamp((value - from) / (to - from), 0, 1)
	return x * x * (3 - 2 * x)
end

-- Secondes pour tomber de `height` studs avec les réglages du saut.
local function fallTime(height: number): number
	return (-FALL_START + math.sqrt(FALL_START * FALL_START + 2 * FALL_GRAVITY * height)) / FALL_GRAVITY
end

-- Joue chaque son de la liste à son moment ; un son trop en retard est sauté.
local function soundCues(list: { { at: number, name: string } }, play: (name: string) -> ()): (t: number) -> ()
	local index = 1
	return function(t: number)
		while list[index] and t >= list[index].at do
			if t < list[index].at + 0.5 then
				play(list[index].name)
			end
			index += 1
		end
	end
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
-- `focus` : endroit que le moteur affiche en priorité. `startAt` : début en heure serveur (nil : maintenant).
-- Bloque jusque-là. Renvoie true si le joueur l'a passée.
local function playScene(focus: CFrame, step: (t: number, camera: Camera) -> boolean, startAt: number?): boolean
	local camera = workspace.CurrentCamera
	local skipped, done = false, false
	local fieldOfView = camera.FieldOfView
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
	local start = startAt or workspace:GetServerTimeNow()
	RunService:BindToRenderStep("SceneVaisseau", Enum.RenderPriority.Camera.Value + 1, function()
		if done then
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.Focus = focus
		local ok, again = pcall(step, math.max(0, workspace:GetServerTimeNow() - start), camera)
		if not ok then
			warn("[Vaisseau] scène interrompue : " .. tostring(again))
		end
		done = not ok or not again
	end)
	while not done and not skipped do
		task.wait()
	end
	RunService:UnbindFromRenderStep("SceneVaisseau")
	camera.FieldOfView = fieldOfView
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
	local lift = smooth(t, LIFT_START, LIFT_END) * LIFT_HEIGHT
	local boost = math.max(0, t - BOOST_AT)
	return home
		* CFrame.new(0, lift, 0)
		* CFrame.Angles(smooth(t, PITCH_START, PITCH_END) * PITCH, 0, 0)
		* CFrame.new(0, 0, -BOOST_DISTANCE * boost ^ 2.5)
end

-- Éclat quand le vaisseau disparaît dans le ciel : dans sa direction, mais devant la brume qui l'éteindrait.
local function flash(target: Vector3)
	local eye = workspace.CurrentCamera.CFrame.Position
	local position = eye + (target - eye).Unit * math.min(110, (target - eye).Magnitude)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * 0.5
	ball.Position = position
	ball.Color = Color3.fromHex("D8F6FF")
	ball.Material = Enum.Material.Neon
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanTouch = false
	ball.CanQuery = false
	ball.CastShadow = false
	ball.Parent = workspace
	local grow = TweenService:Create(ball, TweenInfo.new(0.12), { Size = Vector3.one * 5 })
	grow.Completed:Once(function()
		TweenService:Create(ball, TweenInfo.new(0.3), { Size = Vector3.one * 0.2 }):Play()
	end)
	grow:Play()
	Debris:AddItem(ball, 0.6)
end

local function flyAway(dock: Dock, since: number)
	local ship = dock.ship
	dock.flying = true
	ship:setInside(false)
	ship:setSolid(false)
	local landAt = ShipTimes.RETURN_TIME - LAND_TIME
	local flashed = false
	local cues = soundCues(DEPART_SOUNDS, function(name)
		ship:playSound(name)
	end)
	ship:setOutline(true)
	while true do
		local t = workspace:GetServerTimeNow() - since
		if t >= ShipTimes.RETURN_TIME then
			break
		end
		cues(t)
		if t < landAt then
			ship:place(departFrame(dock.home, t), 1 - smooth(t, 0, RAMP_TIME))
			ship:setPower(smooth(t, 0.4, 1.4))
			ship:setTrails(t >= BOOST_AT and t < ShipTimes.DEPART_TIME)
			if t >= FLASH_AT and not flashed then
				flashed = true
				flash((departFrame(dock.home, t)).Position)
			end
		else
			local landing = smooth(t, landAt, ShipTimes.RETURN_TIME - 0.6)
			local height = (1 - landing) * LIFT_HEIGHT
			ship:setTrails(false)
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
	ship:setOutline(false)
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
	local veiled = false
	playScene(home, function(t, camera)
		local target = (departFrame(home, t) * CFrame.new(0, 4, 0)).Position
		-- La caméra recule et monte un peu, puis le regarde filer dans le ciel.
		local back = smooth(t, 0.5, 3.2)
		local position = eye + home:VectorToWorldSpace(Vector3.new(0, 12 * back, 22 * back))
		camera.CFrame = CFrame.lookAt(position, target)
		-- Elle zoome pendant la montée, et s'ouvre d'un coup à l'accélération.
		camera.FieldOfView = 70 - 34 * smooth(t, 1.4, 3) + 24 * smooth(t, BOOST_AT, BOOST_AT + 0.5)
		if t >= VEIL_AT and not veiled then
			veiled = true
			TravelController.setVeil("Aller")
		end
		return t < VEIL_AT + VEIL_FADE and player:GetAttribute("EnVol") ~= nil
	end)
	if player:GetAttribute("EnVol") ~= nil then
		if not veiled then -- scène passée
			TravelController.setVeil("Aller")
			task.wait(VEIL_FADE)
		end
		ShipAudio.play("cabin")
		warmUpLights()
	end
	while player:GetAttribute("EnVol") ~= nil do
		task.wait(0.1)
	end
	-- Débarqué : largage tout de suite (même serveur), ou départ raté.
	task.wait(0.3)
	if not dropping then
		ShipAudio.stop("cabin", 0.4)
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

-- Départ annoncé par le serveur (DropStart).
type Launch = { at: number, jumpers: { { player: Player, ground: CFrame } } }
local launched: Launch? = nil

-- Un membre du groupe : sa place dans la soute, son saut, son point au sol.
type Jumper = {
	player: Player,
	root: BasePart,
	standing: number, -- hauteur de la racine, debout
	seat: Vector2,
	jumpAt: number,
	from: Vector3, -- bout de la rampe
	target: CFrame, -- debout au sol
	fallFor: number,
	landed: boolean,
	released: boolean, -- le serveur l'a libéré : il bouge lui-même
	landSound: Sound?,
}

local function createJumper(player: Player, ground: CFrame, seat: Vector2, index: number, ignored: { Instance }): Jumper?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) then
		return nil
	end
	local standing = root.Size.Y / 2 + humanoid.HipHeight
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = ignored
	local hit = workspace:Raycast(ground.Position + Vector3.new(0, 1, 0), Vector3.new(0, -(standing + 6), 0), params)
	local height = if hit then hit.Position.Y + standing - ground.Position.Y else 0
	root.Anchored = true
	return {
		player = player,
		root = root,
		standing = standing,
		seat = seat,
		jumpAt = JUMP_AT + (index - 1) * ShipTimes.DROP_STAGGER,
		from = Vector3.zero,
		target = ground + Vector3.new(0, height, 0),
		fallFor = 1,
		landed = false,
		released = false,
		landSound = if player ~= Players.LocalPlayer then ShipAudio.create("landOther", root) else nil,
	}
end

local function playDrop()
	TravelController.setVeil("Largage")
	ShipAudio.play("cabin")
	launched = nil
	local gui = player:WaitForChild("PlayerGui")
	local function giveUp()
		ShipAudio.stop("cabin", 0.4)
		TravelController.setVeil(nil)
		if not gui:FindFirstChild("EcranTitre") then
			endScene()
		end
		Remotes.get("DropDone"):FireServer()
	end
	local limit = os.clock() + SCENE_WAIT
	-- `TitreFerme` peut être faux à cause de notre scène de départ : on ne regarde que l'écran titre.
	while os.clock() < limit and (not getRoot() or gui:FindFirstChild("EcranTitre")) do
		if not gui:FindFirstChild("EcranTitre") then
			warmUpLights() -- l'écran titre a sa propre caméra
		end
		task.wait(0.1)
	end
	task.wait(0.4) -- le temps que le serveur pose le personnage à sa place
	if gui:FindFirstChild("EcranTitre") then
		giveUp()
		return
	end
	warmUpLights()
	while os.clock() - (warmSince or 0) < LIGHT_TIME do
		task.wait()
	end

	-- Prêt : le serveur fait partir le groupe ensemble.
	Remotes.get("DropReady"):FireServer()
	limit = os.clock() + START_WAIT
	while not launched and os.clock() < limit do
		task.wait()
	end
	local launch: Launch? = launched
	local root = getRoot()
	local humanoid = root and (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	if not launch or not root or not humanoid or humanoid.Health <= 0 then
		giveUp()
		return
	end

	local ship = ShipModel.new(workspace)
	local ignored: { Instance } = { ship.model }
	for _, who in Players:GetPlayers() do
		if who.Character then
			table.insert(ignored, who.Character)
		end
	end
	local jumpers: { Jumper } = {}
	local mine: Jumper? = nil
	local center = Vector3.zero
	local look = Vector3.zAxis
	for index, entry in launch.jumpers do
		center += entry.ground.Position / #launch.jumpers
		look = Vector3.new(entry.ground.LookVector.X, 0, entry.ground.LookVector.Z).Unit
		local seat = if #launch.jumpers == 1 then SEAT_ALONE else SEATS[(index - 1) % #SEATS + 1]
		local jumper = createJumper(entry.player, entry.ground, seat, index, ignored)
		if jumper then
			table.insert(jumpers, jumper)
			if entry.player == player then
				mine = jumper
			end
		end
	end
	if not mine then
		ship:destroy()
		giveUp()
		return
	end
	local me: Jumper = mine
	local lastJump = JUMP_AT + (#launch.jumpers - 1) * ShipTimes.DROP_STAGGER
	local leaveAt = lastJump + LEAVE_AFTER
	local axis = CFrame.lookAt(center, center + look) -- nez du vaisseau vers l'avant de la place
	hideGroup = true

	local fallTrack = loadTrack(humanoid, Animations.Drop.fall)
	local landTrack = loadTrack(humanoid, Animations.Drop.land)
	local runTrack = loadTrack(humanoid, Animations.Locomotion.run)
	if runTrack then
		runTrack.Looped = true
	end

	local function shipFrame(t: number): (CFrame, number)
		local far = (1 - math.clamp((t - ARRIVE_AT) / (ARRIVE - ARRIVE_AT), 0, 1)) ^ 3 * ARRIVE_FROM
		local turn = smooth(t, TURN_START, TURN_END)
		local away = math.max(0, t - leaveAt)
		local side = math.atan(ARRIVE_SIDE)
		local brake = math.sin(smooth(t, 0.8, TURN_END) * math.pi)
		local frame = axis
			* CFrame.new(far * ARRIVE_SIDE, SHIP_HEIGHT + far * 0.3, STOP_BEFORE + far)
			* CFrame.Angles(0, side + turn * (math.pi - side), 0)
			* CFrame.Angles(brake * math.rad(12) + smooth(away, 0, 0.6) * math.rad(30), 0, 0)
			* CFrame.Angles(0, 0, math.sin(turn * math.pi) * math.rad(16))
			* CFrame.new(0, 0, -LEAVE_SPEED * away * away)
		return frame, smooth(t, OPEN_START, OPEN_END) * OPEN * (1 - smooth(away, 0.3, 1))
	end

	local function runAt(jumper: Jumper): number
		return jumper.jumpAt - (RUN_TO - jumper.seat.Y) / RUN_SPEED
	end

	-- Dans le vaisseau : debout dans la soute, puis il court sur la rampe.
	local function rideFrame(jumper: Jumper, t: number): CFrame
		local z = jumper.seat.Y + math.max(0, t - runAt(jumper)) * RUN_SPEED
		local slope = math.rad(-90 + 124 * OPEN)
		local y = jumper.standing + 0.1 - math.max(0, z - 7) * math.tan(slope)
		return CFrame.new((shipFrame(t) * CFrame.new(jumper.seat.X, y, z)).Position) * jumper.target.Rotation
	end
	for _, jumper in jumpers do
		jumper.from = rideFrame(jumper, jumper.jumpAt).Position
		jumper.fallFor = fallTime(jumper.from.Y - jumper.target.Position.Y)
	end

	-- Dans le vaisseau, en l'air (il monte un peu, puis tombe de plus en plus vite), ou au sol.
	local function jumperFrame(jumper: Jumper, t: number): CFrame
		local since = t - jumper.jumpAt
		if since <= 0 then
			return rideFrame(jumper, t)
		elseif since >= jumper.fallFor then
			return jumper.target
		end
		local flat = jumper.from:Lerp(jumper.target.Position, since / jumper.fallFor)
		local y = jumper.from.Y - FALL_START * since - FALL_GRAVITY * since * since / 2
		return CFrame.new(flat.X, y, flat.Z) * jumper.target.Rotation
	end

	-- Place le vaisseau et tout le groupe. Continue après la fin de la scène, pour ceux qui tombent encore.
	local function drive(t: number)
		ship:place(shipFrame(t))
		ship:setPower(1)
		ship:setTrails(t < ARRIVE or t > leaveAt)
		for _, jumper in jumpers do
			jumper.released = jumper.released or not jumper.root.Parent or not jumper.root.Anchored
			if jumper.released then
				continue
			end
			jumper.root.CFrame = jumperFrame(jumper, t)
			if t >= jumper.jumpAt + jumper.fallFor and not jumper.landed then
				jumper.landed = true
				landingDust(jumper.target.Position - Vector3.new(0, jumper.standing, 0))
				if jumper.landSound then
					jumper.landSound:Play()
				end
			end
		end
	end

	local landAt = me.jumpAt + me.fallFor
	local sceneEnd = landAt + (if landTrack then LAND_HOLD else 0.5)
	local rearAt = me.jumpAt + math.clamp(lastJump + 0.2 - me.jumpAt, REAR_VIEW, REAR_VIEW_MAX)
	local cues = soundCues({
		{ at = 0, name = "arrive" },
		{ at = 1.4, name = "rampOpen" },
		{ at = me.jumpAt, name = "jump" },
		{ at = leaveAt, name = "leave" },
	}, ShipAudio.play)
	local started, falling, landed, done = false, false, false, false
	local function finish()
		if not done then
			done = true
			Remotes.get("DropDone"):FireServer()
		end
	end

	playScene(me.target, function(t, camera)
		if not started then
			started = true
			ShipAudio.stop("cabin", 0.5)
			TravelController.setVeil(nil)
		end
		if not root.Parent or humanoid.Health <= 0 then
			return false
		end
		drive(t)
		cues(t)
		hideGroup = t < OPEN_START

		if t >= runAt(me) and t < me.jumpAt and runTrack and not runTrack.IsPlaying then
			runTrack:Play(0.1)
		end
		if t >= me.jumpAt and not falling then
			falling = true
			if runTrack then
				runTrack:Stop(0.1)
			end
			if fallTrack then
				-- La pose finale arrive avec le sol.
				fallTrack:Play(0.1, 1, if fallTrack.Length > 0 then fallTrack.Length / me.fallFor else 0.7)
			end
		end
		if falling and not landed then
			-- Le vent monte avec la vitesse de chute.
			local speed = math.clamp((FALL_START + FALL_GRAVITY * (t - me.jumpAt)) / FALL_MAX, 0, 1)
			ShipAudio.play("wind", ShipSounds.wind.volume * speed)
			-- Une piste finie se coupe seule : on fige sa dernière pose en attendant le sol.
			if fallTrack and fallTrack.IsPlaying and fallTrack.Length > 0 then
				if fallTrack.TimePosition >= fallTrack.Length - 0.05 then
					fallTrack:AdjustSpeed(0)
				end
			end
		end
		if t >= landAt and not landed then
			landed = true
			ShipAudio.stop("wind", 0.15)
			ShipAudio.play("land")
			ShipAudio.play("landRubble")
			if landTrack then
				landTrack:Play(0.05)
			end
			if fallTrack then
				fallTrack:Stop(0.05)
			end
		end
		if t >= sceneEnd - RELEASE_EARLY then
			finish()
		end

		if t < rearAt then
			-- Vue 1 : depuis la place, le vaisseau surgit, montre son arrière, et le groupe saute vers nous.
			local near = smooth(t, TURN_START, JUMP_AT - 0.8)
			local eye = axis * Vector3.new(18 - 7 * near, SHIP_HEIGHT - 12 + 15 * near, -26 + 30 * near)
			local target = shipFrame(t).Position + Vector3.new(0, 3, 0)
			camera.CFrame = CFrame.lookAt(eye, target:Lerp(root.Position, smooth(t, OPEN_START, JUMP_AT - 0.8)))
			return true
		end
		-- Vue 2 : derrière le personnage qui tombe, la place en dessous.
		local position = root.Position
		camera.CFrame = CFrame.lookAt(position - look * 15 + Vector3.new(0, 11, 0), position + look * 4)
		local since = t - landAt
		if since >= 0 and since < SHAKE_TIME then
			local force = SHAKE_SIZE * (1 - since / SHAKE_TIME) ^ 2
			camera.CFrame *= CFrame.new(math.sin(since * 90) * force * 0.5, math.cos(since * 75) * force, 0)
		end
		return t < sceneEnd
	end, launch.at)

	for _, name in { "arrive", "rampOpen", "wind" } do -- scène passée : ils ne traînent pas
		ShipAudio.stop(name, 0.3)
	end
	for _, track in { runTrack, fallTrack, landTrack } :: { any } do
		track:Stop(0.15)
	end
	hideGroup = false
	TravelController.setVeil(nil)
	finish()
	me.released = true
	if root.Parent then
		if not landed then
			root.CFrame = me.target -- scène passée ou interrompue : retour au sol
		end
		root.Anchored = false
	end
	endScene()

	-- Les autres finissent de tomber, et le vaisseau de s'éloigner.
	while true do
		local t = workspace:GetServerTimeNow() - launch.at
		if t > leaveAt + 1.8 then
			break
		end
		drive(t)
		RunService.RenderStepped:Wait()
	end
	for _, jumper in jumpers do
		if jumper.landSound then
			Debris:AddItem(jumper.landSound, 2)
		end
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
			ShipAudio.stop("cabin", 0.3)
			ShipAudio.stop("wind", 0.3)
			hideGroup = false
			TravelController.setVeil(nil)
			endScene()
			Remotes.get("DropDone"):FireServer()
		end
		dropping = false
		warmSince = nil
	end
	Remotes.get("DropStart").OnClientEvent:Connect(function(at: number, jumpers: any)
		launched = { at = at, jumpers = jumpers }
	end)
	player:GetAttributeChangedSignal("Largage"):Connect(onDrop)
	task.spawn(onDrop)
end

return ShipController
