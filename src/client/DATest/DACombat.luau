--!strict
--[[
	DACombat

	Combat de démonstration en boucle, côté client seulement : aucun dégât, aucun appel au serveur.
	Le joueur factice enchaîne 3 coups d'épée (animations du jeu) sur Possede1. Avec la DA : traînée cyan
	bordée de noir, arrêt à l'impact, flash sur le 3e coup, possédés à 15 images par seconde.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Data.Animations)
local Swings = require(ReplicatedStorage.Shared.Data.Swings)
local DAConfig = require(script.Parent.DAConfig)

local DACombat = {}

type Possede = { racine: BasePart, depart: CFrame, joints: { [string]: Motor6D }, graine: number, recul: number, choc: number }

local lien: RBXScriptConnection? = nil
local nettoyer: { () -> () } = {}

local function adoucir(t: number): number
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end

-- Pose d'un possédé à l'instant t : voûté, bras qui pendent vers l'avant, tête qui tressaute.
local function poser(p: Possede, t: number)
	local g = p.graine
	local function n(vitesse: number, canal: number): number
		return math.noise(t * vitesse, g * 7.3, canal * 3.1) * 2
	end
	local spasme = if math.noise(t * 1.3, g, 9) > 0.32 then 1 else 0
	local choc = p.choc
	local j = p.joints
	p.racine.CFrame = p.depart * CFrame.new(n(0.5, 1) * 0.25, 0, p.recul) * CFrame.Angles(0, n(0.6, 2) * 0.22, 0)
	j.RootJoint.Transform = CFrame.Angles(math.rad(14) + n(0.9, 3) * 0.1 - choc * 0.75, n(0.8, 4) * 0.12 + choc * 0.25, choc * 0.3)
	j.Neck.Transform = CFrame.Angles(math.rad(-6) + n(1.4, 5) * 0.2 - choc * 0.5, n(1.2, 6) * 0.3 + spasme * 0.35, n(1.6, 7) * 0.3)
	j["Right Shoulder"].Transform = CFrame.Angles(n(1, 8) * 0.15, 0, math.rad(48) + n(1.1, 9) * 0.45 + spasme * 0.35 + choc * 0.9)
	j["Left Shoulder"].Transform = CFrame.Angles(n(1, 10) * 0.15, 0, -math.rad(30) + n(1.2, 11) * 0.45 - choc * 1.1)
	j["Right Hip"].Transform = CFrame.Angles(0, 0, math.rad(8) + n(0.7, 12) * 0.12 - choc * 0.35)
	j["Left Hip"].Transform = CFrame.Angles(0, 0, math.rad(10) + n(0.7, 13) * 0.12 - choc * 0.2)
end

local function trainees(poignee: BasePart, pointe: Vector3): { Trail }
	local c = DAConfig.Combat.trainee
	local long = pointe.Magnitude
	local dir = pointe.Unit
	local function bande(de: number, a: number, couleur: Color3, emission: number, transparence: NumberSequence): Trail
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = dir * de, dir * a
		a0.Parent, a1.Parent = poignee, poignee
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = a0, a1
		t.Color = ColorSequence.new(couleur)
		t.LightEmission, t.LightInfluence = emission, 0
		t.Transparency = transparence
		t.Lifetime = c.duree
		t.MinLength = 0.02
		t.Enabled = false
		t.Parent = poignee
		table.insert(nettoyer, function()
			t:Destroy()
			a0:Destroy()
			a1:Destroy()
		end)
		return t
	end
	local plein = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0.05), NumberSequenceKeypoint.new(1, 1) })
	local debut = long * c.debut
	return {
		bande(debut, long, DAConfig.Couleurs.joueur, 0.15, plein),
		bande(long, long + c.bord, DAConfig.Couleurs.encre, 0, plein),
		bande(debut - c.bord, debut, DAConfig.Couleurs.encre, 0, plein),
	}
end

function DACombat.demarrer(zone: Instance, daActive: () -> boolean)
	if lien then
		return
	end
	local cfg = DAConfig.Combat
	local persos = zone:WaitForChild("Persos")
	local joueur = persos:WaitForChild("Joueur") :: Model
	local racine = joueur:WaitForChild("HumanoidRootPart") :: BasePart
	local depart = racine.CFrame
	local poignee = joueur:WaitForChild("Epee"):WaitForChild("Handle") :: BasePart
	local anim = (joueur:WaitForChild("Humanoid") :: Instance):WaitForChild("Animator") :: Animator

	local function piste(id: string, priorite: Enum.AnimationPriority, boucle: boolean): AnimationTrack
		local a = Instance.new("Animation")
		a.AnimationId = id
		local t = anim:LoadAnimation(a)
		t.Priority, t.Looped = priorite, boucle
		table.insert(nettoyer, function()
			t:Stop(0)
			t:Destroy()
		end)
		return t
	end
	local garde = piste(Animations.Combat.stance, Enum.AnimationPriority.Idle, true)
	local marche = piste(Animations.Locomotion.walkSword, Enum.AnimationPriority.Movement, true)
	garde:Play(0)

	-- Chronologie d'une boucle, en secondes de combat (l'arrêt à l'impact gèle cette horloge).
	local coups = {}
	local t0, avance = 0, 0
	for _, c in cfg.coups do
		local swing = Swings.Epee.hits[c.swing]
		table.insert(coups, { c = c, swing = swing, debut = t0, avance = avance, piste = piste(swing.animation, Enum.AnimationPriority.Action, false) })
		t0 += swing.link
		avance += swing.lunge.distance
	end
	local dernier = coups[#coups]
	local finCoups = dernier.debut + dernier.swing.length + cfg.pause
	local total = finCoups + cfg.retour

	local possedes: { Possede } = {}
	for i = 1, 5 do
		local m = persos:WaitForChild("Possede" .. i) :: Model
		local r = m:WaitForChild("HumanoidRootPart") :: BasePart
		local joints = {}
		for _, d in m:GetDescendants() do
			if d:IsA("Motor6D") then
				joints[d.Name] = d
			end
		end
		possedes[i] = { racine = r, depart = r.CFrame, joints = joints, graine = i, recul = 0, choc = 0 }
	end
	local pointe = poignee:GetAttribute("Pointe") :: Vector3
	local traits = trainees(poignee, pointe)

	local flash = Instance.new("ColorCorrectionEffect")
	flash.Name = "DA_Flash"
	-- Les saturations s'additionnent : viser -1 au total, car en dessous les couleurs s'inversent.
	flash.Saturation = -1 - DAConfig.ColorCorrection.Saturation
	flash.Contrast, flash.Brightness = 4, 0.12
	flash.Enabled = false
	flash.Parent = Lighting

	local horloge, reel, gel, finFlash, dernierPas = 0, 0, 0, 0, -1
	local joues: { [number]: boolean } = {}
	local touches: { [number]: boolean } = {}
	local recule = false
	local function vitesse(v: number)
		for _, p in anim:GetPlayingAnimationTracks() do
			p:AdjustSpeed(if p == marche then -v else v)
		end
	end

	-- Attribut « Ralenti » de la zone (ex. 0.05) : regarder un coup image par image.
	local function echelle(): number
		return (zone:GetAttribute("Ralenti") :: number?) or 1
	end
	local derniereEchelle = 1

	lien = RunService.PreSimulation:Connect(function(dt)
		local ech = echelle()
		dt *= ech
		if ech ~= derniereEchelle then
			derniereEchelle = ech
			vitesse(ech)
		end
		local da = daActive()
		reel += dt
		if flash.Enabled and reel >= finFlash then
			flash.Enabled = false
		end
		if gel > 0 then
			gel -= dt
			if gel > 0 then
				return
			end
			vitesse(ech)
		end
		horloge += dt
		if horloge >= total then
			horloge -= total
			table.clear(joues)
			table.clear(touches)
			recule = false
			marche:Stop(0.15)
		end

		-- Joueur : chaque image, fluide.
		local z = 0
		local trace = false
		for i, k in coups do
			local t = horloge - k.debut
			if t < 0 then
				break
			end
			if not joues[i] then
				joues[i] = true
				if i > 1 then
					coups[i - 1].piste:Stop(0.05)
				end
				k.piste:Play(0.05)
				k.piste:AdjustSpeed(ech)
			end
			local l = k.swing.lunge
			z = k.avance + l.distance * adoucir((t - l.delay) / l.duration)
			if (i == #coups or horloge < coups[i + 1].debut) and t >= k.swing.trail[1] and t <= k.swing.trail[2] + 0.03 then
				trace = true
			end
			if not touches[i] and t >= k.c.impact then
				touches[i] = true
				if da then
					gel = k.c.arret
					vitesse(0)
					if (k.c :: any).flash and DAConfig.Options.flash then
						flash.Enabled = true
						finFlash = reel + cfg.flash
					end
				end
			end
		end
		if horloge > finCoups then
			if not recule then
				recule = true
				marche:Play(0.15)
				marche:AdjustSpeed(-ech)
			end
			z = avance * (1 - (horloge - finCoups) / cfg.retour)
		end
		racine.CFrame = depart * CFrame.new(0, 0, -z)
		for _, t in traits do
			t.Enabled = trace and da
		end

		-- Possédés : même combat, mais leur pose ne change que 15 fois par seconde avec la DA.
		local pas = if da then math.floor(reel * cfg.imagesPossedes) else -2
		if da and pas == dernierPas then
			return
		end
		dernierPas = pas
		local cible = possedes[1]
		local recul, choc = 0, 0
		for i, k in coups do
			local t = horloge - k.debut - k.c.impact
			if touches[i] and t >= 0 then
				recul += k.c.recul * adoucir(t / 0.25)
				choc = math.max(choc, (1 - math.clamp(t / 0.45, 0, 1)) * (if i == #coups then 1.3 else 0.8))
			end
		end
		if horloge > finCoups then
			recul *= 1 - (horloge - finCoups) / cfg.retour
		end
		cible.recul, cible.choc = recul, choc
		for _, p in possedes do
			poser(p, if da then pas / cfg.imagesPossedes else reel)
		end
	end)

	table.insert(nettoyer, function()
		flash:Destroy()
		racine.CFrame = depart
		for _, p in possedes do
			p.racine.CFrame = p.depart
			for _, j in p.joints do
				j.Transform = CFrame.identity
			end
		end
	end)
end

function DACombat.arreter()
	if lien then
		lien:Disconnect()
		lien = nil
	end
	for _, f in nettoyer do
		pcall(f) -- la zone peut être sortie du streaming
	end
	table.clear(nettoyer)
end

return DACombat
