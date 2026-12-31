--!strict
--[[
	TravelService

	Missions séparées : chaque groupe joue dans son propre serveur, avec sa copie de la map.
	- Départ : au Nexus, les joueurs du cercle partent ensemble vers un serveur réservé de la même
	  place (`depart`). Le portail est libre aussitôt pour les suivants.
	- Arrivée : le serveur réservé attend que le groupe soit là (appareil prêt, données chargées),
	  puis lance la mission (WaveService). Un joueur en retard rejoint la mission en cours.
	- Retour : défaite ou « Rentrer au Nexus » -> un Nexus public (`goHome`).
	- Échec : on réessaie, puis le joueur reste au Nexus avec un message.

	Le numéro de mission voyage dans les données de téléportation, que le joueur peut voir et imiter :
	elles ne comptent que dans un serveur réservé, où seul notre code peut l'envoyer.

	Dans Studio, les missions se jouent dans le même serveur, comme avant. Pour tester les voyages
	(mode Test) : game.ServerScriptService:SetAttribute("TesterVoyages", true) côté serveur, en Play.

	Attribut écrit sur chaque Player, lu par TravelController : `Voyage` =
	"Aller" | "Arrivee" | "Retour" | "Echec" | nil (aucun voyage).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")

local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local DataService = require(ServerScriptService.Services.DataService)
local WaveService = require(ServerScriptService.Services.WaveService)

local TRIES = 3 -- essais avant d'abandonner un voyage
local RETRY_DELAY = 2 -- secondes entre deux essais
local STUCK_TIME = 60 -- toujours là après ce temps : le voyage a échoué sans prévenir
local GROUP_WAIT = 20 -- secondes d'attente des joueurs du groupe qui ne sont pas encore arrivés
local READY_WAIT = 45 -- secondes d'attente au plus, même si un joueur présent n'est pas prêt
local DATA_WAIT = 10 -- secondes d'attente au plus des données de voyage d'un joueur
local DATA_GRACE = 1 -- secondes laissées à ces données une fois l'appareil du joueur prêt
local FAIL_MESSAGE_TIME = 5 -- secondes d'affichage du message d'échec
local TEST_ATTRIBUTE = "TesterVoyages"

type Trip = { mission: string, count: number }
-- Voyage en cours d'un joueur : `tries` compte les échecs annoncés par Roblox après le départ.
type Journey = { home: boolean, tries: number }

local TravelService = {}

local journeys: { [Player]: Journey } = {}
local trip: Trip? = nil -- mission de ce serveur (nil : c'est un Nexus)
local missionStarted = false
local arrived: { [Player]: boolean } = {} -- joueurs accueillis dans ce serveur de mission

-- Les missions partent-elles vers un autre serveur ?
function TravelService.isEnabled(): boolean
	return not RunService:IsStudio() or ServerScriptService:GetAttribute(TEST_ATTRIBUTE) == true
end

function TravelService.isMissionServer(): boolean
	return trip ~= nil
end

function TravelService.isTraveling(player: Player): boolean
	return journeys[player] ~= nil
end

----------------------------------------------------------------------
-- Départs
----------------------------------------------------------------------

local function fail(player: Player, reason: string)
	local journey = journeys[player]
	if not journey then
		return
	end
	journeys[player] = nil
	warn(("[Voyage] %s n'a pas pu partir : %s"):format(player.Name, reason))
	if player.Parent ~= Players then
		return
	end
	if journey.home then
		-- Plus rien à faire dans un serveur de mission terminée. La progression est sauvegardée au départ.
		player:Kick("Le retour au Nexus n'a pas marché. Relance le jeu : ta progression est gardée.")
		return
	end
	player:SetAttribute("Voyage", "Echec")
	task.delay(FAIL_MESSAGE_TIME, function()
		if player:GetAttribute("Voyage") == "Echec" then
			player:SetAttribute("Voyage", nil)
		end
	end)
end

-- Envoie ces joueurs (déjà inscrits dans `journeys`). Plusieurs essais si Roblox refuse l'appel.
local function send(players: { Player }, options: TeleportOptions)
	local lastError = ""
	for attempt = 1, TRIES do
		local present: { Player } = {}
		for _, player in players do
			if player.Parent == Players and journeys[player] then
				table.insert(present, player)
			end
		end
		if #present == 0 then
			return
		end
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, present, options)
		end)
		if ok then
			return
		end
		lastError = tostring(err)
		if attempt < TRIES then
			task.wait(RETRY_DELAY)
		end
	end
	for _, player in players do
		fail(player, lastError)
	end
end

local function begin(players: { Player }, home: boolean, options: TeleportOptions, delay: number)
	for _, player in players do
		local journey: Journey = { home = home, tries = 0 }
		journeys[player] = journey
		player:SetAttribute("Voyage", if home then "Retour" else "Aller")
		task.delay(STUCK_TIME, function()
			if journeys[player] == journey then
				fail(player, "toujours là après " .. STUCK_TIME .. " s")
			end
		end)
	end
	if delay > 0 then
		task.delay(delay, send, players, options)
	else
		task.spawn(send, players, options)
	end
end

-- Fait partir un groupe dans son propre serveur de mission, après `delay` secondes (décollage).
function TravelService.depart(missionId: string, players: { Player }, delay: number?)
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = HttpService:GenerateGUID(false)
	options:SetTeleportData({ mission = missionId, count = #players })
	print(("[Voyage] mission %s : départ de %d joueur(s)"):format(missionId, #players))
	begin(players, false, options, delay or 0)
end

-- Renvoie des joueurs dans un Nexus public.
function TravelService.goHome(players: { Player })
	local leaving: { Player } = {}
	for _, player in players do
		if player.Parent == Players and not journeys[player] then
			table.insert(leaving, player)
		end
	end
	if #leaving == 0 then
		return
	end
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ retour = true })
	begin(leaving, true, options, 0)
end

-- L'appel a réussi mais ce joueur n'est pas parti : on le renvoie seul, au même endroit.
local function onInitFailed(
	player: Player,
	result: Enum.TeleportResult,
	message: string,
	_placeId: number,
	options: TeleportOptions
)
	local journey = journeys[player]
	if not journey or result == Enum.TeleportResult.IsTeleporting then
		return -- pas un voyage à nous, ou déjà en route
	end
	journey.tries += 1
	if journey.tries >= TRIES then
		fail(player, ("%s (%s)"):format(message, result.Name))
		return
	end
	task.wait(RETRY_DELAY)
	if journeys[player] == journey then
		send({ player }, options)
	end
end

----------------------------------------------------------------------
-- Arrivées (serveur de mission)
----------------------------------------------------------------------

-- Ce serveur a-t-il le droit de jouer une mission ? (serveur réservé, ou Studio)
local function canHost(): boolean
	return RunService:IsStudio() or (game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0)
end

-- Mission demandée par les données de voyage du joueur (nil : aucune, ou pas encore reçues).
local function readTrip(player: Player): Trip?
	local ok, joinData = pcall(function(): any
		return player:GetJoinData()
	end)
	local data = if ok and type(joinData) == "table" then joinData.TeleportData else nil
	if type(data) ~= "table" or type(data.mission) ~= "string" then
		return nil
	end
	local mission = Missions[data.mission]
	if not mission or mission.sealed then
		return nil
	end
	local count = if type(data.count) == "number" and data.count == data.count then data.count else 1
	return { mission = data.mission, count = math.clamp(math.floor(count), 1, mission.maxPlayers) }
end

-- Les données de voyage viennent de l'appareil du joueur : elles peuvent arriver un peu après lui.
local function waitTrip(player: Player): Trip?
	local limit = os.clock() + DATA_WAIT
	local connected = false
	while player.Parent == Players and os.clock() < limit and not trip do
		local found = readTrip(player)
		if found then
			return found
		end
		if not connected and player.Presence == Enum.PlayerPresence.Connected then
			connected = true
			limit = math.min(limit, os.clock() + DATA_GRACE)
		end
		task.wait(0.1)
	end
	return trip -- un autre joueur du groupe a pu l'apporter entre-temps
end

local function isReady(player: Player): boolean
	return arrived[player] == true
		and player.Presence == Enum.PlayerPresence.Connected
		and DataService.get(player) ~= nil
end

-- Attend le groupe, puis lance la mission.
local function runMissionServer(current: Trip)
	local startedAt = os.clock()
	while true do
		local present = Players:GetPlayers()
		local ready = 0
		for _, player in present do
			if isReady(player) then
				ready += 1
			end
		end
		local elapsed = os.clock() - startedAt
		local allHere = #present >= current.count or elapsed >= GROUP_WAIT
		if #present > 0 and ((allHere and ready == #present) or elapsed >= READY_WAIT) then
			break
		end
		task.wait(0.25)
	end

	missionStarted = true
	local group: { Player } = {}
	for _, player in Players:GetPlayers() do
		if arrived[player] then -- les autres rejoindront la mission une fois accueillis
			table.insert(group, player)
		end
	end
	for _, player in group do
		player:SetAttribute("Voyage", nil)
	end
	if not WaveService.startMission(current.mission, group) then
		TravelService.goHome(group)
	end
end

-- À appeler pour chaque joueur qui rejoint. Renvoie true s'il vient jouer une mission ici :
-- il n'apparaît pas au Nexus, c'est la mission qui le fera apparaître. Peut attendre un instant,
-- sauf dans un Nexus public.
function TravelService.receive(player: Player): boolean
	if not canHost() then
		return false
	end
	local current = trip or waitTrip(player)
	if not current then
		return false
	end
	arrived[player] = true
	if not trip then
		trip = current
		player:SetAttribute("Voyage", "Arrivee")
		task.defer(runMissionServer, current) -- après l'accueil complet du joueur (HubService)
		return true
	end
	-- Le groupe se rassemble encore, ou la mission est déjà lancée (retard, reconnexion).
	if not missionStarted then
		player:SetAttribute("Voyage", "Arrivee")
	else
		task.defer(function()
			local limit = os.clock() + READY_WAIT
			while not isReady(player) and player.Parent == Players and os.clock() < limit do
				task.wait(0.25)
			end
			if not WaveService.joinMission(player) then
				TravelService.goHome({ player })
			end
		end)
	end
	return true
end

function TravelService.init()
	TeleportService.TeleportInitFailed:Connect(onInitFailed)
	Players.PlayerRemoving:Connect(function(player)
		journeys[player] = nil
		arrived[player] = nil
	end)
end

return TravelService
