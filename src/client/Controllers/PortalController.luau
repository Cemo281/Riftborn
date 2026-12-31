--!strict
--[[
	PortalController

	Panneaux des portails de mission (docs/NEXUS.md § 7.4), côté client.

	Au-dessus de chaque portail (`Workspace.Nexus.Jeu.Portails.<id>`, Part `Panneau`), un
	panneau holographique lit les attributs que le serveur écrit sur le Model du portail :
	`Nom` (texte), `Etat` ("Libre", "Decompte", "Decollage", "EnMission", "Scelle"), `Decompte` (secondes
	restantes) et `Joueurs` (nombre dans le cercle). Le controller ne fait que les lire.

	Quand le joueur local est dans le cercle (`Zone`) d'un portail en décompte : grand
	DÉPART DANS 7 au centre de l'écran, avec un anneau qui se vide, puis un flash violet au
	départ (quand son attribut `Zone` passe à "Mission").

	Le Nexus peut être chargé par morceaux (streaming) : les panneaux se rattachent à leur
	Part dès qu'elle arrive.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local PortalController = {}

local Colors = UiStyle.Colors
local new = UiStyle.new
local player = Players.LocalPlayer

local MAX_PLAYERS = 4 -- joueurs max par portail (Data/Missions) ; attribut `JoueursMax` s'il existe
local PANEL_WIDTH = 360 -- taille de dessin du panneau, en pixels
local PANEL_HEIGHT = 160
local PANEL_STUDS = Vector2.new(24, 10.67) -- taille du panneau dans le monde
local RING_TICKS = 24
local CHECK_INTERVAL = 0.1

type StateStyle = { text: string, color: Color3, fill: Color3, fillTransparency: number }

local STATES: { [string]: StateStyle } = {
	Libre = { text = "Ouvert", color = Colors.Cyan, fill = Colors.Cyan, fillTransparency = 0.82 },
	Decompte = { text = "Décompte", color = Colors.Text, fill = Colors.Blue, fillTransparency = 0.45 },
	Decollage = { text = "Décollage", color = Colors.Cyan, fill = Colors.Blue, fillTransparency = 0.6 },
	EnMission = { text = "En mission", color = Colors.Magenta, fill = Colors.Violet, fillTransparency = 0.6 },
	Scelle = { text = "Scellé", color = Color3.fromHex("B4BCD2"), fill = Colors.Metal, fillTransparency = 0.5 },
}

type Portal = {
	model: Model,
	gui: BillboardGui,
	maxCountdown: number,
	countdownAt: number, -- moment où `Decompte` a changé (pour un anneau fluide)
}

local portals: { [Model]: Portal } = {}

local function findPart(model: Instance, name: string): BasePart?
	local part = model:FindFirstChild(name, true)
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

-- Le point est-il dans le cercle ? La Zone est un cylindre (axe X de Roblox) ou un bloc.
local function isInside(zone: BasePart, position: Vector3): boolean
	local localPos = zone.CFrame:PointToObjectSpace(position)
	local size = zone.Size
	if zone:IsA("Part") and zone.Shape == Enum.PartType.Cylinder then
		local radius = math.min(size.Y, size.Z) / 2
		-- Hauteur : la Zone est fine, on accepte le joueur debout dessus.
		return math.abs(localPos.X) <= size.X / 2 + 6 and Vector2.new(localPos.Y, localPos.Z).Magnitude <= radius
	end
	return math.abs(localPos.X) <= size.X / 2
		and math.abs(localPos.Z) <= size.Z / 2
		and math.abs(localPos.Y) <= size.Y / 2 + 6
end

-- Panneau holographique d'un portail. Dessiné à 360 x 150 pixels, puis mis à l'échelle
-- (UIScale) pour garder les mêmes proportions à toutes les distances.
local function createPanel(model: Model): Portal
	local gui = new("BillboardGui", {
		Name = "PanneauPortail_" .. model.Name,
		Size = UDim2.fromScale(PANEL_STUDS.X, PANEL_STUDS.Y),
		LightInfluence = 0,
		MaxDistance = 260,
		AlwaysOnTop = false,
		ResetOnSpawn = false,
		ClipsDescendants = false,
	})
	local canvas = new("Frame", {
		Name = "Toile",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT),
	}, gui)
	local scale = new("UIScale", {}, canvas)
	local function rescale()
		scale.Scale = gui.AbsoluteSize.X / PANEL_WIDTH
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	rescale()

	-- Écran sombre derrière le texte : lisible même devant un ciel clair.
	UiStyle.cutFill(canvas, Colors.Void, 18, 0.35)
	local frameBorder = UiStyle.cutBorder(canvas, Colors.Cyan, 18, 1)
	for _, line in frameBorder:GetChildren() do
		if line:IsA("Frame") then
			line.BackgroundTransparency = math.max(line.BackgroundTransparency, 0.55)
		end
	end

	-- Nom de la mission.
	local nameLabel = UiStyle.title(canvas, model.Name, {
		Name = "Nom",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.new(1, -40, 0, 36),
	})
	new("UIStroke", { Color = Colors.Blue, Thickness = 2, Transparency = 0.4 }, nameLabel)
	UiStyle.glitch(nameLabel, 4, 8)
	-- Trait sous le nom.
	local rule = new("Frame", {
		BackgroundColor3 = Colors.Cyan,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 56),
		Size = UDim2.new(0.8, 0, 0, 1),
	}, canvas)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, rule)

	-- Badge d'état.
	local badge = new("Frame", {
		Name = "Badge",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 66),
		Size = UDim2.fromOffset(220, 42),
	}, canvas)
	local badgeFill = UiStyle.cutFill(badge, Colors.Cyan, 10, 0.8)
	local badgeBorder = UiStyle.cutBorder(badge, Colors.Cyan, 10, 2)
	local badgeText = UiStyle.title(badge, "Ouvert", {
		Name = "Etat",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -60, 0, 22),
	})
	-- Sceau hexagonal (portail scellé), qui tourne lentement.
	local seal = UiStyle.hexagon(badge, UDim2.fromScale(0.62, 0.62), Color3.fromHex("B4BCD2"), 2)
	seal.Position = UDim2.new(0, 22, 0.5, 0)
	UiStyle.diamond(seal, 5, Color3.fromHex("B4BCD2"), { Position = UDim2.fromScale(0.5, 0.5) })

	-- Joueurs dans le cercle : « 2 / 4 » et 4 losanges.
	local playersRow = new("Frame", {
		Name = "Joueurs",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 118),
		Size = UDim2.fromOffset(220, 30),
	}, canvas)
	local countLabel = UiStyle.text(playersRow, "0 / 4", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(0, 70, 0, 22),
		FontFace = UiStyle.Fonts.BodyBold,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local diamonds: { Frame } = {}
	for i = 1, 8 do
		local d = UiStyle.diamond(playersRow, 13, Colors.Metal, {
			Position = UDim2.new(0, 90 + (i - 1) * 30, 0.5, 0),
			Visible = false,
		})
		new("UIStroke", { Color = Colors.Cyan, Thickness = 1, Transparency = 0.3 }, d)
		diamonds[i] = d
	end

	UiStyle.scanlines(canvas, 0, 3)

	local portal: Portal = { model = model, gui = gui, maxCountdown = 0, countdownAt = os.clock() }
	local lastState = ""
	local lastCountdown: number? = nil
	local spin = 0

	local function refresh()
		local state = tostring(model:GetAttribute("Etat") or "Libre")
		local style = STATES[state] or STATES.Libre
		local countdown = tonumber(model:GetAttribute("Decompte")) or 0
		local count = tonumber(model:GetAttribute("Joueurs")) or 0
		local maxPlayers = tonumber(model:GetAttribute("JoueursMax")) or MAX_PLAYERS

		nameLabel.Text = UiStyle.upper(tostring(model:GetAttribute("Nom") or model.Name))

		if state == "Decompte" then
			if lastState ~= "Decompte" then
				portal.maxCountdown = countdown
			end
			portal.maxCountdown = math.max(portal.maxCountdown, countdown)
			if countdown ~= lastCountdown then
				portal.countdownAt = os.clock()
			end
			badgeText.Text = UiStyle.upper(("%s %d"):format(style.text, countdown))
		else
			badgeText.Text = UiStyle.upper(style.text)
		end
		lastCountdown = countdown

		if state ~= lastState then
			lastState = state
			badgeText.TextColor3 = style.color
			UiStyle.setBorderColor(badgeBorder, style.color)
			UiStyle.setFill(badgeFill, style.fill, style.fillTransparency)
			seal.Visible = state == "Scelle"
			nameLabel.TextColor3 = if state == "Scelle" then Colors.Muted else Colors.Text
			playersRow.Visible = state ~= "Scelle"
		end

		countLabel.Text = ("%d / %d"):format(count, maxPlayers)
		for i, d in diamonds do
			d.Visible = i <= maxPlayers
			d.BackgroundColor3 = if i <= count then Colors.Cyan else Colors.Void
		end
	end

	model.AttributeChanged:Connect(refresh)
	refresh()

	-- Animation : le badge pulse pendant le décompte, le sceau tourne.
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		if not gui.Enabled or not gui.Adornee then
			return
		end
		spin += dt
		if lastState == "Decompte" then
			UiStyle.setFill(badgeFill, nil, 0.45 - 0.3 * (0.5 + 0.5 * math.sin(spin * 6)))
		elseif lastState == "Scelle" then
			seal.Rotation = (spin * 20) % 360
		end
	end)

	-- Rattache le panneau à sa Part (elle peut arriver ou repartir avec le streaming).
	local function adorn()
		gui.Adornee = findPart(model, "Panneau")
	end
	model.DescendantAdded:Connect(function(descendant)
		if descendant.Name == "Panneau" then
			adorn()
		end
	end)
	model.DescendantRemoving:Connect(function(descendant)
		if descendant == gui.Adornee then
			task.defer(adorn)
		end
	end)
	adorn()

	gui.Parent = player:WaitForChild("PlayerGui")
	model.Destroying:Once(function()
		connection:Disconnect()
		gui:Destroy()
		portals[model] = nil
	end)
	return portal
end

local function addPortal(model: Instance)
	if model:IsA("Model") and not portals[model] then
		portals[model] = createPanel(model)
	end
end

-- Grand compte à rebours au centre de l'écran (joueur local dans le cercle).
local function createCountdown()
	local screen = new("ScreenGui", {
		Name = "DepartPortail",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local root = new("CanvasGroup", {
		Name = "Depart",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(420, 300),
		GroupTransparency = 1,
		Visible = false,
	}, screen)
	new("UIScale", { Scale = 1 }, root)

	-- Anneau de 24 traits, qui s'éteignent un à un.
	local ring = new("Frame", {
		Name = "Anneau",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 100),
		Size = UDim2.fromOffset(180, 180),
	}, root)
	local ticks: { Frame } = {}
	for i = 1, RING_TICKS do
		local angle = (i - 1) / RING_TICKS * math.pi * 2 - math.pi / 2
		local mark = new("Frame", {
			BackgroundColor3 = Colors.Cyan,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(angle) * 80, 0.5, math.sin(angle) * 80),
			Size = UDim2.fromOffset(16, 4),
			Rotation = math.deg(angle),
		}, ring)
		ticks[i] = mark
	end
	local inner = new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(124, 124),
	}, ring)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, inner)
	new("UIStroke", { Color = Colors.Violet, Thickness = 2, Transparency = 0.3 }, inner)
	local number = UiStyle.title(ring, "7", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(100, 56),
	})
	new("UIStroke", { Color = Colors.Blue, Thickness = 2, Transparency = 0.3 }, number)

	local label = UiStyle.title(root, "Départ dans", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 206),
		Size = UDim2.new(1, 0, 0, 30),
		TextColor3 = Colors.Cyan,
	})
	UiStyle.glitch(label, 3, 6)
	local missionLabel = UiStyle.text(root, "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 244),
		Size = UDim2.new(1, 0, 0, 22),
		FontFace = UiStyle.Fonts.BodyBold,
		TextColor3 = Colors.Text,
	})

	local flash = UiStyle.overlay(screen, Colors.Violet, 1, 20)

	screen.Parent = player:WaitForChild("PlayerGui")

	local shown = false
	local activePortal: Portal? = nil
	local fade = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local function setShown(value: boolean)
		if value == shown then
			return
		end
		shown = value
		if value then
			root.Visible = true
			root.Position = UDim2.fromScale(0.5, 0.42)
			UiStyle.slideIn(root, Vector2.new(0, 20), 0.3)
		else
			local tween = TweenService:Create(root, fade, { GroupTransparency = 1 })
			tween.Completed:Once(function()
				if not shown then
					root.Visible = false
				end
			end)
			tween:Play()
		end
	end

	local function departFlash()
		flash.BackgroundTransparency = 0.15
		TweenService:Create(flash, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
	end

	-- Départ : le serveur fait passer la zone du joueur à "Mission".
	player:GetAttributeChangedSignal("Zone"):Connect(function()
		if player:GetAttribute("Zone") == "Mission" and (shown or activePortal) then
			activePortal = nil
			setShown(false)
			departFlash()
		end
	end)

	-- Vérifie 10 fois par seconde si le joueur est dans un cercle en décompte.
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= CHECK_INTERVAL then
			elapsed = 0
			local character = player.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart")
			local found: Portal? = nil
			if rootPart and rootPart:IsA("BasePart") and player:GetAttribute("Zone") ~= "Mission" then
				for model, portal in portals do
					local zone = findPart(model, "Zone")
					if zone and model:GetAttribute("Etat") == "Decompte" and isInside(zone, rootPart.Position) then
						found = portal
						break
					end
				end
			end
			-- Le portail où on attendait vient de partir en mission avec nous : flash.
			if activePortal and not found and activePortal.model:GetAttribute("Etat") == "EnMission" then
				departFlash()
			end
			activePortal = found
			setShown(found ~= nil)
		end

		local portal = activePortal
		if shown and portal then
			local countdown = tonumber(portal.model:GetAttribute("Decompte")) or 0
			local smooth = math.max(0, countdown - (os.clock() - portal.countdownAt))
			local ratio = if portal.maxCountdown > 0 then math.clamp(smooth / portal.maxCountdown, 0, 1) else 0
			local lit = math.ceil(ratio * RING_TICKS)
			for i, mark in ticks do
				mark.BackgroundColor3 = if i <= lit then Colors.Cyan else Colors.Metal
				mark.BackgroundTransparency = if i <= lit then 0 else 0.5
			end
			number.Text = tostring(countdown)
			missionLabel.Text = tostring(portal.model:GetAttribute("Nom") or portal.model.Name)
		end
	end)
end


-- Surveille l'arrivée du Nexus et de ses portails (le Nexus peut être construit plus tard).
local function watchPortals()
	local onChild = UiStyle.onChild
	onChild(workspace, "Nexus", function(nexus)
		onChild(nexus, "Jeu", function(jeu)
			onChild(jeu, "Portails", function(folder)
				folder.ChildAdded:Connect(addPortal)
				for _, child in folder:GetChildren() do
					addPortal(child)
				end
			end)
		end)
	end)
end

function PortalController.init()
	createCountdown()
	watchPortals()
end

return PortalController
