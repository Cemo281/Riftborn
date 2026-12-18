-- Bot « joueur moyen » et lanceur de séries (T2.10). À coller dans execute_luau, côté Client, en Play,
-- après avoir passé l'écran titre (touche Entrée) et lancé l'enregistreur côté Server.
--
-- Le bot : vise d'abord les sbires (reste à 14 studs d'un boss tant qu'il en reste), frappe au rythme
-- maximal de l'Épée, recule ~1 s après chaque combo de 4 coups, sort de la zone quand un boss
-- montre son signal (Highlight « Telegraph » : pas de côté contre la charge de Brisecoque, recul
-- contre le Vortex). Il n'utilise ni la course ni l'esquive : c'est un joueur faible
-- (≈ 9 dégâts/s réels à la vague 1, contre 25 en théorie).
--
-- _G.runSeries({ {vague, Force, Vitalité, [dernière vague]}, … }, tempsMax) : pour chaque ligne,
-- répartit les points (il faut assez de points : « /xp N » dans le chat), lance « /vague N »,
-- laisse jouer jusqu'à la dernière vague, puis se tue pendant un combat pour finir la mission.
-- Défaut connu : avec une « dernière vague » > vague, certaines lignes ont été enregistrées
-- « Pause en 1-3 s » (mesures fausses à ignorer) ; à corriger avant de reprendre.
-- _G.botStop = true arrête le bot.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TCS = game:GetService("TextChatService")
local plr = Players.LocalPlayer
_G.botStop = true
task.wait(0.3)
_G.botStop = false
local attack = RS:FindFirstChild("AttackRequest", true)
task.spawn(function()
	local last, hitsInCombo, retreatUntil, dodgeUntil, dodgeDir = 0, 0, 0, 0, nil
	while not _G.botStop do
		task.wait(0.05)
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (hum and root and hum.Health > 0) then continue end
		if not char:FindFirstChildOfClass("Tool") then
			for _, t in plr.Backpack:GetChildren() do
				if t:IsA("Tool") then hum:EquipTool(t) break end
			end
		end
		local folder = workspace:FindFirstChild("Enemies")
		local best, bestDist, boss, bossDist = nil, math.huge, nil, math.huge
		local now = os.clock()
		if folder then
			for _, m in folder:GetChildren() do
				local eh = m:FindFirstChildOfClass("Humanoid")
				local ep = m.PrimaryPart
				if eh and ep and eh.Health > 0 then
					local d = (ep.Position - root.Position).Magnitude
					if m:GetAttribute("IsBoss") then
						boss, bossDist = ep, d
					elseif d < bestDist then
						best, bestDist = ep, d
					end
					local tel = m:FindFirstChild("Telegraph")
					if tel and tel:IsA("Highlight") and now > dodgeUntil then
						local away = root.Position - ep.Position
						away = Vector3.new(away.X, 0, away.Z)
						if away.Magnitude < 0.1 then away = Vector3.xAxis end
						away = away.Unit
						if m:GetAttribute("EnemyId") == "Brisecoque" then
							dodgeDir = Vector3.new(-away.Z, 0, away.X)
							dodgeUntil = now + 1.3
						elseif d < 18 then
							dodgeDir = away
							dodgeUntil = now + 1.4
						end
					end
				end
			end
		end
		if now < dodgeUntil and dodgeDir then
			hum:Move(dodgeDir)
			continue
		end
		if best and boss and bossDist < 14 then
			local away = root.Position - boss.Position
			away = Vector3.new(away.X, 0, away.Z)
			local toAdd = best.Position - root.Position
			toAdd = Vector3.new(toAdd.X, 0, toAdd.Z)
			local dir = away.Unit * 1.5 + (if toAdd.Magnitude > 0.1 then toAdd.Unit else Vector3.zero)
			hum:Move(dir.Unit)
			if bestDist < 7.5 and now - last >= 0.52 then
				root.CFrame = CFrame.lookAt(root.Position, Vector3.new(best.Position.X, root.Position.Y, best.Position.Z))
				last = now
				attack:FireServer()
			end
			continue
		end
		local target, tDist = best, bestDist
		if not target then target, tDist = boss, bossDist end
		if not target then continue end
		local p = target.Position
		if now < retreatUntil then
			local away = root.Position - p
			away = Vector3.new(away.X, 0, away.Z)
			if away.Magnitude > 0.1 then hum:Move(away.Unit) end
			continue
		end
		if tDist > 4.5 then hum:MoveTo(p) else hum:Move(Vector3.zero) end
		if tDist < 7.5 then
			root.CFrame = CFrame.lookAt(root.Position, Vector3.new(p.X, root.Position.Y, p.Z))
			if now - last >= 0.52 then
				last = now
				attack:FireServer()
				hitsInCombo += 1
				if hitsInCombo >= 4 then
					hitsInCombo = 0
					retreatUntil = now + 0.95
				end
			end
		end
	end
end)
_G.setStats = function(f, v)
	RS:FindFirstChild("ResetStats", true):FireServer() task.wait(1.3)
	if f > 0 then RS:FindFirstChild("AllocateStat", true):FireServer("Force", f) task.wait(0.3) end
	if v > 0 then RS:FindFirstChild("AllocateStat", true):FireServer("Vitalite", v) task.wait(0.5) end
end
_G.runSeries = function(list, maxT)
	task.spawn(function()
		for _, c in list do
			local lastWave = c[4] or c[1]
			while RS:GetAttribute("WaveState") ~= "Attente" do task.wait(1) end
			task.wait(2)
			_G.setStats(c[2], c[3])
			task.wait(1)
			TCS.TextChannels.RBXGeneral:SendAsync("/vague " .. c[1])
			local t = os.clock()
			while RS:GetAttribute("WaveState") ~= "Attente" and RS:GetAttribute("WaveState") ~= "Defaite" do
				local s = RS:GetAttribute("WaveState")
				if s == "Combat" and (RS:GetAttribute("Wave") > lastWave or os.clock() - t > maxT) then
					if os.clock() - t > maxT then
						print(("[BAL] v%d : TROP LONG, %s restants"):format(c[1], tostring(RS:GetAttribute("EnemiesLeft"))))
					end
					local h = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
					if h then h.Health = 0 end
				end
				task.wait(0.5)
			end
		end
		print("[BAL] série finie")
	end)
end
-- Série de référence (A = sans stats, B = points attendus moitié Force / moitié Vitalité) :
-- _G.runSeries({{1,0,0,4},{5,0,0},{10,0,0},{5,3,3},{10,6,6},{15,9,9},{20,12,12},{20,0,24},{20,24,0}}, 240)
return "bot prêt"
