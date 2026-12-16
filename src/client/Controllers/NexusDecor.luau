--!strict
--[[
	NexusDecor

	Côté client :
	  1. anime le décor du Nexus d'après les tags posés par tools/map/nexus.luau (docs/NEXUS.md § 6) ;
	  2. applique l'éclairage de la zone où se trouve le joueur local (attribut `Zone` du joueur :
	     "Nexus" ou sans attribut -> Nexus.Ambiance, "Mission" -> VilleEnvahie.Ambiance), avec un court fondu.

	Tags (sur une Part, ou sur un Model animé autour de son pivot ; axes = ceux de la pièce) :
	  NexusTourne    Vitesse (°/s, 20), Axe ("Y")
	  NexusFlotte    Amplitude (1), Periode (4 s)
	  NexusPulse     Periode (2 s), Min (0,4)       couleur et lumières qui respirent
	  NexusGresille  Frequence (0,3)                 petits sauts par seconde
	  NexusTapis     Vitesse (4), Longueur (10)      avance le long de son −Z puis revient au départ
	  NexusBalance   Angle (25°), Periode (6 s), Axe ("Y")
	  NexusVaVient   Amplitude (4), Periode (8 s), Axe ("X")  translation aller-retour (pont roulant)
	  NexusFrappe    Course (2), Periode (2,4 s), Axe ("Y")   monte lentement, retombe d'un coup sur sa position
	                 d'origine ; à l'impact, les ParticleEmitter nommés « Etincelles » sous l'objet émettent
	                 `Gerbe` particules (30)
	  NexusFeu       Min (0,55), Vitesse (6)          couleur et lumières qui vacillent comme un feu
	  NexusClignote  Periode (1,4 s), Allume (0,18)   s'allume une fraction de la période (balise)
	  NexusChaine    Articulations ("A,B,C"), Periode (6 s)   bras articulé : chaque sous-Model nommé tourne
	                 autour de son pivot et entraîne les suivants ; sur chaque articulation : Axe ("X"),
	                 Angle (15°), Decalage (0 à 1, retard dans le cycle)
	  NexusGrue      Angle (°), Descente1 (4), Descente2 (4), Periode (26 s)   grue : le sous-Model « Fleche »
	                 tourne autour de son axe Y (de 0 à Angle et retour), le sous-Model « Crochet » (dans la flèche)
	                 descend et remonte le long de son −Y à chaque bout de la course (Descente1, puis Descente2)
	Les lumières d'une pièce sont ses enfants Light, et ceux de ses Attachments.
	Rien n'est animé à plus de 250 studs de la caméra. Les morceaux qui arrivent ou repartent
	avec le streaming sont pris et lâchés automatiquement.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local NexusDecor = {}

local DISTANCE_MAX = 250
local FONDU = 1.2
local TAGS = {
	"NexusTourne", "NexusFlotte", "NexusPulse", "NexusGresille", "NexusTapis", "NexusBalance",
	"NexusVaVient", "NexusFrappe", "NexusFeu", "NexusClignote", "NexusChaine", "NexusGrue",
}
local MOUVEMENT = {
	"NexusTourne", "NexusFlotte", "NexusTapis", "NexusBalance", "NexusGresille", "NexusVaVient", "NexusFrappe",
	"NexusChaine", "NexusGrue",
}

-- Animation du décor ------------------------------------------------------------------

type Piece = {
	part: BasePart,
	joint: number, -- articulation de NexusChaine qui porte la pièce (0 : aucune)
	offset: CFrame, -- position de la pièce dans le repère du pivot
	color: Color3,
	transparency: number,
	lights: { { light: Light, brightness: number } },
	guis: { SurfaceGui },
}

type Entree = {
	inst: Instance,
	pivot: CFrame, -- pivot d'origine
	pieces: { Piece },
	phase: number,
	bouge: boolean,
	pulse: boolean,
	feu: boolean,
	clignote: boolean,
	gresille: boolean,
	glitchFin: number,
	glitchDecalage: Vector3,
	glitchProchain: number,
	frappeAvant: number, -- position dans le cycle de NexusFrappe à l'image précédente
	etincelles: { ParticleEmitter },
	joints: { Joint },
	grue: boolean, -- NexusGrue : joints[1] = flèche (rotation), joints[2] = crochet (translation)
}

type Joint = {
	pivot: CFrame, -- pivot d'origine de l'articulation (monde)
	axe: Vector3,
	angle: number, -- radians
	decalage: number,
}

local entrees: { [Instance]: Entree } = {}

local function attr(inst: Instance, nom: string, defaut: any): any
	local v = inst:GetAttribute(nom)
	if v == nil then
		return defaut
	end
	return v
end

local function axe(nom: string): Vector3
	if nom == "X" then
		return Vector3.xAxis
	elseif nom == "Z" then
		return Vector3.zAxis
	end
	return Vector3.yAxis
end

local function lire(inst: Instance): Entree?
	local pivot: CFrame
	local parts: { BasePart } = {}
	if inst:IsA("BasePart") then
		pivot = inst.CFrame
		table.insert(parts, inst)
	elseif inst:IsA("Model") then
		pivot = inst:GetPivot()
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
	else
		return nil
	end
	if #parts == 0 then
		return nil
	end
	-- articulations de NexusChaine (dans l'ordre) : une pièce appartient à la plus profonde qui la contient
	local joints: { Joint } = {}
	local modelesJoint: { Instance } = {}
	if inst:HasTag("NexusGrue") then
		for _, nom in { "Fleche", "Crochet" } do
			local j = inst:FindFirstChild(nom, true)
			if j and j:IsA("Model") then
				table.insert(modelesJoint, j)
				table.insert(joints, { pivot = j:GetPivot(), axe = Vector3.yAxis, angle = 0, decalage = 0 })
			end
		end
		if #joints < 2 then
			table.clear(joints)
			table.clear(modelesJoint)
		end
	elseif inst:HasTag("NexusChaine") then
		for _, nom in string.split(attr(inst, "Articulations", ""), ",") do
			local j = inst:FindFirstChild(nom, true)
			if j and j:IsA("Model") then
				table.insert(modelesJoint, j)
				table.insert(joints, {
					pivot = j:GetPivot(),
					axe = axe(attr(j, "Axe", "X")),
					angle = math.rad(attr(j, "Angle", 15)),
					decalage = attr(j, "Decalage", 0),
				})
			end
		end
	end
	local pieces: { Piece } = {}
	for _, p in parts do
		local joint = 0
		for k = #modelesJoint, 1, -1 do
			if p:IsDescendantOf(modelesJoint[k]) then
				joint = k
				break
			end
		end
		local lights = {}
		local guis = {}
		for _, l in p:GetChildren() do
			if l:IsA("Light") then
				table.insert(lights, { light = l, brightness = l.Brightness })
			elseif l:IsA("SurfaceGui") then
				table.insert(guis, l)
			elseif l:IsA("Attachment") then
				for _, la in l:GetChildren() do
					if la:IsA("Light") then
						table.insert(lights, { light = la, brightness = la.Brightness })
					end
				end
			end
		end
		table.insert(pieces, {
			part = p,
			joint = joint,
			offset = pivot:ToObjectSpace(p.CFrame),
			color = p.Color,
			transparency = p.Transparency,
			lights = lights,
			guis = guis,
		})
	end
	local bouge = false
	for _, nom in MOUVEMENT do
		if inst:HasTag(nom) then
			bouge = true
		end
	end
	local etincelles = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("ParticleEmitter") and d.Name == "Etincelles" then
			table.insert(etincelles, d)
		end
	end
	local pos = pivot.Position
	return {
		inst = inst,
		pivot = pivot,
		pieces = pieces,
		-- déphasage : attribut Phase, sinon tiré de la position (deux voisins ne bougent pas ensemble)
		phase = attr(inst, "Phase", (math.sin(pos.X * 12.9898 + pos.Z * 78.233) * 43758.5453) % 1),
		bouge = bouge,
		pulse = inst:HasTag("NexusPulse"),
		feu = inst:HasTag("NexusFeu"),
		clignote = inst:HasTag("NexusClignote"),
		gresille = inst:HasTag("NexusGresille"),
		glitchFin = 0,
		glitchDecalage = Vector3.zero,
		glitchProchain = 0,
		frappeAvant = 0,
		etincelles = etincelles,
		joints = joints,
		grue = inst:HasTag("NexusGrue") and #joints == 2,
	}
end

-- Remet la pièce dans son état d'origine (avant de la relire ou de la lâcher).
local function restaurer(e: Entree)
	for _, pc in e.pieces do
		if pc.part.Parent then
			pc.part.CFrame = e.pivot * pc.offset
			pc.part.Color = pc.color
			pc.part.Transparency = pc.transparency
			for _, l in pc.lights do
				l.light.Brightness = l.brightness
			end
			for _, g in pc.guis do
				g.Enabled = true
			end
		end
	end
end

local function retirer(inst: Instance)
	local e = entrees[inst]
	if e then
		restaurer(e)
		entrees[inst] = nil
	end
end

local function ajouter(inst: Instance)
	retirer(inst)
	local e = lire(inst)
	if e then
		entrees[inst] = e
	end
end

local function mouvement(e: Entree, t: number): CFrame
	local inst = e.inst
	local cf = e.pivot
	if inst:HasTag("NexusFlotte") then
		local periode = attr(inst, "Periode", 4)
		local amplitude = attr(inst, "Amplitude", 1)
		cf = cf + Vector3.new(0, amplitude * math.sin((t / periode + e.phase) * 2 * math.pi), 0)
	end
	if inst:HasTag("NexusTapis") then
		local vitesse = attr(inst, "Vitesse", 4)
		local longueur = attr(inst, "Longueur", 10)
		cf = cf * CFrame.new(0, 0, -((t * vitesse + e.phase * longueur) % longueur))
	end
	if inst:HasTag("NexusTourne") then
		local vitesse = attr(inst, "Vitesse", 20)
		cf = cf * CFrame.fromAxisAngle(axe(attr(inst, "Axe", "Y")), math.rad(vitesse * t))
	end
	if inst:HasTag("NexusBalance") then
		local angle = attr(inst, "Angle", 25)
		local periode = attr(inst, "Periode", 6)
		local a = math.rad(angle) * math.sin((t / periode + e.phase) * 2 * math.pi)
		cf = cf * CFrame.fromAxisAngle(axe(attr(inst, "Axe", "Y")), a)
	end
	if inst:HasTag("NexusVaVient") then
		local amplitude = attr(inst, "Amplitude", 4)
		local periode = attr(inst, "Periode", 8)
		-- sinus : ralentit aux deux bouts comme un vrai pont roulant
		cf = cf * CFrame.new(axe(attr(inst, "Axe", "X")) * amplitude * math.sin((t / periode + e.phase) * 2 * math.pi))
	end
	if inst:HasTag("NexusFrappe") then
		local periode = attr(inst, "Periode", 2.4)
		local course = attr(inst, "Course", 2)
		local u = (t / periode + e.phase) % 1
		-- 0 → 0,62 : monte en douceur ; 0,62 → 0,7 : tenu en haut ; 0,7 → 0,76 : chute ; puis posé sur l'enclume
		local h
		if u < 0.62 then
			local s = u / 0.62
			h = s * s * (3 - 2 * s)
		elseif u < 0.7 then
			h = 1
		elseif u < 0.76 then
			local s = (u - 0.7) / 0.06
			h = 1 - s * s
		else
			h = 0
		end
		if u >= 0.76 and (e.frappeAvant < 0.76 or e.frappeAvant > u) then
			for _, em in e.etincelles do
				em:Emit(attr(inst, "Gerbe", 30))
			end
		end
		e.frappeAvant = u
		cf = cf * CFrame.new(axe(attr(inst, "Axe", "Y")) * course * h)
	end
	if e.gresille then
		if t >= e.glitchProchain then
			-- sauts au hasard : en moyenne `Frequence` par seconde
			local frequence = math.max(attr(inst, "Frequence", 0.3), 0.01)
			e.glitchProchain = t - math.log(1 - math.random()) / frequence
			e.glitchFin = t + 0.06 + math.random() * 0.1
			e.glitchDecalage = Vector3.new((math.random() - 0.5) * 0.6, (math.random() - 0.5) * 0.3, 0)
		end
		if t < e.glitchFin then
			cf = cf * CFrame.new(e.glitchDecalage)
		end
	end
	return cf
end

-- Cycle de la grue (u de 0 à 1) -> rotation de la flèche (0 à 1 de l'angle) et descente du crochet (studs).
-- Prend au bout 1, remonte, tourne, pose au bout 2, remonte, revient ; temps morts en haut et en bas.
local function lisse(a: number, b: number, u: number): number
	local s = math.clamp((u - a) / (b - a), 0, 1)
	return s * s * (3 - 2 * s)
end
local function cycleGrue(u: number, d1: number, d2: number): (number, number)
	local rot = lisse(0.24, 0.48, u) - lisse(0.72, 0.96, u)
	local h = d1 * (lisse(0.0, 0.1, u) - lisse(0.14, 0.24, u)) + d2 * (lisse(0.48, 0.58, u) - lisse(0.62, 0.72, u))
	return rot, h
end

local partsAMouvoir: { BasePart } = {}
local cfAMouvoir: { CFrame } = {}

local function pas()
	local camera = workspace.CurrentCamera
	if not camera or next(entrees) == nil then
		return
	end
	local t = os.clock()
	local oeil = camera.CFrame.Position
	table.clear(partsAMouvoir)
	table.clear(cfAMouvoir)
	for inst, e in entrees do
		if (e.pivot.Position - oeil).Magnitude > DISTANCE_MAX then
			continue
		end
		if e.bouge then
			local cf = mouvement(e, t)
			if e.grue then
				local u = (t / attr(inst, "Periode", 26) + e.phase) % 1
				local rot, h = cycleGrue(u, attr(inst, "Descente1", 4), attr(inst, "Descente2", 4))
				local f, c = e.joints[1], e.joints[2]
				local w = { [0] = cf * e.pivot:Inverse() }
				w[1] = w[0] * f.pivot * CFrame.fromAxisAngle(Vector3.yAxis, math.rad(attr(inst, "Angle", 0)) * rot) * f.pivot:Inverse()
				w[2] = w[1] * c.pivot * CFrame.new(0, -h, 0) * c.pivot:Inverse()
				for _, pc in e.pieces do
					table.insert(partsAMouvoir, pc.part)
					table.insert(cfAMouvoir, w[pc.joint] * e.pivot * pc.offset)
				end
			elseif #e.joints > 0 then
				-- cinématique directe : W[k] = W[k-1] * (pivot_k * rotation_k * pivot_k⁻¹), dans le repère du monde
				local periode = attr(inst, "Periode", 6)
				local w = { [0] = cf * e.pivot:Inverse() }
				for k, j in e.joints do
					local a = j.angle * math.sin((t / periode + e.phase + j.decalage) * 2 * math.pi)
					w[k] = w[k - 1] * j.pivot * CFrame.fromAxisAngle(j.axe, a) * j.pivot:Inverse()
				end
				for _, pc in e.pieces do
					table.insert(partsAMouvoir, pc.part)
					table.insert(cfAMouvoir, w[pc.joint] * e.pivot * pc.offset)
				end
			else
				for _, pc in e.pieces do
					table.insert(partsAMouvoir, pc.part)
					table.insert(cfAMouvoir, cf * pc.offset)
				end
			end
		end
		local lumineux = e.pulse or e.feu or e.clignote
		if lumineux or e.gresille then
			local k = 1
			if e.pulse then
				local periode = attr(inst, "Periode", 2)
				local mini = attr(inst, "Min", 0.4)
				k = mini + (1 - mini) * (0.5 + 0.5 * math.sin((t / periode + e.phase) * 2 * math.pi))
			elseif e.feu then
				-- bruit lissé à deux fréquences : des vagues lentes et des sautes rapides
				local vitesse = attr(inst, "Vitesse", 6)
				local mini = attr(inst, "Min", 0.55)
				local b = math.noise(t * vitesse * 0.25, e.phase * 37) + 0.5 * math.noise(t * vitesse, e.phase * 91)
				k = math.clamp(0.8 + 0.5 * b, mini, 1)
			elseif e.clignote then
				local periode = attr(inst, "Periode", 1.4)
				local allume = attr(inst, "Allume", 0.18)
				k = if (t / periode + e.phase) % 1 < allume then 1 else 0.15
			end
			local eteint = e.gresille and t < e.glitchFin
			for _, pc in e.pieces do
				if lumineux then
					pc.part.Color = Color3.new(pc.color.R * k, pc.color.G * k, pc.color.B * k)
					for _, l in pc.lights do
						l.light.Brightness = l.brightness * k
					end
				end
				if e.gresille then
					pc.part.Transparency = if eteint then math.min(1, pc.transparency + 0.5) else pc.transparency
					for _, g in pc.guis do
						g.Enabled = not eteint
					end
				end
			end
		end
	end
	if #partsAMouvoir > 0 then
		workspace:BulkMoveTo(partsAMouvoir, cfAMouvoir, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function aUnTag(inst: Instance): boolean
	for _, nom in TAGS do
		if inst:HasTag(nom) then
			return true
		end
	end
	return false
end

local function brancherTags()
	for _, nom in TAGS do
		for _, inst in CollectionService:GetTagged(nom) do
			if not entrees[inst] then
				ajouter(inst)
			end
		end
		CollectionService:GetInstanceAddedSignal(nom):Connect(function(inst)
			-- un Model arrive d'un bloc (streaming Atomic) : on attend la fin de l'image pour avoir ses enfants
			task.defer(function()
				if inst.Parent then
					ajouter(inst)
				end
			end)
		end)
		CollectionService:GetInstanceRemovedSignal(nom):Connect(function(inst)
			if not inst.Parent then
				entrees[inst] = nil -- reparti avec le streaming
			elseif aUnTag(inst) then
				ajouter(inst) -- un seul tag retiré : on relit les autres
			else
				retirer(inst)
			end
		end)
	end
	RunService.RenderStepped:Connect(pas)
end

-- Éclairage selon la zone -----------------------------------------------------------------

local PROPRIETES_EFFETS: { [string]: { string } } = {
	Atmosphere = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" },
	BloomEffect = { "Intensity", "Size", "Threshold" },
	ColorCorrectionEffect = { "Brightness", "Contrast", "Saturation", "TintColor" },
	Clouds = { "Cover", "Density", "Color" },
}
-- Un fondu de ClockTime ferait passer le soleil par midi : on la change d'un coup.
local INSTANTANE = { ClockTime = true }
-- Valeur d'une propriété de Lighting quand l'ambiance de la zone ne la donne pas : sans cela,
-- un réglage d'une zone (brouillard, teinte du soleil) restait dans l'autre (T2c.23).
local DEFAUTS: { [string]: any } = {
	GeographicLatitude = 41.7333,
	Brightness = 2,
	ExposureCompensation = 0,
	Ambient = Color3.fromRGB(70, 70, 70),
	OutdoorAmbient = Color3.fromRGB(128, 128, 128),
	ColorShift_Top = Color3.new(0, 0, 0),
	ColorShift_Bottom = Color3.new(0, 0, 0),
	EnvironmentDiffuseScale = 1,
	EnvironmentSpecularScale = 1,
	FogColor = Color3.fromRGB(192, 192, 192),
	FogStart = 0,
	FogEnd = 100000,
}

local tweens: { Tween } = {}
local zoneAppliquee: string? = nil

-- Effets gérés ici : ceux de la place (présents au chargement du module, avant tout init) et
-- nos copies. Les effets des autres controllers (flash d'impact, flou de course) ne sont pas touchés.
local geres: { [Instance]: boolean } = {}
local function gerer(c: Instance)
	geres[c] = true
	c.Destroying:Once(function()
		geres[c] = nil
	end)
end

local function source(zone: string): Instance?
	local map = workspace:FindFirstChild(if zone == "Mission" then "VilleEnvahie" else "Nexus")
	return map and map:FindFirstChild("Ambiance")
end

local function estEffet(c: Instance): boolean
	return c:IsA("Atmosphere") or c:IsA("Sky") or c:IsA("PostEffect") or c:IsA("Clouds")
end

for _, cont in { Lighting, workspace.Terrain } :: { Instance } do
	for _, c in cont:GetChildren() do
		if estEffet(c) then
			gerer(c)
		end
	end
end

local function tween(inst: Instance, buts: { [string]: any })
	local tw = TweenService:Create(inst, TweenInfo.new(FONDU, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), buts)
	table.insert(tweens, tw)
	tw:Play()
end

local function appliquer(zone: string, instantane: boolean): boolean
	local src = source(zone)
	if not src then
		return false
	end
	for _, tw in tweens do
		tw:Cancel()
	end
	table.clear(tweens)
	zoneAppliquee = zone

	-- propriétés de Lighting
	local lighting: any = Lighting
	local buts = {}
	local valeurs = table.clone(DEFAUTS)
	for k, v in src:GetAttributes() do
		valeurs[k] = v
	end
	for k, v in valeurs do
		if instantane or INSTANTANE[k] then
			lighting[k] = v
		else
			buts[k] = v
		end
	end
	if next(buts) then
		tween(Lighting, buts)
	end

	-- effets : on garde un effet de chaque classe et on fait glisser ses réglages
	local voulus: { [string]: Instance } = {}
	for _, c in src:GetChildren() do
		voulus[c.ClassName] = c
	end
	local presents: { [string]: Instance } = {}
	for _, cont in { Lighting, workspace.Terrain } :: { Instance } do
		for _, c in cont:GetChildren() do
			if not estEffet(c) or not geres[c] then
				continue
			end
			if voulus[c.ClassName] and not presents[c.ClassName] then
				presents[c.ClassName] = c
			elseif c:IsA("Clouds") and not presents.Clouds then
				-- pas de nuages dans cette zone : on les efface en douceur (le Terrain les garde)
				presents.Clouds = c
				if instantane then
					c.Enabled = false
				else
					tween(c, { Cover = 0 })
					task.delay(FONDU, function()
						if zoneAppliquee == zone then
							c.Enabled = false
						end
					end)
				end
			else
				c:Destroy()
			end
		end
	end
	for classe, modele in voulus do
		local cible = presents[classe]
		local props = PROPRIETES_EFFETS[classe]
		if cible and props and not instantane then
			local b = {}
			for _, p in props do
				b[p] = (modele :: any)[p]
			end
			local c: any = cible
			if classe == "Clouds" and not c.Enabled then
				c.Cover = 0
			end
			c.Enabled = true
			tween(cible, b)
		else
			if cible then
				cible:Destroy()
			end
			local copie = modele:Clone()
			gerer(copie)
			if copie:IsA("Clouds") then
				copie.Enabled = true
				copie.Parent = workspace.Terrain
			else
				copie.Parent = Lighting
			end
		end
	end
	return true
end

local function zoneDuJoueur(): string
	return if Players.LocalPlayer:GetAttribute("Zone") == "Mission" then "Mission" else "Nexus"
end

local function brancherEclairage()
	local function maj(instantane: boolean)
		local zone = zoneDuJoueur()
		if zone ~= zoneAppliquee then
			appliquer(zone, instantane)
		end
	end
	Players.LocalPlayer:GetAttributeChangedSignal("Zone"):Connect(function()
		maj(false)
	end)
	-- la map ou son ambiance peut arriver après le joueur
	local function surveiller(map: Instance)
		if map.Name ~= "Nexus" and map.Name ~= "VilleEnvahie" then
			return
		end
		map.ChildAdded:Connect(function(c)
			if c.Name == "Ambiance" and zoneAppliquee ~= zoneDuJoueur() then
				maj(true)
			end
		end)
		if zoneAppliquee ~= zoneDuJoueur() then
			maj(true)
		end
	end
	for _, c in workspace:GetChildren() do
		surveiller(c)
	end
	workspace.ChildAdded:Connect(surveiller)
	maj(true)
end

function NexusDecor.init()
	brancherTags()
	brancherEclairage()
end

return NexusDecor
