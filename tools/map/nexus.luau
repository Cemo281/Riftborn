--[[
	Riftborn : construction du Nexus (hub), d'après docs/NEXUS.md.

	À lancer par le MCP : execute_luau, contexte Edit (prendre le verrou Studio avant).
	Le script détruit puis reconstruit Workspace.Nexus à l'identique (graines fixes). Pas de Terrain :
	en dessous, le vide.

	Repère : centre C = (−2000, 100, 0), nord = −Z, sol des zones en y = 100 (haut des dalles).
	Les coordonnées des zones sont relatives à C (voir le plan de docs/NEXUS.md § 4).

	Repères de jeu (contrat du tour 4, docs/PARALLELE.md : ne pas renommer ni déplacer sans prévenir) :
	  Nexus.Jeu.PlayerSpawn                       Part invisible, tournée vers le nord (le cristal)
	  Nexus.Jeu.Portails.<id>.Zone / .Panneau      id = TempleGele, VilleEnvahie, NeoShibuya, CoeurDeLaFaille
	  Nexus.Jeu.Stations.<id>.Comptoir             id = Boutique, Forge, Dechetterie
	  Nexus.Jeu.Entrainement.Mannequins (Folder de Parts), Nexus.Jeu.Entrainement.Zone
	  Nexus.Ambiance                               même format que VilleEnvahie.Ambiance

	Tags d'animation (CollectionService), lus côté client par Controllers/NexusDecor.
	Posés sur une Part ou un Model (Model : animé autour de son pivot, ModelStreamingMode Atomic).
	Les axes sont ceux de la pièce (ou du pivot du Model), pas ceux du monde.
	  NexusTourne    rotation continue           Vitesse (°/s, 20), Axe ("X", "Y" ou "Z", "Y")
	  NexusFlotte    monte et descend            Amplitude (1), Periode (4 s)
	  NexusPulse     la lumière respire          Periode (2 s), Min (0,4)
	  NexusGresille  clignote et se décale       Frequence (0,3)
	  NexusTapis     avance en boucle            Vitesse (4), Longueur (10) : le long de son −Z, puis retour
	  NexusBalance   va-et-vient autour du pivot Angle (25°), Periode (6 s), Axe ("Y")
	Attribut commun facultatif : Phase (0 à 1), pour décaler des objets qui ont le même mouvement.

	Les grands éléments seront remplacés un à un par des modèles Blender (passes T2c.9 à T2c.14,
	docs/NEXUS.md § 8), sans toucher aux repères de Nexus.Jeu.
]]

local CENTRE_POS = Vector3.new(-2000, 100, 0)
local GRAINE = 11

-- Plan : tirage principal. Détails : tirage à part, pour que le plan reste le même
-- quand on ajoute ou change un détail.
local rng = Random.new(GRAINE)
local function r(a: number, b: number): number
	return rng:NextNumber(a, b)
end
local rngD = Random.new(GRAINE * 101)
local function dr(a: number, b: number): number
	return rngD:NextNumber(a, b)
end
local function dchance(p: number): boolean
	return rngD:NextNumber() < p
end

local CollectionService = game:GetService("CollectionService")
local M = Enum.Material
local function hex(s: string): Color3
	return Color3.fromHex(s)
end
local C = {
	vide = hex("0B0618"),
	brume = hex("1A0F3A"),
	pierre = hex("2A2D3A"),
	pierreClaire = hex("343848"),
	roche = hex("221F2E"),
	metal = hex("3B4252"),
	metalUse = hex("565E70"),
	neon = hex("2E8BFF"),
	cyan = hex("5CE1FF"),
	faille = hex("8A3FFF"),
	failleIntense = hex("C04BFF"),
	holo = hex("DCEBFF"),
	alerte = hex("FF3B5C"),
	eteint = hex("3A3250"),
	orange = hex("FF8A3B"),
	rouille = hex("4A3A3A"),
}
local ETINCELLE = "rbxasset://textures/particles/sparkles_main.dds"

local O = CFrame.new(CENTRE_POS)
local function P(x: number, y: number, z: number): CFrame
	return O * CFrame.new(x, y, z)
end
local function V(x: number, y: number, z: number): Vector3
	return CENTRE_POS + Vector3.new(x, y, z)
end

-- Petites aides -----------------------------------------------------------------

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.Slate
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Décor sans collision : ne gêne ni le joueur ni les ennemis.
local function deco(p: BasePart, ombre: boolean?): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = ombre == true
	return p
end

local function neon(parent: Instance, size: Vector3, cf: CFrame, color: Color3): Part
	local p = part(parent, size, cf, color, M.Neon)
	deco(p)
	return p
end

-- Cylindre dont l'axe est le Y du cf.
local function cylindre(parent, hauteur: number, diametre: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, Vector3.new(hauteur, diametre, diametre), cf * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function modele(parent: Instance, nom: string): Model
	local m = Instance.new("Model")
	m.Name = nom
	m.Parent = parent
	return m
end

local function dossier(nom: string, parent: Instance?): Folder
	local f = Instance.new("Folder")
	f.Name = nom
	f.Parent = parent
	return f
end

local function lumiere(p: BasePart, couleur: Color3, portee: number, eclat: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = couleur
	l.Range = portee
	l.Brightness = eclat
	l.Shadows = false
	l.Parent = p
	return l
end

local function tag(i: Instance, nom: string, attributs: { [string]: any }?)
	CollectionService:AddTag(i, nom)
	if attributs then
		for k, v in attributs do
			i:SetAttribute(k, v)
		end
	end
	if i:IsA("Model") then
		i.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end
end

local function particules(p: BasePart, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = ETINCELLE
	e.LightEmission = 1
	e.LightInfluence = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = p
	return e
end

-- Anneau de sol (couronne) fait de N blocs : rIn → rOut, haut en yTop (relatif à cf).
local function couronne(parent, cf: CFrame, rIn: number, rOut: number, yTop: number, epaisseur: number, n: number, color: Color3, material: Enum.Material?)
	local largeur = 2 * rOut * math.tan(math.pi / n) + 0.2
	for i = 0, n - 1 do
		local a = i * 2 * math.pi / n
		part(parent, Vector3.new(largeur, epaisseur, rOut - rIn), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, yTop - epaisseur / 2, -(rIn + rOut) / 2), color, material)
	end
end

-- Cercle néon fin (le cercle est dans le plan XZ du cf). Arc de a0 à a1 (radians) si donnés.
local function cercleNeon(parent, cf: CFrame, rayon: number, epaisseur: number, n: number, color: Color3, a0: number?, a1: number?)
	local debut, fin = a0 or 0, a1 or 2 * math.pi
	local pasA = (fin - debut) / n
	local longueur = 2 * rayon * math.tan(pasA / 2) + 0.05
	for i = 0, n - 1 do
		local a = debut + (i + 0.5) * pasA
		neon(parent, Vector3.new(longueur, epaisseur, epaisseur), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -rayon), color)
	end
end

-- Garde-corps : poteaux de métal et barre néon, de a à b (positions relatives à C, sol en y).
local function gardeCorps(parent, a: Vector3, b: Vector3, couleur: Color3?)
	local d = b - a
	local L = d.Magnitude
	local cf = CFrame.lookAt(CENTRE_POS + a, CENTRE_POS + b) * CFrame.new(0, 0, -L / 2)
	-- la vraie barrière : bloc invisible de 3 de haut
	local barriere = part(parent, Vector3.new(0.6, 3, L), cf * CFrame.new(0, 1.5, 0), C.metal, M.Metal)
	barriere.Transparency = 1
	barriere.CastShadow = false
	neon(parent, Vector3.new(0.3, 0.3, L), cf * CFrame.new(0, 3, 0), couleur or C.cyan)
	deco(part(parent, Vector3.new(0.2, 0.2, L), cf * CFrame.new(0, 1.4, 0), C.metal, M.Metal))
	local n = math.max(1, math.floor(L / 6))
	for i = 0, n do
		local z = -L / 2 + i * L / n
		deco(part(parent, Vector3.new(0.5, 3, 0.5), cf * CFrame.new(0, 1.5, z), C.metal, M.Metal))
	end
end

-- Enseigne holographique : texte sur une Part invisible, face avant tournée vers `regard`.
local function enseigne(parent, texte: string, pos: Vector3, regard: Vector3, largeur: number, hauteur: number, couleur: Color3?): Part
	local cf = CFrame.lookAt(V(pos.X, pos.Y, pos.Z), V(regard.X, pos.Y, regard.Z))
	local p = part(parent, Vector3.new(largeur, hauteur, 0.2), cf, C.holo, M.SmoothPlastic)
	p.Name = "Enseigne"
	p.Transparency = 1
	deco(p)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.Michroma
	t.Text = texte
	t.TextScaled = true
	t.TextColor3 = couleur or C.cyan
	t.TextStrokeTransparency = 0.6
	t.TextStrokeColor3 = C.neon
	t.Parent = gui
	-- cadre néon fin
	neon(parent, Vector3.new(largeur + 1, 0.2, 0.2), cf * CFrame.new(0, -hauteur / 2 - 0.4, 0), C.neon)
	neon(parent, Vector3.new(largeur * 0.6, 0.15, 0.15), cf * CFrame.new(0, hauteur / 2 + 0.4, 0), C.neon)
	tag(p, "NexusGresille", { Frequence = 0.35 })
	return p
end

-- Écran holographique (glyphes qui défilent) : panneau bleuté très transparent qui grésille.
local function ecranHolo(parent, cf: CFrame, largeur: number, hauteur: number, texte: string?): Part
	local p = part(parent, Vector3.new(largeur, hauteur, 0.1), cf, C.holo, M.ForceField)
	p.Transparency = 0.35
	deco(p)
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0
	gui.Brightness = 1.5
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.Code
	t.Text = texte or "▮▯▮ ◇ ▯▮▯\n⟡ ▮▮▯ ⟡\n▯◇▮▯▮"
	t.TextScaled = true
	t.TextColor3 = C.cyan
	t.Parent = gui
	tag(p, "NexusGresille", { Frequence = 0.6 })
	return p
end

-- Fissure lumineuse en zigzag au sol, de `depart` (position relative à C) dans la direction `angle`.
local function fissure(parent, depart: Vector3, angle: number, longueur: number, largeur: number, couleur: Color3?): Model
	local m = modele(parent, "Fissure")
	local pos = depart
	local fait = 0
	local cap = angle
	while fait < longueur do
		local l = math.min(dr(2.5, 5), longueur - fait)
		cap = angle + dr(-0.6, 0.6)
		local suivant = pos + Vector3.new(math.sin(cap) * l, 0, -math.cos(cap) * l)
		local w = largeur * (1 - fait / longueur * 0.7)
		neon(m, Vector3.new(w, 0.12, l + w), CFrame.lookAt(V(pos.X, pos.Y, pos.Z), V(suivant.X, pos.Y, suivant.Z)) * CFrame.new(0, 0, -l / 2), couleur or C.faille)
		-- petites branches
		if dchance(0.25) then
			local b = cap + (dchance(0.5) and 1 or -1) * dr(0.6, 1.1)
			local lb = dr(1.5, 3)
			local fin = pos + Vector3.new(math.sin(b) * lb, 0, -math.cos(b) * lb)
			neon(m, Vector3.new(w * 0.5, 0.11, lb), CFrame.lookAt(V(pos.X, pos.Y, pos.Z), V(fin.X, pos.Y, fin.Z)) * CFrame.new(0, 0, -lb / 2), couleur or C.faille)
		end
		pos = suivant
		fait += l
	end
	tag(m, "NexusPulse", { Periode = dr(2.5, 4), Min = 0.45 })
	return m
end

-- Lampadaire : mât sombre, tête néon cyan, lumière douce sur le sol.
local function lampadaire(parent, pos: Vector3, h: number?)
	local haut = h or 9
	local m = modele(parent, "Lampadaire")
	deco(part(m, Vector3.new(0.6, haut, 0.6), P(pos.X, pos.Y + haut / 2, pos.Z), C.metal, M.Metal), true)
	deco(part(m, Vector3.new(1.4, 0.6, 1.4), P(pos.X, pos.Y + 0.3, pos.Z), C.metal, M.Metal))
	local tete = neon(m, Vector3.new(1, 1.6, 1), P(pos.X, pos.Y + haut + 0.4, pos.Z), C.cyan)
	lumiere(tete, C.neon, 20, 1.5)
	return m
end

local function caisse(parent, cf: CFrame, t: number)
	local p = part(parent, Vector3.new(t, t, t), cf, C.metal, M.DiamondPlate)
	neon(parent, Vector3.new(t + 0.05, 0.15, 0.15), cf * CFrame.new(0, t / 2 - 0.4, -t / 2), C.neon)
	return p
end

-- Dessous rocheux d'une plateforme qui flotte : couches qui rétrécissent vers le bas.
local function dessous(parent, cfHaut: CFrame, sx: number, sz: number, profondeur: number, rond: boolean?)
	local y = -4
	local echelle = 1
	local k = 0
	while y > -profondeur do
		k += 1
		local h = dr(5, 9)
		echelle *= dr(0.68, 0.8)
		local cf = cfHaut * CFrame.new(dr(-2, 2), y - h / 2, dr(-2, 2)) * CFrame.Angles(0, dr(-0.3, 0.3), 0)
		local p
		if rond then
			p = cylindre(parent, h, sx * echelle, cf, C.roche, M.Slate)
		else
			p = part(parent, Vector3.new(sx * echelle, h, sz * echelle), cf, C.roche, M.Slate)
		end
		deco(p)
		y -= h * 0.8
		if k > 6 then
			break
		end
	end
	-- éclats qui dépassent sur le pourtour
	for _ = 1, math.floor((sx + sz) / 12) do
		local a = dr(0, 2 * math.pi)
		local rx, rz = math.sin(a) * sx * 0.4, math.cos(a) * sz * 0.4
		deco(part(parent, Vector3.new(dr(4, 9), dr(6, 14), dr(4, 9)), cfHaut * CFrame.new(rx, dr(-10, -6), rz) * CFrame.Angles(dr(-0.5, 0.5), dr(0, 3), dr(-0.5, 0.5)), C.roche, M.Slate))
	end
end

-- Chaque morceau est construit hors du DataModel puis rangé, pour ne pas bloquer Studio.
local ancien = workspace:FindFirstChild("Nexus")
if ancien then
	ancien:Destroy()
end
local nexus = Instance.new("Model")
nexus.Name = "Nexus"
nexus:SetAttribute("Centre", CENTRE_POS)
nexus.Parent = workspace

local decor = dossier("Decor", nexus)
local function morceau(nom: string, construire: (Folder) -> ())
	local f = dossier(nom)
	construire(f)
	f.Parent = decor
	task.wait()
end

-- Avenue de a à b (2D relatifs à C), avec une brèche au milieu enjambée par un pont de lumière.
local function avenue(f: Instance, a: Vector2, b: Vector2, largeur: number, breche: number)
	local d = b - a
	local L = d.Magnitude
	local dir = Vector3.new(d.X, 0, d.Y).Unit
	local base = CFrame.lookAt(V(a.X, 0, a.Y), V(a.X, 0, a.Y) + dir)
	local m1 = L / 2 - breche / 2
	local m2 = L / 2 + breche / 2
	for _, seg in { { 0, m1 }, { m2, L } } do
		local l = seg[2] - seg[1]
		local cf = base * CFrame.new(0, 0, -(seg[1] + l / 2))
		part(f, Vector3.new(largeur, 4, l), cf * CFrame.new(0, -2, 0), C.pierre, M.Slate)
		for s = -1, 1, 2 do
			neon(f, Vector3.new(0.4, 0.2, l), cf * CFrame.new(s * (largeur / 2 - 0.6), 0.1, 0), C.neon)
		end
		dessous(f, cf, largeur, l, 14)
	end
	-- bords cassés de la brèche
	for _, z in { m1, m2 } do
		for k = 1, 3 do
			deco(part(f, Vector3.new(dr(2, 4), dr(1, 2.5), dr(1.5, 3)), base * CFrame.new(dr(-largeur / 2, largeur / 2), dr(-1.5, -0.5), -z) * CFrame.Angles(dr(-0.4, 0.4), dr(0, 3), dr(-0.4, 0.4)), C.pierreClaire, M.Slate))
		end
		neon(f, Vector3.new(largeur - 1, 0.15, 0.3), base * CFrame.new(0, 0.05, -z), C.faille)
	end
	-- pont de lumière
	local cfp = base * CFrame.new(0, 0, -L / 2)
	local pont = part(f, Vector3.new(largeur - 2, 0.6, breche + 2), cfp * CFrame.new(0, -0.3, 0), C.cyan, M.Glass)
	pont.Transparency = 0.55
	pont.Name = "PontDeLumiere"
	for i = -2, 2 do
		neon(f, Vector3.new(largeur - 3, 0.1, 0.15), cfp * CFrame.new(0, 0.02, i * (breche + 2) / 5), C.cyan)
	end
	for s = -1, 1, 2 do
		local x = s * (largeur / 2 - 1)
		local p0 = (cfp * CFrame.new(x, 0, breche / 2 + 1)).Position - CENTRE_POS
		local p1 = (cfp * CFrame.new(x, 0, -breche / 2 - 1)).Position - CENTRE_POS
		gardeCorps(f, p0, p1, C.cyan)
		neon(f, Vector3.new(0.4, 0.4, breche + 2), cfp * CFrame.new(x, 0, 0), C.neon)
	end
	-- lampadaires aux deux bouts du pont
	for _, z in { m1 - 2, m2 + 2 } do
		local pos = (base * CFrame.new(largeur / 2 - 1, 0, -z)).Position - CENTRE_POS
		lampadaire(f, pos)
	end
end

-- 1. Place du Cœur ----------------------------------------------------------------
morceau("Place", function(f)
	cylindre(f, 4, 90, P(0, -2, 0), C.pierre, M.Slate).Name = "Sol"
	dessous(f, P(0, 0, 0), 84, 84, 40, true)
	-- joints des dalles en néon bleu (cercles et rayons ; les vraies dalles hexagonales viendront de Blender)
	local joints = dossier("Joints", f)
	for _, rayon in { 14, 24, 34, 44.2 } do
		cercleNeon(joints, P(0, 0.03, 0), rayon, 0.15, math.floor(rayon * 1.2), C.neon)
	end
	for i = 0, 11 do
		local a = (i + 0.5) * math.pi / 6
		local l = 44 - 10
		neon(joints, Vector3.new(0.15, 0.15, l), P(0, 0.03, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -(10 + l / 2)), C.neon)
	end
	-- fissures violettes qui rayonnent depuis le cristal
	for i = 0, 6 do
		local a = i * 2 * math.pi / 7 + dr(-0.2, 0.2)
		fissure(f, Vector3.new(math.sin(a) * 9, 0.06, -math.cos(a) * 9), a, dr(18, 34), 0.7)
	end
	-- socle du cristal : 3 marches, néon sur les arêtes
	for i, d in { 18, 14, 10 } do
		cylindre(f, 1, d, P(0, i - 0.5, 0), C.metal, M.DiamondPlate)
		cercleNeon(f, P(0, i, 0), d / 2 - 0.1, 0.15, 24, i == 3 and C.faille or C.neon)
	end
	local foyer = neon(f, Vector3.new(0.4, 7, 7), P(0, 3.05, 0) * CFrame.Angles(0, 0, math.rad(90)), C.failleIntense)
	foyer.Shape = Enum.PartType.Cylinder
	particules(foyer, {
		Color = ColorSequence.new(C.failleIntense, C.cyan),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.2, 1),
		Lifetime = NumberRange.new(3, 5),
		Rate = 14,
		Speed = NumberRange.new(2, 4),
		SpreadAngle = Vector2.new(15, 15),
		EmissionDirection = Enum.NormalId.Right, -- axe du cylindre = vers le haut
	})
	-- cristal (flotte 6 studs au-dessus du socle) : 3 éclats
	local cristal = modele(f, "Cristal")
	local yC = 3 + 6 + 11
	local c1 = part(cristal, Vector3.new(7, 22, 7), P(0, yC, 0) * CFrame.Angles(0, math.rad(45), 0), C.faille, M.Neon)
	part(cristal, Vector3.new(3.5, 12, 3.5), P(3.2, yC - 3, 1.5) * CFrame.Angles(0, math.rad(20), math.rad(-22)), C.failleIntense, M.Neon)
	part(cristal, Vector3.new(3, 9, 3), P(-3, yC - 5, -2) * CFrame.Angles(math.rad(-15), math.rad(60), math.rad(25)), C.failleIntense, M.Neon)
	for _, p in cristal:GetChildren() do
		deco(p :: BasePart)
	end
	cristal.PrimaryPart = c1
	tag(cristal, "NexusFlotte", { Amplitude = 1.2, Periode = 5 })
	lumiere(c1, C.faille, 40, 2)
	-- 3 anneaux (diamètres 18, 22, 26)
	for i, info in { { 18, C.cyan, 25, "X" }, { 22, C.neon, -18, "Z" }, { 26, C.faille, 12, "Y" } } do
		local anneau = modele(f, "Anneau" .. i)
		local centre = P(0, yC, 0) * CFrame.Angles(math.rad(70 + i * 15), math.rad(i * 50), 0)
		cercleNeon(anneau, centre, info[1] / 2, 0.5, 32, info[2])
		anneau.WorldPivot = centre
		tag(anneau, "NexusTourne", { Vitesse = info[3], Axe = info[4] })
	end
	-- bancs, bornes holographiques et caisses sur le pourtour
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local cf = P(math.sin(a) * 30, 0, -math.cos(a) * 30) * CFrame.Angles(0, -a, 0)
		local banc = modele(f, "Banc")
		part(banc, Vector3.new(7, 0.5, 2), cf * CFrame.new(0, 1.6, 0), C.metal, M.Metal)
		part(banc, Vector3.new(7, 1.6, 0.4), cf * CFrame.new(0, 2.6, 1), C.metal, M.Metal)
		for s = -1, 1, 2 do
			part(banc, Vector3.new(0.5, 1.4, 1.8), cf * CFrame.new(s * 3, 0.7, 0), C.metalUse, M.Metal)
		end
		neon(banc, Vector3.new(7, 0.1, 0.1), cf * CFrame.new(0, 1.86, -1), C.neon)
		-- borne à côté
		local bcf = cf * CFrame.new(6, 0, 0)
		part(f, Vector3.new(1.2, 3.5, 1.2), bcf * CFrame.new(0, 1.75, 0), C.metal, M.Metal)
		neon(f, Vector3.new(1.3, 0.2, 1.3), bcf * CFrame.new(0, 3.5, 0), C.cyan)
		ecranHolo(f, bcf * CFrame.new(0, 5.4, 0) * CFrame.Angles(math.rad(-10), 0, 0), 3, 2)
	end
	for i = 0, 2 do
		local a = math.rad(160 + i * 25)
		local cf = P(math.sin(a) * 40, 0, -math.cos(a) * 40) * CFrame.Angles(0, dr(0, 3), 0)
		caisse(f, cf * CFrame.new(0, 1.5, 0), 3)
		if dchance(0.6) then
			caisse(f, cf * CFrame.new(0.3, 4, 0.2) * CFrame.Angles(0, 0.3, 0), 2.4)
		end
	end
	-- lampadaires autour de la place
	for i = 0, 5 do
		local a = math.rad(30 + i * 60)
		lampadaire(f, Vector3.new(math.sin(a) * 42.5, 0, -math.cos(a) * 42.5))
	end
end)

-- 2. Avenues, ponts, balcon sud ----------------------------------------------------
morceau("Avenues", function(f)
	-- ouest (forge) et est (boutique)
	avenue(f, Vector2.new(-42, 0), Vector2.new(-77, 0), 16, 12)
	avenue(f, Vector2.new(42, 0), Vector2.new(77, 0), 16, 12)
	-- diagonales vers l'entraînement (sud-ouest) et la déchetterie (sud-est)
	local u = Vector2.new(90, 85).Unit
	avenue(f, Vector2.new(-u.X, u.Y) * 40, Vector2.new(-u.X, u.Y) * 89, 16, 12)
	avenue(f, u * 40, u * 89, 16, 12)
	-- nord : dalle puis grand escalier (30 de large) jusqu'à la terrasse (+6)
	part(f, Vector3.new(30, 4, 14), P(0, -2, -45), C.pierre, M.Slate)
	local marches = 12
	for i = 1, marches do
		local z0 = -50 - (i - 1) * 45 / marches
		local l = -95 - z0 + 1
		local h = 4 + i * 0.5
		part(f, Vector3.new(30, h, l), P(0, i * 0.5 - h / 2, z0 - l / 2), C.pierreClaire, M.Slate)
		-- nez de marche lumineux, une marche sur trois
		if i % 3 == 0 then
			neon(f, Vector3.new(28, 0.1, 0.2), P(0, i * 0.5 + 0.02, z0 + 0.1), C.neon)
		end
	end
	dessous(f, P(0, 0, -72), 30, 50, 22)
	for s = -1, 1, 2 do
		neon(f, Vector3.new(0.4, 0.3, 46), P(s * 14.6, 3.2, -72.5) * CFrame.Angles(math.atan(6 / 45), 0, 0), C.neon)
		-- murets de l'escalier
		part(f, Vector3.new(1.2, 2, 46), P(s * 15.4, 3.8, -72.5) * CFrame.Angles(math.atan(6 / 45), 0, 0), C.metal, M.Metal)
	end
	-- balcon sud : avancée en demi-lune sur le vide
	local balcon = cylindre(f, 4, 52, P(0, -2, 48), C.pierre, M.Slate)
	balcon.Name = "Balcon"
	dessous(f, P(0, 0, 52), 46, 46, 26, true)
	local n = 14
	for i = 0, n - 1 do
		local a0 = math.rad(-75 + i * 150 / n)
		local a1 = math.rad(-75 + (i + 1) * 150 / n)
		local p0 = Vector3.new(26 * math.sin(a0), 0, 48 + 26 * math.cos(a0))
		local p1 = Vector3.new(26 * math.sin(a1), 0, 48 + 26 * math.cos(a1))
		gardeCorps(f, p0, p1, C.cyan)
	end
	cercleNeon(f, P(0, 0.04, 48), 24.5, 0.2, 20, C.neon, math.rad(105), math.rad(255))
	-- longue-vue face au vide
	local lv = modele(f, "LongueVue")
	part(lv, Vector3.new(0.8, 3.4, 0.8), P(0, 1.7, 70), C.metal, M.Metal)
	part(lv, Vector3.new(1, 1, 2.6), P(0, 3.8, 70.3) * CFrame.Angles(math.rad(8), 0, 0), C.metalUse, M.Metal)
	neon(lv, Vector3.new(0.7, 0.7, 0.1), P(0, 3.95, 71.65) * CFrame.Angles(math.rad(8), 0, 0), C.cyan)
end)

-- 3. Portes des Failles (terrasse nord) --------------------------------------------
local PORTAILS = {
	{ id = "TempleGele", x = -66, ouvert = false },
	{ id = "VilleEnvahie", x = -22, ouvert = true },
	{ id = "NeoShibuya", x = 22, ouvert = false },
	{ id = "CoeurDeLaFaille", x = 66, ouvert = false },
}
local Z_PORTAIL = -115
local Y_TERRASSE = 6
local Y_ESTRADE = Y_TERRASSE + 1.5
local Y_ANNEAU = Y_ESTRADE + 10.5 -- centre de l'anneau (diamètre 20)

morceau("Portes", function(f)
	-- terrasse (+6) en dalles de métal
	part(f, Vector3.new(184, 10, 46), P(0, Y_TERRASSE - 5, -117), C.metal, M.DiamondPlate).Name = "Terrasse"
	dessous(f, P(0, -4, -117), 180, 44, 30)
	for i = -4, 4 do
		neon(f, Vector3.new(0.12, 0.1, 44), P(i * 20, Y_TERRASSE + 0.03, -117), C.neon).Transparency = 0.4
	end
	-- garde-corps avant (sauf l'escalier) et côtés
	gardeCorps(f, Vector3.new(-92, Y_TERRASSE, -94.5), Vector3.new(-15, Y_TERRASSE, -94.5), C.neon)
	gardeCorps(f, Vector3.new(15, Y_TERRASSE, -94.5), Vector3.new(92, Y_TERRASSE, -94.5), C.neon)
	gardeCorps(f, Vector3.new(-91.5, Y_TERRASSE, -94.5), Vector3.new(-91.5, Y_TERRASSE, -140), C.neon)
	gardeCorps(f, Vector3.new(91.5, Y_TERRASSE, -94.5), Vector3.new(91.5, Y_TERRASSE, -140), C.neon)
	-- mur du fond en ruine, percé d'arches (piliers de hauteurs cassées, linteaux, néon dans les arches)
	for i = -4, 4 do
		local x = i * 20
		local h = 26 + ((i * 7) % 5) * 3
		part(f, Vector3.new(6, h, 4), P(x, Y_TERRASSE + h / 2, -139), C.pierre, M.Slate)
		deco(part(f, Vector3.new(4, 3, 3), P(x + dr(-1, 1), Y_TERRASSE + h + 1, -139) * CFrame.Angles(dr(-0.4, 0.4), 0, dr(-0.5, 0.5)), C.pierreClaire, M.Slate))
		neon(f, Vector3.new(0.3, h - 4, 0.3), P(x + 3.1, Y_TERRASSE + h / 2, -137), C.neon)
	end
	for i = -4, 3 do
		local x = i * 20 + 10
		if i ~= -2 then -- un linteau tombé
			part(f, Vector3.new(14, 4, 4), P(x, Y_TERRASSE + 24, -139), C.pierre, M.Slate)
		else
			deco(part(f, Vector3.new(14, 4, 4), P(x, Y_TERRASSE + 2.5, -134) * CFrame.Angles(0.1, 0.25, 0.32), C.pierre, M.Slate), true)
		end
	end
	for _, info in PORTAILS do
		local p = modele(f, info.id)
		local allume = info.ouvert and C.neon or C.eteint
		-- estrade octogonale (22 de diamètre, 1,5 de haut)
		local cfE = P(info.x, Y_TERRASSE + 0.75, Z_PORTAIL - 3)
		for k = 0, 3 do
			part(p, Vector3.new(22 * math.tan(math.pi / 8) + 0.1, 1.5, 22), cfE * CFrame.Angles(0, k * math.pi / 4, 0), C.metal, M.DiamondPlate)
		end
		cercleNeon(p, cfE * CFrame.new(0, 0.77, 0) * CFrame.Angles(0, math.pi / 8, 0), 10.6, 0.2, 8, allume)
		-- pieds de l'anneau
		for s = -1, 1, 2 do
			part(p, Vector3.new(3, 4, 4), P(info.x + s * 8.5, Y_ESTRADE + 2, Z_PORTAIL) * CFrame.Angles(0, 0, s * 0.35), C.metal, M.Metal)
		end
		-- anneau de 24 segments
		local cfA = P(info.x, Y_ANNEAU, Z_PORTAIL) * CFrame.Angles(math.rad(90), 0, 0) -- plan XZ du cf = plan vertical XY
		for k = 0, 23 do
			local a = k * 2 * math.pi / 24
			part(p, Vector3.new(2.9, 2, 2.4), cfA * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -9), k % 2 == 0 and C.metal or C.metalUse, M.Metal)
			if k % 6 == 0 then
				part(p, Vector3.new(1.4, 2.6, 3.6), cfA * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -10.6), C.metal, M.Metal)
			end
		end
		cercleNeon(p, cfA * CFrame.new(0, 1.25, 0), 10, 0.35, 24, allume)
		cercleNeon(p, cfA * CFrame.new(0, -1.25, 0), 10, 0.35, 24, allume)
		-- anneau intérieur qui tourne en sens inverse
		local interieur = modele(p, "AnneauInterieur")
		cercleNeon(interieur, cfA, 8, 0.6, 24, info.ouvert and C.faille or C.eteint)
		for k = 0, 5 do
			neon(interieur, Vector3.new(0.5, 0.7, 1.6), cfA * CFrame.Angles(0, k * math.pi / 3, 0) * CFrame.new(0, 0, -7.4), info.ouvert and C.cyan or C.eteint)
		end
		interieur.WorldPivot = P(info.x, Y_ANNEAU, Z_PORTAIL)
		tag(interieur, "NexusTourne", { Vitesse = info.ouvert and -40 or -6, Axe = "Z" })
		-- surface
		local surface = cylindre(p, 0.4, 15.5, cfA, info.ouvert and C.faille or C.vide, info.ouvert and M.Neon or M.Glass)
		deco(surface)
		surface.Name = "Surface"
		if info.ouvert then
			surface.Transparency = 0.15
			lumiere(surface, C.faille, 30, 2.5)
			tag(surface, "NexusPulse", { Periode = 2.5, Min = 0.6 })
			-- tourbillon : particules aspirées vers le centre du disque
			local tourbillon = part(p, Vector3.new(15, 15, 0.2), P(info.x, Y_ANNEAU, Z_PORTAIL + 0.4), C.faille, M.SmoothPlastic)
			tourbillon.Transparency = 1
			deco(tourbillon)
			tourbillon.Name = "Tourbillon"
			particules(tourbillon, {
				Shape = Enum.ParticleEmitterShape.Disc,
				ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
				ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
				EmissionDirection = Enum.NormalId.Back,
				Color = ColorSequence.new(C.cyan, C.failleIntense),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.05) }),
				Transparency = NumberSequence.new(0.1, 0.9),
				Lifetime = NumberRange.new(0.8, 1.2),
				Rate = 60,
				Speed = NumberRange.new(5, 8),
				RotSpeed = NumberRange.new(-200, 200),
			})
			-- aperçu de la ville en feu : cendres orangées qui s'échappent vers la terrasse
			particules(tourbillon, {
				EmissionDirection = Enum.NormalId.Back,
				Color = ColorSequence.new(C.orange, hex("FF4A2A")),
				LightEmission = 0.6,
				Size = NumberSequence.new(0.25, 0.1),
				Transparency = NumberSequence.new(0.2, 1),
				Lifetime = NumberRange.new(2, 3.5),
				Rate = 10,
				Speed = NumberRange.new(2, 5),
				SpreadAngle = Vector2.new(30, 30),
				Acceleration = Vector3.new(0, 1.5, 0),
			})
			-- lueur orangée au cœur du tourbillon
			local coeur = neon(p, Vector3.new(0.3, 5, 5), P(info.x, Y_ANNEAU, Z_PORTAIL + 0.25) * CFrame.Angles(0, math.rad(90), 0), C.orange)
			coeur.Shape = Enum.PartType.Cylinder
			coeur.Transparency = 0.5
			tag(coeur, "NexusPulse", { Periode = 1.3, Min = 0.5 })
		else
			-- 3 barres d'énergie et sceau hexagonal ; fissures figées sur la surface noire
			for b = -1, 1 do
				neon(p, Vector3.new(17, 0.5, 0.5), P(info.x, Y_ANNEAU + b * 4, Z_PORTAIL + 0.6), C.faille)
			end
			for k = 1, 4 do
				local a = dr(0, 2 * math.pi)
				local l = dr(3, 6)
				neon(p, Vector3.new(0.2, l, 0.1), P(info.x + math.cos(a) * (2 + l / 2), Y_ANNEAU + math.sin(a) * (2 + l / 2), Z_PORTAIL + 0.25) * CFrame.Angles(0, 0, a - math.pi / 2), C.faille).Transparency = 0.3
			end
			local sceau = modele(p, "Sceau")
			cercleNeon(sceau, P(info.x, Y_ANNEAU, Z_PORTAIL + 0.9) * CFrame.Angles(math.rad(90), 0, 0), 3.5, 0.3, 6, C.failleIntense)
			cercleNeon(sceau, P(info.x, Y_ANNEAU, Z_PORTAIL + 0.9) * CFrame.Angles(math.rad(90), math.rad(30), 0), 2.2, 0.2, 6, C.failleIntense)
			sceau.WorldPivot = P(info.x, Y_ANNEAU, Z_PORTAIL + 0.9)
			tag(sceau, "NexusTourne", { Vitesse = 10, Axe = "Z" })
		end
		-- cercle du groupe au sol, devant l'anneau, et chevrons vers le portail
		cercleNeon(p, P(info.x, Y_TERRASSE + 0.12, -103), 8, 0.25, 32, info.ouvert and C.cyan or C.eteint)
		for k = 0, 2 do
			local z = -97 - k * 4
			for s = -1, 1, 2 do
				neon(p, Vector3.new(0.3, 0.1, 3), P(info.x + s * 1, Y_TERRASSE + 0.12, z) * CFrame.Angles(0, s * math.rad(45), 0), info.ouvert and C.cyan or C.eteint)
			end
		end
		-- poussière d'énergie autour du portail
		if info.ouvert then
			local poussiere = part(p, Vector3.new(22, 1, 8), P(info.x, Y_ESTRADE + 0.5, Z_PORTAIL), C.cyan, M.SmoothPlastic)
			poussiere.Transparency = 1
			deco(poussiere)
			particules(poussiere, {
				Color = ColorSequence.new(C.cyan),
				Size = NumberSequence.new(0.2, 0),
				Transparency = NumberSequence.new(0.3, 1),
				Lifetime = NumberRange.new(3, 5),
				Rate = 8,
				Speed = NumberRange.new(1, 2),
				EmissionDirection = Enum.NormalId.Top,
			})
		end
	end
	-- lampadaires sur la terrasse, entre les portails
	for _, x in { -88, -44, 0, 44, 88 } do
		lampadaire(f, Vector3.new(x, Y_TERRASSE, -98), 8)
	end
	enseigne(f, "PORTES DES FAILLES", Vector3.new(0, 44, -132), Vector3.new(0, 44, 0), 64, 8)
end)

-- 4. Forge (ouest) ------------------------------------------------------------------
morceau("Forge", function(f)
	part(f, Vector3.new(60, 4, 60), P(-104, -2, 0), C.pierre, M.Slate).Name = "Sol"
	dessous(f, P(-104, 0, 0), 58, 58, 34)
	-- halle 44 × 36, ouverte à l'est : piliers, poutres, toit à moitié effondré
	local hx, hz = -108, 0
	part(f, Vector3.new(2, 18, 36), P(hx - 22, 9, hz), C.metal, M.Metal)
	part(f, Vector3.new(44, 18, 2), P(hx, 9, hz - 18), C.metal, M.Metal)
	part(f, Vector3.new(30, 18, 2), P(hx - 7, 9, hz + 18), C.metal, M.Metal)
	-- mur sud cassé
	part(f, Vector3.new(14, 7, 2), P(hx + 15, 3.5, hz + 18), C.metal, M.Metal)
	for _, z in { -18, -6, 6, 18 } do
		part(f, Vector3.new(2.4, 20, 2.4), P(hx + 22, 10, hz + z), C.metalUse, M.Metal)
		neon(f, Vector3.new(0.2, 18, 0.2), P(hx + 23.3, 10, hz + z), C.neon)
	end
	for i = 0, 5 do
		local x = hx - 20 + i * 8
		deco(part(f, Vector3.new(1.2, 1.6, 38), P(x, 19.5, hz), C.metal, M.Metal), true)
	end
	part(f, Vector3.new(26, 1, 38), P(hx - 9, 20.8, hz), C.metal, M.CorrodedMetal)
	-- plaques tombées (la moitié est du toit)
	deco(part(f, Vector3.new(12, 0.8, 14), P(hx + 12, 3, hz - 10) * CFrame.Angles(0.15, 0.3, 0.5), C.metal, M.CorrodedMetal), true)
	deco(part(f, Vector3.new(10, 0.8, 9), P(hx + 16, 1.2, hz + 11) * CFrame.Angles(-0.1, -0.2, 0.2), C.metal, M.CorrodedMetal), true)
	-- foyer d'énergie dans sa cage
	local foyer = cylindre(f, 10, 6, P(hx - 4, 5, hz), C.cyan, M.Neon)
	deco(foyer).Name = "Foyer"
	lumiere(foyer, C.cyan, 35, 3)
	tag(foyer, "NexusPulse", { Periode = 1.6, Min = 0.5 })
	for k = 0, 7 do
		local a = k * math.pi / 4
		part(f, Vector3.new(0.5, 12, 0.5), P(hx - 4 + math.cos(a) * 4, 6, hz + math.sin(a) * 4), C.metal, M.Metal)
	end
	for _, y in { 0.5, 6, 11.5 } do
		couronne(f, P(hx - 4, y, hz), 3.6, 4.4, 0.5, 1, 12, C.metalUse, M.Metal)
	end
	local etincelles = part(f, Vector3.new(2, 1, 2), P(hx - 4, 11, hz), C.cyan, M.SmoothPlastic)
	etincelles.Transparency = 1
	deco(etincelles)
	particules(etincelles, {
		Color = ColorSequence.new(C.holo, C.neon),
		Size = NumberSequence.new(0.3, 0),
		Lifetime = NumberRange.new(0.6, 1.2),
		Rate = 30,
		Speed = NumberRange.new(8, 14),
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = Vector3.new(0, -25, 0),
		EmissionDirection = Enum.NormalId.Top,
	})
	-- enclume, lame bleue posée dessus
	part(f, Vector3.new(3, 3, 5), P(hx + 6, 1.5, hz), C.metal, M.Metal)
	part(f, Vector3.new(4, 1.5, 7), P(hx + 6, 3.75, hz), C.metalUse, M.Metal)
	part(f, Vector3.new(3, 1.2, 2), P(hx + 6, 3.6, hz + 4.2), C.metalUse, M.Metal) -- bigorne
	local lame = neon(f, Vector3.new(0.6, 0.15, 6), P(hx + 6, 4.6, hz) * CFrame.Angles(0, 0.2, 0), C.cyan)
	tag(lame, "NexusPulse", { Periode = 2.2, Min = 0.5 })
	-- 2 bras mécaniques au plafond, qui se balancent au-dessus de l'enclume
	for s = -1, 1, 2 do
		local bras = modele(f, "BrasMecanique")
		local pivot = P(hx + 6, 19, hz + s * 7)
		part(bras, Vector3.new(2.4, 1.2, 2.4), pivot, C.metalUse, M.Metal)
		part(bras, Vector3.new(1, 8, 1), pivot * CFrame.new(0, -4.5, 0), C.metal, M.Metal)
		part(bras, Vector3.new(1.6, 1.6, 1.6), pivot * CFrame.new(0, -9, 0), C.metalUse, M.Metal)
		part(bras, Vector3.new(0.8, 5, 0.8), pivot * CFrame.new(0, -9, -s * 2.2) * CFrame.Angles(s * 0.9, 0, 0), C.metal, M.Metal)
		for k = -1, 1, 2 do
			part(bras, Vector3.new(0.3, 2, 0.6), pivot * CFrame.new(k * 0.5, -12.3, -s * 4) * CFrame.Angles(0, 0, k * 0.3), C.metal, M.Metal)
		end
		neon(bras, Vector3.new(0.3, 0.3, 0.3), pivot * CFrame.new(0, -9, 0.85), C.cyan)
		for _, p in bras:GetChildren() do
			deco(p :: BasePart, true)
		end
		bras.WorldPivot = pivot
		tag(bras, "NexusBalance", { Angle = 22, Periode = 7, Axe = "X", Phase = s > 0 and 0.5 or 0 })
	end
	-- râteliers d'armes (mur nord) : épées, lances, katanas
	for k = 0, 2 do
		local x = hx - 16 + k * 10
		part(f, Vector3.new(8, 0.6, 1), P(x, 2, hz - 16.4), C.metal, M.Metal)
		part(f, Vector3.new(8, 0.6, 1), P(x, 7, hz - 16.4), C.metal, M.Metal)
		for w = 0, 3 do
			local wx = x - 3 + w * 2
			local long = k == 1 and 8 or 5
			part(f, Vector3.new(0.3, long, 0.15), P(wx, 1.5 + long / 2, hz - 16.1), C.metalUse, M.Metal)
			neon(f, Vector3.new(0.08, long - 1, 0.17), P(wx + 0.12, 1.8 + long / 2, hz - 16.1), C.neon)
			part(f, Vector3.new(1, 0.3, 0.3), P(wx, 2.3, hz - 16), C.metal, M.Metal)
		end
	end
	-- cuves de refroidissement (liquide bleu)
	for k, z in { -10, 10 } do
		cylindre(f, 4, 5, P(hx - 16, 2, hz + z), C.metal, M.Metal)
		local liquide = neon(f, Vector3.new(0.2, 4.4, 4.4), P(hx - 16, 4.05, hz + z) * CFrame.Angles(0, 0, math.rad(90)), C.neon)
		liquide.Shape = Enum.PartType.Cylinder
		tag(liquide, "NexusPulse", { Periode = 3, Min = 0.6, Phase = k * 0.4 })
	end
	-- cheminée qui crache des étincelles bleues
	cylindre(f, 30, 4, P(hx - 18, 15, hz + 14), C.metal, M.CorrodedMetal)
	local bouche = neon(f, Vector3.new(0.4, 4.2, 4.2), P(hx - 18, 30.1, hz + 14) * CFrame.Angles(0, 0, math.rad(90)), C.cyan)
	bouche.Shape = Enum.PartType.Cylinder
	particules(bouche, {
		Color = ColorSequence.new(C.cyan, C.neon),
		Size = NumberSequence.new(0.35, 0),
		Lifetime = NumberRange.new(1.5, 2.5),
		Rate = 12,
		Speed = NumberRange.new(5, 9),
		SpreadAngle = Vector2.new(20, 20),
		Acceleration = Vector3.new(1, -3, 0),
		EmissionDirection = Enum.NormalId.Right,
	})
	-- écran au-dessus de l'établi (le Comptoir est dans Nexus.Jeu.Stations.Forge)
	ecranHolo(f, CFrame.lookAt(V(-80, 6, 0), V(0, 6, 0)), 6, 3, "FORGE\n▮▯ ⟡ ▯▮")
	enseigne(f, "FORGE", Vector3.new(-85, 24, 0), Vector3.new(0, 24, 0), 22, 5)
end)

-- 5. Boutique (est) ------------------------------------------------------------------
morceau("Boutique", function(f)
	part(f, Vector3.new(60, 4, 60), P(104, -2, 0), C.pierre, M.Slate).Name = "Sol"
	dessous(f, P(104, 0, 0), 58, 58, 34)
	-- 3 conteneurs (2 étages), découpés côté place
	for _, info in { { 112, 5, -8, 26, C.metal }, { 112, 5, 16, 26, C.metalUse }, { 112, 15, 2, 30, C.metal } } do
		local cf = P(info[1], info[2], info[3])
		part(f, Vector3.new(10, 10, info[4]), cf, info[5], M.CorrodedMetal)
		for k = -2, 2 do
			deco(part(f, Vector3.new(10.2, 9.4, 0.3), cf * CFrame.new(0, 0, k * info[4] / 5), C.metal, M.Metal))
		end
		neon(f, Vector3.new(0.2, 0.2, info[4]), cf * CFrame.new(-5.1, 4.9, 0), C.neon)
	end
	-- auvent en tôle avec bande néon, câbles qui pendent
	part(f, Vector3.new(14, 0.5, 30), P(100, 11, 2) * CFrame.Angles(0, 0, math.rad(-8)), C.metalUse, M.CorrodedMetal)
	neon(f, Vector3.new(0.3, 0.5, 30), P(93, 10.1, 2), C.neon)
	for _, z in { -12, 16 } do
		part(f, Vector3.new(0.8, 10, 0.8), P(94, 5, z), C.metal, M.Metal)
	end
	for k = 0, 4 do
		deco(part(f, Vector3.new(0.15, dr(2, 5), 0.15), P(95 + dr(0, 3), 8.5, -10 + k * 6) * CFrame.Angles(dr(-0.2, 0.2), 0, dr(-0.2, 0.2)), C.vide, M.SmoothPlastic))
	end
	-- vitrines : objets qui tournent sur des socles lumineux
	local objets = { "fiole", "cristal", "caisse", "fiole" }
	for k, z in { -22, -15, 19, 26 } do
		local cf = P(97, 0, z)
		cylindre(f, 3, 3, cf * CFrame.new(0, 1.5, 0), C.metal, M.Metal)
		cercleNeon(f, cf * CFrame.new(0, 3.02, 0), 1.4, 0.15, 12, C.cyan)
		local objet = modele(f, "Vitrine")
		local o = cf * CFrame.new(0, 5, 0)
		local kind = objets[k]
		if kind == "fiole" then
			local corps = cylindre(objet, 1.6, 1.2, o, C.holo, M.Glass)
			corps.Transparency = 0.3
			neon(objet, Vector3.new(0.9, 0.9, 0.9), o * CFrame.new(0, -0.2, 0), C.failleIntense).Shape = Enum.PartType.Ball
			cylindre(objet, 0.6, 0.5, o * CFrame.new(0, 1.1, 0), C.metal, M.Metal)
		elseif kind == "cristal" then
			neon(objet, Vector3.new(0.9, 2, 0.9), o * CFrame.Angles(0, 0, math.rad(45)) * CFrame.Angles(math.rad(45), 0, 0), C.faille)
		else
			part(objet, Vector3.new(1.4, 1.4, 1.4), o * CFrame.Angles(0.3, 0.3, 0), C.metal, M.DiamondPlate)
			neon(objet, Vector3.new(1.45, 0.15, 1.45), o * CFrame.Angles(0.3, 0.3, 0), C.cyan)
		end
		for _, p in objet:GetDescendants() do
			if p:IsA("BasePart") then
				deco(p)
			end
		end
		objet.WorldPivot = o
		tag(objet, "NexusTourne", { Vitesse = 45 })
		tag(objet, "NexusFlotte", { Amplitude = 0.4, Periode = 3 })
		local halo = neon(f, Vector3.new(0.1, 2.6, 2.6), cf * CFrame.new(0, 3.1, 0) * CFrame.Angles(0, 0, math.rad(90)), C.cyan)
		halo.Shape = Enum.PartType.Cylinder
		halo.Transparency = 0.6
	end
	-- écrans publicitaires qui grésillent sur la façade
	ecranHolo(f, CFrame.lookAt(V(106.8, 15, -6), V(0, 15, -6)), 8, 5, "◇ OFFRE ◇\n▮▯▮▯▮")
	ecranHolo(f, CFrame.lookAt(V(106.8, 16, 10), V(0, 16, 10)), 6, 7, "⟡\n▯▮▯\n⟡")
	ecranHolo(f, CFrame.lookAt(V(106.8, 5, 23), V(0, 5, 23)), 4, 3)
	-- caisse holographique sur le comptoir (le Comptoir est dans Nexus.Jeu.Stations.Boutique)
	ecranHolo(f, CFrame.lookAt(V(96, 4.6, 2), V(0, 4.6, 2)) * CFrame.Angles(math.rad(-15), 0, 0), 3, 1.8, "0000 ¤")
	enseigne(f, "BOUTIQUE", Vector3.new(93, 15, 2), Vector3.new(0, 15, 2), 22, 4.5)
	caisse(f, P(90, 1.5, -24) * CFrame.Angles(0, 0.4, 0), 3)
	caisse(f, P(89, 1.2, -20) * CFrame.Angles(0, -0.2, 0), 2.4)
end)

-- 6. Déchetterie (sud-est) ------------------------------------------------------------
morceau("Dechetterie", function(f)
	part(f, Vector3.new(64, 4, 54), P(90, -2, 85), C.pierre, M.Slate).Name = "Sol"
	dessous(f, P(90, 0, 85), 62, 52, 32)
	-- tôles au sud et à l'est, grillage au nord et à l'ouest (entrée au coin nord-ouest)
	for k = 0, 9 do
		local x = 60 + k * 6.2
		deco(part(f, Vector3.new(6.4, dr(5, 7), 0.3), P(x, 3, 111.5) * CFrame.Angles(dr(-0.06, 0.06), 0, dr(-0.04, 0.04)), k % 2 == 0 and C.metal or C.rouille, M.CorrodedMetal), true).CanCollide = true
	end
	for k = 0, 7 do
		local z = 60 + k * 6.6
		deco(part(f, Vector3.new(0.3, dr(5, 7), 6.8), P(121.5, 3, z) * CFrame.Angles(0, 0, dr(-0.05, 0.05)), k % 2 == 0 and C.metalUse or C.rouille, M.CorrodedMetal), true).CanCollide = true
	end
	for _, seg in { { Vector3.new(74, 0, 58.5), Vector3.new(121, 0, 58.5) }, { Vector3.new(58.5, 0, 72), Vector3.new(58.5, 0, 111) } } do
		local a, b = seg[1], seg[2]
		local L = (b - a).Magnitude
		local cf = CFrame.lookAt(V(a.X, 0, a.Z), V(b.X, 0, b.Z)) * CFrame.new(0, 0, -L / 2)
		local grille = part(f, Vector3.new(0.2, 5, L), cf * CFrame.new(0, 2.5, 0), C.metalUse, M.DiamondPlate)
		grille.Transparency = 0.55
		for i = 0, math.floor(L / 6) do
			part(f, Vector3.new(0.5, 5.5, 0.5), cf * CFrame.new(0, 2.75, -L / 2 + i * 6), C.metal, M.Metal)
		end
	end
	-- tas de ferraille (plaques, tuyaux, carcasses) avec quelques néons cassés qui clignotent
	for _, centre in { Vector3.new(100, 0, 74), Vector3.new(84, 0, 98), Vector3.new(112, 0, 80) } do
		for k = 1, 14 do
			local h = dr(0, 4) * (1 - k / 16)
			local cf = P(centre.X + dr(-5, 5), h + 0.6, centre.Z + dr(-5, 5)) * CFrame.Angles(dr(-1, 1), dr(0, 3), dr(-1, 1))
			if dchance(0.3) then
				deco(cylindre(f, dr(3, 6), dr(0.6, 1.2), cf, C.metalUse, M.CorrodedMetal), true)
			else
				deco(part(f, Vector3.new(dr(1.5, 4), dr(0.3, 1.5), dr(1.5, 4)), cf, dchance(0.5) and C.metal or C.rouille, M.CorrodedMetal), true)
			end
		end
		part(f, Vector3.new(7, 2.5, 7), P(centre.X, 1.2, centre.Z), C.metal, M.CorrodedMetal) -- base du tas (collision)
		for _ = 1, 2 do
			local casse = neon(f, Vector3.new(dr(0.3, 0.6), 0.2, dr(1.5, 3)), P(centre.X + dr(-3, 3), dr(1.5, 3), centre.Z + dr(-3, 3)) * CFrame.Angles(dr(-1, 1), dr(0, 3), dr(-1, 1)), dchance(0.5) and C.neon or C.faille)
			tag(casse, "NexusGresille", { Frequence = 1.5 })
		end
	end
	-- broyeur : trémie, 2 rouleaux dentés, lumière violette dans la fente
	part(f, Vector3.new(12, 6, 10), P(108, 3, 100), C.metal, M.Metal).Name = "Broyeur"
	for s = -1, 1, 2 do
		part(f, Vector3.new(12, 5, 1), P(108, 8.5, 100 + s * 5.5) * CFrame.Angles(s * -0.5, 0, 0), C.metalUse, M.CorrodedMetal)
	end
	part(f, Vector3.new(1, 5, 10), P(102, 8.5, 100) * CFrame.Angles(0, 0, -0.5), C.metalUse, M.CorrodedMetal)
	part(f, Vector3.new(1, 5, 10), P(114, 8.5, 100) * CFrame.Angles(0, 0, 0.5), C.metalUse, M.CorrodedMetal)
	for s = -1, 1, 2 do
		local rouleau = modele(f, "Rouleau")
		local cf = P(108, 6.6, 100 + s * 1.4)
		local axeR = cylindre(rouleau, 10, 2.4, cf * CFrame.Angles(0, 0, math.rad(90)), C.metalUse, M.Metal)
		axeR.Name = "Axe"
		for k = 0, 7 do
			part(rouleau, Vector3.new(10, 0.5, 0.5), cf * CFrame.Angles(k * math.pi / 4, 0, 0) * CFrame.new(0, 1.3, 0), C.metal, M.Metal)
		end
		for _, p in rouleau:GetChildren() do
			deco(p :: BasePart)
		end
		rouleau.WorldPivot = cf
		tag(rouleau, "NexusTourne", { Vitesse = s * 90, Axe = "X" })
	end
	local fente = neon(f, Vector3.new(10, 0.3, 0.6), P(108, 6.2, 100), C.faille)
	lumiere(fente, C.faille, 18, 2)
	tag(fente, "NexusPulse", { Periode = 1, Min = 0.5 })
	-- tapis roulant qui mène les débris au broyeur
	part(f, Vector3.new(18, 1, 4), P(93, 3.5, 100), C.metal, M.Metal)
	for _, x in { 86, 93, 100 } do
		part(f, Vector3.new(0.8, 3, 3.6), P(x, 1.5, 100), C.metal, M.Metal)
	end
	neon(f, Vector3.new(18, 0.15, 0.2), P(93, 4.05, 98.1), C.neon)
	neon(f, Vector3.new(18, 0.15, 0.2), P(93, 4.05, 101.9), C.neon)
	for k = 0, 3 do
		local objet = part(f, Vector3.new(dr(1.4, 2.4), dr(1, 2), dr(1.4, 2.4)), CFrame.lookAt(V(85, 5, 100), V(100, 5, 100)), dchance(0.5) and C.metalUse or C.rouille, M.CorrodedMetal)
		deco(objet)
		tag(objet, "NexusTapis", { Vitesse = 3, Longueur = 15, Phase = k / 4 })
	end
	-- grue magnétique : pivot, bras, aimant qui balaie les tas
	part(f, Vector3.new(3, 18, 3), P(116, 9, 70), C.metal, M.Metal)
	local grue = modele(f, "Grue")
	local pivot = P(116, 18.5, 70)
	part(grue, Vector3.new(4, 1.5, 4), pivot, C.metalUse, M.Metal)
	part(grue, Vector3.new(1.6, 1.6, 22), pivot * CFrame.Angles(0, math.rad(-45), 0) * CFrame.new(0, 0.5, -10), C.metal, M.Metal)
	local bout = pivot * CFrame.Angles(0, math.rad(-45), 0) * CFrame.new(0, 0, -20)
	part(grue, Vector3.new(0.2, 9, 0.2), bout * CFrame.new(0, -4.5, 0), C.vide, M.SmoothPlastic)
	cylindre(grue, 1.2, 4, bout * CFrame.new(0, -9.6, 0), C.metalUse, M.Metal)
	neon(grue, Vector3.new(3, 0.2, 3), bout * CFrame.new(0, -10.3, 0), C.neon)
	for _, p in grue:GetChildren() do
		deco(p :: BasePart, true)
	end
	grue.WorldPivot = pivot
	tag(grue, "NexusBalance", { Angle = 40, Periode = 12, Axe = "Y" })
	-- cabine de la balance, derrière le comptoir (Nexus.Jeu.Stations.Dechetterie.Comptoir)
	local face = CFrame.lookAt(V(66, 0, 64), V(0, 0, 0))
	part(f, Vector3.new(12, 0.6, 8), face * CFrame.new(0, 9.5, 3), C.metalUse, M.CorrodedMetal)
	for s = -1, 1, 2 do
		part(f, Vector3.new(0.8, 9, 0.8), face * CFrame.new(s * 5.5, 4.5, 6.5), C.metal, M.Metal)
	end
	part(f, Vector3.new(12, 9, 0.6), face * CFrame.new(0, 4.5, 7), C.metal, M.Metal)
	local plateau = modele(f, "Balance")
	neon(plateau, Vector3.new(0.2, 3, 3), face * CFrame.new(-2.5, 6, 0) * CFrame.Angles(0, 0, math.rad(90)), C.cyan).Shape = Enum.PartType.Cylinder
	ecranHolo(plateau, face * CFrame.new(-2.5, 7.4, 0) * CFrame.Angles(0, math.pi, 0), 2.4, 1, "0.0 kg")
	tag(plateau, "NexusFlotte", { Amplitude = 0.25, Periode = 2.5 })
	ecranHolo(f, face * CFrame.new(2.5, 6.5, 6.6) * CFrame.Angles(0, math.pi, 0), 5, 3, "RECYCLAGE\n▯▮▯")
	enseigne(f, "DÉCHETTERIE", Vector3.new(70, 13, 66), Vector3.new(0, 13, 0), 22, 4)
end)

-- 7. Zone d'entraînement (sud-ouest) ---------------------------------------------------
local ENT = Vector3.new(-90, 0, 85)
morceau("Entrainement", function(f)
	local cf = P(ENT.X, 0, ENT.Z)
	cylindre(f, 2, 56, cf * CFrame.new(0, -3, 0), C.vide, M.Slate).Name = "Arene"
	dessous(f, cf, 74, 74, 32, true)
	-- 3 marches tout autour (de −2 à 0), puis le bord jusqu'au rayon 38
	couronne(f, cf, 28, 29.5, -1.33, 2, 40, C.pierreClaire, M.Slate)
	couronne(f, cf, 29.5, 31, -0.67, 3, 40, C.pierreClaire, M.Slate)
	couronne(f, cf, 31, 38, 0, 4, 40, C.pierre, M.Slate)
	cercleNeon(f, cf * CFrame.new(0, -1.95, 0), 27.8, 0.2, 40, C.cyan)
	-- grille holographique (lignes cyan qui pulsent doucement)
	local grille = modele(f, "Grille")
	for i = -3, 3 do
		local l = 54 * math.cos(math.asin(math.abs(i) * 8 / 28))
		neon(grille, Vector3.new(0.15, 0.1, l), cf * CFrame.new(i * 8, -1.95, 0), C.cyan)
		neon(grille, Vector3.new(l, 0.1, 0.15), cf * CFrame.new(0, -1.95, i * 8), C.cyan)
	end
	tag(grille, "NexusPulse", { Periode = 3, Min = 0.3 })
	-- barrière holographique basse, avec 4 ouvertures
	for q = 0, 3 do
		local a0 = q * math.pi / 2 + math.rad(55)
		local a1 = a0 + math.rad(70)
		local n = 8
		for i = 0, n - 1 do
			local a = a0 + (i + 0.5) * (a1 - a0) / n
			local l = 2 * 36.5 * math.tan((a1 - a0) / n / 2) + 0.05
			local p = part(f, Vector3.new(l, 2.4, 0.2), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.2, -36.5), C.cyan, M.ForceField)
			p.Transparency = 0.5
			deco(p).CanCollide = true
		end
		cercleNeon(f, cf * CFrame.new(0, 2.4, 0), 36.5, 0.15, 8, C.cyan, a0, a1)
	end
	-- tableau holographique au bord (le lot L y montre le DPS)
	ecranHolo(f, CFrame.lookAt(V(ENT.X, 7, ENT.Z - 36), V(ENT.X, 7, ENT.Z)), 12, 5, "DPS\n—")
	part(f, Vector3.new(0.8, 5, 0.8), P(ENT.X - 5, 2.5, ENT.Z - 36.3), C.metal, M.Metal)
	part(f, Vector3.new(0.8, 5, 0.8), P(ENT.X + 5, 2.5, ENT.Z - 36.3), C.metal, M.Metal)
	-- socles des mannequins (les emplacements sont dans Nexus.Jeu.Entrainement.Mannequins)
	for i = 1, 4 do
		cylindre(f, 0.3, 3, cf * CFrame.new(-12 + (i - 1) * 8, -1.85, -16), C.metal, M.Metal)
	end
	cercleNeon(f, cf * CFrame.new(0, -1.9, 0), 3, 0.2, 16, C.faille)
	-- lampadaires
	for _, a in { 20, 160, 200, 340 } do
		local r2 = math.rad(a)
		lampadaire(f, Vector3.new(ENT.X + math.sin(r2) * 34, 0, ENT.Z - math.cos(r2) * 34))
	end
	enseigne(f, "ENTRAÎNEMENT", Vector3.new(ENT.X + 24, 12, ENT.Z - 30), Vector3.new(0, 12, 0), 24, 4)
end)

-- 8. Ruines et vide (pourtour) ---------------------------------------------------------
morceau("Ruines", function(f)
	local nTours = 11
	for i = 1, nTours do
		local a = (i / nTours) * 2 * math.pi + r(-0.15, 0.15)
		local d = r(165, 215)
		local x, z = math.sin(a) * d, -math.cos(a) * d
		local w, h = r(14, 22), r(40, 90)
		local tour = modele(f, "Tour" .. i)
		local prof = w * r(0.8, 1.2)
		local cfT = P(x, (h - 60) / 2, z) * CFrame.Angles(0, r(0, 3), 0)
		part(tour, Vector3.new(w, h + 60, prof), cfT, C.pierre, M.Concrete)
		-- bandes de fenêtres, quelques-unes éclairées en bleu
		-- (le bas de la tour est en y = −60, le sol des zones en y = 0 : une bande tous les 6 studs au-dessus)
		for e = 0, math.floor((h - 4) / 6) do
			local y = -(h + 60) / 2 + 60 + e * 6 + 2 -- dans le repère de la tour
			for s = -1, 1, 2 do
				deco(part(tour, Vector3.new(w - 2, 1.6, 0.3), cfT * CFrame.new(0, y, s * (prof / 2 + 0.1)), C.vide, M.SmoothPlastic))
				if dchance(0.18) then
					neon(tour, Vector3.new(dr(2, 5), 1.4, 0.35), cfT * CFrame.new(dr(-w / 3, w / 3), y, s * (prof / 2 + 0.12)), C.neon)
				end
			end
		end
		-- armatures qui dépassent de la cassure
		for _ = 1, 4 do
			deco(part(tour, Vector3.new(0.3, dr(3, 7), 0.3), cfT * CFrame.new(dr(-w / 2, w / 2), (h + 60) / 2 + 1.5, dr(-prof / 2, prof / 2)) * CFrame.Angles(dr(-0.4, 0.4), 0, dr(-0.4, 0.4)), C.rouille, M.CorrodedMetal))
		end
		-- sommet coupé qui flotte et tourne lentement
		local sommet = modele(f, "Sommet" .. i)
		local hs = r(10, 18)
		local cfS = P(x, h + r(10, 20), z) * CFrame.Angles(r(-0.2, 0.2), r(0, 3), r(-0.2, 0.2))
		part(sommet, Vector3.new(w * 0.9, hs, prof * 0.9), cfS, C.pierre, M.Concrete)
		deco(part(sommet, Vector3.new(w * 0.92, 1.2, prof * 0.92), cfS * CFrame.new(0, hs / 2 - 0.6, 0), C.metal, M.Metal))
		if dchance(0.5) then
			neon(sommet, Vector3.new(w * 0.6, 1.2, 0.3), cfS * CFrame.new(0, 0, prof * 0.45 + 0.1), C.neon)
		end
		sommet.WorldPivot = cfS
		tag(sommet, "NexusFlotte", { Amplitude = 1.5, Periode = r(6, 9) })
		tag(sommet, "NexusTourne", { Vitesse = dr(-3, 3), Axe = "Y" })
	end
	for i = 1, 14 do
		local a = r(0, 2 * math.pi)
		local d = r(140, 300)
		local ilot = modele(f, "Ilot" .. i)
		local sx, sy, sz = r(8, 24), r(4, 10), r(8, 24)
		local cfI = P(math.sin(a) * d, r(-50, 40), -math.cos(a) * d) * CFrame.Angles(r(-0.3, 0.3), r(0, 3), r(-0.3, 0.3))
		part(ilot, Vector3.new(sx, sy, sz), cfI, C.pierre, M.Slate)
		deco(part(ilot, Vector3.new(sx * 0.6, sy, sz * 0.6), cfI * CFrame.new(dr(-1, 1), -sy * 0.8, dr(-1, 1)) * CFrame.Angles(0, 0.4, 0), C.roche, M.Slate))
		-- morceau de rue : bordure et lampadaire encore allumé
		if dchance(0.45) then
			deco(part(ilot, Vector3.new(sx * 0.9, 0.4, 1), cfI * CFrame.new(0, sy / 2 + 0.2, sz * 0.3), C.pierreClaire, M.Concrete))
			local mat = cfI * CFrame.new(sx * 0.3, sy / 2, 0)
			deco(part(ilot, Vector3.new(0.5, 7, 0.5), mat * CFrame.new(0, 3.5, 0), C.metal, M.Metal))
			local tete = neon(ilot, Vector3.new(0.9, 1.2, 0.9), mat * CFrame.new(0, 7.4, 0), C.cyan)
			if dchance(0.5) then
				tag(tete, "NexusGresille", { Frequence = 0.8 })
			end
		end
		for _, p in ilot:GetChildren() do
			deco(p :: BasePart)
		end
		ilot.WorldPivot = cfI
		tag(ilot, "NexusFlotte", { Amplitude = r(1, 3), Periode = r(5, 10) })
	end
	-- faille dans le ciel (nord) : déchirure violette qui pulse
	local failleCiel = modele(f, "FailleCiel")
	local x, y = -40, 0
	for k = 1, 9 do
		local nx, ny = x + r(15, 25), y + r(-14, 14)
		local a = Vector3.new(x, 180 + y, -520)
		local b = Vector3.new(nx, 180 + ny, -520)
		local l = (b - a).Magnitude
		local epaisseur = 6 - math.abs(k - 5) * 0.9
		neon(failleCiel, Vector3.new(l, epaisseur, 2), CFrame.lookAt(CENTRE_POS + (a + b) / 2, CENTRE_POS + b) * CFrame.Angles(0, math.rad(90), 0), C.failleIntense)
		local halo = neon(failleCiel, Vector3.new(l + 4, epaisseur * 3, 1), CFrame.lookAt(CENTRE_POS + (a + b) / 2 + Vector3.new(0, 0, -3), CENTRE_POS + b + Vector3.new(0, 0, -3)) * CFrame.Angles(0, math.rad(90), 0), C.faille)
		halo.Transparency = 0.7
		x, y = nx, ny
	end
	tag(failleCiel, "NexusPulse", { Periode = 6, Min = 0.6 })
	-- cendres et poussière d'énergie qui montent du vide
	local source = part(f, Vector3.new(360, 1, 360), P(0, -45, 0), C.faille, M.SmoothPlastic)
	source.Transparency = 1
	deco(source)
	source.Name = "CendresDuVide"
	particules(source, {
		Color = ColorSequence.new(C.failleIntense, C.cyan),
		LightEmission = 0.7,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.3, 1),
		Lifetime = NumberRange.new(12, 18),
		Rate = 60,
		Speed = NumberRange.new(4, 8),
		SpreadAngle = Vector2.new(10, 10),
		Acceleration = Vector3.new(0.4, 0, 0.2),
		EmissionDirection = Enum.NormalId.Top,
	})
end)

-- 9. Repères de jeu (contrat) ------------------------------------------------------------
do
	local jeu = dossier("Jeu")

	local spawn = part(jeu, Vector3.new(6, 1, 6), CFrame.lookAt(V(0, 0.5, 32), V(0, 0.5, 0)), Color3.new(1, 1, 1), M.SmoothPlastic)
	spawn.Name = "PlayerSpawn"
	spawn.Transparency = 1
	deco(spawn)

	local portails = dossier("Portails", jeu)
	for _, info in PORTAILS do
		local m = modele(portails, info.id)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local zone = part(m, Vector3.new(10, 16, 16), P(info.x, Y_TERRASSE + 5, -103) * CFrame.Angles(0, 0, math.rad(90)), C.cyan, M.SmoothPlastic)
		zone.Shape = Enum.PartType.Cylinder
		zone.Name = "Zone"
		zone.Transparency = 1
		zone.CanCollide = false
		zone.CanQuery = true
		zone.CanTouch = true
		zone.CastShadow = false
		local panneau = part(m, Vector3.new(12, 5, 0.5), P(info.x, Y_ANNEAU + 10 + 4 + 2.5, Z_PORTAIL), C.holo, M.SmoothPlastic)
		panneau.Name = "Panneau"
		panneau.Transparency = 1
		deco(panneau)
		m.PrimaryPart = zone
	end

	local stations = dossier("Stations", jeu)
	local function station(id: string, size: Vector3, cf: CFrame)
		local m = modele(stations, id)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local comptoir = part(m, size, cf, C.metal, M.Metal)
		comptoir.Name = "Comptoir"
		neon(m, Vector3.new(0.2, 0.2, size.Z), cf * CFrame.new(size.X / 2, size.Y / 2 - 0.1, 0), C.cyan)
		neon(m, Vector3.new(size.X, 0.2, 0.2), cf * CFrame.new(0, size.Y / 2 - 0.1, -size.Z / 2), C.cyan)
		m.PrimaryPart = comptoir
	end
	-- établi devant la halle, face à la place (est)
	station("Forge", Vector3.new(3, 3.4, 10), P(-80, 1.7, 0))
	-- comptoir sous l'auvent, face à la place (ouest)
	station("Boutique", Vector3.new(3, 3.4, 10), P(96, 1.7, 2))
	-- cabine de la balance, face à l'allée (vers la place)
	station("Dechetterie", Vector3.new(10, 3.4, 3), CFrame.lookAt(V(66, 1.7, 64), V(0, 1.7, 0)))

	local ent = dossier("Entrainement", jeu)
	local mannequins = dossier("Mannequins", ent)
	local centreArene = V(ENT.X, -2 + 0.5, ENT.Z)
	local function emplacement(nom: string, pos: Vector3, regard: Vector3)
		local p = part(mannequins, Vector3.new(2, 1, 2), CFrame.lookAt(pos, Vector3.new(regard.X, pos.Y, regard.Z)), C.cyan, M.SmoothPlastic)
		p.Name = nom
		p.Transparency = 1
		deco(p)
	end
	for i = 1, 4 do
		local pos = centreArene + Vector3.new(-12 + (i - 1) * 8, 0, -16)
		emplacement("Mannequin" .. i, pos, pos + Vector3.new(0, 0, 1))
	end
	emplacement("Sparring", centreArene, centreArene + Vector3.new(0, 0, -1))
	local zoneEnt = part(ent, Vector3.new(14, 56, 56), CFrame.new(V(ENT.X, 5, ENT.Z)) * CFrame.Angles(0, 0, math.rad(90)), C.cyan, M.SmoothPlastic)
	zoneEnt.Shape = Enum.PartType.Cylinder
	zoneEnt.Name = "Zone"
	zoneEnt.Transparency = 1
	zoneEnt.CanCollide = false
	zoneEnt.CanQuery = true
	zoneEnt.CanTouch = true
	zoneEnt.CastShadow = false

	jeu.Parent = nexus
end

-- 10. Ambiance (appliquée côté client par Controllers/NexusDecor) ---------------------------
-- Attributs = propriétés de Lighting ; enfants = effets copiés dans Lighting.
-- Réglée à l'image (2026-12-08) : avec les valeurs de départ de docs/NEXUS.md, le sol était noir
-- et le brouillard bleu électrique ; ambiance plus claire, brouillard violet sombre.
do
	local ambiance = Instance.new("Configuration")
	ambiance.Name = "Ambiance"
	ambiance:SetAttribute("ClockTime", 0)
	ambiance:SetAttribute("Brightness", 1.5)
	ambiance:SetAttribute("ExposureCompensation", 0.4)
	ambiance:SetAttribute("Ambient", hex("5A4C8A"))
	ambiance:SetAttribute("OutdoorAmbient", hex("7060A8"))
	ambiance:SetAttribute("EnvironmentDiffuseScale", 0.6)
	ambiance:SetAttribute("EnvironmentSpecularScale", 0.6)
	local atmo = Instance.new("Atmosphere")
	atmo.Density = 0.32
	atmo.Offset = 0
	atmo.Color = hex("3B2470")
	atmo.Decay = hex("1A0F3A")
	atmo.Glare = 0.2
	atmo.Haze = 1.2
	atmo.Parent = ambiance
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 1
	bloom.Size = 30
	bloom.Threshold = 0.9
	bloom.Parent = ambiance
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Contrast = 0.1
	cc.Saturation = -0.05
	cc.TintColor = hex("DCD6FF")
	cc.Parent = ambiance
	local ciel = Instance.new("Sky")
	ciel.CelestialBodiesShown = false
	ciel.StarCount = 5000
	ciel.Parent = ambiance
	ambiance.Parent = nexus
end

local n = 0
for _, d in nexus:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return "Nexus construit : " .. n .. " pièces"
