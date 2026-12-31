-- Test de DataService hors de Studio : deux serveurs simulés partagent un faux DataStore.
-- Aucune vraie sauvegarde n'est touchée. Demande l'exécuteur `lune` (hors du manifeste du projet) :
--   lune run tools/test_sauvegarde.luau src/server/Services/DataService.luau
local fs, luau, task = require("@lune/fs"), require("@lune/luau"), require("@lune/task")
local path = (require("@lune/process")).args[1]
local src = fs.readFile(path)
-- temps divisé par 20
local function sub(a, b) local n; src, n = src:gsub(a, b); assert(n == 1, a) end
sub("LOCK_WAIT = 30", "LOCK_WAIT = 1.5"); sub("LOCK_RETRY = 3", "LOCK_RETRY = 0.15")
sub("AUTOSAVE_INTERVAL = 60", "AUTOSAVE_INTERVAL = 0.5"); sub("RETRY_DELAY = 1", "RETRY_DELAY = 0.05")

local function deep(t) if type(t) ~= "table" then return t end local c = {} for k, v in t do c[k] = deep(v) end return c end
local function signal() local fns = {} return { Connect = function(_, f) table.insert(fns, f) end, Fire = function(_, ...) for _, f in fns do task.spawn(f, ...) end end } end
local DB, mode, writes = {}, {}, 0
local Store = {}
function Store:UpdateAsync(key, fn)
	task.wait(mode.delay or 0.02)
	if mode.fail then error("502: panne") end
	if mode.conflict then mode.conflict = nil fn(deep(DB[key])) end
	local v = fn(deep(DB[key]))
	if v == nil then return nil end
	assert(v.version, "version absente"); DB[key] = deep(v); writes += 1
	return v
end
local guid = 0
local function server()
	local players = { list = {}, PlayerAdded = signal(), PlayerRemoving = signal() }
	function players:GetPlayers() return self.list end
	local s = { players = players, warns = {}, kicked = false }
	local services = {
		DataStoreService = { GetDataStore = function() return Store end }, Players = players,
		HttpService = { GenerateGUID = function() guid += 1 return "g" .. guid end },
		ReplicatedStorage = { Shared = { Remotes = "R", Types = "T" } },
	}
	local env = {
		game = { GetService = function(_, n) return services[n] end, BindToClose = function(_, f) s.close = f end },
		require = function(x) return if x == "R" then { get = function() return { FireClient = function() end } end } else {} end,
		Instance = { new = function() local e = signal() return { Event = e, Fire = function(_, ...) e:Fire(...) end } end },
		warn = function(m) table.insert(s.warns, m) end, task = task,
	}
	s.ds = luau.load(src, { debugName = "DataService", environment = env, injectGlobals = true })()
	s.ds.init()
	function s.join(id) local p = { UserId = id or 1, Name = "J", Parent = players } p.Kick = function() s.kicked = true end
		table.insert(players.list, p) players.PlayerAdded:Fire(p) return p end
	function s.leave(p) p.Parent = nil players.PlayerRemoving:Fire(p) end
	return s
end
local function gold(s, p, n) s.ds.update(p, function(d) d.gold += n end) end
local pass, bad = 0, 0
local function check(name, ok) if ok then pass += 1 print("ok   " .. name) else bad += 1 print("RATE " .. name) end end
local function reset(v) DB, mode, writes = { Player_1 = v }, {}, 0 end

reset() local a = server() local p = a.join() task.wait(.1)
check("nouveau joueur chargé et verrouillé", a.ds.get(p) ~= nil and DB.Player_1.session ~= nil)
gold(a, p, 50) a.leave(p) task.wait(.1)
check("départ : écrit et déverrouillé", DB.Player_1.gold == 50 and DB.Player_1.session == nil)

reset({ version = 1, level = 4, xp = 7, gold = 10, points = 1, stats = { Force = 3 } })
a = server() local b = server() p = a.join() task.wait(.1)
check("ancienne sauvegarde sans verrou lue", a.ds.get(p).level == 4 and a.ds.get(p).stats.Force == 3)
gold(a, p, 90) mode.delay = .3 a.leave(p) local q = b.join() task.wait(.35)
check("2e serveur attend tant que le 1er écrit", b.ds.get(q) == nil or b.ds.get(q).gold == 100)
task.wait(1.2) check("changement rapide : rien de perdu", b.ds.get(q) and b.ds.get(q).gold == 100) mode.delay = nil
gold(b, q, 5) b.leave(q) task.wait(.1) check("puis sauvé par le 2e", DB.Player_1.gold == 105 and DB.Player_1.session == nil)

reset() a = server() b = server() p = a.join() task.wait(.1) gold(a, p, 20) task.wait(.7)
check("sauvegarde auto garde le verrou", DB.Player_1.gold == 20 and DB.Player_1.session ~= nil)
q = b.join() task.wait(.8) check("serveur figé : attente d'abord", b.ds.get(q) == nil)
task.wait(1.2) check("puis reprise après le délai", b.ds.get(q) and b.ds.get(q).gold == 20)
gold(b, q, 1) gold(a, p, 999) task.wait(.8)
check("l'ancien n'écrase pas et déconnecte", DB.Player_1.gold == 21 and a.kicked and not b.kicked)

reset({ version = 1, level = 9, gold = 1, stats = {} }) mode.fail = true a = server() p = a.join() task.wait(.4) mode.fail = nil
gold(a, p, 5) a.leave(p) task.wait(.1) check("panne à la lecture : jamais écrasé", DB.Player_1.level == 9 and DB.Player_1.gold == 1)

reset({ version = 2, level = 9, gold = 1, stats = {} }) a = server() p = a.join() task.wait(.1) gold(a, p, 5) a.leave(p) task.wait(.1)
check("version plus récente : intacte", DB.Player_1.version == 2 and DB.Player_1.gold == 1 and writes == 0)

reset({ version = 1, level = 3, gold = 8, stats = {} }) mode.delay = .1 a = server() p = a.join() task.wait(.03) a.leave(p) task.wait(.4)
check("parti pendant le chargement : déverrouillé, intact", DB.Player_1.session == nil and DB.Player_1.gold == 8 and a.ds.get(p) == nil)

reset() mode.conflict = true a = server() p = a.join() task.wait(.1) gold(a, p, 3) a.close()
check("fermeture : écrit et déverrouillé", DB.Player_1.gold == 3 and DB.Player_1.session == nil)

reset() a = server() p = a.join(-1) task.wait(.1) gold(a, p, 3) a.leave(p) task.wait(.1)
check("joueur de test local : rien écrit", writes == 0 and DB["Player_-1"] == nil)
reset() a = server() p = a.join() task.wait(.1) a.leave(p) p = a.join() task.wait(.6) check("retour sur le même serveur", a.ds.get(p) ~= nil and DB.Player_1.session ~= nil)
print(pass .. " réussis, " .. bad .. " ratés") require("@lune/process").exit(bad)
