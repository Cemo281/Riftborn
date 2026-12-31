--!strict
--[[
	DataService

	Charge et sauvegarde les données des joueurs (Types.PlayerData). Seul module qui parle au DataStore.

	- DataStore `Riftborn_v1`, clé `Player_<UserId>` (docs/DECISIONS.md, 2026-12-18).
	- Chargement à l'arrivée (pcall, 3 essais), puis migration vers la version actuelle.
	- Verrou de session : la sauvegarde porte l'identifiant du serveur qui l'utilise (champ `session`),
	  posé au chargement et retiré à la dernière écriture. Un joueur qui change vite de serveur attend
	  donc que l'ancien ait fini d'écrire. Si l'ancien ne répond plus (serveur planté), le nouveau prend
	  la main après LOCK_WAIT secondes, et l'ancien n'a plus le droit d'écrire.
	  Tout passe par UpdateAsync : lire et poser le verrou se fait en une seule opération.
	- Sauvegarde par UpdateAsync : au départ du joueur, toutes les 60 s si quelque chose a changé,
	  et à la fermeture du serveur (BindToClose).
	- Si la lecture échoue (Studio sans « Enable Studio Access to API Services », panne de Roblox) :
	  la partie reste jouable avec des données par défaut, mais elles ne sont JAMAIS sauvegardées,
	  pour ne pas écraser une sauvegarde qu'on n'a pas pu lire. Un seul avertissement dans l'Output.

	Contrat (docs/PARALLELE.md, tour 9) :
	  DataService.get(player): PlayerData?       -- nil tant que les données ne sont pas chargées ; lecture seule
	  DataService.update(player, fn)              -- modifie, marque à sauvegarder, envoie PlayerDataChanged
	  DataService.Loaded: RBXScriptSignal         -- (player, data) une fois les données chargées
	                                              -- (data est une copie : modifier par update)
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

type PlayerData = Types.PlayerData

local STORE_NAME = "Riftborn_v1"
local KEY_PREFIX = "Player_"
local CURRENT_VERSION = 1
local TRIES = 3 -- essais pour lire ou écrire
local RETRY_DELAY = 1 -- secondes avant le 2e essai (doublé ensuite)
local AUTOSAVE_INTERVAL = 60 -- secondes
local LOCK_WAIT = 30 -- secondes d'attente si un autre serveur utilise encore la sauvegarde
local LOCK_RETRY = 3 -- secondes entre deux essais pendant cette attente
local CLOSE_TIMEOUT = 25 -- secondes au plus pour tout sauvegarder à la fermeture (Roblox en laisse 30)

local STAT_IDS: { Types.StatId } = { "Force", "Esprit", "Energie", "Vitalite", "Agilite" }

-- État de chaque joueur présent.
type Profile = {
	data: PlayerData,
	dirty: boolean, -- modifié depuis la dernière sauvegarde
	canSave: boolean, -- false si la lecture a échoué : on n'écrit jamais
	saving: boolean,
	session: string, -- identifiant du verrou posé sur la sauvegarde
}

local DataService = {}

local loadedEvent = Instance.new("BindableEvent")
DataService.Loaded = loadedEvent.Event

local profiles: { [Player]: Profile } = {}
local loading = 0 -- chargements en cours (la fermeture du serveur les attend)
local store: DataStore? = nil
local warned = false
local changedRemote: RemoteEvent

-- Un seul avertissement par serveur, quelle que soit la cause.
local function warnOnce(message: string)
	if not warned then
		warned = true
		warn("[Sauvegarde] " .. message .. " : données par défaut, rien ne sera sauvegardé.")
	end
end

local function defaultData(): PlayerData
	local stats = {}
	for _, statId in STAT_IDS do
		stats[statId] = 0
	end
	return {
		version = CURRENT_VERSION,
		level = 1,
		xp = 0,
		gold = 0,
		points = 0,
		stats = stats,
	}
end

local function copy(data: PlayerData): PlayerData
	return {
		version = data.version,
		level = data.level,
		xp = data.xp,
		gold = data.gold,
		points = data.points,
		stats = table.clone(data.stats),
	}
end

-- Entier >= minimum, ou `default` si la valeur n'est pas un nombre fini.
local function wholeNumber(value: any, default: number, minimum: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return default
	end
	return math.max(minimum, math.floor(value))
end

-- Migrations : MIGRATIONS[n] passe une sauvegarde brute de la version n à n + 1.
-- Ajouter un champ = incrémenter CURRENT_VERSION (et `version` dans Types), écrire sa migration
-- ici et lire le champ dans `migrate`.
local MIGRATIONS: { [number]: (any) -> () } = {
	-- [1] = function(raw) raw.nouveauChamp = 0 end,
}

-- Transforme ce qui sort du DataStore (nil, ancienne version, valeurs abîmées) en PlayerData propre.
local function migrate(raw: any): PlayerData
	if type(raw) ~= "table" then
		return defaultData() -- nouveau joueur
	end
	local version = wholeNumber(raw.version, 1, 1)
	while version < CURRENT_VERSION do
		local step = MIGRATIONS[version]
		if step then
			step(raw)
		end
		version += 1
	end

	-- Chaque champ est vérifié : un champ manquant ou faux reprend sa valeur par défaut.
	local data = defaultData()
	data.level = wholeNumber(raw.level, 1, 1)
	data.xp = wholeNumber(raw.xp, 0, 0)
	data.gold = wholeNumber(raw.gold, 0, 0)
	data.points = wholeNumber(raw.points, 0, 0)
	if type(raw.stats) == "table" then
		for _, statId in STAT_IDS do
			data.stats[statId] = wholeNumber(raw.stats[statId], 0, 0)
		end
	end
	return data
end

-- Lance `fn` jusqu'à TRIES fois. Renvoie (true, résultat) ou (false, dernière erreur).
local function withRetries(fn: () -> any): (boolean, any)
	local delay = RETRY_DELAY
	local lastError: any = nil
	for attempt = 1, TRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastError = result
		-- Studio sans accès aux API : réessayer ne sert à rien.
		if tostring(result):find("Studio", 1, true) then
			break
		end
		if attempt < TRIES then
			task.wait(delay)
			delay *= 2
		end
	end
	return false, lastError
end

local function sendToClient(player: Player, data: PlayerData)
	changedRemote:FireClient(player, copy(data))
end

-- Un seul essai de lecture, qui pose aussi le verrou.
-- Renvoie "ok" et la sauvegarde brute, "locked" (utilisée ailleurs), "newer" (écrite par une version
-- plus récente du jeu : on n'y touche pas) ou "error" et l'erreur.
local function acquire(activeStore: DataStore, player: Player, session: string, force: boolean): (string, any)
	local status, raw = "error", nil :: any
	local ok, err = withRetries(function()
		return activeStore:UpdateAsync(KEY_PREFIX .. player.UserId, function(current)
			-- Peut être rappelée par Roblox si un autre serveur écrit au même moment : on repart de zéro.
			raw = current
			local saved = if type(current) == "table" then current else nil
			if saved and wholeNumber(saved.version, 1, 1) > CURRENT_VERSION then
				status = "newer"
				return nil -- nil : rien n'est écrit
			end
			if saved and saved.session ~= nil and saved.session ~= session and not force then
				status = "locked"
				return nil
			end
			status = "ok"
			local locked = if saved then table.clone(saved) else defaultData() :: any
			locked.session = session
			return locked, { player.UserId }
		end)
	end)
	if not ok then
		return "error", err
	end
	return status, raw
end

-- Retire le verrou sans rien changer d'autre (joueur parti avant la fin du chargement).
local function release(activeStore: DataStore, player: Player, session: string)
	local ok, err = withRetries(function()
		return activeStore:UpdateAsync(KEY_PREFIX .. player.UserId, function(current)
			if type(current) ~= "table" or current.session ~= session then
				return nil
			end
			local unlocked = table.clone(current)
			unlocked.session = nil
			return unlocked, { player.UserId }
		end)
	end)
	if not ok then
		warn(("[Sauvegarde] verrou de %s non retiré : %s"):format(player.Name, tostring(err)))
	end
end

local function loadProfile(player: Player)
	local data = defaultData()
	local canSave = false
	local session = HttpService:GenerateGUID(false)
	-- Test local à plusieurs joueurs (UserId négatifs) : ni lu, ni sauvegardé.
	local activeStore = if player.UserId > 0 then store else nil
	if activeStore then
		local deadline = os.clock() + LOCK_WAIT
		local status, result = acquire(activeStore, player, session, false)
		while status == "locked" and player.Parent == Players do
			local force = os.clock() >= deadline
			if force then
				warn(
					("[Sauvegarde] %s : l'ancien serveur ne répond plus, on reprend sa sauvegarde"):format(player.Name)
				)
			else
				task.wait(LOCK_RETRY)
			end
			status, result = acquire(activeStore, player, session, force)
		end
		if status == "ok" then
			data = migrate(result)
			canSave = true
		elseif status == "newer" then
			warnOnce(("sauvegarde de %s écrite par une version plus récente du jeu"):format(player.Name))
		elseif status == "error" then
			warnOnce(("lecture impossible pour %s (%s)"):format(player.Name, tostring(result)))
		end
	end

	if player.Parent ~= Players then
		-- Parti pendant le chargement : rien à garder, mais le prochain serveur ne doit pas attendre.
		if activeStore and canSave then
			release(activeStore, player, session)
		end
		return
	end
	profiles[player] = { data = data, dirty = false, canSave = canSave, saving = false, session = session }
	sendToClient(player, data)
	loadedEvent:Fire(player, copy(data))
end

local started: { [Player]: boolean } = {}

local function load(player: Player)
	if started[player] then
		return
	end
	started[player] = true
	loading += 1
	local ok, err = pcall(loadProfile, player)
	loading -= 1
	if not ok then
		warn(("[Sauvegarde] chargement de %s impossible : %s"):format(player.Name, tostring(err)))
	end
	if player.Parent ~= Players then
		started[player] = nil
	end
end

-- Écrit les données du joueur dans le DataStore (si on a le droit et s'il y a du nouveau).
-- Si une écriture est déjà en cours, attend sa fin puis écrit ce qui a changé depuis.
-- `last` : dernière écriture (départ, fermeture) ; elle retire aussi le verrou, même sans changement.
local function save(player: Player, profile: Profile, last: boolean)
	while profile.saving do
		task.wait()
	end
	local activeStore = store
	if not activeStore or not profile.canSave or not (profile.dirty or last) then
		return
	end
	profile.saving = true
	profile.dirty = false -- un update pendant l'écriture remettra dirty à true
	local snapshot = copy(profile.data) :: any
	snapshot.session = if last then nil else profile.session
	local owned = true
	local ok, result = withRetries(function()
		return activeStore:UpdateAsync(KEY_PREFIX .. player.UserId, function(current)
			-- Le verrou n'est plus à nous : un autre serveur a pris la suite, on n'écrase rien.
			owned = type(current) == "table" and current.session == profile.session
			if not owned then
				return nil
			end
			return snapshot, { player.UserId }
		end)
	end)
	profile.saving = false
	if not ok then
		profile.dirty = true
		warn(("[Sauvegarde] échec pour %s : %s"):format(player.Name, tostring(result)))
		return
	end
	if last or not owned then
		profile.canSave = false -- verrou rendu ou perdu : plus aucune écriture
	end
	if not owned then
		warn(("[Sauvegarde] %s : sauvegarde reprise par un autre serveur, rien n'a été écrit"):format(player.Name))
		if player.Parent == Players then
			player:Kick("Ta partie a été ouverte sur un autre serveur. Reconnecte-toi pour continuer.")
		end
	end
end

function DataService.get(player: Player): PlayerData?
	local profile = profiles[player]
	return profile and profile.data
end

function DataService.update(player: Player, fn: (PlayerData) -> ())
	local profile = profiles[player]
	if not profile then
		warn(("[Sauvegarde] update ignoré : données de %s pas encore chargées"):format(player.Name))
		return
	end
	fn(profile.data)
	profile.dirty = true
	sendToClient(player, profile.data)
end

function DataService.init()
	changedRemote = Remotes.get("PlayerDataChanged")

	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warnOnce(("DataStore inaccessible (%s)"):format(tostring(result)))
	end

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			save(player, profile, true)
			profiles[player] = nil
			started[player] = nil
		end
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player, profile in profiles do
				if profile.dirty and not profile.saving then
					task.spawn(save, player, profile, false)
				end
			end
		end
	end)

	-- Fermeture du serveur : tout le monde est sauvegardé en parallèle avant l'arrêt.
	game:BindToClose(function()
		local pending = 0
		for player, profile in profiles do
			pending += 1
			task.spawn(function()
				save(player, profile, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + CLOSE_TIMEOUT
		while (pending > 0 or loading > 0) and os.clock() < deadline do
			task.wait()
		end
	end)
end

return DataService
