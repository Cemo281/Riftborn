-- Enregistreur d'équilibrage (T2.10). À coller dans execute_luau, côté Server, en Play.
-- Pour chaque vague jouée : durée, PV au départ, PV perdus, mort, ennemis restants,
-- multiplicateur de dégâts du joueur, et qui a fait les dégâts (l'ennemi le plus proche à chaque perte).
-- Écrit une ligne « [BAL] … » dans l'Output et garde tout dans _G.bal.runs.
-- Attention : require() depuis le MCP donne une copie neuve des modules (pas celle du jeu) :
-- on lit donc les attributs et l'état publié par WaveService, sans appeler les services.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if _G.balConns then
	for _, c in _G.balConns do
		c:Disconnect()
	end
end
_G.balConns = {}
_G.bal = { runs = {} }
_G.balHits = {}
_G.balTag = _G.balTag or "MESURE"
local plr = Players:GetPlayers()[1]
local cur = nil
local function hook(char)
	local h = char:WaitForChild("Humanoid")
	local root = char:WaitForChild("HumanoidRootPart")
	local last = h.Health
	table.insert(_G.balConns, h.HealthChanged:Connect(function(v)
		local d = last - v
		last = v
		if not (cur and not cur.dur) or d <= 0.5 then return end
		cur.lost += d
		local best, bd = nil, 1e9
		for _, m in workspace.Enemies:GetChildren() do
			local ep = m.PrimaryPart
			local eh = m:FindFirstChildOfClass("Humanoid")
			if ep and eh and eh.Health > 0 then
				local dd = (ep.Position - root.Position).Magnitude
				if dd < bd then best, bd = m, dd end
			end
		end
		local k = best and best:GetAttribute("EnemyId") or "?"
		_G.balHits[k] = (_G.balHits[k] or 0) + d
	end))
	table.insert(_G.balConns, h.Died:Connect(function()
		if cur and not cur.dur then
			cur.deaths += 1
			cur.diedAt = os.clock() - cur.t0
			cur.leftAtDeath = RS:GetAttribute("EnemiesLeft")
		end
	end))
end
if plr.Character then hook(plr.Character) end
table.insert(_G.balConns, plr.CharacterAdded:Connect(hook))
table.insert(_G.balConns, RS:GetAttributeChangedSignal("WaveState"):Connect(function()
	local s = RS:GetAttribute("WaveState")
	local h = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if s == "Combat" then
		_G.balHits = {}
		cur = { tag = _G.balTag, wave = RS:GetAttribute("Wave"), t0 = os.clock(), lost = 0, deaths = 0,
			max = h and h.MaxHealth or 0, hp0 = h and h.Health or 0, dmgMul = plr:GetAttribute("DamageMultiplier") or 1 }
		task.delay(0.5, function() if cur then cur.total = RS:GetAttribute("EnemiesLeft") end end)
	elseif cur and not cur.dur then
		cur.dur = os.clock() - cur.t0
		cur.endState = s
		table.insert(_G.bal.runs, cur)
		local t = {}
		for k, v in _G.balHits do table.insert(t, ("%s %d"):format(k:sub(1, 5), v)) end
		print(("[BAL] %s v%d %s en %.1fs, PV %d -> perdus %d (max %d), morts %d (à %.0fs), restants %s/%s, dégâts x%.2f | %s"):format(
			cur.tag, cur.wave, tostring(s), cur.dur, cur.hp0, cur.lost, cur.max, cur.deaths, cur.diedAt or 0,
			tostring(cur.leftAtDeath or RS:GetAttribute("EnemiesLeft")), tostring(cur.total), cur.dmgMul, table.concat(t, ", ")))
	end
end))
return "enregistreur prêt"
