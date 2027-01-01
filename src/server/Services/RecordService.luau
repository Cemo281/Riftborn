--!strict
--[[
	RecordService

	Meilleurs scores des défis : un OrderedDataStore par défi (`Riftborn_Defi_<id>_v1`, clé
	`Player_<UserId>`), et les 5 premiers sur le grand écran `Nexus.Jeu.Entrainement.EcranRecords`.
	- Dans Studio, les stores portent le suffixe `_Studio` : les tests ne vont pas dans le vrai classement.
	- Les scores faits sur ce serveur s'affichent tout de suite, même si le DataStore ne répond pas ;
	  ceux des autres serveurs arrivent à la lecture suivante.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Challenges = require(ReplicatedStorage.Shared.Data.Challenges)

type Challenge = Challenges.Challenge

local KEY_PREFIX = "Player_"
local TOP = 5
local REFRESH = 60 -- secondes entre deux lectures du classement
local PIXELS_PER_STUD = 20

local VIOLET = Color3.fromHex("9B6BFF")
local CYAN = Color3.fromHex("5CE1FF")
local WHITE = Color3.fromHex("DCEBFF")
local MUTED = Color3.fromHex("8C93B0")
local GOLD = Color3.fromHex("FFC94D")
local VOID = Color3.fromHex("0B0618")
local BOLD = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)

type Row = { rank: TextLabel, name: TextLabel, score: TextLabel }

local RecordService = {}

local stores: { [string]: OrderedDataStore } = {}
local saved: { [string]: { [number]: number } } = {} -- dernier classement lu : UserId -> score
local here: { [string]: { [number]: number } } = {} -- meilleurs scores faits sur ce serveur
local names: { [number]: string } = {}
local rows: { [string]: { Row } } = {}
local warned = false

local function warnOnce(message: string)
	if not warned then
		warned = true
		warn("[Records] DataStore inaccessible, classement de ce serveur seulement : " .. message)
	end
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		names[userId] = player.Name
	elseif not names[userId] then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		if not ok then
			return "???" -- pas gardé : nouvel essai à la lecture suivante
		end
		names[userId] = name
	end
	return names[userId]
end

local function draw(challenge: Challenge)
	local list = rows[challenge.id]
	if not list then
		return -- écran absent
	end
	local merged = table.clone(saved[challenge.id])
	for userId, score in here[challenge.id] do
		local other = merged[userId]
		if not other or Challenges.isBetter(challenge, score, other) then
			merged[userId] = score
		end
	end
	local entries = {}
	for userId, score in merged do
		table.insert(entries, { userId = userId, score = score })
	end
	table.sort(entries, function(a, b)
		if a.score == b.score then
			return a.userId < b.userId
		end
		return Challenges.isBetter(challenge, a.score, b.score)
	end)
	for i, row in list do
		local entry = entries[i]
		local name = if entry then nameOf(entry.userId) else "—"
		row.name.Text = name
		row.name.TextColor3 = if not entry then MUTED elseif i == 1 then GOLD else WHITE
		row.score.Text = if entry then Challenges.format(challenge, entry.score) else ""
	end
end

local function read(challenge: Challenge)
	local store = stores[challenge.id]
	if not store then
		return
	end
	local ok, result = pcall(function()
		return store:GetSortedAsync(challenge.lowerIsBetter, TOP):GetCurrentPage()
	end)
	if not ok then
		warnOnce(tostring(result))
		return
	end
	local scores = {}
	for _, entry in result do
		local userId = tonumber((tostring(entry.key):gsub("^" .. KEY_PREFIX, "")))
		if userId then
			scores[userId] = entry.value
		end
	end
	saved[challenge.id] = scores
end

-- Enregistre un score. Renvoie le meilleur score du joueur et s'il vient d'être battu. Attend le DataStore.
function RecordService.submit(player: Player, challenge: Challenge, score: number): (number, boolean)
	local mine = here[challenge.id]
	local userId = player.UserId
	local best, isNew = score, true
	local known = mine[userId]
	if known and not Challenges.isBetter(challenge, score, known) then
		best, isNew = known, false
	end
	mine[userId] = best
	names[userId] = player.Name

	local store = stores[challenge.id]
	if store and userId > 0 then -- joueurs simulés (UserId négatif) : jamais sauvegardés
		local ok, err = pcall(function()
			store:UpdateAsync(KEY_PREFIX .. userId, function(old: any)
				if type(old) == "number" and not Challenges.isBetter(challenge, best, old) then
					isNew = isNew and best ~= old
					if Challenges.isBetter(challenge, old, best) then
						best, isNew = old, false
					end
					return nil :: any -- rien à écrire
				end
				return best, { userId }
			end)
		end)
		if ok then
			mine[userId] = best
		else
			warnOnce(tostring(err))
		end
	end
	task.spawn(draw, challenge)
	return best, isNew
end

local function label(parent: Instance, text: string, x: number, y: number, w: number, h: number, color: Color3): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Position = UDim2.fromScale(x, y)
	item.Size = UDim2.fromScale(w, h)
	item.FontFace = BOLD
	item.Text = text
	item.TextColor3 = color
	item.TextScaled = true
	item.Parent = parent
	return item
end

local function createBoard(screen: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Records"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.LightInfluence = 0
	gui.Brightness = 1.3
	gui.MaxDistance = 250
	gui.ZOffset = 2 -- devant l'image de l'écran

	local back = Instance.new("Frame") -- cache les courbes de l'image, garde son cadre
	back.BackgroundColor3 = VOID
	back.BackgroundTransparency = 0.1
	back.BorderSizePixel = 0
	back.Position = UDim2.fromScale(0.03, 0.09)
	back.Size = UDim2.fromScale(0.94, 0.82)
	back.Parent = gui

	label(back, "RECORDS", 0.3, 0.01, 0.4, 0.17, VIOLET)
	local width = 1 / #Challenges.LIST
	for c, challenge in Challenges.LIST do
		local column = Instance.new("Frame")
		column.BackgroundTransparency = 1
		column.Position = UDim2.fromScale((c - 1) * width, 0.2)
		column.Size = UDim2.fromScale(width, 0.8)
		column.Parent = back
		label(column, challenge.name, 0.05, 0, 0.9, 0.18, CYAN)
		local line = Instance.new("Frame")
		line.BackgroundColor3 = VIOLET
		line.BorderSizePixel = 0
		line.Position = UDim2.fromScale(0.06, 0.19)
		line.Size = UDim2.new(0.88, 0, 0, 2)
		line.Parent = column
		local list: { Row } = {}
		for i = 1, TOP do
			local y = 0.22 + (i - 1) * 0.152
			local row = {
				rank = label(column, tostring(i), 0.05, y, 0.07, 0.145, MUTED),
				name = label(column, "—", 0.14, y, 0.46, 0.145, MUTED),
				score = label(column, "", 0.61, y, 0.34, 0.145, CYAN),
			}
			row.name.TextXAlignment = Enum.TextXAlignment.Left
			row.score.TextXAlignment = Enum.TextXAlignment.Right
			list[i] = row
		end
		rows[challenge.id] = list
	end
	gui.Parent = screen
end

local function setup()
	local ent = workspace:WaitForChild("Nexus"):WaitForChild("Jeu"):WaitForChild("Entrainement")
	local screen = ent:WaitForChild("EcranRecords", 10)
	if not (screen and screen:IsA("BasePart")) then
		warn("[Records] Nexus.Jeu.Entrainement.EcranRecords introuvable : pas de classement affiché")
		return
	end
	createBoard(screen)
	while true do
		for _, challenge in Challenges.LIST do
			read(challenge)
			draw(challenge)
		end
		task.wait(REFRESH)
	end
end

function RecordService.init()
	local suffix = if RunService:IsStudio() then "_Studio" else ""
	for _, challenge in Challenges.LIST do
		saved[challenge.id] = {}
		here[challenge.id] = {}
		local ok, result = pcall(function()
			return DataStoreService:GetOrderedDataStore("Riftborn_Defi_" .. challenge.id .. "_v1" .. suffix)
		end)
		if ok then
			stores[challenge.id] = result
		else
			warnOnce(tostring(result))
		end
	end
	task.spawn(setup)
end

return RecordService
