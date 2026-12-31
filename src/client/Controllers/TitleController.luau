--!strict
--[[
	TitleController

	Écran titre, à la connexion seulement (docs/NEXUS.md § 7.2) : RIFTBORN qui grésille,
	sous-titre LA DERNIÈRE FAILLE, gros bouton ENTRER. Derrière, la caméra tourne lentement
	(un tour en 60 s) autour de `Nexus.Jeu.CibleCamera` : Part invisible posée sur le point
	regardé, attributs `OrbitRayon` et `OrbitHauteur` (studs). Sans elle : 32 studs devant le
	spawn, rayon 90, hauteur 50. Si un décor se trouve entre le point regardé et la caméra,
	celle-ci se rapproche aussitôt (elle ne passe jamais dans un immeuble), puis repart doucement.
	Tant que le Nexus n'existe pas, la caméra tourne au-dessus de la place de la Ville envahie,
	plus près (40 studs, 26 de haut) : son brouillard cache tout au-delà d'une centaine de studs.
	Il ne se montre pas quand on change de serveur (départ en mission, retour : TravelController).
	ENTRER (clic, toucher, Entrée ou bouton A) : fondu au noir de 0,6 s, puis caméra normale.

	Pendant l'écran titre, les contrôles du personnage sont coupés.
	Quand il se ferme, l'attribut local `TitreFerme` du joueur passe à vrai.

	Tests dans Studio : pour passer l'écran titre sans cliquer, mettre l'attribut
	`PasserTitre` du joueur local à vrai (execute_luau côté Client).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TravelController = require(script.Parent:WaitForChild("TravelController"))
local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local TitleController = {}

local ORBIT_RADIUS = 90
local ORBIT_HEIGHT = 50
local CITY_ORBIT_RADIUS = 40 -- au-dessus de la place de la ville (demi-côté 55 : pas d'immeuble)
local CITY_ORBIT_HEIGHT = 26 -- au-dessus des arbres de la place
local ORBIT_PERIOD = 60 -- secondes pour un tour
local SPAWN_TO_CENTER = 32 -- le spawn est à 32 studs du cristal, tourné vers lui
local LOOK_UP = 8 -- sans CibleCamera, on regarde 8 studs au-dessus du centre
local CAMERA_MARGIN = 2 -- distance gardée devant un mur qui masque la vue
local CAMERA_MIN_DISTANCE = 6 -- la caméra ne se colle jamais plus près du point regardé
local CAMERA_RETURN_SPEED = 0.6 -- part de la distance reprise par seconde, une fois la vue libre
local EYE_OFFSETS = { -- décalages de l'œil vérifiés (droite, haut), en studs
	Vector3.zero,
	Vector3.new(2, 0, 0),
	Vector3.new(-2, 0, 0),
	Vector3.new(0, 2, 0),
	Vector3.new(0, -2, 0),
}
local FADE_TIME = 0.6
local ASH_COUNT = 36

local Colors = UiStyle.Colors
local new = UiStyle.new
local player = Players.LocalPlayer

local function positiveAttribute(part: Instance, name: string, default: number): number
	local value = part:GetAttribute(name)
	if type(value) == "number" and value > 0 then
		return value
	end
	return default
end

-- Point regardé (centre de l'orbite) et taille de l'orbite (rayon, hauteur) :
-- 1. `Nexus.Jeu.CibleCamera` et ses attributs OrbitRayon / OrbitHauteur ;
-- 2. sinon le cristal du Nexus, déduit du spawn (qui le regarde) ;
-- 3. sinon le centre de la place de la ville (milieu de ses portails) ;
-- 4. sinon le personnage.
local function findCenter(): (Vector3?, number, number)
	local nexus = workspace:FindFirstChild("Nexus")
	local jeu = nexus and nexus:FindFirstChild("Jeu")
	local target = jeu and jeu:FindFirstChild("CibleCamera")
	if target and target:IsA("BasePart") then
		return target.Position,
			positiveAttribute(target, "OrbitRayon", ORBIT_RADIUS),
			positiveAttribute(target, "OrbitHauteur", ORBIT_HEIGHT)
	end
	local spawn = jeu and jeu:FindFirstChild("PlayerSpawn")
	if spawn and spawn:IsA("BasePart") then
		local look = spawn.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local crystal = if flat.Magnitude > 0.01 then spawn.Position + flat.Unit * SPAWN_TO_CENTER else spawn.Position
		return crystal + Vector3.new(0, LOOK_UP, 0), ORBIT_RADIUS, ORBIT_HEIGHT
	end
	local city = workspace:FindFirstChild("VilleEnvahie")
	local cityGame = city and city:FindFirstChild("Jeu")
	local portals = cityGame and cityGame:FindFirstChild("SpawnPoints")
	if portals then
		local sum, count = Vector3.zero, 0
		for _, point in portals:GetChildren() do
			if point:IsA("BasePart") then
				sum += point.Position
				count += 1
			end
		end
		if count >= 2 then
			return sum / count + Vector3.new(0, LOOK_UP, 0), CITY_ORBIT_RADIUS, CITY_ORBIT_HEIGHT
		end
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position + Vector3.new(0, LOOK_UP, 0), CITY_ORBIT_RADIUS, CITY_ORBIT_HEIGHT
	end
	return nil, ORBIT_RADIUS, ORBIT_HEIGHT
end

-- Premier obstacle entre `from` et `to` : une partie visible, ou une collision invisible (elle
-- double les immeubles dont les meshes ne se touchent pas). On traverse les personnages et les
-- parties à la fois invisibles et sans collision (lumières, zones).
local blockParams = RaycastParams.new()
blockParams.FilterType = Enum.RaycastFilterType.Exclude
local function firstObstacle(from: Vector3, to: Vector3): Vector3?
	local ignored: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignored, other.Character)
		end
	end
	local direction = to - from
	for _ = 1, 8 do
		blockParams.FilterDescendantsInstances = ignored
		local result = workspace:Raycast(from, direction, blockParams)
		if not result then
			return nil
		end
		local hit = result.Instance
		if hit.Transparency < 0.9 or hit.CanCollide then
			return result.Position
		end
		table.insert(ignored, hit)
	end
	return nil
end

local function getControls(): any?
	local playerScripts = player:WaitForChild("PlayerScripts")
	local module = playerScripts:WaitForChild("PlayerModule", 5)
	if not module then
		return nil
	end
	local ok, playerModule = pcall(require, module)
	if ok and playerModule and playerModule.GetControls then
		return playerModule:GetControls()
	end
	return nil
end

-- Cendres et poussière d'énergie qui montent doucement à l'écran.
local function addAsh(parent: Instance): () -> ()
	local rng = Random.new()
	local holder = new("Frame", {
		Name = "Cendres",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, parent)
	type Ash = { frame: Frame, x: number, y: number, speed: number, sway: number, phase: number }
	local ashes: { Ash } = {}
	local palette = { Colors.Violet, Colors.Cyan, Colors.Magenta, Colors.Blue }
	local function reset(ash: Ash, anywhere: boolean)
		ash.x = rng:NextNumber(0, 1)
		ash.y = if anywhere then rng:NextNumber(0, 1) else rng:NextNumber(1.02, 1.1)
		ash.speed = rng:NextNumber(0.02, 0.07)
		ash.sway = rng:NextNumber(0.004, 0.015)
		ash.phase = rng:NextNumber(0, math.pi * 2)
		local size = rng:NextInteger(2, 5)
		ash.frame.Size = UDim2.fromOffset(size, size)
		ash.frame.BackgroundColor3 = palette[rng:NextInteger(1, #palette)]
		ash.frame.BackgroundTransparency = rng:NextNumber(0.1, 0.6)
	end
	for _ = 1, ASH_COUNT do
		local frame = new("Frame", { BorderSizePixel = 0, Rotation = 45, ZIndex = 2 }, holder)
		local ash: Ash = { frame = frame, x = 0, y = 0, speed = 0, sway = 0, phase = 0 }
		reset(ash, true)
		table.insert(ashes, ash)
	end
	local t = 0
	local connection = RunService.RenderStepped:Connect(function(dt)
		t += dt
		for _, ash in ashes do
			ash.y -= ash.speed * dt
			if ash.y < -0.05 then
				reset(ash, false)
			end
			ash.frame.Position = UDim2.fromScale(ash.x + math.sin(t * 1.3 + ash.phase) * ash.sway, ash.y)
		end
	end)
	return function()
		connection:Disconnect()
	end
end

-- Trait décoratif horizontal qui se termine par un losange (de chaque côté du sous-titre).
local function ornament(parent: Instance, position: UDim2, anchorX: number, flip: boolean)
	local line = new("Frame", {
		BackgroundColor3 = Colors.Cyan,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(anchorX, 0.5),
		Position = position,
		Size = UDim2.new(0.12, 0, 0, 1),
		ZIndex = 4,
	}, parent)
	new("UIGradient", {
		Transparency = NumberSequence.new(if flip then 0 else 1, if flip then 1 else 0),
	}, line)
	UiStyle.diamond(line, 7, Colors.Cyan, {
		Position = UDim2.fromScale(if flip then 0 else 1, 0.5),
	})
end

local opened = false

function TitleController.init()
	if opened then
		return
	end
	opened = true

	local camera = workspace.CurrentCamera
	-- En parallèle : si le module des contrôles tarde, l'écran titre s'affiche quand même tout de suite.
	local controls: any = nil
	task.spawn(function()
		local found = getControls()
		if found and player:GetAttribute("TitreFerme") ~= true then
			controls = found
			found:Disable()
		end
	end)

	local screen = new("ScreenGui", {
		Name = "EcranTitre",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 20,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})

	-- Fond : assombri en haut et en bas, plus clair au centre (on voit le Nexus tourner).
	local shade = new("Frame", {
		Name = "Ombre",
		BackgroundColor3 = Colors.Void,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
	}, screen)
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Colors.Void, Colors.Night),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.35, 0.6),
			NumberSequenceKeypoint.new(0.65, 0.6),
			NumberSequenceKeypoint.new(1, 0.05),
		}),
	}, shade)

	-- Fissures violettes qui partent des bords et pulsent lentement.
	local cracks = new("CanvasGroup", {
		Name = "Fissures",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		GroupTransparency = 0.4,
		ZIndex = 1,
	}, screen)
	UiStyle.crack(cracks, Vector2.new(0.0, 0.12), 9, 0.035, Colors.Violet, 3)
	UiStyle.crack(cracks, Vector2.new(1.0, 0.2), 8, 0.035, Colors.Violet, 8)
	UiStyle.crack(cracks, Vector2.new(0.04, 0.86), 7, 0.03, Colors.Magenta, 11)
	UiStyle.crack(cracks, Vector2.new(0.97, 0.82), 9, 0.032, Colors.Violet, 21)
	TweenService:Create(
		cracks,
		TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ GroupTransparency = 0.05 }
	):Play()

	local stopAsh = addAsh(screen)
	UiStyle.scanlines(shade, 90, 6)

	-- Colonne centrale.
	local column = new("Frame", {
		Name = "Centre",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
	}, screen)

	local title = UiStyle.title(column, "Riftborn", {
		Name = "Titre",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.34),
		Size = UDim2.fromScale(0.72, 0.14),
		TextColor3 = Color3.new(1, 1, 1),
	}, { gradient = UiStyle.Gradients.Sunset, glow = Colors.Pink })
	new("UIStroke", { Color = Color3.fromHex("3A0B2E"), Thickness = 2, Transparency = 0.2 }, title)
	UiStyle.glitch(title, 2.5, 5)

	-- Nom en katakana, façon enseigne au néon d'une ville sous la pluie.
	UiStyle.text(column, "リ フ ト ボ ー ン", {
		Name = "Katakana",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.235),
		Size = UDim2.fromScale(0.3, 0.042),
		TextColor3 = Colors.Pink,
		TextTransparency = 0.1,
	})

	local subtitle = UiStyle.title(column, "La dernière faille", {
		Name = "SousTitre",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.34, 0.035),
		TextColor3 = Colors.Cyan,
	})
	ornament(column, UDim2.fromScale(0.31, 0.45), 1, false)
	ornament(column, UDim2.fromScale(0.69, 0.45), 0, true)

	local status = UiStyle.text(screen, "SIGNAL DE FAILLE : INSTABLE", {
		Name = "Statut",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -20),
		Size = UDim2.fromOffset(300, 16),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Colors.Muted,
		FontFace = UiStyle.Fonts.BodyBold,
	})
	TweenService:Create(
		status,
		TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ TextTransparency = 0.7 }
	):Play()

	local closing = false
	local orbitConnection: RBXScriptConnection? = nil
	local close: (instant: boolean) -> ()

	local button = UiStyle.button(column, "Entrer", function()
		close(false)
	end, {
		Name = "Entrer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.66),
		Size = UDim2.new(0.24, 0, 0.1, 0),
	})
	new("UISizeConstraint", { MinSize = Vector2.new(240, 64), MaxSize = Vector2.new(420, 96) }, button.root)

	-- Les autres interfaces (HUD, esquive…) sont cachées tant que l'écran titre est ouvert.
	local playerGui = player:WaitForChild("PlayerGui")
	local hidden: { ScreenGui } = {}
	local function hide(gui: Instance)
		if gui:IsA("ScreenGui") and gui ~= screen and gui.Enabled then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
	for _, gui in playerGui:GetChildren() do
		hide(gui)
	end
	local hideConnection = playerGui.ChildAdded:Connect(hide)
	local function showOthers()
		hideConnection:Disconnect()
		for _, gui in hidden do
			if gui.Parent then
				gui.Enabled = true
			end
		end
		table.clear(hidden)
	end

	screen.Parent = playerGui

	-- Entrée d'écran : le titre descend, le bouton monte un peu après.
	UiStyle.slideIn(title, Vector2.new(0, -30), 0.6)
	UiStyle.slideIn(subtitle, Vector2.new(0, -20), 0.6)
	local buttonTarget = button.root.Position
	button.root.Visible = false
	task.delay(0.45, function()
		if not closing then
			button.root.Visible = true
			button.root.Position = buttonTarget
			UiStyle.slideIn(button.root, Vector2.new(0, 30), 0.4)
			if GuiService:IsTenFootInterface() or game:GetService("UserInputService").GamepadEnabled then
				GuiService.SelectedObject = button.root
			end
		end
	end)

	-- Caméra : orbite lente autour du centre.
	camera.CameraType = Enum.CameraType.Scriptable
	local firstCenter, radius, height = findCenter()
	local center = firstCenter or Vector3.zero
	local elapsed = 0
	local distanceScale = 1 -- part de la distance voulue (moins de 1 quand un décor masque la vue)
	orbitConnection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		local found, foundRadius, foundHeight = findCenter()
		if found then
			-- Premier centre trouvé : on y va d'un coup ; ensuite, on glisse (streaming).
			center = if firstCenter then center:Lerp(found, math.min(1, dt * 2)) else found
			firstCenter = firstCenter or found
			radius += (foundRadius - radius) * math.min(1, dt * 2)
			height += (foundHeight - height) * math.min(1, dt * 2)
		end
		local angle = elapsed / ORBIT_PERIOD * math.pi * 2
		local offset = Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
		local distance = offset.Magnitude
		-- Un décor entre le point regardé et la caméra : elle se rapproche d'un coup, devant lui ;
		-- la voie libre, elle reprend doucement sa place sur l'orbite.
		-- Cinq rayons : l'axe et quatre autour de l'œil, pour que le bord de l'image ne morde
		-- pas non plus dans un mur.
		local wanted = 1
		if distance > 0 then
			local frame = CFrame.lookAt(center + offset, center)
			local clear = distance
			for _, side in EYE_OFFSETS do
				local eye = center + offset + frame:VectorToWorldSpace(side)
				local obstacle = firstObstacle(center, eye)
				if obstacle then
					clear = math.min(clear, (obstacle - center).Magnitude - CAMERA_MARGIN)
				end
			end
			wanted = math.clamp(clear, math.min(CAMERA_MIN_DISTANCE, distance), distance) / distance
		end
		if wanted < distanceScale then
			distanceScale = wanted
		else
			distanceScale = math.min(wanted, distanceScale + CAMERA_RETURN_SPEED * dt)
		end
		camera.CFrame = CFrame.lookAt(center + offset * distanceScale, center)
	end)

	local function restoreGame()
		if orbitConnection then
			orbitConnection:Disconnect()
			orbitConnection = nil
		end
		stopAsh()
		showOthers()
		ContextActionService:UnbindAction("EntrerTitre")
		if GuiService.SelectedObject == button.root then
			GuiService.SelectedObject = nil
		end
		camera.CameraType = Enum.CameraType.Custom
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		if controls then
			controls:Enable()
		end
		player:SetAttribute("TitreFerme", true)
	end

	close = function(instant: boolean)
		if closing then
			return
		end
		closing = true
		button.setEnabled(false)
		if instant then
			restoreGame()
			screen:Destroy()
			return
		end
		-- Fondu au noir, on rend la caméra, puis le noir s'efface sur le jeu.
		local black = UiStyle.overlay(screen, Color3.new(0, 0, 0), 1, 100)
		local fadeIn = TweenService:Create(black, TweenInfo.new(FADE_TIME), { BackgroundTransparency = 0 })
		fadeIn.Completed:Once(function()
			restoreGame()
			for _, child in screen:GetChildren() do
				if child ~= black then
					child:Destroy()
				end
			end
			local fadeOut = TweenService:Create(black, TweenInfo.new(FADE_TIME), { BackgroundTransparency = 1 })
			fadeOut.Completed:Once(function()
				screen:Destroy()
			end)
			fadeOut:Play()
		end)
		fadeIn:Play()
	end

	-- Entrée au clavier (la manette passe par la sélection du bouton).
	ContextActionService:BindAction("EntrerTitre", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and button.root.Visible then
			close(false)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter)

	-- Départ en mission ou retour au Nexus : le joueur est déjà passé par l'écran titre.
	TravelController.onArrival(function()
		close(true)
	end)

	-- Raccourci de test (Studio) : passer l'écran titre sans cliquer.
	if RunService:IsStudio() then
		local function checkSkip()
			if player:GetAttribute("PasserTitre") then
				close(true)
			end
		end
		player:GetAttributeChangedSignal("PasserTitre"):Connect(checkSkip)
		checkSkip()
	end
end

return TitleController
