--!strict
--[[
	ChallengeService

	Défis du centre d'entraînement (config : Data/Challenges), lancés depuis la borne de l'entrée.
	Le client demande seulement « ce défi » ou « j'abandonne » ; départ, chrono, score et note sont
	calculés ici.

	Déroulement : Rejoindre (aller au départ) -> Compte (3, 2, 1) -> EnCours -> Fini.
	Sortir du départ pendant le compte ramène à Rejoindre. Mort, sortie du centre, abandon ou retard : Annule.

	Remote `ChallengeState` (S -> C) : une table { phase, id, target, radius, at, score, touches, gate,
	gates, grade, best, isRecord, reason } ; `at` est une heure serveur (GetServerTimeNow).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Challenges = require(ReplicatedStorage.Shared.Data.Challenges)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RateLimit = require(ServerScriptService.Util.RateLimit)
local CombatService = require(ServerScriptService.Services.CombatService)
local LaserService = require(ServerScriptService.Services.LaserService)
local RecordService = require(ServerScriptService.Services.RecordService)
local TrainingService = require(ServerScriptService.Services.TrainingService)

local TICK = 0.05
local REQUEST_INTERVAL = 0.5
local RADIUS = { Reflexes = 3.5, Esquive = 9, Frappe = 8 } -- rayon du départ, en studs

type Session = {
	challenge: Challenges.Challenge,
	character: Model,
	phase: string, -- "Rejoindre" | "Compte" | "EnCours"
	dummy: TrainingService.Dummy?,
	target: Vector3,
	radius: number,
	at: number, -- fin de la phase en cours (os.clock)
	startedAt: number,
	score: number,
	touches: number,
	gate: number, -- dernier laser passé (Reflexes)
}

local ChallengeService = {}

local sessions: { [Player]: Session } = {}
local limiter = RateLimit.new()
local stateRemote: RemoteEvent
local zone: BasePart? = nil
local startPad: BasePart? = nil

local function send(player: Player, session: Session, extra: { [string]: any }?)
	local message: { [string]: any } = {
		phase = session.phase,
		id = session.challenge.id,
		target = session.target,
		radius = session.radius,
		at = workspace:GetServerTimeNow() + (session.at - os.clock()),
		score = session.score,
		touches = session.touches,
		gate = session.gate,
		gates = LaserService.count(),
	}
	if extra then
		for key, value in extra do
			message[key] = value
		end
	end
	stateRemote:FireClient(player, message)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function inCentre(position: Vector3): boolean
	local part = zone
	if not part then
		return false
	end
	local offset = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

local function close(player: Player)
	local session = sessions[player]
	sessions[player] = nil
	if session and session.dummy then
		TrainingService.setDuel(session.dummy, nil)
	end
end

local function cancel(player: Player, reason: string?)
	local session = sessions[player]
	if session then
		close(player)
		send(player, session, { phase = "Annule", reason = reason })
	end
end

local function finish(player: Player, session: Session)
	if sessions[player] ~= session then
		return -- déjà fini
	end
	local challenge = session.challenge
	if challenge.id == "Reflexes" then
		local seconds = os.clock() - session.startedAt + session.touches * Challenges.TOUCH_PENALTY
		session.score = math.round(seconds * 100)
	else
		session.score = math.floor(session.score + 0.5)
	end
	close(player)
	local grade = Challenges.grade(challenge, session.score)
	send(player, session, { phase = "Fini", grade = grade })
	if session.score <= 0 then
		return -- rien fait : pas de record
	end
	-- Le record vient du DataStore : il complète le résultat quand il arrive.
	task.spawn(function()
		local best, isRecord = RecordService.submit(player, challenge, session.score)
		if player.Parent == Players then
			send(player, session, { phase = "Record", grade = grade, best = best, isRecord = isRecord })
		end
	end)
end

-- Mannequin (ou sparring) libre le plus proche du joueur.
local function freeDummy(sparring: boolean, from: Vector3): TrainingService.Dummy?
	local best: TrainingService.Dummy?, bestDistance = nil, math.huge
	for _, dummy in TrainingService.getDummies(sparring) do
		local taken = false
		for _, session in sessions do
			taken = taken or session.dummy == dummy
		end
		local distance = (dummy.root.Position - from).Magnitude
		if not taken and distance < bestDistance then
			best, bestDistance = dummy, distance
		end
	end
	return best
end

local function onRequest(player: Player, id: unknown)
	if id == nil then
		cancel(player, nil)
		return
	end
	local challenge = if type(id) == "string" then Challenges.byId[id] else nil
	if not challenge or not limiter:tryUse(player, REQUEST_INTERVAL) then
		return
	end
	local root = rootOf(player)
	if not root or not inCentre(root.Position) or player:GetAttribute("Zone") ~= "Nexus" then
		return
	end
	close(player) -- un nouveau défi remplace l'ancien

	local dummy: TrainingService.Dummy? = nil
	local target: Vector3
	if challenge.id == "Reflexes" then
		local pad = startPad
		if not pad or LaserService.count() == 0 then
			return
		end
		target = pad.Position
	else
		dummy = freeDummy(challenge.id == "Esquive", root.Position)
		if not dummy then
			stateRemote:FireClient(player, { phase = "Annule", id = challenge.id, reason = "Toutes les places sont prises" })
			return
		end
		target = dummy.root.Position - Vector3.new(0, 3, 0)
	end
	local session: Session = {
		challenge = challenge,
		character = player.Character :: Model,
		phase = "Rejoindre",
		dummy = dummy,
		target = target,
		radius = RADIUS[challenge.id],
		at = os.clock() + Challenges.JOIN_TIME,
		startedAt = 0,
		score = 0,
		touches = 0,
		gate = 0,
	}
	sessions[player] = session
	send(player, session)
end

local function addTouch(player: Player, session: Session)
	session.touches += 1
	if session.challenge.maxTouches and session.touches >= session.challenge.maxTouches then
		finish(player, session)
	else
		send(player, session)
	end
end

local function begin(player: Player, session: Session)
	session.phase = "EnCours"
	session.startedAt = os.clock()
	session.at = session.startedAt + session.challenge.duration
	if session.challenge.id == "Esquive" and session.dummy then
		TrainingService.setDuel(session.dummy, {
			player = player,
			count = 0,
			onResult = function(dodged)
				if sessions[player] ~= session then
					return
				end
				if dodged then
					session.score += 1
					send(player, session)
				else
					addTouch(player, session)
				end
			end,
		})
	end
	send(player, session)
end

local function update(player: Player, session: Session)
	local root = rootOf(player)
	if not root or player.Character ~= session.character then
		cancel(player, "Tu es tombé au combat")
		return
	end
	if not inCentre(root.Position) or player:GetAttribute("Zone") ~= "Nexus" then
		cancel(player, "Tu as quitté le centre")
		return
	end
	local now = os.clock()
	if session.phase == "EnCours" then
		if now >= session.at then
			if session.challenge.id == "Reflexes" then
				cancel(player, "Temps écoulé")
			else
				finish(player, session)
			end
		end
		return
	end

	local offset = root.Position - session.target
	local onPad = Vector3.new(offset.X, 0, offset.Z).Magnitude <= session.radius
	if session.phase == "Rejoindre" then
		if onPad then
			session.phase = "Compte"
			session.at = now + Challenges.COUNTDOWN
			send(player, session)
		elseif now >= session.at then
			cancel(player, "Départ trop tardif")
		end
	elseif not onPad then
		session.phase = "Rejoindre" -- parti avant le signal
		session.at = now + Challenges.JOIN_TIME
		send(player, session)
	elseif now >= session.at then
		begin(player, session)
	end
end

local function running(player: Player, id: string): Session?
	local session = sessions[player]
	return if session and session.phase == "EnCours" and session.challenge.id == id then session else nil
end

function ChallengeService.init()
	stateRemote = Remotes.get("ChallengeState")
	Remotes.get("ChallengeRequest").OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(close)

	LaserService.Crossed:Connect(function(player: Player, gate: number)
		local session = running(player, "Reflexes")
		if session and gate == session.gate + 1 then -- dans l'ordre : aucun laser contourné
			session.gate = gate
			if gate >= LaserService.count() then
				finish(player, session)
			else
				send(player, session)
			end
		end
	end)
	LaserService.Touched:Connect(function(player: Player)
		local session = running(player, "Reflexes")
		if session then
			addTouch(player, session)
		end
	end)
	CombatService.Hit:Connect(function(player: Player, humanoid: Humanoid, damage: number)
		local session = running(player, "Frappe")
		if session and session.dummy and session.dummy.humanoid == humanoid then
			-- Sans le bonus de Force : un nouveau joueur peut battre un ancien.
			local strength = player:GetAttribute("DamageMultiplier")
			session.score += damage / (if typeof(strength) == "number" and strength > 0 then strength else 1)
			send(player, session)
		end
	end)

	task.spawn(function()
		local ent = workspace:WaitForChild("Nexus"):WaitForChild("Jeu"):WaitForChild("Entrainement")
		zone = ent:WaitForChild("Zone") :: BasePart
		startPad = ent:WaitForChild("Depart", 10) :: BasePart?
		if not startPad then
			warn("[Défis] Nexus.Jeu.Entrainement.Depart introuvable : pas de défi Réflexes")
		end
		while true do
			for player, session in table.clone(sessions) do
				update(player, session)
			end
			task.wait(TICK)
		end
	end)
end

return ChallengeService
