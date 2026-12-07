--[[
	Riftborn : construction de la Ville envahie (première map).

	À lancer par le MCP : execute_luau, contexte Edit (prendre le verrou Studio avant).
	Le script détruit puis reconstruit Workspace.VilleEnvahie à l'identique (graine fixe).
	Le sol est en Terrain (asphalte, pavés, herbe) : la zone est vidée puis refaite.

	Plan (vue de dessus, centre = ORIGINE, symétrie par rotation de 90°) :
	  - Place centrale : carré de 110 x 110 (zone de combat).
	  - 4 rues (28 de large) qui partent de la place jusqu'à un « carrefour de portail »
	    au bout (là où s'ouvriront les portails des possédés).
	  - Dans chaque coin : 2 ruelles (10 de large) qui partent de l'angle de la place,
	    derrière les immeubles, et rejoignent les bouts de rue. Des passages entre les
	    immeubles relient rues et ruelles.
	  - Repères : VilleEnvahie.SpawnPoints (portails des ennemis), VilleEnvahie.PlayerSpawn.
	  - L'ambiance (éclairage) est rangée dans VilleEnvahie.Ambiance, sans être appliquée.
]]

-- Le Terrain est rempli sur une grille de 4 studs : sa surface tombe en y = 2.
-- Les pièces partent donc de ORIGINE (y = 2), le Terrain de TERRE (y = 0).
local TERRE = Vector3.new(2000, 0, 0)
local ORIGINE = TERRE + Vector3.new(0, 2, 0)
local GRAINE = 7

local PLACE = 55 -- demi-côté de la place centrale
local RUE = 14 -- demi-largeur de la chaussée
local TROTTOIR = 5
local RANGEE_A = 19 -- façade des immeubles côté rue
local RANGEE_FIN = 45 -- arrière des immeubles = début de la ruelle
local RUELLE_FIN = 55 -- fin de la ruelle = façade du bloc du coin
local BOUT = 150 -- fin des immeubles le long des rues
local FOND = 170 -- mur du fond (derrière le carrefour du portail)
local LIMITE = 172 -- murs invisibles

local rng = Random.new(GRAINE)
local function r(a: number, b: number): number
	return rng:NextNumber(a, b)
end
local function ri(a: number, b: number): number
	return rng:NextInteger(a, b)
end
local function chance(p: number): boolean
	return rng:NextNumber() < p
end
local function pick<T>(t: { T }): T
	return t[rng:NextInteger(1, #t)]
end

local M = Enum.Material
local C = {
	beton = {
		Color3.fromRGB(78, 76, 74),
		Color3.fromRGB(64, 63, 62),
		Color3.fromRGB(88, 84, 78),
		Color3.fromRGB(58, 56, 60),
		Color3.fromRGB(70, 66, 58),
	},
	brique = { Color3.fromRGB(84, 52, 44), Color3.fromRGB(68, 46, 40), Color3.fromRGB(74, 58, 50) },
	corniche = Color3.fromRGB(44, 43, 44),
	fenetre = Color3.fromRGB(14, 14, 17),
	rouille = { Color3.fromRGB(88, 50, 32), Color3.fromRGB(66, 40, 28), Color3.fromRGB(52, 44, 40) },
	carrosserie = {
		Color3.fromRGB(78, 32, 30),
		Color3.fromRGB(42, 54, 64),
		Color3.fromRGB(64, 64, 56),
		Color3.fromRGB(30, 30, 33),
		Color3.fromRGB(86, 74, 46),
		Color3.fromRGB(96, 96, 96),
	},
	feuille = { Color3.fromRGB(38, 58, 30), Color3.fromRGB(46, 66, 34), Color3.fromRGB(32, 50, 30) },
	tronc = Color3.fromRGB(52, 40, 32),
	lierre = { Color3.fromRGB(34, 56, 30), Color3.fromRGB(44, 64, 32), Color3.fromRGB(52, 70, 38) },
	trottoir = Color3.fromRGB(86, 84, 80),
	brule = Color3.fromRGB(24, 22, 22),
	faille = Color3.fromRGB(176, 70, 255),
	feu = Color3.fromRGB(255, 140, 60),
	marquage = Color3.fromRGB(150, 146, 120),
}

-- Petites aides -----------------------------------------------------------------

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.Concrete
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Décor sans collision (lierre, débris, marquages) : ne gêne ni le joueur ni les ennemis.
local function deco(p: BasePart, ombre: boolean?)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = ombre == true
	return p
end

local function cylindre(parent, longueur, diametre, cf, color, material)
	-- axe du cylindre = Y du cf
	local p = part(parent, Vector3.new(longueur, diametre, diametre), cf * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function boule(parent, diametre, cf, color, material)
	local p = part(parent, Vector3.new(diametre, diametre, diametre), cf, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function modele(parent: Instance, nom: string): Model
	local m = Instance.new("Model")
	m.Name = nom
	m.Parent = parent
	return m
end

local function lumiere(p: BasePart, couleur: Color3, portee: number, eclat: number)
	local l = Instance.new("PointLight")
	l.Color = couleur
	l.Range = portee
	l.Brightness = eclat
	l.Shadows = false
	l.Parent = p
	return l
end

-- Repère local d'une rangée : X le long de la rangée, Z vers l'arrière (loin de la rue).
local function repere(origine: Vector3, x: Vector3, z: Vector3): CFrame
	return CFrame.fromMatrix(origine, x, Vector3.yAxis, z)
end

-- Gravats --------------------------------------------------------------------------

local function gravats(parent, cf: CFrame, rayon: number, n: number, couleur: Color3)
	for _ = 1, n do
		local t = r(0.8, 3.4)
		local pos = cf * CFrame.new(r(-rayon, rayon), t * 0.25, r(-rayon, rayon))
		local p = part(
			parent,
			Vector3.new(t * r(0.8, 1.6), t * r(0.5, 1), t * r(0.8, 1.6)),
			pos * CFrame.Angles(r(-0.6, 0.6), r(0, 6.28), r(-0.6, 0.6)),
			couleur:Lerp(C.brule, r(0, 0.4)),
			pick({ M.Concrete, M.Concrete, M.Slate, M.Brick })
		)
		if t < 2.2 then
			deco(p)
		end
	end
end

-- Végétation -----------------------------------------------------------------------

-- Arbre détaillé : racines, tronc coudé, branches qui portent des grappes de feuillage
-- (vivant) ou branches nues avec rameaux (mort).
-- Les tirages du générateur principal sont les mêmes, dans le même ordre, que ceux du premier
-- arbre simple : la disposition de toute la ville en dépend. Le détail vient d'un second générateur.
local function arbre(parent, cf: CFrame, echelle: number?)
	local s = echelle or r(0.8, 1.3)
	local h = r(9, 14) * s
	local penche = CFrame.Angles(r(-0.12, 0.12), r(0, 6.28), r(-0.12, 0.12))
	local diam = r(1.2, 1.8) * s
	local mort = chance(0.2)
	local branchesMortes = {}
	local grappes = {}
	if mort then
		for _ = 1, ri(2, 4) do
			local lb = r(3, 6) * s
			table.insert(branchesMortes, { lb = lb, hauteur = h * r(0.6, 0.95), cap = r(0, 6.28), incl = r(0.5, 1.1) })
		end
	else
		for _ = 1, ri(3, 5) do
			local d = r(6, 10) * s
			table.insert(grappes, { d = d, pos = Vector3.new(r(-3, 3) * s, h + r(-2, 2) * s, r(-3, 3) * s), couleur = pick(C.feuille) })
		end
	end

	local g = Random.new(math.floor(h * 1000 + diam * 100))
	local function rr(a: number, b: number): number
		return g:NextNumber(a, b)
	end

	local m = modele(parent, "Arbre")
	local base = cf * penche
	local ecorce = C.tronc:Lerp(Color3.fromRGB(28, 24, 20), 0.35)

	-- racines qui sortent du sol (sans collision : on ne trébuche pas dessus)
	for i = 1, 4 do
		local lr = diam * rr(1.3, 2)
		deco(cylindre(
			m,
			lr,
			diam * rr(0.35, 0.5),
			base * CFrame.Angles(0, i * math.pi / 2 + rr(-0.4, 0.4), 0) * CFrame.new(0, diam * 0.15, -lr * 0.4) * CFrame.Angles(math.rad(-72), 0, 0),
			ecorce,
			M.Wood
		))
	end
	-- tronc en deux parties, avec un coude
	local h1 = h * 0.55
	cylindre(m, h1, diam, base * CFrame.new(0, h1 / 2, 0), C.tronc, M.Wood)
	local coude = base * CFrame.new(0, h1 * 0.95, 0) * CFrame.Angles(rr(-0.18, 0.18), 0, rr(-0.18, 0.18))
	local h2 = h - h1 * 0.95 + 0.5
	cylindre(m, h2, diam * 0.72, coude * CFrame.new(0, h2 / 2, 0), C.tronc, M.Wood)
	boule(m, diam * 0.95, coude, C.tronc, M.Wood)
	-- mousse sur le tronc
	deco(part(m, Vector3.new(diam * 0.55, h1 * rr(0.3, 0.6), 0.3), base * CFrame.Angles(0, rr(0, 6.28), 0) * CFrame.new(0, h1 * 0.35, -diam * 0.42), pick(C.lierre), M.Grass))

	local function branche(depuis: Vector3, vers: Vector3, epaisseur: number, couleur: Color3)
		local l = (vers - depuis).Magnitude
		cylindre(m, l, epaisseur, CFrame.lookAt(depuis:Lerp(vers, 0.5), vers) * CFrame.Angles(-math.pi / 2, 0, 0), couleur, M.Wood)
	end

	if mort then
		for _, b in branchesMortes do
			local pied = base * CFrame.new(0, b.hauteur, 0) * CFrame.Angles(0, b.cap, b.incl)
			cylindre(m, b.lb, 0.5 * s, pied * CFrame.new(0, b.lb / 2, 0), C.tronc, M.Wood)
			local bout = pied * CFrame.new(0, b.lb, 0)
			-- rameaux au bout de la branche
			for _ = 1, 2 do
				local lt = b.lb * rr(0.35, 0.6)
				cylindre(m, lt, 0.25 * s, bout * CFrame.Angles(rr(-0.7, 0.7), 0, rr(-0.7, 0.7)) * CFrame.new(0, lt / 2, 0), ecorce, M.Wood)
			end
			if g:NextNumber() < 0.5 then
				-- lierre qui pend de la branche morte
				deco(part(m, Vector3.new(0.5, rr(2, 4) * s, 0.3), CFrame.new(bout.Position) * CFrame.new(0, -1.5 * s, 0), pick(C.lierre), M.Grass))
			end
		end
	else
		local sommet = coude * CFrame.new(0, h2 * 0.6, 0)
		for _, gr in grappes do
			-- grappes écartées et un peu plus basses que les tirages bruts : on voit les branches
			local centre = (base * CFrame.new(gr.pos.X * 1.9, gr.pos.Y - 1.5 * s, gr.pos.Z * 1.9)).Position
			-- branche du tronc jusqu'à la grappe
			local depart = (coude * CFrame.new(0, h2 * rr(0.2, 0.7), 0)).Position
			branche(depart, centre - Vector3.new(0, gr.d * 0.2, 0), diam * 0.32, C.tronc)
			-- feuillage : une masse sombre dessous, une masse principale, des touffes plus claires autour
			local sombre = gr.couleur:Lerp(Color3.fromRGB(14, 22, 14), 0.45)
			local clair = gr.couleur:Lerp(Color3.fromRGB(92, 112, 60), 0.3)
			local dessous = boule(m, gr.d * 0.62, CFrame.new(centre - Vector3.new(0, gr.d * 0.18, 0)), sombre, M.Grass)
			dessous.CanCollide = false
			local masse = boule(m, gr.d * 0.64, CFrame.new(centre), gr.couleur, M.Grass)
			masse.CanCollide = false
			for _ = 1, 3 do
				local dir = Vector3.new(rr(-1, 1), rr(-0.2, 1), rr(-1, 1)).Unit
				deco(boule(m, gr.d * rr(0.32, 0.48), CFrame.new(centre + dir * gr.d * 0.33), if g:NextNumber() < 0.5 then clair else gr.couleur, M.Grass), true)
			end
			-- mousse qui pend sous la grappe
			if g:NextNumber() < 0.5 then
				local lp = rr(2, 4.5) * s
				deco(part(m, Vector3.new(rr(0.4, 0.8), lp, 0.3), CFrame.new(centre + Vector3.new(rr(-1, 1) * gr.d * 0.25, -gr.d * 0.35 - lp / 2, rr(-1, 1) * gr.d * 0.25)), sombre, M.Grass))
			end
		end
		-- petite touffe au sommet
		deco(boule(m, 3.5 * s, sommet * CFrame.new(0, 2 * s, 0), pick(C.feuille), M.Grass), true)
	end
	return m
end

local function buisson(parent, cf: CFrame)
	for _ = 1, ri(1, 3) do
		local d = r(2.5, 5)
		deco(boule(parent, d, cf * CFrame.new(r(-2, 2), d * 0.25, r(-2, 2)), pick(C.feuille), M.Grass))
	end
end

-- Lierre qui tombe d'une façade : cf = haut de la façade, -Z = vers l'extérieur.
local function lierre(parent, cf: CFrame, longueur: number)
	local l = 0
	local x = 0
	while l < longueur do
		local seg = r(3, 7)
		local w = r(1, 2.6)
		x += r(-0.8, 0.8)
		deco(part(parent, Vector3.new(w, seg, 0.4), cf * CFrame.new(x, -l - seg / 2, -0.2), pick(C.lierre), M.LeafyGrass))
		l += seg
		if chance(0.3) then
			-- feuillage plus épais
			deco(boule(parent, r(2, 3.5), cf * CFrame.new(x, -l, -0.6), pick(C.feuille), M.Grass))
		end
	end
end

-- Immeuble en ruine -------------------------------------------------------------------
-- cf : centre de l'emprise au sol ; la façade principale regarde -Z.
-- opts.faces : faces qui reçoivent des fenêtres, parmi "avant", "arriere", "gauche", "droite".

local ETAGE = 11

local function fenetres(parent, cf: CFrame, largeur: number, nEtages: number, couleur: Color3)
	-- cf : centre bas de la face, -Z vers l'extérieur
	local n = math.floor((largeur - 3) / 6)
	if n < 1 then
		return
	end
	local pas = (largeur - 3) / n
	for e = 0, nEtages - 1 do
		for i = 1, n do
			local x = -largeur / 2 + 1.5 + pas * (i - 0.5)
			local y = e * ETAGE + (e == 0 and 5 or 6)
			local tirage = rng:NextNumber()
			if tirage < 0.06 then
				-- fenêtre murée / disparue : rien
			else
				local p = part(parent, Vector3.new(3.4, e == 0 and 6 or 4.6, 0.3), cf * CFrame.new(x, y, -0.1), C.fenetre, M.SmoothPlastic)
				deco(p)
				if tirage > 0.985 then
					p.Color = Color3.fromRGB(120, 50, 170) -- lueur violette : un possédé à l'intérieur
					p.Material = M.Neon
				elseif tirage > 0.96 then
					p.Color = Color3.fromRGB(150, 80, 40) -- feu à l'intérieur
					p.Material = M.Neon
				end
				-- appui de fenêtre
				deco(part(parent, Vector3.new(4, 0.4, 0.8), cf * CFrame.new(x, y - (e == 0 and 3.2 or 2.5), -0.3), couleur:Lerp(C.corniche, 0.5)))
			end
		end
	end
	return n
end

local function immeuble(parent, cf: CFrame, w: number, d: number, h: number, opts: any?)
	opts = opts or {}
	local m = modele(parent, "Immeuble")
	local brique = chance(0.35)
	local couleur = brique and pick(C.brique) or pick(C.beton)
	local mat = brique and M.Brick or M.Concrete
	local nEt = math.max(2, math.floor(h / ETAGE))
	local hCorps = (nEt - 1) * ETAGE

	-- corps intact
	part(m, Vector3.new(w, hCorps, d), cf * CFrame.new(0, hCorps / 2, 0), couleur, mat)
	-- corniches entre les étages
	for e = 1, nEt - 1 do
		deco(part(m, Vector3.new(w + 0.8, 0.7, d + 0.8), cf * CFrame.new(0, e * ETAGE, 0), C.corniche, M.Concrete), true)
	end
	-- dernier étage effondré : des pans de murs de hauteurs différentes
	local nSeg = ri(3, 5)
	local sw = w / nSeg
	for i = 1, nSeg do
		local hh = ETAGE * r(0.2, 1)
		if chance(0.3) then
			hh = 0
		end
		if hh > 1 then
			local dd = d * r(0.5, 1)
			local dz = (d - dd) / 2 * (chance(0.5) and 1 or -1)
			part(m, Vector3.new(sw + 0.02, hh, dd), cf * CFrame.new(-w / 2 + sw * (i - 0.5), hCorps + hh / 2, dz), couleur, mat)
		end
	end
	-- mousse sur le toit
	if chance(0.6) then
		deco(part(m, Vector3.new(w * r(0.3, 0.8), 0.4, d * r(0.3, 0.8)), cf * CFrame.new(r(-w / 5, w / 5), hCorps + 0.2, r(-d / 5, d / 5)), pick(C.lierre), M.LeafyGrass))
	end
	if chance(0.25) then
		arbre(m, cf * CFrame.new(r(-w / 4, w / 4), hCorps, r(-d / 4, d / 4)), r(0.5, 0.8))
	end

	-- fenêtres
	local faces = opts.faces or { "avant", "arriere", "gauche", "droite" }
	for _, f in faces do
		local fcf, largeur
		if f == "avant" then
			fcf, largeur = cf * CFrame.new(0, 0, -d / 2), w
		elseif f == "arriere" then
			fcf, largeur = cf * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, -d / 2), w
		elseif f == "gauche" then
			fcf, largeur = cf * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(0, 0, -w / 2), d
		else
			fcf, largeur = cf * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(0, 0, -w / 2), d
		end
		fenetres(m, fcf, largeur, nEt - 1, couleur)
		-- lierre qui descend du toit
		if chance(0.55) then
			for _ = 1, ri(1, 3) do
				lierre(m, fcf * CFrame.new(r(-largeur / 2 + 2, largeur / 2 - 2), hCorps, 0), r(6, hCorps * 0.9))
			end
		end
	end

	-- dégâts sur la façade avant : une brèche noire et des gravats
	local avant = cf * CFrame.new(0, 0, -d / 2)
	if chance(0.35) then
		local bx = r(-w / 2 + 5, w / 2 - 5)
		local by = r(ETAGE, hCorps - 4)
		deco(part(m, Vector3.new(r(5, 9), r(5, 8), 0.5), avant * CFrame.new(bx, by, -0.2) * CFrame.Angles(0, 0, r(-0.5, 0.5)), C.brule, M.Slate))
		gravats(m, avant * CFrame.new(bx, 0, -3), 3, ri(4, 7), couleur)
	end
	-- dalle tombée contre la façade
	if chance(0.3) then
		local lw = r(6, 12)
		part(m, Vector3.new(lw, 1, r(9, 14)), avant * CFrame.new(r(-w / 2 + lw / 2, w / 2 - lw / 2), 3.5, -4) * CFrame.Angles(math.rad(r(55, 70)), 0, 0), couleur, mat)
	end
	gravats(m, avant * CFrame.new(0, 0, -2.5), w / 2.5, ri(2, 6), couleur)

	-- boîte invisible : on ne grimpe pas sur les toits (double saut compris)
	local bloc = part(m, Vector3.new(w, 90, d), cf * CFrame.new(0, 45, 0), couleur)
	bloc.Name = "Limite"
	bloc.Transparency = 1
	bloc.CanQuery = false
	bloc.CastShadow = false
	return m
end

-- Rangée d'immeubles le long d'une rue. rep : origine = coin côté rue, X le long, Z vers l'arrière.
local function rangee(parent, rep: CFrame, longueur: number, profondeur: number, hMin: number, hMax: number, opts: any?)
	opts = opts or {}
	local x = 0
	local passage = opts.passage -- position (le long de la rangée) d'un passage vers la ruelle
	while x < longueur - 0.01 do
		if passage and x >= passage then
			-- passage de 7 studs entre deux immeubles
			local pc = rep * CFrame.new(x + 3.5, 0, profondeur / 2)
			gravats(parent, pc, 2.5, ri(2, 4), pick(C.beton))
			if chance(0.5) then
				buisson(parent, pc * CFrame.new(0, 0, r(-6, 6)))
			end
			x += 7
			passage = nil
		end
		local w = math.min(r(16, 28), longueur - x)
		if passage and x + w > passage then
			w = math.max(passage - x, 6)
		end
		if longueur - (x + w) < 8 and not passage then
			w = longueur - x
		end
		local dd = profondeur - (chance(0.3) and r(0, 4) or 0)
		immeuble(parent, rep * CFrame.new(x + w / 2, 0, dd / 2 + (profondeur - dd)), w, dd, r(hMin, hMax), opts)
		x += w
	end
end

-- Véhicules --------------------------------------------------------------------------

local function voiture(parent, cf: CFrame)
	local m = modele(parent, "Epave")
	local brulee = chance(0.45)
	local couleur = brulee and pick(C.rouille) or pick(C.carrosserie)
	local mat = brulee and M.CorrodedMetal or M.Metal
	local pose = rng:NextNumber()
	local base = cf
	if pose < 0.15 then
		base = cf * CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0, math.pi) * CFrame.new(0, -2.5, 0) -- sur le toit
	elseif pose < 0.3 then
		base = cf * CFrame.new(0, 3, 0) * CFrame.Angles(0, 0, math.rad(90)) -- sur le flanc
	else
		base = cf * CFrame.Angles(r(-0.05, 0.05), 0, r(-0.05, 0.05))
	end
	part(m, Vector3.new(6, 2, 13), base * CFrame.new(0, 2, 0), couleur, mat)
	local ecrase = chance(0.35) and 0.8 or 0
	deco(part(m, Vector3.new(5.2, 1.8 - ecrase, 6.4), base * CFrame.new(0, 3.9 - ecrase / 2, 0.6), C.fenetre, M.Glass))
	part(m, Vector3.new(5.6, 0.4, 6.6), base * CFrame.new(0, 4.9 - ecrase, 0.6) * CFrame.Angles(r(-0.08, 0.08), 0, r(-0.08, 0.08)), couleur, mat)
	for _, pos in { Vector3.new(-2.8, 1.2, -4.2), Vector3.new(2.8, 1.2, -4.2), Vector3.new(-2.8, 1.2, 4.2), Vector3.new(2.8, 1.2, 4.2) } do
		if not chance(0.2) then
			local roue = part(m, Vector3.new(1.1, 2.4, 2.4), base * CFrame.new(pos), Color3.fromRGB(22, 22, 22), M.Rubber)
			roue.Shape = Enum.PartType.Cylinder
			deco(roue)
		end
	end
	-- phares
	for _, sx in { -2, 2 } do
		deco(part(m, Vector3.new(1.2, 0.6, 0.2), base * CFrame.new(sx, 2.3, -6.5), Color3.fromRGB(90, 88, 80), M.Glass))
	end
	if brulee then
		deco(part(m, Vector3.new(6.2, 0.1, 13.2), base * CFrame.new(0, 3.05, 0), C.brule, M.Slate))
	end
	if chance(0.3) then
		lierre(m, base * CFrame.new(r(-2, 2), 5, r(-3, 3)) * CFrame.Angles(0, r(0, 6.28), 0), r(3, 5))
	end
	return m
end

local function bus(parent, cf: CFrame)
	local m = modele(parent, "Bus")
	local couleur = pick(C.rouille):Lerp(C.brule, 0.35)
	local base = cf
	part(m, Vector3.new(8.5, 8, 30), base * CFrame.new(0, 5, 0), couleur, M.CorrodedMetal)
	for i = 0, 5 do
		for _, sx in { -4.3, 4.3 } do
			deco(part(m, Vector3.new(0.3, 3, 4), base * CFrame.new(sx, 6.6, -11 + i * 4.6), C.fenetre, M.Glass))
		end
	end
	deco(part(m, Vector3.new(7, 3.4, 0.3), base * CFrame.new(0, 6.4, -15.05), C.fenetre, M.Glass))
	for _, pos in { Vector3.new(-4, 1.3, -10), Vector3.new(4, 1.3, -10), Vector3.new(-4, 1.3, 10), Vector3.new(4, 1.3, 10) } do
		local roue = part(m, Vector3.new(1.2, 2.6, 2.6), base * CFrame.new(pos), Color3.fromRGB(22, 22, 22), M.Rubber)
		roue.Shape = Enum.PartType.Cylinder
		deco(roue)
	end
	lierre(m, base * CFrame.new(r(-3, 3), 9, -2) * CFrame.Angles(0, math.pi / 2, 0), 6)
	deco(part(m, Vector3.new(8.6, 0.2, 30.1), base * CFrame.new(0, 9.05, 0), C.brule, M.Slate))
	return m
end

-- Mobilier urbain ----------------------------------------------------------------------

local function lampadaire(parent, cf: CFrame)
	local m = modele(parent, "Lampadaire")
	local etat = rng:NextNumber()
	local base = cf
	if etat < 0.2 then
		-- tombé en travers
		base = cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(math.rad(r(80, 88)), 0, 0)
	elseif etat < 0.45 then
		base = cf * CFrame.Angles(math.rad(r(-18, 18)), 0, math.rad(r(-18, 18)))
	end
	local metal = Color3.fromRGB(40, 42, 44)
	cylindre(m, 15, 0.7, base * CFrame.new(0, 7.5, 0), metal, M.Metal)
	part(m, Vector3.new(0.5, 0.5, 4), base * CFrame.new(0, 15, -1.8), metal, M.Metal)
	local tete = part(m, Vector3.new(1.4, 0.6, 2), base * CFrame.new(0, 14.8, -3.6), metal, M.Metal)
	if etat > 0.7 then
		local ampoule = part(m, Vector3.new(1, 0.2, 1.6), base * CFrame.new(0, 14.45, -3.6), Color3.fromRGB(255, 200, 140), M.Neon)
		deco(ampoule)
		lumiere(ampoule, Color3.fromRGB(255, 190, 130), 22, 1.2)
	end
	deco(tete, true)
	return m
end

local function baril(parent, cf: CFrame)
	local m = modele(parent, "BarilEnFeu")
	local b = cylindre(m, 3, 2.2, cf * CFrame.new(0, 1.5, 0), pick(C.rouille), M.CorrodedMetal)
	local feu = Instance.new("Fire")
	feu.Size = 4
	feu.Heat = 7
	feu.Color = C.feu
	feu.SecondaryColor = Color3.fromRGB(255, 60, 20)
	feu.Parent = b
	lumiere(b, C.feu, 20, 2)
	return m
end

local function barriere(parent, cf: CFrame)
	-- barrière de béton (type « séparateur »), légèrement déplacée
	part(parent, Vector3.new(2.2, 3, 8), cf * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, r(-0.3, 0.3), r(-0.08, 0.08)), C.trottoir, M.Concrete)
end

local function toles(parent, cf: CFrame, longueur: number)
	-- barricade de tôles rouillées
	local x = -longueur / 2
	while x < longueur / 2 do
		local w = r(3, 5)
		part(parent, Vector3.new(w, r(5, 7.5), 0.3), cf * CFrame.new(x + w / 2, 3, 0) * CFrame.Angles(r(-0.12, 0.12), 0, r(-0.08, 0.08)), pick(C.rouille), M.CorrodedMetal)
		x += w - 0.4
	end
	for _ = 1, 2 do
		part(parent, Vector3.new(0.6, 8, 0.6), cf * CFrame.new(r(-longueur / 2, longueur / 2), 4, 0.5), C.tronc, M.Wood)
	end
end

local function faille(parent, cf: CFrame, longueur: number, epaisseur: number)
	-- fissure violette au sol (marque de la corruption)
	local x = 0
	local angle = 0
	local pos = cf
	while x < longueur do
		local seg = r(2, 5)
		angle = r(-0.7, 0.7)
		pos = pos * CFrame.Angles(0, angle, 0)
		local p = part(parent, Vector3.new(epaisseur * r(0.6, 1.2), 0.15, seg), pos * CFrame.new(0, 0.08, -seg / 2), C.faille, M.Neon)
		deco(p)
		pos = pos * CFrame.new(0, 0, -seg)
		x += seg
	end
end

-- Grande déchirure violette dans le ciel (vue depuis la place, vers le nord = -Z)
local function faille_ciel(parent, O: CFrame)
	local pos = O * CFrame.new(0, 80, -330)
	local dir = 0
	for _ = 1, 10 do
		local seg = r(18, 30)
		dir = math.clamp(-dir * 0.6 + r(-0.45, 0.45), -0.5, 0.5) -- zigzag autour de la verticale
		local cf = pos * CFrame.Angles(0, 0, dir)
		local w = r(4, 9)
		deco(part(parent, Vector3.new(w, seg + 1, 1), cf * CFrame.new(0, seg / 2, 0), Color3.fromRGB(240, 200, 255), M.Neon))
		deco(part(parent, Vector3.new(w * 2.2, seg + 3, 0.8), cf * CFrame.new(0, seg / 2, -0.9), C.faille, M.Neon))
		local halo = part(parent, Vector3.new(w * 5, seg + 8, 0.5), cf * CFrame.new(0, seg / 2, -1.8), Color3.fromRGB(110, 30, 160), M.Neon)
		halo.Transparency = 0.65
		deco(halo)
		if chance(0.45) then
			-- branche qui part de la déchirure
			local lb = r(12, 22)
			local cote = chance(0.5) and 1 or -1
			deco(part(parent, Vector3.new(w * 0.45, lb, 0.8), cf * CFrame.new(0, seg * r(0.3, 0.8), -0.4) * CFrame.Angles(0, 0, cote * r(0.7, 1.2)) * CFrame.new(0, lb / 2, 0), C.faille, M.Neon))
		end
		pos = cf * CFrame.new(0, seg, 0)
	end
end

-- Terrain -----------------------------------------------------------------------------

local T = workspace.Terrain

local function sol(cx: number, cz: number, sx: number, sz: number, mat: Enum.Material, rot: number?)
	T:FillBlock(CFrame.new(TERRE + Vector3.new(cx, -2, cz)) * CFrame.Angles(0, rot or 0, 0), Vector3.new(sx, 4, sz), mat)
end

local function construireTerrain()
	local zone = 460
	-- vider la zone (au-dessus et en dessous du sol)
	T:FillBlock(CFrame.new(TERRE + Vector3.new(0, 20, 0)), Vector3.new(zone, 60, zone), M.Air)
	T:FillBlock(CFrame.new(TERRE + Vector3.new(0, -4, 0)), Vector3.new(zone, 8, zone), M.Asphalt)
	-- la place : pavés
	sol(0, 0, PLACE * 2, PLACE * 2, M.Pavement)
	-- ruelles et bouts de rue : terre et boue
	for q = 0, 3 do
		local rot = CFrame.Angles(0, q * math.pi / 2, 0)
		local function solQ(a, b, sa, sb, mat)
			local p = rot * Vector3.new(a, 0, b)
			local s = rot:VectorToWorldSpace(Vector3.new(sa, 0, sb))
			sol(p.X, p.Z, math.abs(s.X), math.abs(s.Z), mat)
		end
		solQ((RANGEE_FIN + RUELLE_FIN) / 2, (PLACE + FOND) / 2, RUELLE_FIN - RANGEE_FIN, FOND - PLACE, M.Ground)
		solQ((PLACE + FOND) / 2, (RANGEE_FIN + RUELLE_FIN) / 2, FOND - PLACE, RUELLE_FIN - RANGEE_FIN, M.Ground)
	end
	-- la nature reprend ses droits : plaques d'herbe et monticules
	for _ = 1, 70 do
		local x, z = r(-FOND, FOND), r(-FOND, FOND)
		sol(x, z, r(6, 22), r(6, 22), pick({ M.Grass, M.LeafyGrass, M.LeafyGrass, M.Mud }), r(0, 3.14))
	end
	-- la place aussi : herbe et boue entre les pavés
	for _ = 1, 30 do
		sol(r(-PLACE, PLACE), r(-PLACE, PLACE), r(5, 16), r(5, 16), pick({ M.Grass, M.LeafyGrass, M.LeafyGrass, M.Mud, M.Ground }), r(0, 3.14))
	end
	-- petites bosses de terre au pied des façades (pas sur les chaussées)
	for _ = 1, 30 do
		local x, z = r(-FOND, FOND), r(-FOND, FOND)
		local ax, az = math.abs(x), math.abs(z)
		local loinDesRues = math.min(ax, az) > RANGEE_A - 3
		if loinDesRues and math.max(ax, az) > PLACE - 6 then
			T:FillBall(TERRE + Vector3.new(x, -2.5, z), r(3, 4.5), pick({ M.Grass, M.LeafyGrass, M.Ground }))
		end
	end
	T:SetMaterialColor(M.Asphalt, Color3.fromRGB(46, 46, 48))
	T:SetMaterialColor(M.Pavement, Color3.fromRGB(70, 68, 66))
	T:SetMaterialColor(M.Grass, Color3.fromRGB(58, 74, 42))
	T:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(50, 68, 38))
	T:SetMaterialColor(M.Ground, Color3.fromRGB(62, 52, 44))
	T:SetMaterialColor(M.Mud, Color3.fromRGB(48, 40, 34))
end

-- Construction ------------------------------------------------------------------------

local ancienne = workspace:FindFirstChild("VilleEnvahie")
if ancienne then
	ancienne:Destroy()
end

local ville = Instance.new("Model")
ville.Name = "VilleEnvahie"
ville:SetAttribute("Origine", ORIGINE)

local function dossier(nom: string, parent: Instance?): Folder
	local f = Instance.new("Folder")
	f.Name = nom
	f.Parent = parent
	return f
end

-- Chaque morceau est construit hors du DataModel puis rangé, pour ne pas bloquer Studio.
local CENTRE = CFrame.new(ORIGINE)
local function morceau(nom: string, construire: (Folder, CFrame) -> ())
	local f = dossier(nom)
	construire(f, CENTRE)
	f.Parent = ville
	task.wait()
end

construireTerrain()
ville.Parent = workspace
task.wait()

-- 1. La place centrale
morceau("Place", function(f, O)
	-- monument détruit au centre
	cylindre(f, 1.2, 30, O * CFrame.new(0, 0.6, 0), C.trottoir, M.Concrete)
	local marche = part(f, Vector3.new(1.2, 22, 22), O * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90)), C.trottoir, M.Concrete)
	marche.Shape = Enum.PartType.Cylinder
	part(f, Vector3.new(8, 9, 8), O * CFrame.new(0, 6.7, 0) * CFrame.Angles(0, 0.3, 0), Color3.fromRGB(72, 74, 70), M.Marble)
	-- moignon de statue (jambes) et morceaux tombés
	part(f, Vector3.new(2, 5, 2.4), O * CFrame.new(-1.4, 13.7, 0) * CFrame.Angles(0, 0.3, 0.1), Color3.fromRGB(66, 82, 76), M.Metal)
	part(f, Vector3.new(2, 3.5, 2.4), O * CFrame.new(1.6, 13, 0.4) * CFrame.Angles(0, 0.3, -0.15), Color3.fromRGB(66, 82, 76), M.Metal)
	part(f, Vector3.new(4, 8, 3), O * CFrame.new(9, 2.4, -6) * CFrame.Angles(0.4, 1.1, 1.3), Color3.fromRGB(66, 82, 76), M.Metal)
	-- colonnes tombées autour
	for i = 1, 3 do
		local a = i * 2.1 + r(-0.3, 0.3)
		local l = r(10, 16)
		cylindre(f, l, 3, O * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.5, -r(18, 24)) * CFrame.Angles(math.rad(90), 0, r(-0.3, 0.3)), Color3.fromRGB(80, 78, 74), M.Marble)
	end
	-- la faille au sol, sous le monument : l'invasion a commencé ici
	for _ = 1, 6 do
		faille(f, O * CFrame.new(0, 2.2, 0) * CFrame.Angles(0, r(0, 6.28), 0) * CFrame.new(0, -2.2, -15), r(10, 22), r(0.6, 1.2))
	end
	local coeur = part(f, Vector3.new(1, 1, 1), O * CFrame.new(0, 18, 0), C.faille, M.Neon)
	coeur.Transparency = 1
	deco(coeur)
	lumiere(coeur, C.faille, 32, 1.6)
	-- éboulis d'immeubles effondrés sur la place (couverture)
	for _, e in { { -30, -38, 0.4 }, { 34, 30, 2.2 } } do
		local ec = O * CFrame.new(e[1], 0, e[2]) * CFrame.Angles(0, e[3], 0)
		local coul = pick(C.beton)
		part(f, Vector3.new(16, 1.5, 10), ec * CFrame.new(0, 3, 0) * CFrame.Angles(math.rad(22), 0, math.rad(6)), coul, M.Concrete)
		part(f, Vector3.new(12, 1.5, 9), ec * CFrame.new(-4, 4.5, 5) * CFrame.Angles(math.rad(-35), 0.4, 0), coul:Lerp(C.brule, 0.2), M.Concrete)
		part(f, Vector3.new(1, 9, 1), ec * CFrame.new(5, 4, -2) * CFrame.Angles(0.5, 0, 0.3), Color3.fromRGB(70, 46, 36), M.CorrodedMetal)
		part(f, Vector3.new(1, 7, 1), ec * CFrame.new(6.5, 3, -1) * CFrame.Angles(0.6, 0, 0.6), Color3.fromRGB(70, 46, 36), M.CorrodedMetal)
		gravats(f, ec, 8, 14, coul)
		buisson(f, ec * CFrame.new(-6, 0, -5))
		lierre(f, ec * CFrame.new(0, 7, 2), 5)
	end
	-- jeunes arbres poussés entre les pavés
	for _ = 1, 4 do
		local a, d = r(0, 6.28), r(22, 46)
		arbre(f, O * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -d), r(0.6, 0.9))
	end
	-- cratères d'explosion
	for _ = 1, 5 do
		local a, d = r(0, 6.28), r(24, 44)
		local cc = O * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -d)
		local trou = part(f, Vector3.new(0.2, r(9, 14), r(9, 14)), cc * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), C.brule, M.Slate)
		trou.Shape = Enum.PartType.Cylinder
		deco(trou)
		gravats(f, cc, 6, ri(4, 7), C.trottoir)
	end
	-- jardinières envahies + arbres aux 4 coins de la place
	for q = 0, 3 do
		local c = O * CFrame.Angles(0, q * math.pi / 2, 0) * CFrame.new(PLACE - 18, 0, -(PLACE - 18))
		part(f, Vector3.new(14, 1.4, 14), c * CFrame.new(0, 0.7, 0), C.trottoir, M.Concrete)
		deco(part(f, Vector3.new(13, 0.3, 13), c * CFrame.new(0, 1.45, 0), pick(C.lierre), M.LeafyGrass))
		arbre(f, c * CFrame.new(0, 1.4, 0), r(1.2, 1.5))
		buisson(f, c * CFrame.new(r(-4, 4), 1.4, r(-4, 4)))
		baril(f, c * CFrame.new(-10, 0, 10))
	end
	-- couverture : épaves et barrières près des bords
	voiture(f, O * CFrame.new(-30, 0, 34) * CFrame.Angles(0, 1.2, 0))
	voiture(f, O * CFrame.new(36, 0, -24) * CFrame.Angles(0, 0.3, 0))
	bus(f, O * CFrame.new(-42, 0, 10) * CFrame.Angles(0, 0.3, 0) * CFrame.new(0, 4.25, 0) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.new(0, -5, 0))
	for _ = 1, 4 do
		local a = r(0, 6.28)
		barriere(f, O * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -r(28, 40)))
	end
end)

-- 2. Les 4 rues
for q = 0, 3 do
	morceau("Rue" .. q, function(f, O)
		local R = O * CFrame.Angles(0, q * math.pi / 2, 0)
		-- dans ce repère, la rue suit +Z (b), la chaussée est |x| < RUE
		local milieu = (PLACE + BOUT) / 2
		-- trottoirs fissurés
		for _, cote in { -1, 1 } do
			local b = PLACE
			while b < BOUT do
				local l = math.min(r(8, 16), BOUT - b)
				local dalle = part(
					f,
					Vector3.new(TROTTOIR, 0.8, l - 0.3),
					R * CFrame.new(cote * (RUE + TROTTOIR / 2), 0.4, b + l / 2) * CFrame.Angles(r(-0.02, 0.02), 0, r(-0.02, 0.02)),
					C.trottoir,
					M.Concrete
				)
				if chance(0.2) then
					dalle.Color = C.trottoir:Lerp(C.brule, 0.4)
				end
				b += l
			end
		end
		-- marquage effacé au milieu
		for b = PLACE + 4, BOUT, 12 do
			if chance(0.7) then
				local p = part(f, Vector3.new(0.6, 0.05, 6), R * CFrame.new(0, 0.03, b), C.marquage, M.SmoothPlastic)
				p.Transparency = 0.5
				deco(p)
			end
		end
		-- fissures dans la chaussée
		for _ = 1, 8 do
			local c = R * CFrame.new(r(-RUE + 2, RUE - 2), 0.04, r(PLACE, BOUT)) * CFrame.Angles(0, r(0, 6.28), 0)
			deco(part(f, Vector3.new(0.4, 0.06, r(4, 10)), c, C.brule, M.Slate))
		end
		-- épaves (on garde une voie libre)
		local b = PLACE + r(10, 20)
		while b < BOUT - 10 do
			local x = pick({ -1, 1 }) * r(4, RUE - 4)
			voiture(f, R * CFrame.new(x, 0, b) * CFrame.Angles(0, r(-0.6, 0.6) + (chance(0.5) and math.pi or 0), 0))
			if chance(0.3) then
				-- carambolage
				voiture(f, R * CFrame.new(x + r(-3, 3), 0, b + r(9, 12)) * CFrame.Angles(0, r(-1, 1), 0))
				b += 12
			end
			b += r(18, 30)
		end
		-- lampadaires des deux côtés
		for lb = PLACE + 8, BOUT - 4, 24 do
			for _, cote in { -1, 1 } do
				if chance(0.8) then
					lampadaire(f, R * CFrame.new(cote * (RUE + 1.5), 0.8, lb + (cote > 0 and 12 or 0)) * CFrame.Angles(0, cote > 0 and math.pi / 2 or -math.pi / 2, 0))
				end
			end
		end
		-- arbres poussés à travers le trottoir
		for _ = 1, ri(2, 4) do
			arbre(f, R * CFrame.new(pick({ -1, 1 }) * r(RUE - 1, RUE + 3), 0, r(PLACE + 5, BOUT - 5)))
		end
		for _ = 1, ri(3, 6) do
			buisson(f, R * CFrame.new(pick({ -1, 1 }) * r(RUE - 3, RUE + 3), 0, r(PLACE, BOUT)))
		end
		-- barrage abandonné au milieu de la rue
		local barrage = R * CFrame.new(0, 0, milieu + r(-10, 10))
		for i = -1, 1 do
			if chance(0.75) then
				barriere(f, barrage * CFrame.new(i * 9, 0, r(-1, 1)) * CFrame.Angles(0, math.pi / 2, 0))
			end
		end
		baril(f, barrage * CFrame.new(pick({ -1, 1 }) * r(5, 9), 0, 4))
		-- carrefour du portail : fissures violettes (le portail viendra plus tard)
		local portail = R * CFrame.new(0, 0, (BOUT + FOND) / 2)
		for _ = 1, 4 do
			faille(f, portail * CFrame.Angles(0, r(0, 6.28), 0), r(6, 12), r(0.3, 0.6))
		end
		gravats(f, portail * CFrame.new(0, 0, 8), 12, ri(6, 10), pick(C.beton))
	end)
end

-- 3. Les 4 coins : rangées d'immeubles, ruelles, bloc du coin, murs du fond
for q = 0, 3 do
	morceau("Quartier" .. q, function(f, O)
		local R = O * CFrame.Angles(0, q * math.pi / 2, 0)
		-- dans ce repère : la rue « nord » suit +Z (b) sur le côté x > 0 ; la rue « est » suit +X (a) côté z > 0
		local prof = RANGEE_FIN - RANGEE_A
		local longueur = BOUT - PLACE
		-- rangée A, le long de la rue nord (façade en x = RANGEE_A, de b = BOUT vers b = PLACE)
		rangee(f, R * repere(Vector3.new(RANGEE_A, 0, BOUT), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)), longueur, prof, 24, 46, {
			passage = r(25, 60),
		})
		-- rangée B, le long de la rue est (façade en z = RANGEE_A, de a = PLACE vers a = BOUT)
		rangee(f, R * repere(Vector3.new(PLACE, 0, RANGEE_A), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)), longueur, prof, 24, 46, {
			passage = r(25, 60),
		})
		-- bloc du coin, vu depuis les ruelles : façades en x = RUELLE_FIN et en z = RUELLE_FIN
		local profC = 30
		rangee(f, R * repere(Vector3.new(RUELLE_FIN, 0, FOND), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)), FOND - RUELLE_FIN, profC, 30, 60, {
			faces = { "avant" },
		})
		rangee(f, R * repere(Vector3.new(RUELLE_FIN + profC, 0, RUELLE_FIN), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)), FOND - RUELLE_FIN - profC, profC, 30, 60, {
			faces = { "avant" },
		})
		-- tours au cœur du bloc (silhouette au-dessus des toits)
		for _ = 1, 2 do
			immeuble(f, R * CFrame.new(r(100, 150), 0, r(100, 150)) * CFrame.Angles(0, r(-0.2, 0.2), 0), r(24, 34), r(24, 34), r(66, 96), { faces = { "avant", "gauche" } })
		end
		-- murs du fond, derrière les carrefours des portails (rue nord et rue est)
		rangee(f, R * repere(Vector3.new(0, 0, FOND), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)), RUELLE_FIN, 26, 36, 56, { faces = { "avant" } })
		rangee(f, R * repere(Vector3.new(FOND, 0, RUELLE_FIN), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)), RUELLE_FIN, 26, 36, 56, { faces = { "avant" } })
		-- mur entre le bloc du coin et le mur du fond (ferme l'angle)
		local angle = part(f, Vector3.new(30, 50, 30), R * CFrame.new(RUELLE_FIN + 15, 25, FOND + 13), pick(C.beton), M.Concrete)
		angle.Name = "Angle"
		local angle2 = part(f, Vector3.new(30, 50, 30), R * CFrame.new(FOND + 13, 25, RUELLE_FIN + 15), pick(C.beton), M.Concrete)
		angle2.Name = "Angle"

		-- les deux ruelles : sombres, encombrées, envahies
		for _, ruelle in {
			{ axe = Vector3.new(0, 0, 1), cote = Vector3.new(1, 0, 0) }, -- ruelle nord : x entre RANGEE_FIN et RUELLE_FIN
			{ axe = Vector3.new(1, 0, 0), cote = Vector3.new(0, 0, 1) }, -- ruelle est
		} do
			local mid = (RANGEE_FIN + RUELLE_FIN) / 2
			local function point(le: number, tr: number): CFrame
				local p = ruelle.axe * le + ruelle.cote * (mid + tr)
				return R * CFrame.lookAt(p, p + ruelle.axe)
			end
			local le = PLACE + r(8, 16)
			while le < BOUT do
				local t = rng:NextNumber()
				if t < 0.25 then
					-- benne à ordures rouillée
					part(f, Vector3.new(4, 4.5, 7), point(le, pick({ -1, 1 }) * 2.4) * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, r(-0.2, 0.2), 0), pick(C.rouille), M.CorrodedMetal)
				elseif t < 0.45 then
					-- caisses
					for i = 1, ri(2, 4) do
						local s = r(2.2, 3.4)
						part(f, Vector3.new(s, s, s), point(le + r(-2, 2), pick({ -1, 1 }) * 3.2) * CFrame.new(0, s / 2 + (i > 2 and s or 0), 0) * CFrame.Angles(0, r(0, 1), 0), Color3.fromRGB(78, 62, 44), M.WoodPlanks)
					end
				elseif t < 0.6 then
					-- poutre tombée en travers, au-dessus du passage
					local p = part(f, Vector3.new(1.4, 1.4, 14), point(le, 0) * CFrame.new(0, 7, 0) * CFrame.Angles(0, math.pi / 2, r(-0.35, 0.35)), Color3.fromRGB(60, 46, 40), M.CorrodedMetal)
					p.CanCollide = false
				elseif t < 0.75 then
					toles(f, point(le, 3.4) * CFrame.Angles(0, math.pi / 2, 0), r(6, 10))
				else
					gravats(f, point(le, 0), 3.5, ri(4, 8), pick(C.beton))
				end
				if chance(0.5) then
					buisson(f, point(le + r(-4, 4), pick({ -1, 1 }) * 3.5))
				end
				if chance(0.25) then
					baril(f, point(le + 5, pick({ -1, 1 }) * 3))
				end
				le += r(14, 22)
			end
			-- lumière froide au milieu de la ruelle (une ampoule nue)
			local lampe = part(f, Vector3.new(0.6, 0.6, 0.6), point((PLACE + BOUT) / 2, 4.4) * CFrame.new(0, 12, 0), Color3.fromRGB(200, 220, 255), M.Neon)
			deco(lampe)
			lumiere(lampe, Color3.fromRGB(170, 200, 255), 24, 1)
		end
	end)
end

-- 4. Horizon : silhouettes de tours en ruine, et la faille dans le ciel
morceau("Horizon", function(f, O)
	for i = 1, 36 do
		local a = i / 36 * math.pi * 2 + r(-0.05, 0.05)
		local d = r(250, 420)
		local w = r(20, 50)
		local h = r(50, 170)
		local c = O * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -d)
		local p = part(f, Vector3.new(w, h, w), c * CFrame.new(0, h / 2, 0), Color3.fromRGB(34, 33, 38), M.Concrete)
		p.CastShadow = false
		p.CanQuery = false
		-- sommet cassé
		local s = part(f, Vector3.new(w * 0.5, r(8, 25), w * 0.7), c * CFrame.new(r(-w / 4, w / 4), h + 6, 0) * CFrame.Angles(0, 0, r(-0.4, 0.4)), Color3.fromRGB(34, 33, 38), M.Concrete)
		s.CastShadow = false
		s.CanQuery = false
	end
	-- la faille violette, symbole du jeu : une grande déchirure verticale dans le ciel, au nord
	faille_ciel(f, O)
	-- cendres qui tombent doucement au-dessus de la place
	local zoneCendres = part(f, Vector3.new(300, 1, 300), O * CFrame.new(0, 70, 0), Color3.new(), M.SmoothPlastic)
	zoneCendres.Name = "Cendres"
	zoneCendres.Transparency = 1
	deco(zoneCendres)
	local cendres = Instance.new("ParticleEmitter")
	cendres.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	cendres.Color = ColorSequence.new(Color3.fromRGB(170, 160, 160))
	cendres.LightEmission = 0
	cendres.Size = NumberSequence.new(0.25)
	cendres.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.3), NumberSequenceKeypoint.new(1, 1) })
	cendres.Lifetime = NumberRange.new(10, 14)
	cendres.Rate = 40
	cendres.Speed = NumberRange.new(4, 7)
	cendres.EmissionDirection = Enum.NormalId.Bottom
	cendres.SpreadAngle = Vector2.new(20, 20)
	cendres.Acceleration = Vector3.new(1.5, 0, 0.8)
	cendres.Parent = zoneCendres
end)

-- 5. Limites invisibles, repères de jeu, ambiance
morceau("Jeu", function(f, O)
	for q = 0, 3 do
		local R = O * CFrame.Angles(0, q * math.pi / 2, 0)
		local mur = part(f, Vector3.new(LIMITE * 2 + 4, 120, 4), R * CFrame.new(0, 60, LIMITE + 2), Color3.new(), M.SmoothPlastic)
		mur.Name = "MurInvisible"
		mur.Transparency = 1
		mur.CanQuery = false
		mur.CastShadow = false
	end
	local plafond = part(f, Vector3.new(LIMITE * 2, 2, LIMITE * 2), O * CFrame.new(0, 90, 0), Color3.new(), M.SmoothPlastic)
	plafond.Name = "PlafondInvisible"
	plafond.Transparency = 1
	plafond.CanQuery = false
	plafond.CastShadow = false

	-- points d'apparition des ennemis : un par carrefour de portail
	local points = dossier("SpawnPoints", f)
	local noms = { "PortailNord", "PortailEst", "PortailSud", "PortailOuest" }
	for q = 0, 3 do
		local R = O * CFrame.Angles(0, q * math.pi / 2, 0)
		local p = part(points, Vector3.new(4, 1, 4), R * CFrame.new(0, 0.5, (BOUT + FOND) / 2), C.faille, M.SmoothPlastic)
		p.Name = noms[q + 1]
		p.Transparency = 1
		deco(p)
	end
	-- arrivée des joueurs (le largage du vaisseau visera ce point)
	local arrivee = part(f, Vector3.new(6, 1, 6), O * CFrame.new(0, 0.5, PLACE - 20), Color3.new(1, 1, 1), M.SmoothPlastic)
	arrivee.Name = "PlayerSpawn"
	arrivee.Transparency = 1
	deco(arrivee)
	f.Name = "Jeu"
end)

-- L'ambiance de la map (crépuscule violet), rangée sans être appliquée : Lighting est commun
-- à toute la place. tools/map/ambiance.luau l'applique ou remet l'éclairage de l'Archipel.
-- Attributs = propriétés de Lighting ; enfants = effets copiés dans Lighting.
local ambiance = Instance.new("Configuration")
ambiance.Name = "Ambiance"
ambiance:SetAttribute("ClockTime", 17.55)
ambiance:SetAttribute("Brightness", 1.9) -- un peu moins de lumière : les nuages noirs la bloquent
ambiance:SetAttribute("ExposureCompensation", 0.15)
ambiance:SetAttribute("Ambient", Color3.fromRGB(96, 78, 108))
ambiance:SetAttribute("OutdoorAmbient", Color3.fromRGB(150, 122, 160))
ambiance:SetAttribute("EnvironmentDiffuseScale", 0.5)
ambiance:SetAttribute("EnvironmentSpecularScale", 0.5)
local atmo = Instance.new("Atmosphere")
atmo.Density = 0.45
atmo.Offset = 0.3
atmo.Color = Color3.fromRGB(118, 66, 100)
atmo.Decay = Color3.fromRGB(86, 30, 70)
atmo.Glare = 0
atmo.Haze = 2.6
atmo.Parent = ambiance
local cc = Instance.new("ColorCorrectionEffect")
cc.Saturation = -0.18
cc.Contrast = 0.1
cc.Brightness = 0.02
cc.TintColor = Color3.fromRGB(255, 228, 236)
cc.Parent = ambiance
local ciel = Instance.new("Sky")
ciel.CelestialBodiesShown = false -- pas de soleil ni de lune : seule la faille éclaire le ciel
ciel.StarCount = 1500
ciel.Parent = ambiance
-- nuages noirs qui couvrent le ciel (copiés dans Workspace.Terrain, pas dans Lighting)
local nuages = Instance.new("Clouds")
nuages.Cover = 0.78
nuages.Density = 0.75
nuages.Color = Color3.fromRGB(34, 28, 38)
nuages.Parent = ambiance
local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.9
bloom.Size = 28
bloom.Threshold = 0.85
bloom.Parent = ambiance
ambiance.Parent = ville

local n = 0
for _, d in ville:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return "VilleEnvahie construite : " .. n .. " pièces"