--[[
	Riftborn : construction du Nexus (hub), d'après docs/NEXUS.md.

	À lancer par le MCP : execute_luau, contexte Edit (prendre le verrou Studio avant).
	Le script détruit puis reconstruit Workspace.Nexus à l'identique (graine fixe). Pas de Terrain :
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
	  NexusTapis     avance en boucle            Vitesse (4), Longueur (studs, le long de son −Z, puis retour au départ)
	  NexusBalance   va-et-vient autour du pivot Angle (25°), Periode (6 s), Axe ("Y")
]]

local CENTRE_POS = Vector3.new(-2000, 100, 0)
local GRAINE = 11

local rng = Random.new(GRAINE)
local function r(a: number, b: number): number
	return rng:NextNumber(a, b)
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
	metal = hex("3B4252"),
	metalUse = hex("565E70"),
	neon = hex("2E8BFF"),
	cyan = hex("5CE1FF"),
	faille = hex("8A3FFF"),
	failleIntense = hex("C04BFF"),
	holo = hex("DCEBFF"),
	alerte = hex("FF3B5C"),
	eteint = hex("3A3250"),
}

local O = CFrame.new(CENTRE_POS)
local function P(x: number, y: number, z: number): CFrame
	return O * CFrame.new(x, y, z)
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

local function boule(parent, diametre: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, Vector3.one * diametre, cf, color, material)
	p.Shape = Enum.PartType.Ball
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

-- Anneau de sol (couronne) fait de N blocs : rIn → rOut, haut en yTop (relatif à cf).
local function couronne(parent, cf: CFrame, rIn: number, rOut: number, yTop: number, epaisseur: number, n: number, color: Color3, material: Enum.Material?)
	local largeur = 2 * rOut * math.tan(math.pi / n) + 0.2
	for i = 0, n - 1 do
		local a = i * 2 * math.pi / n
		part(
			parent,
			Vector3.new(largeur, epaisseur, rOut - rIn),
			cf * CFrame.Angles(0, a, 0) * CFrame.new(0, yTop - epaisseur / 2, -(rIn + rOut) / 2),
			color,
			material
		)
	end
end

-- Cercle néon fin (au sol ou vertical selon cf : le cercle est dans le plan XZ du cf).
local function cercleNeon(parent, cf: CFrame, rayon: number, epaisseur: number, n: number, color: Color3)
	local longueur = 2 * rayon * math.tan(math.pi / n) + 0.05
	for i = 0, n - 1 do
		local a = i * 2 * math.pi / n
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
	local n = math.max(1, math.floor(L / 6))
	for i = 0, n do
		local z = -L / 2 + i * L / n
		deco(part(parent, Vector3.new(0.5, 3, 0.5), cf * CFrame.new(0, 1.5, z), C.metal, M.Metal))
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
	local base = CFrame.lookAt(CENTRE_POS + Vector3.new(a.X, 0, a.Y), CENTRE_POS + Vector3.new(a.X, 0, a.Y) + dir)
	local m1 = L / 2 - breche / 2
	local m2 = L / 2 + breche / 2
	for _, seg in { { 0, m1 }, { m2, L } } do
		local l = seg[2] - seg[1]
		local cf = base * CFrame.new(0, 0, -(seg[1] + l / 2))
		part(f, Vector3.new(largeur, 4, l), cf * CFrame.new(0, -2, 0), C.pierre, M.Slate)
		-- bords néon des chemins
		for s = -1, 1, 2 do
			neon(f, Vector3.new(0.4, 0.2, l), cf * CFrame.new(s * (largeur / 2 - 0.6), 0.1, 0), C.neon)
		end
	end
	-- pont de lumière
	local cfp = base * CFrame.new(0, 0, -L / 2)
	local pont = part(f, Vector3.new(largeur - 2, 0.6, breche + 2), cfp * CFrame.new(0, -0.3, 0), C.cyan, M.Glass)
	pont.Transparency = 0.55
	pont.Name = "PontDeLumiere"
	for s = -1, 1, 2 do
		local x = s * (largeur / 2 - 1)
		local p0 = (cfp * CFrame.new(x, 0, breche / 2 + 1)).Position - CENTRE_POS
		local p1 = (cfp * CFrame.new(x, 0, -breche / 2 - 1)).Position - CENTRE_POS
		gardeCorps(f, p0, p1, C.cyan)
		neon(f, Vector3.new(0.4, 0.4, breche + 2), cfp * CFrame.new(x, 0, 0), C.neon)
	end
end

-- 1. Place du Cœur ----------------------------------------------------------------
morceau("Place", function(f)
	cylindre(f, 4, 90, P(0, -2, 0), C.pierre, M.Slate).Name = "Sol"
	-- socle du cristal : 3 marches
	for i, d in { 18, 14, 10 } do
		cylindre(f, 1, d, P(0, i - 0.5, 0), C.metal, M.DiamondPlate)
	end
	-- cristal (flotte 6 studs au-dessus du socle)
	local cristal = modele(f, "Cristal")
	local c1 = part(cristal, Vector3.new(7, 22, 7), P(0, 3 + 6 + 11, 0) * CFrame.Angles(0, math.rad(45), 0), C.faille, M.Neon)
	deco(c1)
	cristal.PrimaryPart = c1
	tag(cristal, "NexusFlotte", { Amplitude = 1.2, Periode = 5 })
	lumiere(c1, C.faille, 40, 2)
	-- 3 anneaux (diamètres 18, 22, 26)
	for i, info in { { 18, C.cyan, 25, "X" }, { 22, C.neon, -18, "Z" }, { 26, C.faille, 12, "Y" } } do
		local anneau = modele(f, "Anneau" .. i)
		local centre = P(0, 3 + 6 + 11, 0) * CFrame.Angles(math.rad(70 + i * 15), math.rad(i * 50), 0)
		cercleNeon(anneau, centre, info[1] / 2, 0.5, 32, info[2])
		anneau.WorldPivot = centre
		tag(anneau, "NexusTourne", { Vitesse = info[3], Axe = info[4] })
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
	end
	for s = -1, 1, 2 do
		neon(f, Vector3.new(0.4, 0.3, 46), P(s * 14.6, 3.2, -72.5) * CFrame.Angles(math.atan(6 / 45), 0, 0), C.neon)
	end
	-- balcon sud : avancée en demi-lune sur le vide
	local balcon = cylindre(f, 4, 52, P(0, -2, 48), C.pierre, M.Slate)
	balcon.Name = "Balcon"
	local n = 14
	for i = 0, n - 1 do
		local a0 = math.rad(-75 + i * 150 / n)
		local a1 = math.rad(-75 + (i + 1) * 150 / n)
		local p0 = Vector3.new(26 * math.sin(a0), 0, 48 + 26 * math.cos(a0))
		local p1 = Vector3.new(26 * math.sin(a1), 0, 48 + 26 * math.cos(a1))
		gardeCorps(f, p0, p1, C.cyan)
	end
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
	-- terrasse (+6)
	part(f, Vector3.new(184, 10, 46), P(0, Y_TERRASSE - 5, -117), C.metal, M.DiamondPlate).Name = "Terrasse"
	-- garde-corps avant (sauf l'escalier) et côtés
	gardeCorps(f, Vector3.new(-92, Y_TERRASSE, -94.5), Vector3.new(-15, Y_TERRASSE, -94.5), C.neon)
	gardeCorps(f, Vector3.new(15, Y_TERRASSE, -94.5), Vector3.new(92, Y_TERRASSE, -94.5), C.neon)
	gardeCorps(f, Vector3.new(-91.5, Y_TERRASSE, -94.5), Vector3.new(-91.5, Y_TERRASSE, -140), C.neon)
	gardeCorps(f, Vector3.new(91.5, Y_TERRASSE, -94.5), Vector3.new(91.5, Y_TERRASSE, -140), C.neon)
	-- mur du fond en ruine, percé d'arches
	for i = -4, 4 do
		local x = i * 20
		local h = 26 + ((i * 7) % 5) * 3
		part(f, Vector3.new(6, h, 4), P(x, Y_TERRASSE + h / 2, -139), C.pierre, M.Slate)
	end
	for i = -4, 3 do
		local x = i * 20 + 10
		part(f, Vector3.new(14, 4, 4), P(x, Y_TERRASSE + 24, -139), C.pierre, M.Slate)
	end
	for _, info in PORTAILS do
		local p = modele(f, info.id)
		-- estrade octogonale (22 de diamètre, 1,5 de haut)
		for k = 0, 3 do
			part(p, Vector3.new(22 * math.tan(math.pi / 8) * 1.0 + 0.1, 1.5, 22), P(info.x, Y_TERRASSE + 0.75, Z_PORTAIL - 3) * CFrame.Angles(0, k * math.pi / 4, 0), C.metal, M.DiamondPlate)
		end
		-- anneau de 24 segments
		local cfA = P(info.x, Y_ANNEAU, Z_PORTAIL) * CFrame.Angles(math.rad(90), 0, 0) -- plan XZ du cf = plan vertical XY
		for k = 0, 23 do
			local a = k * 2 * math.pi / 24
			part(p, Vector3.new(2.9, 2, 2.4), cfA * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -9), C.metal, M.Metal)
		end
		cercleNeon(p, cfA * CFrame.new(0, 1.25, 0), 10, 0.35, 24, info.ouvert and C.neon or C.eteint)
		cercleNeon(p, cfA * CFrame.new(0, -1.25, 0), 10, 0.35, 24, info.ouvert and C.neon or C.eteint)
		-- anneau intérieur qui tourne en sens inverse
		local interieur = modele(p, "AnneauInterieur")
		cercleNeon(interieur, cfA, 8, 0.6, 24, info.ouvert and C.faille or C.eteint)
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
		else
			-- 3 barres d'énergie et sceau hexagonal
			for b = -1, 1 do
				neon(p, Vector3.new(17, 0.5, 0.5), P(info.x, Y_ANNEAU + b * 4, Z_PORTAIL + 0.6), C.faille)
			end
			local sceau = modele(p, "Sceau")
			cercleNeon(sceau, P(info.x, Y_ANNEAU, Z_PORTAIL + 0.9) * CFrame.Angles(math.rad(90), 0, 0), 3.5, 0.3, 6, C.failleIntense)
			sceau.WorldPivot = P(info.x, Y_ANNEAU, Z_PORTAIL + 0.9)
			tag(sceau, "NexusTourne", { Vitesse = 10, Axe = "Z" })
		end
		-- cercle du groupe au sol, devant l'anneau
		cercleNeon(p, P(info.x, Y_TERRASSE + 0.12, -103), 8, 0.25, 32, info.ouvert and C.cyan or C.eteint)
	end
	-- enseigne
	local enseigne = part(f, Vector3.new(60, 8, 0.5), P(0, 44, -132), C.holo, M.SmoothPlastic)
	enseigne.Name = "Enseigne"
	enseigne.Transparency = 1
	deco(enseigne)
end)

-- 4. Forge (ouest) ------------------------------------------------------------------
morceau("Forge", function(f)
	part(f, Vector3.new(60, 4, 60), P(-104, -2, 0), C.pierre, M.Slate).Name = "Sol"
	-- halle 44 × 36, ouverte à l'est
	local hx, hz = -108, 0
	part(f, Vector3.new(2, 18, 36), P(hx - 22, 9, hz), C.metal, M.Metal)
	part(f, Vector3.new(44, 18, 2), P(hx, 9, hz - 18), C.metal, M.Metal)
	part(f, Vector3.new(44, 18, 2), P(hx, 9, hz + 18), C.metal, M.Metal)
	part(f, Vector3.new(26, 1, 38), P(hx - 9, 18.5, hz), C.metal, M.CorrodedMetal) -- toit à moitié effondré
	-- foyer d'énergie
	local foyer = cylindre(f, 10, 6, P(hx - 4, 5, hz), C.cyan, M.Neon)
	deco(foyer).Name = "Foyer"
	lumiere(foyer, C.cyan, 35, 3)
	tag(foyer, "NexusPulse", { Periode = 1.6, Min = 0.5 })
	-- enclume
	part(f, Vector3.new(3, 3, 5), P(hx + 6, 1.5, hz), C.metal, M.Metal)
	part(f, Vector3.new(4, 1.5, 7), P(hx + 6, 3.75, hz), C.metalUse, M.Metal)
end)

-- 5. Boutique (est) ------------------------------------------------------------------
morceau("Boutique", function(f)
	part(f, Vector3.new(60, 4, 60), P(104, -2, 0), C.pierre, M.Slate).Name = "Sol"
	-- 3 conteneurs (2 étages)
	part(f, Vector3.new(10, 10, 26), P(112, 5, -8), C.metal, M.CorrodedMetal)
	part(f, Vector3.new(10, 10, 26), P(112, 5, 16), C.metalUse, M.CorrodedMetal)
	part(f, Vector3.new(10, 10, 30), P(112, 15, 2), C.metal, M.CorrodedMetal)
	-- auvent
	part(f, Vector3.new(14, 0.5, 30), P(100, 11, 2) * CFrame.Angles(0, 0, math.rad(-8)), C.metalUse, M.CorrodedMetal)
	neon(f, Vector3.new(0.3, 0.5, 30), P(93, 10.1, 2), C.neon)
end)

-- 6. Déchetterie (sud-est) ------------------------------------------------------------
morceau("Dechetterie", function(f)
	part(f, Vector3.new(64, 4, 54), P(90, -2, 85), C.pierre, M.Slate).Name = "Sol"
	-- broyeur, tas de ferraille, cabine
	part(f, Vector3.new(12, 10, 10), P(108, 5, 100), C.metal, M.Metal).Name = "Broyeur"
	for i = 1, 4 do
		part(f, Vector3.new(r(6, 10), r(3, 6), r(6, 10)), P(80 + i * 7, 1.5, 100 + r(-4, 4)) * CFrame.Angles(0, r(0, 3), r(-0.2, 0.2)), C.metalUse, M.CorrodedMetal)
	end
	part(f, Vector3.new(10, 9, 8), P(70, 4.5, 70), C.metal, M.Metal).Name = "Cabine"
end)

-- 7. Zone d'entraînement (sud-ouest) ---------------------------------------------------
local ENT = Vector3.new(-90, 0, 85)
morceau("Entrainement", function(f)
	local cf = P(ENT.X, 0, ENT.Z)
	cylindre(f, 2, 56, cf * CFrame.new(0, -3, 0), C.pierre, M.Slate).Name = "Arene"
	-- 3 marches tout autour (de −2 à 0), puis le bord jusqu'au rayon 38
	couronne(f, cf, 28, 29.5, -1.33, 2, 40, C.pierreClaire, M.Slate)
	couronne(f, cf, 29.5, 31, -0.67, 3, 40, C.pierreClaire, M.Slate)
	couronne(f, cf, 31, 38, 0, 4, 40, C.pierre, M.Slate)
	-- grille holographique
	local grille = dossier("Grille", f)
	for i = -3, 3 do
		neon(grille, Vector3.new(0.2, 0.1, 54 * math.cos(math.asin(math.abs(i) * 8 / 28)) ), cf * CFrame.new(i * 8, -1.95, 0), C.cyan)
		neon(grille, Vector3.new(54 * math.cos(math.asin(math.abs(i) * 8 / 28)), 0.1, 0.2), cf * CFrame.new(0, -1.95, i * 8), C.cyan)
	end
	for _, g in grille:GetChildren() do
		tag(g, "NexusPulse", { Periode = 3, Min = 0.3 })
	end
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
		part(tour, Vector3.new(w, h + 60, w * r(0.8, 1.2)), P(x, (h - 60) / 2, z) * CFrame.Angles(0, r(0, 3), 0), C.pierre, M.Concrete)
		-- sommet coupé qui flotte
		local sommet = modele(f, "Sommet" .. i)
		part(sommet, Vector3.new(w * 0.9, r(10, 18), w * 0.9), P(x, h + r(10, 20), z) * CFrame.Angles(r(-0.2, 0.2), r(0, 3), r(-0.2, 0.2)), C.pierre, M.Concrete)
		tag(sommet, "NexusFlotte", { Amplitude = 1.5, Periode = r(6, 9) })
	end
	for i = 1, 14 do
		local a = r(0, 2 * math.pi)
		local d = r(140, 300)
		local ilot = modele(f, "Ilot" .. i)
		part(ilot, Vector3.new(r(8, 24), r(4, 10), r(8, 24)), P(math.sin(a) * d, r(-50, 40), -math.cos(a) * d) * CFrame.Angles(r(-0.3, 0.3), r(0, 3), r(-0.3, 0.3)), C.pierre, M.Slate)
		tag(ilot, "NexusFlotte", { Amplitude = r(1, 3), Periode = r(5, 10) })
	end
	-- faille dans le ciel (nord)
	local failleCiel = modele(f, "FailleCiel")
	local x, y = -40, 0
	for k = 1, 9 do
		local nx, ny = x + r(15, 25), y + r(-14, 14)
		local a = Vector3.new(x, 180 + y, -520)
		local b = Vector3.new(nx, 180 + ny, -520)
		local l = (b - a).Magnitude
		neon(failleCiel, Vector3.new(l, 6 - math.abs(k - 5) * 0.9, 2), CFrame.lookAt(CENTRE_POS + (a + b) / 2, CENTRE_POS + b) * CFrame.Angles(0, math.rad(90), 0), C.failleIntense)
		x, y = nx, ny
	end
	tag(failleCiel, "NexusPulse", { Periode = 6, Min = 0.6 })
end)

-- 9. Repères de jeu (contrat) ------------------------------------------------------------
do
	local jeu = dossier("Jeu")

	local spawn = part(jeu, Vector3.new(6, 1, 6), CFrame.lookAt(CENTRE_POS + Vector3.new(0, 0.5, 32), CENTRE_POS + Vector3.new(0, 0.5, 0)), Color3.new(1, 1, 1), M.SmoothPlastic)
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
		m.PrimaryPart = comptoir
	end
	-- établi devant la halle, face à la place (est)
	station("Forge", Vector3.new(3, 3.4, 10), P(-80, 1.7, 0))
	-- comptoir sous l'auvent, face à la place (ouest)
	station("Boutique", Vector3.new(3, 3.4, 10), P(96, 1.7, 2))
	-- cabine de la balance, face à l'allée (vers la place)
	station("Dechetterie", Vector3.new(10, 3.4, 3), CFrame.lookAt(CENTRE_POS + Vector3.new(66, 1.7, 64), CENTRE_POS + Vector3.new(0, 1.7, 0)))

	local ent = dossier("Entrainement", jeu)
	local mannequins = dossier("Mannequins", ent)
	local centreArene = CENTRE_POS + Vector3.new(ENT.X, -2 + 0.5, ENT.Z)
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
	local zoneEnt = part(ent, Vector3.new(14, 56, 56), CFrame.new(CENTRE_POS + Vector3.new(ENT.X, 5, ENT.Z)) * CFrame.Angles(0, 0, math.rad(90)), C.cyan, M.SmoothPlastic)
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
do
	local ambiance = Instance.new("Configuration")
	ambiance.Name = "Ambiance"
	ambiance:SetAttribute("ClockTime", 0)
	ambiance:SetAttribute("Brightness", 1.5)
	ambiance:SetAttribute("ExposureCompensation", 0)
	ambiance:SetAttribute("Ambient", hex("1A1030"))
	ambiance:SetAttribute("OutdoorAmbient", hex("2A1E50"))
	ambiance:SetAttribute("EnvironmentDiffuseScale", 0.4)
	ambiance:SetAttribute("EnvironmentSpecularScale", 0.6)
	local atmo = Instance.new("Atmosphere")
	atmo.Density = 0.35
	atmo.Offset = 0
	atmo.Color = hex("6A4CFF")
	atmo.Decay = hex("1A0F3A")
	atmo.Glare = 0.3
	atmo.Haze = 2
	atmo.Parent = ambiance
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 1
	bloom.Size = 30
	bloom.Threshold = 0.9
	bloom.Parent = ambiance
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Contrast = 0.15
	cc.Saturation = 0.1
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
