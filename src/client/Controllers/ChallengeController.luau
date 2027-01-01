--!strict
--[[
	ChallengeController

	Affichage des défis du centre d'entraînement (ChallengeService décide de tout) :
	- le choix du défi, ouvert par StationController depuis la borne (`open`) ;
	- un repère au sol et au-dessus du départ à rejoindre ;
	- le compte à rebours, le chrono et le score en haut de l'écran, sans cadre ;
	- la note à la fin, avec le record du joueur et un bouton pour rejouer.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Challenges = require(ReplicatedStorage.Shared.Data.Challenges)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local ChallengeController = {}

local Colors = UiStyle.Colors
local new = UiStyle.new
local player = Players.LocalPlayer

local NOTICE_TIME = 3 -- secondes d'affichage d'un message (abandon, temps écoulé)
local GO_TIME = 0.7
local GRADE_COLORS = {
	S = Color3.fromHex("FFC94D"),
	A = Colors.Cyan,
	B = Colors.Blue,
	C = Colors.Magenta,
	D = Colors.Muted,
}

type State = { [string]: any }

local request: RemoteEvent
local gui: ScreenGui
local hud: Frame
local hudName: TextLabel
local hudTime: TextLabel
local hudInfo: TextLabel
local quitButton: TextButton
local big: TextLabel
local marker: Part
local markerGui: BillboardGui
local markerText: TextLabel
local path: Beam -- trait au sol, du joueur au départ

local state: State? = nil
local goUntil = 0
local noticeToken = 0
local result: { close: (instant: boolean?) -> (), best: TextLabel, id: string }? = nil

local function stroke(label: TextLabel)
	label.TextStrokeColor3 = Colors.Void
	label.TextStrokeTransparency = 0.3
end

local function bold(parent: Instance, name: string, props: { [string]: any }): TextLabel
	local label = UiStyle.text(parent, "", props)
	label.Name = name
	label.FontFace = UiStyle.Fonts.BodyBold
	stroke(label)
	return label
end

local function plural(count: number, word: string): string
	return ("%d %s%s"):format(count, word, if count > 1 then "s" else "")
end

-- Ferme sur Échap, B, ou quand `tooFar` devient vrai. Renvoie la fonction de fermeture.
local function closable(window: CanvasGroup, tooFar: (() -> boolean)?, onClose: () -> ()): (boolean?) -> ()
	local connections: { RBXScriptConnection } = {}
	local closed = false
	local function close(instant: boolean?)
		if closed then
			return
		end
		closed = true
		for _, connection in connections do
			connection:Disconnect()
		end
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(window) then
			GuiService.SelectedObject = nil
		end
		if instant then
			window:Destroy()
		else
			UiStyle.slideOut(window, Vector2.new(0, 20), 0.2, function()
				window:Destroy()
			end)
		end
		onClose()
	end
	table.insert(connections, UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			close(false)
		end
	end))
	if tooFar then
		table.insert(connections, RunService.Heartbeat:Connect(function()
			if tooFar() then
				close(false)
			end
		end))
	end
	return close
end

local function selectOnGamepad(button: GuiObject)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = button
	end
end

----------------------------------------------------------------------
-- Choix du défi (borne)
----------------------------------------------------------------------

export type Options = {
	screen: ScreenGui,
	counter: BasePart,
	maxDistance: number,
	onClose: () -> (), -- appelé une fois, quelle que soit la fermeture
}

function ChallengeController.open(options: Options): (boolean?) -> ()
	if result then
		result.close(true)
	end
	local window, content = UiStyle.panel(options.screen, {
		name = "ChoixDefi",
		size = UDim2.fromScale(0.94, 0.96),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		cut = 20,
		transparency = 0.06,
	})
	new("UISizeConstraint", { MaxSize = Vector2.new(720, 312) }, window)
	UiStyle.title(content, "Défis", {
		Position = UDim2.fromOffset(28, 18),
		Size = UDim2.new(1, -120, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	local close = closable(window, function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		return not options.counter.Parent
			or not (root and root:IsA("BasePart"))
			or (root.Position - options.counter.Position).Magnitude > options.maxDistance
	end, options.onClose)

	local leave = new("TextButton", {
		Name = "Fermer",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 10),
		Size = UDim2.fromOffset(44, 44),
		FontFace = UiStyle.Fonts.BodyBold,
		Text = "X",
		TextColor3 = Colors.Muted,
		TextSize = 24,
		ZIndex = 5,
	}, content)
	leave.Activated:Connect(function()
		close(false)
	end)

	local first: GuiObject? = nil
	for i, challenge in Challenges.LIST do
		local row = new("Frame", {
			Name = challenge.id,
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 28, 0, 56 + (i - 1) * 80),
			Size = UDim2.new(1, -56, 0, 72),
			ZIndex = 4,
		}, content)
		new("Frame", { -- filet entre les lignes
			BackgroundColor3 = Colors.Violet,
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 1),
			ZIndex = 4,
		}, row)
		local name = bold(row, "Nom", {
			Position = UDim2.fromOffset(0, 10),
			Size = UDim2.new(1, -190, 0, 24),
			TextColor3 = Colors.Cyan,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		name.Text = UiStyle.upper(challenge.name)
		UiStyle.text(row, challenge.rule, {
			Name = "Regle",
			Position = UDim2.fromOffset(0, 34),
			Size = UDim2.new(1, -190, 0, 38),
			TextScaled = false,
			TextSize = 17,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		local button = UiStyle.button(row, "Lancer", function()
			request:FireServer(challenge.id)
			close(false)
		end, {
			Name = "Lancer",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 2),
			Size = UDim2.fromOffset(168, 64),
		})
		first = first or button.root
	end
	UiStyle.slideIn(window, Vector2.new(0, 24), 0.25)
	if first then
		selectOnGamepad(first)
	end
	return close
end

-- La note est-elle à l'écran ? (B la ferme, sans esquiver en plus)
function ChallengeController.isResultOpen(): boolean
	return result ~= nil
end

----------------------------------------------------------------------
-- Note de fin
----------------------------------------------------------------------

local function showResult(message: State)
	if result then
		result.close(true)
	end
	local challenge = Challenges.byId[message.id]
	local color = GRADE_COLORS[message.grade] or Colors.Text
	local window, content = UiStyle.panel(gui, {
		name = "NoteDefi",
		size = UDim2.new(0.94, 0, 0, 268),
		position = UDim2.fromScale(0.5, 0.46),
		anchor = Vector2.new(0.5, 0.5),
		cut = 20,
		border = color,
		transparency = 0.06,
	})
	new("UISizeConstraint", { MaxSize = Vector2.new(520, 268) }, window)

	-- Police FAILLE (images) : un TextLabel s'arrête à 100 pixels.
	local size = UDim2.fromOffset(150, 116)
	local letter = UiStyle.title(content, message.grade, {
		Name = "Note",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(104, 92),
		Size = UDim2.fromOffset(240, 186),
		TextColor3 = color,
	})
	TweenService:Create(letter, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = size }):Play()

	local function line(name: string, y: number, height: number, lineColor: Color3): TextLabel
		return bold(content, name, {
			Position = UDim2.fromOffset(196, y),
			Size = UDim2.new(1, -224, 0, height),
			TextColor3 = lineColor,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
	end
	line("Defi", 26, 22, Colors.Muted).Text = UiStyle.upper(challenge.name)
	line("Score", 54, 40, Colors.Text).Text = Challenges.format(challenge, message.score)
	local detail = line("Detail", 100, 20, Colors.Muted)
	if message.id ~= "Frappe" then
		detail.Text = if message.touches == 0 then "Aucune touche" else plural(message.touches, "touche")
		if message.id == "Reflexes" and message.touches > 0 then
			detail.Text ..= (" (+%d s)"):format(message.touches * Challenges.TOUCH_PENALTY)
		end
	end
	local best = line("Record", 130, 22, Colors.Cyan)

	local close = closable(window, nil, function()
		result = nil
	end)
	local again = UiStyle.button(content, "Rejouer", function()
		request:FireServer(message.id)
		close(false)
	end, {
		Name = "Rejouer",
		Position = UDim2.new(0, 24, 1, -88),
		Size = UDim2.new(0.5, -30, 0, 64),
	})
	UiStyle.button(content, "Fermer", function()
		close(false)
	end, {
		Name = "Fermer",
		Position = UDim2.new(0.5, 6, 1, -88),
		Size = UDim2.new(0.5, -30, 0, 64),
	})
	result = { close = close, best = best, id = message.id }
	UiStyle.slideIn(window, Vector2.new(0, 24), 0.25)
	selectOnGamepad(again.root)
end

local function showRecord(message: State)
	local open = result
	if open and open.id == message.id then
		open.best.Text = if message.isRecord
			then "Nouveau record !"
			else "Ton record : " .. Challenges.format(Challenges.byId[message.id], message.best)
		open.best.TextColor3 = if message.isRecord then GRADE_COLORS.S else Colors.Cyan
	end
end

----------------------------------------------------------------------
-- Pendant le défi
----------------------------------------------------------------------

local function notice(text: string)
	noticeToken += 1
	local token = noticeToken
	hud.Visible = true
	quitButton.Visible = false
	hudName.Text, hudTime.Text, hudInfo.Text = "", "", text
	hudInfo.Position = UDim2.fromOffset(0, 26)
	task.delay(NOTICE_TIME, function()
		if noticeToken == token and not state then
			hud.Visible = false
		end
	end)
end

local function infoText(current: State): string
	local touches = plural(current.touches, "touche")
	if current.id == "Reflexes" then
		return ("Laser %d/%d   %s"):format(current.gate, current.gates, touches)
	elseif current.id == "Esquive" then
		return ("%s   %s"):format(plural(current.score, "esquive"), touches)
	end
	return ("%d pts"):format(current.score)
end

local function onState(message: State)
	local phase = message.phase
	if phase == "Record" then
		showRecord(message)
		return
	end
	if phase == "Fini" or phase == "Annule" then
		state = nil
		hud.Visible = false
		big.Visible = false
		marker.Parent = nil
		markerGui.Enabled = false
		path.Enabled = false
		if phase == "Fini" then
			showResult(message)
		else
			notice(message.reason or "Défi abandonné")
		end
		return
	end

	if phase == "Rejoindre" and result then
		result.close(true)
	end
	if phase == "EnCours" and not (state and state.phase == "EnCours") then
		goUntil = os.clock() + GO_TIME
	end
	state = message
	noticeToken += 1
	local challenge = Challenges.byId[message.id]
	hud.Visible = true
	quitButton.Visible = true
	hudName.Text = UiStyle.upper(challenge.name)
	local waiting = phase ~= "EnCours"
	hudInfo.Text = if phase == "Rejoindre" then challenge.goal elseif waiting then "Prépare-toi" else infoText(message)

	marker.Size = Vector3.new(0.15, message.radius * 2, message.radius * 2)
	marker.CFrame = CFrame.new(message.target + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	marker.Parent = if waiting then workspace else nil
	markerGui.Enabled = phase == "Rejoindre"
	path.Enabled = phase == "Rejoindre"
	-- pas encore de chrono : la consigne remonte sous le nom du défi
	hudInfo.Position = UDim2.fromOffset(0, if waiting then 26 else 66)
	quitButton.Position = UDim2.new(0.5, 0, 0, if waiting then 46 else 86)
end

local function render()
	local current = state
	if not current then
		return
	end
	local left = math.max(0, current.at - workspace:GetServerTimeNow())
	if current.phase == "Compte" then
		big.Visible = true
		big.Text = tostring(math.clamp(math.ceil(left), 1, Challenges.COUNTDOWN))
		hudTime.Text = ""
	elseif current.phase == "EnCours" then
		big.Visible = os.clock() < goUntil
		big.Text = "GO !"
		-- Réflexes : le temps monte ; les autres : il reste…
		local challenge = Challenges.byId[current.id]
		local shown = if challenge.lowerIsBetter
			then challenge.duration - left + current.touches * Challenges.TOUCH_PENALTY
			else left
		hudTime.Text = (("%.1f"):format(shown):gsub("%.", ","))
	else
		big.Visible = false
		hudTime.Text = ""
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local from = path.Attachment0
			if not from or from.Parent ~= root then -- premier défi, ou personnage réapparu
				from = root:FindFirstChild("RootAttachment") :: Attachment? or new("Attachment", { Name = "TraitDefi" }, root)
				path.Attachment0 = from
			end
			markerText.Text = ("DÉPART  %d m"):format(math.round((root.Position - current.target).Magnitude))
		end
	end
end

local function createGui()
	gui = new("ScreenGui", {
		Name = "Defis",
		ResetOnSpawn = false,
		DisplayOrder = 9,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	hud = new("Frame", {
		Name = "EnCours",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(320, 132),
		Visible = false,
	}, gui)
	local function centred(name: string, y: number, height: number, color: Color3): TextLabel
		return bold(hud, name, {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, height),
			TextColor3 = color,
		})
	end
	hudName = centred("Nom", 0, 20, Colors.Cyan)
	hudTime = centred("Temps", 20, 44, Colors.Text)
	hudInfo = centred("Info", 66, 22, Colors.Text)
	quitButton = new("TextButton", {
		Name = "Abandonner",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 88),
		Size = UDim2.fromOffset(140, 44),
		FontFace = UiStyle.Fonts.Body,
		Text = "Abandonner",
		TextColor3 = Colors.Muted,
		TextSize = 17,
		TextStrokeColor3 = Colors.Void,
		TextStrokeTransparency = 0.4,
		Selectable = false,
	}, hud)
	quitButton.Activated:Connect(function()
		request:FireServer()
	end)
	big = bold(gui, "Compte", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.34),
		Size = UDim2.fromOffset(300, 120),
		Visible = false,
	})

	marker = new("Part", {
		Name = "DepartDefi",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Colors.Cyan,
		Transparency = 0.65,
	})
	markerGui = new("BillboardGui", {
		Name = "RepereDepart",
		Adornee = marker,
		AlwaysOnTop = true,
		Enabled = false,
		ResetOnSpawn = false,
		Size = UDim2.fromOffset(170, 26),
		StudsOffsetWorldSpace = Vector3.new(0, 8, 0),
	}, player:WaitForChild("PlayerGui"))
	path = new("Beam", {
		Name = "Chemin",
		Attachment1 = new("Attachment", nil, marker),
		Color = ColorSequence.new(Colors.Cyan),
		FaceCamera = true,
		LightEmission = 1,
		LightInfluence = 0,
		Width0 = 0.25,
		Width1 = 0.6,
		Transparency = NumberSequence.new(0.35),
		Enabled = false,
	}, marker)
	markerText = bold(markerGui, "Texte", { Size = UDim2.fromScale(1, 1), TextColor3 = Colors.Cyan })
end

function ChallengeController.init()
	request = Remotes.get("ChallengeRequest")
	createGui()
	Remotes.get("ChallengeState").OnClientEvent:Connect(onState)
	RunService.RenderStepped:Connect(render)
end

return ChallengeController
