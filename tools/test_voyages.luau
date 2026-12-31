-- Test de TravelService hors de Studio : serveurs, joueurs et téléportations simulés.
-- Demande l'exécuteur `lune` (hors du manifeste du projet) :
--   lune run tools/test_voyages.luau src/server/Services/TravelService.luau
local fs, luau, task, process = require("@lune/fs"), require("@lune/luau"), require("@lune/task"), require("@lune/process")
local src = fs.readFile(process.args[1])
local function sub(name, value)
	local n
	src, n = src:gsub("local " .. name .. " = %d+", "local " .. name .. " = " .. value)
	assert(n == 1, name)
end
sub("RETRY_DELAY", 0.05) sub("STUCK_TIME", 0.8) sub("GROUP_WAIT", 1) sub("READY_WAIT", 2)
sub("DATA_WAIT", 0.8) sub("DATA_GRACE", 0.3) sub("FAIL_MESSAGE_TIME", 0.2)
src = src:gsub("task%.wait%(0%.25%)", "task.wait(0.03)"):gsub("task%.wait%(0%.1%)", "task.wait(0.03)")

local function signal()
	local fns = {}
	return { Connect = function(_, f) table.insert(fns, f) end, Fire = function(_, ...) for _, f in fns do task.spawn(f, ...) end end }
end
local Enum_ = { PlayerPresence = { Connected = "C", Loading = "L" }, TeleportResult = { IsTeleporting = { Name = "IsTeleporting" }, Failure = { Name = "Failure" } } }

local function server(opts)
	local players = { list = {}, PlayerRemoving = signal() }
	function players:GetPlayers() return table.clone(self.list) end
	local s = { calls = {}, started = nil, joined = {}, initFailed = signal(), mode = "ok" }
	local services = {
		HttpService = { GenerateGUID = function() return "guid" .. math.random(1e9) end },
		Players = players,
		ReplicatedStorage = { Shared = { Data = { Missions = "M" } } },
		RunService = { IsStudio = function() return false end },
		ServerScriptService = { Services = { DataService = "D", WaveService = "W" }, GetAttribute = function() end },
		TeleportService = {
			TeleportInitFailed = s.initFailed,
			TeleportAsync = function(_, _, group, options)
				table.insert(s.calls, { group = group, options = options })
				if s.mode == "error" then error("refus") end
				if s.mode == "once" then s.mode = "ok" error("refus") end
				if s.mode == "ok" then for _, p in group do s.leave(p) end end
			end,
		},
	}
	local modules = {
		M = { Ville = { sealed = false, maxPlayers = 4 }, Scellee = { sealed = true, maxPlayers = 4 } },
		D = { get = function(p) return p.data end },
		W = {
			startMission = function(id, group) s.started = { id = id, n = #group } return true end,
			joinMission = function(p) if opts.over then return false end table.insert(s.joined, p) return true end,
		},
	}
	local env = {
		Enum = Enum_, task = task, warn = function() end, print = function() end,
		require = function(x) return modules[x] end,
		game = { PlaceId = 1, PrivateServerId = if opts.reserved then "x" else "", PrivateServerOwnerId = 0, GetService = function(_, n) return services[n] end },
		Instance = { new = function() return { SetTeleportData = function(self, d) self.data = d end } end },
	}
	s.t = luau.load(src, { debugName = "TravelService", environment = env, injectGlobals = true })()
	s.t.init()
	function s.join(name, data, o)
		o = o or {}
		local p = { Name = name, Parent = players, attrs = {}, data = if o.noData then nil else {}, Presence = o.presence or "C", kicked = false }
		function p:GetJoinData() return { TeleportData = self.trip } end
		function p:SetAttribute(k, v) self.attrs[k] = v end
		function p:GetAttribute(k) return self.attrs[k] end
		function p:Kick() self.kicked = true end
		if o.late then task.delay(o.late, function() p.trip = data end) else p.trip = data end
		table.insert(players.list, p)
		return p
	end
	function s.leave(p)
		local i = table.find(players.list, p)
		if i then table.remove(players.list, i) end
		players.PlayerRemoving:Fire(p)
		p.Parent = nil
	end
	return s
end

local results, pending = {}, 0
local function case(name, fn) -- les cas ne partagent rien : ils tournent en même temps
	pending += 1
	task.spawn(function()
		local ok, value = pcall(fn)
		results[name] = ok and value == true
		if not ok then print(value) end
		pending -= 1
	end)
end
local trip2 = { mission = "Ville", count = 2 }

case("départ groupé, un seul serveur réservé", function()
	local s = server({}) local a, b = s.join("a"), s.join("b")
	s.t.depart("Ville", { a, b }) task.wait(0.05)
	return #s.calls == 1 and #s.calls[1].group == 2 and s.calls[1].options.ReservedServerId ~= nil and s.calls[1].options.data.count == 2 and not s.t.isTraveling(a)
end)
case("deux groupes, deux serveurs différents", function()
	local s = server({}) local a, b = s.join("a"), s.join("b")
	s.t.depart("Ville", { a }) s.t.depart("Ville", { b }) task.wait(0.05)
	return s.calls[1].options.ReservedServerId ~= s.calls[2].options.ReservedServerId
end)
case("premier refus : nouvel essai réussi", function()
	local s = server({}) s.mode = "once" local a = s.join("a")
	s.t.depart("Ville", { a }) task.wait(0.2)
	return #s.calls == 2 and a.Parent == nil and s.calls[1].options == s.calls[2].options
end)
case("refus répétés : message puis joueur libre", function()
	local s = server({}) s.mode = "error" local a = s.join("a")
	s.t.depart("Ville", { a }) task.wait(0.2)
	local shown = a.attrs.Voyage == "Echec" and not s.t.isTraveling(a) task.wait(0.3)
	return #s.calls == 3 and shown and a.attrs.Voyage == nil and not a.kicked
end)
case("échec annoncé après coup : renvoyé seul, même serveur", function()
	local s = server({}) s.mode = "stay" local a, b = s.join("a"), s.join("b")
	s.t.depart("Ville", { a, b }) s.leave(b) s.mode = "ok"
	s.initFailed:Fire(a, Enum_.TeleportResult.Failure, "raté", 1, s.calls[1].options) task.wait(0.2)
	return #s.calls == 2 and #s.calls[2].group == 1 and s.calls[2].options == s.calls[1].options and a.Parent == nil
end)
case("bloqué sans nouvelle : échec après le délai", function()
	local s = server({}) s.mode = "stay" local a = s.join("a")
	s.t.depart("Ville", { a }) task.wait(0.9)
	return a.attrs.Voyage == "Echec"
end)
case("serveur public : données imitées ignorées", function()
	local s = server({}) local a = s.join("a", trip2)
	return s.t.receive(a) == false and not s.t.isMissionServer()
end)
case("groupe complet : mission lancée une fois", function()
	local s = server({ reserved = true }) local a = s.join("a", trip2)
	local ra = s.t.receive(a) task.wait(0.15) local before = s.started
	local b = s.join("b", trip2) local rb = s.t.receive(b) task.wait(0.1)
	return ra and rb and before == nil and s.started.n == 2 and a.attrs.Voyage == nil
end)
case("données en retard : attendues", function()
	local s = server({ reserved = true }) local a = s.join("a", { mission = "Ville", count = 1 }, { late = 0.15 })
	local r = s.t.receive(a) task.wait(0.1)
	return r and s.started ~= nil
end)
case("deux arrivées simultanées avec retard : une seule mission", function()
	local s = server({ reserved = true }) local a, b = s.join("a", trip2, { late = 0.1 }), s.join("b", trip2, { late = 0.1 })
	local r = {} for i, p in { a, b } do task.spawn(function() r[i] = s.t.receive(p) end) end task.wait(0.35)
	return r[1] and r[2] and s.started.n == 2 and #s.joined == 0
end)
case("absent : départ sans lui, puis il rejoint", function()
	local s = server({ reserved = true }) local a = s.join("a", trip2) s.t.receive(a) task.wait(1.2)
	local alone = s.started and s.started.n == 1 local b = s.join("b", trip2) s.t.receive(b) task.wait(0.1)
	return alone and s.joined[1] == b
end)
case("sauvegarde pas chargée : on attend", function()
	local s = server({ reserved = true }) local a = s.join("a", { mission = "Ville", count = 1 }, { noData = true })
	s.t.receive(a) task.wait(0.3) local before = s.started a.data = {} task.wait(0.1)
	return before == nil and s.started ~= nil
end)
case("arrivé après la fin : renvoyé au Nexus public", function()
	local s = server({ reserved = true, over = true }) local a = s.join("a", { mission = "Ville", count = 1 }) s.t.receive(a) task.wait(0.1)
	local b = s.join("b", trip2) s.t.receive(b) task.wait(0.1)
	return #s.calls == 1 and s.calls[1].group[1] == b and s.calls[1].options.ReservedServerId == nil
end)
case("mission scellée ou inconnue : refusée", function()
	local s = server({ reserved = true }) local a = s.join("a", { mission = "Scellee", count = 1 })
	return s.t.receive(a) == false
end)
case("retour impossible : déconnecté proprement", function()
	local s = server({ reserved = true }) s.mode = "error" local a = s.join("a")
	s.t.goHome({ a }) s.t.goHome({ a }) task.wait(0.25)
	return #s.calls == 3 and a.kicked
end)

while pending > 0 do task.wait(0.05) end
local bad = 0
for name, ok in results do
	if not ok then bad += 1 end
	print((if ok then "ok   " else "RATÉ ") .. name)
end
print(bad .. " raté(s)")
process.exit(bad)
