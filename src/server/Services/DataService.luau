--!strict
--[[
	DataService

	Charge et sauvegarde les données des joueurs (Types.PlayerData). Seul module qui parle au DataStore.

	- DataStore `Riftborn_v1`, clé `Player_<UserId>` (docs/DECISIONS.md, 2026-12-18).
	- Chargement à l'arrivée (GetAsync, pcall, 3 essais), puis migration vers la version actuelle.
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
local CLOSE_TIMEOUT = 25 -- secondes au plus pour tout sauvegarder à la fermeture (Roblox en laisse 30)

local STAT_IDS: { Types.StatId } = { "Force", "Esprit", "Energie", "Vitalite", "Agilite" }

-- État de chaque joueur présent.
type Profile = {
	data: PlayerData,
	dirty: boolean, -- modifié depuis la dernière sauvegarde
	canSave: boolean, -- false si la lecture a échoué : on n'écrit jamais
	saving: boolean,
}

local DataService = {}

local loadedEvent = Instance.new("BindableEvent")
DataService.Loaded = loadedEvent.Event

local profiles: { [Player]: Profile } = {}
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

local function load(player: Player)
	if profiles[player] then
		return
	end
	local data: PlayerData
	local canSave = false
	local activeStore = store
	if activeStore then
		local key = KEY_PREFIX .. player.UserId
		local ok, result = withRetries(function()
			return activeStore:GetAsync(key)
		end)
		if ok then
			data = migrate(result)
			canSave = true
		else
			warnOnce(("lecture impossible pour %s (%s)"):format(player.Name, tostring(result)))
			data = defaultData()
		end
	else
		data = defaultData()
	end

	if player.Parent ~= Players then
		return -- parti pendant le chargement : rien à garder
	end
	-- Test local à plusieurs joueurs (UserId négatifs) : jamais sauvegardé.
	if player.UserId <= 0 then
		canSave = false
	end
	profiles[player] = { data = data, dirty = false, canSave = canSave, saving = false }
	sendToClient(player, data)
	loadedEvent:Fire(player, copy(data))
end

-- Écrit les données du joueur dans le DataStore (si on a le droit et s'il y a du nouveau).
-- Si une écriture est déjà en cours, attend sa fin puis écrit ce qui a changé depuis.
local function save(player: Player, profile: Profile)
	while profile.saving do
		task.wait()
	end
	local activeStore = store
	if not activeStore or not profile.canSave or not profile.dirty then
		return
	end
	profile.saving = true
	profile.dirty = false -- un update pendant l'écriture remettra dirty à true
	local snapshot = copy(profile.data)
	local key = KEY_PREFIX .. player.UserId
	local ok, result = withRetries(function()
		return activeStore:UpdateAsync(key, function()
			return snapshot, { player.UserId }
		end)
	end)
	profile.saving = false
	if not ok then
		profile.dirty = true
		warn(("[Sauvegarde] échec pour %s : %s"):format(player.Name, tostring(result)))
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
			save(player, profile)
			profiles[player] = nil
		end
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player, profile in profiles do
				if profile.dirty and not profile.saving then
					task.spawn(save, player, profile)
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
				save(player, profile)
				pending -= 1
			end)
		end
		local deadline = os.clock() + CLOSE_TIMEOUT
		while pending > 0 and os.clock() < deadline do
			task.wait()
		end
	end)
end

return DataService
