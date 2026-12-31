--!strict
--[[
	TravelController

	Écran de traversée entre le Nexus et une mission (deux serveurs différents, voir TravelService).
	Lit l'attribut `Voyage` que le serveur écrit sur le joueur : "Aller", "Arrivee", "Retour", "Echec".
	Le même écran est donné à Roblox pour couvrir le chargement (SetTeleportGui), et il s'affiche dès
	l'arrivée jusqu'à ce que le personnage soit là : pas de vue vide entre les deux.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local TravelController = {}

local FADE = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local ARRIVAL_LIMIT = 90 -- secondes : au-delà, l'écran s'efface quoi qu'il arrive
local DATA_WAIT = 5 -- secondes pendant lesquelles les données de voyage peuvent encore arriver
local FRAME_COLOR = Color3.fromHex("9D7BFF")

local TEXTS: { [string]: { title: string, info: string } } = {
	Aller = { title = "En vol", info = "Cap sur la zone d'invasion..." },
	Arrivee = { title = "En vol", info = "On attend le reste du groupe..." },
	Retour = { title = "Retour au Nexus", info = "Le vaisseau te ramène..." },
	Echec = { title = "Départ impossible", info = "Le vaisseau n'a pas pu décoller. Réessaie dans un instant." },
	Largage = { title = "En vol", info = "Prépare-toi à sauter..." },
}

local player = Players.LocalPlayer

local veil: string? = nil -- texte affiché à la demande de ShipController (clé de TEXTS)
local refresh: (() -> ())? = nil

-- Montre l'écran pendant une scène du vaisseau (nil : le laisser suivre le voyage).
function TravelController.setVeil(key: string?)
	veil = key
	if refresh then
		refresh()
	end
end

-- Données du voyage qui a amené le joueur ici (nil : il vient de lancer le jeu).
local function arrivalData(): any
	local ok, data = pcall(function()
		return TeleportService:GetLocalPlayerTeleportData()
	end)
	return if ok and type(data) == "table" then data else nil
end

-- Appelle `callback` si le joueur vient d'un autre serveur du jeu : tout de suite si on le sait déjà,
-- sinon dès que ses données de voyage arrivent.
function TravelController.onArrival(callback: () -> ())
	local function isArriving(): boolean
		local data = arrivalData()
		return data ~= nil and (data.mission ~= nil or data.retour ~= nil)
	end
	if isArriving() then
		callback()
		return
	end
	task.spawn(function()
		local limit = os.clock() + DATA_WAIT
		while os.clock() < limit do
			task.wait(0.1)
			if isArriving() then
				callback()
				return
			end
		end
	end)
end

function TravelController.init()
	local screen = UiStyle.new("ScreenGui", {
		Name = "Traversee",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 100,
		Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local root = UiStyle.new("CanvasGroup", {
		Name = "Fond",
		BackgroundColor3 = UiStyle.Colors.Void,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		GroupTransparency = 1,
	}, screen)
	local title = UiStyle.title(root, "Traversée", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.new(0.8, 0, 0, 48),
	})
	local line = UiStyle.new("Frame", {
		Name = "Faille",
		BackgroundColor3 = FRAME_COLOR,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(260, 2),
	}, root)
	local info = UiStyle.text(root, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.58),
		Size = UDim2.new(0.8, 0, 0, 24),
		TextColor3 = UiStyle.Colors.Muted,
	})
	screen.Parent = player:WaitForChild("PlayerGui")

	-- Le trait respire tant que l'écran est visible.
	RunService.RenderStepped:Connect(function()
		if screen.Enabled then
			line.Size = UDim2.fromOffset(200 + 80 * math.sin(os.clock() * 2.5), 2)
		end
	end)

	local shown = false
	local function setShown(value: boolean, instant: boolean?)
		if value == shown then
			return
		end
		shown = value
		if value then
			screen.Enabled = true
		end
		if instant then
			root.GroupTransparency = if value then 0 else 1
			screen.Enabled = value
			return
		end
		local tween = TweenService:Create(root, FADE, { GroupTransparency = if value then 0 else 1 })
		tween.Completed:Once(function()
			if not shown then
				screen.Enabled = false
			end
		end)
		tween:Play()
	end

	local arriving = false

	local function update()
		local state = player:GetAttribute("Voyage")
		local texts = TEXTS[if state == nil and arriving then "Arrivee" else tostring(state)]
		if texts then
			title.Text = UiStyle.upper(texts.title)
			info.Text = texts.info
		end
		if state == nil and arriving then
			info.Text = "Presque arrivé..." -- le groupe est là, ou le Nexus se charge
		end
		if veil then
			title.Text = UiStyle.upper(TEXTS[veil].title)
			info.Text = TEXTS[veil].info
		end
		-- Au départ, on voit d'abord le vaisseau décoller : l'écran attend `setVeil`.
		local watching = state == "Aller" and player:GetAttribute("EnVol") ~= nil
		setShown(veil ~= nil or (texts ~= nil and not watching), arriving)
		if state == "Aller" or state == "Retour" then
			-- Copie donnée à Roblox : elle reste affichée pendant le changement de serveur.
			local copy = screen:Clone()
			copy.Enabled = true
			local cover = copy:FindFirstChild("Fond")
			if cover and cover:IsA("CanvasGroup") then
				cover.GroupTransparency = 0
			end
			pcall(function()
				TeleportService:SetTeleportGui(copy)
			end)
		end
	end
	player:GetAttributeChangedSignal("Voyage"):Connect(update)
	refresh = update
	update()

	TravelController.onArrival(function()
		arriving = true
		update()
		-- L'écran s'efface quand le personnage est là et que le groupe ne s'attend plus.
		task.spawn(function()
			local limit = os.clock() + ARRIVAL_LIMIT
			while os.clock() < limit do
				local character = player.Character
				local ready = character and character:FindFirstChild("HumanoidRootPart")
				if ready and player:GetAttribute("Voyage") == nil then
					task.wait(0.3) -- le temps que le serveur pose le personnage à sa place
					break
				end
				task.wait(0.1)
			end
			arriving = false
			update()
		end)
	end)
end

return TravelController
