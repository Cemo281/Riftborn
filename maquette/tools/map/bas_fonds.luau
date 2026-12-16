assert(game.PlaceId==0 and (workspace:FindFirstChild("NexusBlockout") or game.ServerStorage:FindFirstChild("NexusBlockout")) and not workspace:FindFirstChild("Nexus"))
local kit=game.ServerStorage.DecorModels.Nexus
for _,p in kit:GetDescendants() do
 if p.Name=="PreviewPivot" then
 local m=p.Parent
 if m:FindFirstChild("Ancres") and m.Name:match("Usine") then m.PrimaryPart=m.Ancres else m.WorldPivot=p.Value end
 p:Destroy()
 end
end
local plan=workspace:FindFirstChild("NexusBlockout") or game.ServerStorage.NexusBlockout
local preview=Instance.new("Model")
preview.Name="BasFonds"
local decor=preview
local function morceau(nom,build)
 local f=Instance.new("Model")
 f.Name=nom
 build(f)
 f.Parent=preview
end
local normal
local CENTRE_POS=Vector3.zero
local GRAINE = 11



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


local function bruler(n: number)
	for _ = 1, n do
		rngD:NextNumber()
	end
end
local rngS = Random.new(GRAINE * 7)
local function sr(a: number, b: number): number
	return rngS:NextNumber(a, b)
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


local function couronne(parent, cf: CFrame, rIn: number, rOut: number, yTop: number, epaisseur: number, n: number, color: Color3, material: Enum.Material?)
	local largeur = 2 * rOut * math.tan(math.pi / n) + 0.2
	for i = 0, n - 1 do
		local a = i * 2 * math.pi / n
		part(parent, Vector3.new(largeur, epaisseur, rOut - rIn), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, yTop - epaisseur / 2, -(rIn + rOut) / 2), color, material)
	end
end


local function cercleNeon(parent, cf: CFrame, rayon: number, epaisseur: number, n: number, color: Color3, a0: number?, a1: number?)
	local debut, fin = a0 or 0, a1 or 2 * math.pi
	local pasA = (fin - debut) / n
	local longueur = 2 * rayon * math.tan(pasA / 2) + 0.05
	for i = 0, n - 1 do
		local a = debut + (i + 0.5) * pasA
		neon(parent, Vector3.new(longueur, epaisseur, epaisseur), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -rayon), color)
	end
end


local function gardeCorps(parent, a: Vector3, b: Vector3, couleur: Color3?)
	local d = b - a
	local L = d.Magnitude
	local cf = CFrame.lookAt(CENTRE_POS + a, CENTRE_POS + b) * CFrame.new(0, 0, -L / 2)

	local barriere = part(parent, Vector3.new(0.6, 3, L), cf * CFrame.new(0, 1.5, 0), C.metal, M.Metal)
	barriere.Transparency = 1
	barriere.CastShadow = false
	local _ = couleur
	deco(part(parent, Vector3.new(0.3, 0.3, L), cf * CFrame.new(0, 3, 0), C.metalUse, M.Metal))
	deco(part(parent, Vector3.new(0.2, 0.2, L), cf * CFrame.new(0, 1.4, 0), C.metal, M.Metal))
	local n = math.max(1, math.floor(L / 6))
	for i = 0, n do
		local z = -L / 2 + i * L / n
		deco(part(parent, Vector3.new(0.5, 3, 0.5), cf * CFrame.new(0, 1.5, z), C.metal, M.Metal))
	end
end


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
	tag(p, "NexusGresille", { Frequence = 0.35 })
	return p
end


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
	return p
end



C.beton = hex("3A3D45")
C.betonSombre = hex("2C2E35")
C.trottoir = hex("BDB8AE")
C.asphalte = hex("1C1D23")


C.dallage = hex("A9A49B")
C.dallageClair = hex("C8C2B6")
C.allee = hex("CDB99A")
C.bordure = hex("E4DFD5")
C.herbe = hex("5E8A45")
C.feuillage = hex("6F9E4E")
C.tronc = hex("5A4433")
C.vitre = hex("12101A")
C.rose = hex("FF4FD8")
C.chaud = hex("E8A05A")
C.bois = hex("4A3A2E")
local BETONS = { hex("3A3F4A"), hex("2F3440"), hex("474B52"), hex("3E3A44"), hex("4A4038"), hex("35413F"), hex("50464A") }
local FENETRES = { C.chaud, C.chaud, C.chaud, C.cyan, C.rose, hex("9FE8C8") }

local FENETRES_NUIT = { hex("DCEBFF"), hex("DCEBFF"), C.rose, C.cyan, C.chaud, hex("B07CFF") }
local TOLES = { hex("3A2C2A"), hex("2E333B"), hex("2C3636"), hex("383024") }
local BACHES = { hex("6B3A4A"), hex("2F5A66"), hex("6A5A3A"), hex("4A3466"), hex("3A5A44"), hex("5A5F6A") }
local NEONS = { C.rose, C.cyan, C.neon, C.failleIntense, C.chaud }
local MOTS = { "NOUILLES", "PIÈCES", "SOUPE", "BATTERIES", "PUCES", "THÉ", "BROCHETTES", "ÉCHANGE", "RÉPARE", "DORTOIR", "CLINIQUE", "PRÊTS", "BAR", "JEUX", "HÔTEL", "CRÉDITS", "IMPLANTS", "EAU" }
local TAGS = { "LIBRES", "LA FAILLE MENT", "∆ RIFT ∆", "PAS DE RETOUR", "ZONE 9", "ON SURVIT", "BAS-NEXUS", "ILS NOUS OUBLIENT" }
local function au(liste)
	return liste[rngD:NextInteger(1, #liste)]
end


local ENT = Vector3.new(-90, 0, 85)


local function panneau(parent, texte: string, cf: CFrame, l: number, h: number, couleur: Color3, gresille: boolean?): Part
	local p = part(parent, Vector3.new(l, h, 0.25), cf, hex("120E18"), M.SmoothPlastic)
	deco(p)
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Brightness = 2.5
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.Michroma
	t.Text = texte
	t.TextScaled = true
	t.TextColor3 = couleur
	t.Parent = gui

	local dos = gui:Clone()
	dos.Face = Enum.NormalId.Back
	dos.Parent = p
	if gresille then
		tag(p, "NexusGresille", { Frequence = dr(0.3, 1) })
	end
	return p
end


local function enseigneVerticale(parent, texte: string, cf: CFrame, h: number, couleur: Color3)
	local p = part(parent, Vector3.new(0.5, h, 2.6), cf, hex("120E18"), M.SmoothPlastic)
	deco(p)
	local lettres = {}
	for _, c in utf8.codes(texte) do
		table.insert(lettres, utf8.char(c))
	end
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.LightInfluence = 0
		gui.Brightness = 2.5
		gui.Parent = p
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.Michroma
		t.Text = table.concat(lettres, "\n")
		t.TextScaled = true
		t.TextColor3 = couleur
		t.Parent = gui
	end
	if dchance(0.4) then
		tag(p, "NexusGresille", { Frequence = dr(0.3, 1.2) })
	end
end


local function graffiti(parent, cf: CFrame, texte: string)
	local p = part(parent, Vector3.new(7, 2.6, 0.05), cf, C.holo, M.SmoothPlastic)
	p.Transparency = 1
	deco(p)
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 1
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.PermanentMarker
	t.Text = texte
	t.TextScaled = true
	t.TextColor3 = au({ C.rose, C.cyan, hex("E8E04A"), hex("E86A4A"), C.holo })
	t.Rotation = dr(-6, 6)
	t.Parent = gui
end


local function brasero(parent, x: number, z: number)
	cylindre(parent, 3, 2.2, P(x, 1.5, z), hex("3A2A24"), M.Metal)
	local foyer = part(parent, Vector3.new(1.6, 0.4, 1.6), P(x, 3.1, z), C.orange, M.Neon)
	deco(foyer)
	local feu = Instance.new("Fire")
	feu.Size = 4
	feu.Heat = 7
	feu.Color = C.orange
	feu.SecondaryColor = hex("FF3B1A")
	feu.Parent = foyer
	lumiere(foyer, C.orange, 18, 2)
end


local function caisseBois(parent, cf: CFrame, t: number)
	return part(parent, Vector3.new(t, t * 0.8, t), cf, C.bois, M.WoodPlanks)
end
local function sac(parent, x: number, z: number)
	local p = part(parent, Vector3.new(dr(1.6, 2.4), dr(1.2, 1.8), dr(1.6, 2.4)), P(x, 0.6, z) * CFrame.Angles(0, dr(0, 3), 0), hex("17171C"), M.Plastic)
	p.Shape = Enum.PartType.Ball
	deco(p, true)
end


local function abri(parent, cf: CFrame)
	local m = modele(parent, "Abri")
	for s = -1, 1, 2 do
		part(m, Vector3.new(0.3, 3.4, 0.3), cf * CFrame.new(s * 3, 1.7, -2.6), C.metalUse, M.Metal)
	end
	deco(part(m, Vector3.new(7, 0.1, 6), cf * CFrame.new(0, 4.1, -0.4) * CFrame.Angles(math.rad(-14), 0, 0), au(BACHES), M.Fabric), true)
	deco(part(m, Vector3.new(3, 0.5, 5), cf * CFrame.new(-1.4, 0.25, 0), hex("5A5550"), M.Fabric))
	part(m, Vector3.new(2.2, 1.8, 1.8), cf * CFrame.new(2, 0.9, 1) * CFrame.Angles(0, dr(-0.3, 0.3), 0), hex("6A5A40"), M.Cardboard)
	part(m, Vector3.new(1.6, 1.2, 1.4), cf * CFrame.new(2.2, 2.4, 1) * CFrame.Angles(0, dr(-0.3, 0.3), 0), hex("6A5A40"), M.Cardboard)
	if dchance(0.5) then
		local l = neon(m, Vector3.new(0.4, 0.5, 0.4), cf * CFrame.new(0.6, 3.3, -1.5), C.chaud)
		lumiere(l, C.chaud, 9, 1)
	end
end


local function epave(parent, cf: CFrame)
	local m = modele(parent, "Epave")
	local teinte = au({ hex("2E3440"), hex("3A2626"), hex("26302C"), hex("3A3426") })
	part(m, Vector3.new(5, 1.8, 11), cf * CFrame.new(0, 1.9, 0), teinte, M.Metal)
	part(m, Vector3.new(4.4, 1.6, 5), cf * CFrame.new(0, 3.6, 0.8), teinte, M.Metal)
	deco(part(m, Vector3.new(4.5, 1.1, 4.6), cf * CFrame.new(0, 3.6, 0.8), C.vitre, M.Glass))
	for s = -1, 1, 2 do
		part(m, Vector3.new(1.5, 1, 1.5), cf * CFrame.new(s * 1.6, 0.5, -3.5), hex("55555A"), M.Concrete)
		part(m, Vector3.new(1.5, 1, 1.5), cf * CFrame.new(s * 1.6, 0.5, 3.5), hex("55555A"), M.Concrete)
	end
end


local function cable(parent, a: Vector3, b: Vector3, fleche: number)
	local n = 6
	local function pt(t: number): Vector3
		return a:Lerp(b, t) - Vector3.new(0, fleche * 4 * t * (1 - t), 0)
	end
	for i = 0, n - 1 do
		local p0, p1 = pt(i / n), pt((i + 1) / n)
		deco(part(parent, Vector3.new(0.12, 0.12, (p1 - p0).Magnitude + 0.05), CFrame.lookAt((p0 + p1) / 2, p1), hex("0E0E12"), M.SmoothPlastic))
	end
	if dchance(0.3) then
		local couleur = au({ C.rose, C.chaud, C.cyan })
		for _, t in { 0.25, 0.5, 0.75 } do
			local l = neon(parent, Vector3.new(0.7, 0.9, 0.7), CFrame.new(pt(t) - Vector3.new(0, 0.6, 0)), couleur)
			l.Shape = Enum.PartType.Ball
		end
	end
end




local rngP = Random.new(GRAINE * 13)
local function pr(a: number, b: number): number
	return rngP:NextNumber(a, b)
end
local function pau(liste)
	return liste[rngP:NextInteger(1, #liste)]
end
local PUBS = {
	{ titre = "KAIRO", slogan = "L'ÉNERGIE DE LA FAILLE", kana = "カイロ", c1 = "FF2FB4", c2 = "5A1AFF", texte = "FFFFFF", icone = "●", police = Enum.Font.GothamBlack },
	{ titre = "NEURO+", slogan = "VOIS PLUS LOIN", kana = "ニューロ", c1 = "00E5FF", c2 = "0B2A8A", texte = "FFFFFF", icone = "◉", police = Enum.Font.Michroma },
	{ titre = "SOMA", slogan = "DORS SANS RÊVES", kana = "ソーマ", c1 = "B07CFF", c2 = "1A0F5A", texte = "F2E8FF", icone = "☾", police = Enum.Font.Sarpanch },
	{ titre = "RAMEN 24/24", slogan = "BOUILLON VÉRITABLE", kana = "ラーメン", c1 = "FF7A2F", c2 = "B0102A", texte = "FFF4D6", icone = "◒", police = Enum.Font.GothamBlack },
	{ titre = "KUROGANE", slogan = "CRÉDITS EN 3 MINUTES", kana = "クロガネ", c1 = "FFC83A", c2 = "5A2A00", texte = "1A1000", icone = "¥", police = Enum.Font.Oswald },
	{ titre = "HOLO-AMI", slogan = "TU N'ES PLUS SEUL", kana = "ホロ", c1 = "FF6FD8", c2 = "2AD4FF", texte = "FFFFFF", icone = "♥", police = Enum.Font.Sarpanch },
	{ titre = "ORBITAL", slogan = "QUITTEZ LE NEXUS", kana = "オービタル", c1 = "5CE1FF", c2 = "3A1A8A", texte = "FFFFFF", icone = "◐", police = Enum.Font.Michroma },
	{ titre = "VOLT", slogan = "BATTERIES SANS FIN", kana = "ボルト", c1 = "B6FF3A", c2 = "0A4A2A", texte = "0A1A0A", icone = "ϟ", police = Enum.Font.GothamBlack },
	{ titre = "SYNTH·EAU", slogan = "PURE À 99 %", kana = "シンセ", c1 = "7FE8FF", c2 = "0A5A8A", texte = "FFFFFF", icone = "◆", police = Enum.Font.Oswald },
	{ titre = "ZEN-9", slogan = "LE CALME EN GÉLULE", kana = "ゼン", c1 = "FF3B5C", c2 = "3A0A2A", texte = "FFFFFF", icone = "✚", police = Enum.Font.Arcade },

	{ titre = "MIRAI MOTORS", slogan = "ROULEZ AU-DESSUS DES TOITS", kana = "ミライ", c1 = "FF4F4F", c2 = "2A0A4A", texte = "FFFFFF", icone = "▲", police = Enum.Font.Michroma },
	{ titre = "AKANE TÉLÉCOM", slogan = "TOUJOURS CONNECTÉ", kana = "アカネ", c1 = "FF2F6F", c2 = "1A1A4A", texte = "FFFFFF", icone = "◎", police = Enum.Font.Oswald },
	{ titre = "SUSHI-GLOW", slogan = "FRAIS DEPUIS CE MATIN", kana = "スシ", c1 = "FF9A3F", c2 = "3A1A0A", texte = "FFF4D6", icone = "◈", police = Enum.Font.Sarpanch },
	{ titre = "NOVA RÊVE", slogan = "DES RÊVES SUR MESURE", kana = "ノヴァ", c1 = "9A7CFF", c2 = "0A1A4A", texte = "FFFFFF", icone = "✦", police = Enum.Font.Sarpanch },
	{ titre = "CHROME+", slogan = "UN BRAS NEUF EN 1 HEURE", kana = "クローム", c1 = "C8D8E8", c2 = "2A3A4A", texte = "0A1420", icone = "⬢", police = Enum.Font.GothamBlack },
	{ titre = "LUCKY 88", slogan = "LA CHANCE EST ICI", kana = "ラッキー", c1 = "FFD03A", c2 = "8A0A2A", texte = "FFFFFF", icone = "★", police = Enum.Font.Arcade },
	{ titre = "PURE AIR", slogan = "RESPIREZ ENFIN", kana = "エア", c1 = "7AFFD8", c2 = "0A3A3A", texte = "06201A", icone = "○", police = Enum.Font.Michroma },
	{ titre = "TAKO BAR", slogan = "OUVERT TOUTE LA NUIT", kana = "タコ", c1 = "FF5FA0", c2 = "2A0A3A", texte = "FFFFFF", icone = "♪", police = Enum.Font.GothamBlack },
	{ titre = "SÉCU-9", slogan = "VOTRE VIE PROTÉGÉE", kana = "セキュ", c1 = "5CE1FF", c2 = "0A0A1A", texte = "FFFFFF", icone = "■", police = Enum.Font.Oswald },
	{ titre = "KIBO CLINIQUE", slogan = "SOINS À CRÉDIT", kana = "キボ", c1 = "6AFF8A", c2 = "0A2A1A", texte = "06200E", icone = "✚", police = Enum.Font.Michroma },
}

local paquetPubs: { number } = {}
local function prochainePub()
	if #paquetPubs == 0 then
		for i = 1, #PUBS do
			table.insert(paquetPubs, rngP:NextInteger(1, #paquetPubs + 1), i)
		end
	end
	return PUBS[table.remove(paquetPubs)]
end
local MAX_LUMIERES_PUB = 40
local nbLumieresPub = 0

local function texte(parent: Instance, t: string, pos: UDim2, taille: UDim2, couleur: Color3, police: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = taille
	l.Font = police
	l.Text = t
	l.TextScaled = true
	l.TextColor3 = couleur
	l.Parent = parent
	return l
end






local function cadreCouleur(parent: Instance, pos: UDim2, taille: UDim2, couleur: Color3, transp: number?): Frame
	local b = Instance.new("Frame")
	b.Position = pos
	b.Size = taille
	b.BackgroundColor3 = couleur
	b.BackgroundTransparency = transp or 0
	b.BorderSizePixel = 0
	b.Parent = parent
	return b
end
local function contenuPub(gui: SurfaceGui, pub, vertical: boolean)
	local c1, c2 = hex(pub.c1), hex(pub.c2)
	local couleurTexte = hex(pub.texte)
	local couleurTitre = couleurTexte
	local fondStyle = rngP:NextInteger(1, 3)
	local fond = cadreCouleur(gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.new(1, 1, 1))
	if fondStyle == 1 then
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(c1, c2)
		g.Rotation = vertical and 90 or pr(-35, 35)
		g.Parent = fond
	elseif fondStyle == 2 then
		fond.BackgroundColor3 = c2
		if vertical then
			cadreCouleur(fond, UDim2.fromScale(0, 0.62), UDim2.fromScale(1, 0.38), c1, 0.15)
		else
			cadreCouleur(fond, UDim2.fromScale(0, 0), UDim2.fromScale(0.32, 1), c1, 0.15)
		end
		couleurTexte = Color3.new(1, 1, 1)
		couleurTitre = Color3.new(1, 1, 1)
	else
		fond.BackgroundColor3 = hex("0A0A14")
		for k = 1, 9 do
			cadreCouleur(fond, UDim2.fromScale(k / 10, 0), UDim2.new(0, 1, 1, 0), c1, 0.85)
			cadreCouleur(fond, UDim2.fromScale(0, k / 10), UDim2.new(1, 0, 0, 1), c1, 0.85)
		end
		couleurTexte = Color3.new(1, 1, 1)
		couleurTitre = c1
	end
	local bord = Instance.new("UIStroke")
	bord.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bord.Color = if fondStyle == 3 then c1 else Color3.new(1, 1, 1)
	bord.Thickness = if fondStyle == 3 then 6 else 4
	bord.Transparency = 0.3
	bord.Parent = fond
	for i = 1, 8 do
		cadreCouleur(fond, UDim2.fromScale(0, i / 9), UDim2.new(1, 0, 0.015, 0), Color3.new(0, 0, 0), 0.82)
	end
	local function pastille(pos: UDim2, taille: number)
		local rond = cadreCouleur(fond, pos, UDim2.fromScale(taille, taille), c2)
		rond.AnchorPoint = Vector2.new(0.5, 0.5)
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1
		ratio.DominantAxis = vertical and Enum.DominantAxis.Width or Enum.DominantAxis.Height
		ratio.Parent = rond
		local coin = Instance.new("UICorner")
		coin.CornerRadius = UDim.new(0.5, 0)
		coin.Parent = rond
		local anneau = Instance.new("UIStroke")
		anneau.Color = c1
		anneau.Thickness = 3
		anneau.Parent = rond
		texte(rond, pub.icone, UDim2.fromScale(0.15, 0.15), UDim2.fromScale(0.7, 0.7), c1, Enum.Font.GothamBlack)
	end
	local function colonneKana(pos: UDim2, taille: UDim2, couleur: Color3)
		local lettres = {}
		for _, c in utf8.codes(pub.kana) do
			table.insert(lettres, utf8.char(c))
		end
		texte(fond, table.concat(lettres, "\n"), pos, taille, couleur, Enum.Font.GothamBlack)
	end
	if vertical then
		if rngP:NextNumber() < 0.5 then
			colonneKana(UDim2.fromScale(0.1, 0.03), UDim2.fromScale(0.8, 0.55), couleurTexte)
			pastille(UDim2.fromScale(0.5, 0.7), 0.55)
			texte(fond, pub.titre, UDim2.fromScale(0.05, 0.82), UDim2.fromScale(0.9, 0.1), couleurTitre, pub.police)
			texte(fond, pub.slogan, UDim2.fromScale(0.05, 0.92), UDim2.fromScale(0.9, 0.05), couleurTexte, Enum.Font.GothamBold)
		else
			local bandeau = cadreCouleur(fond, UDim2.fromScale(0, 0.04), UDim2.fromScale(1, 0.16), c2, 0.1)
			texte(bandeau, pub.titre, UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.8), if fondStyle == 3 then c1 else Color3.new(1, 1, 1), pub.police)
			pastille(UDim2.fromScale(0.5, 0.42), 0.75)
			texte(fond, pub.kana, UDim2.fromScale(0.08, 0.66), UDim2.fromScale(0.84, 0.12), couleurTexte, Enum.Font.GothamBlack)
			texte(fond, pub.slogan, UDim2.fromScale(0.06, 0.82), UDim2.fromScale(0.88, 0.12), couleurTexte, Enum.Font.GothamBold)
		end
	else
		local mise = rngP:NextInteger(1, 4)
		if mise == 1 or mise == 2 then
			local gauche = mise == 1
			pastille(UDim2.fromScale(gauche and 0.17 or 0.83, 0.5), 0.7)
			local x = gauche and 0.34 or 0.04
			texte(fond, pub.titre, UDim2.fromScale(x, 0.1), UDim2.fromScale(0.62, 0.45), couleurTitre, pub.police)
			texte(fond, pub.slogan, UDim2.fromScale(x, 0.58), UDim2.fromScale(0.62, 0.17), couleurTexte, Enum.Font.GothamBold)
			texte(fond, pub.kana, UDim2.fromScale(x, 0.78), UDim2.fromScale(0.35, 0.14), couleurTexte, Enum.Font.GothamBold).TextTransparency = 0.3
		elseif mise == 3 then
			texte(fond, pub.kana, UDim2.fromScale(0.05, 0.05), UDim2.fromScale(0.3, 0.16), couleurTexte, Enum.Font.GothamBold).TextTransparency = 0.25
			texte(fond, pub.titre, UDim2.fromScale(0.06, 0.2), UDim2.fromScale(0.88, 0.48), couleurTitre, pub.police)
			local bandeau = cadreCouleur(fond, UDim2.fromScale(0, 0.72), UDim2.fromScale(1, 0.2), c1, 0.05)
			texte(bandeau, pub.icone .. "  " .. pub.slogan .. "  " .. pub.icone, UDim2.fromScale(0.04, 0.12), UDim2.fromScale(0.92, 0.76), c2, Enum.Font.GothamBold)
		else
			cadreCouleur(fond, UDim2.fromScale(0, 0), UDim2.fromScale(0.24, 1), c2, 0.05)
			colonneKana(UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.16, 0.88), c1)
			texte(fond, pub.titre, UDim2.fromScale(0.28, 0.12), UDim2.fromScale(0.68, 0.42), couleurTitre, pub.police)
			texte(fond, pub.slogan, UDim2.fromScale(0.28, 0.58), UDim2.fromScale(0.68, 0.16), couleurTexte, Enum.Font.GothamBold)
			pastille(UDim2.fromScale(0.86, 0.84), 0.2)
		end
	end
end



local function ecranPub(parent: Instance, cf: CFrame, l: number, h: number, eclaire: boolean): Part
	local info = prochainePub()
	local ecran = part(parent, Vector3.new(l, h, 0.2), cf, hex("0A0A10"), M.SmoothPlastic)
	ecran.Name = "Pub"
	deco(ecran)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = math.clamp(320 / math.max(l, h), 3, 40)
	gui.LightInfluence = 0
	gui.Brightness = pr(0.55, 0.8)
	gui.Parent = ecran
	contenuPub(gui, info, h > l * 1.3)
	if eclaire and nbLumieresPub < MAX_LUMIERES_PUB then
		nbLumieresPub += 1
		local lum = Instance.new("SurfaceLight")
		lum.Face = Enum.NormalId.Front
		lum.Color = hex(info.c1)
		lum.Range = math.clamp(math.max(l, h) * 1.3, 12, 30)
		lum.Brightness = 1.2
		lum.Angle = 80
		lum.Shadows = false
		lum.Parent = ecran
	end
	if rngP:NextNumber() < 0.1 then
		tag(ecran, "NexusGresille", { Frequence = pr(0.2, 0.5) })
	end
	return ecran
end




local SUPPORTS_PUB = game:GetService("ServerStorage").DecorModels.Nexus.Pubs
local ECRANS_PUB = {
	Pub_Facade1 = { 8, 4.4, 1.05 },
	Pub_Facade2 = { 8, 10.2, 1.05 },
	Pub_Banniere = { 3.6, 15, 1.05 },
	Pub_Toit = { 16, 9, 0 },
	Pub_Geant = { 14, 24, 2.1 },
}
local Z_ECRAN_TOIT = 9
local function posePub(parent: Instance, nom: string, cf: CFrame, largeur: number?, echelle: number?, eclaire: boolean): Model
	local support = SUPPORTS_PUB[nom]:Clone()
	local e = ECRANS_PUB[nom]
	local sx = if largeur then largeur / e[1] else 1
	if sx ~= 1 then
		for _, p in support:GetChildren() do
			if p:IsA("BasePart") then
				local loc = support:GetPivot():ToObjectSpace(p.CFrame)
				p.Size = Vector3.new(p.Size.X * sx, p.Size.Y, p.Size.Z)
				p.CFrame = support:GetPivot() * (CFrame.new(loc.X * sx, loc.Y, loc.Z) * loc.Rotation)
			end
		end
	end
	if echelle and echelle ~= 1 then
		support:ScaleTo(echelle)
	end
	local k = echelle or 1
	support:PivotTo(cf)
	support.Parent = parent
	local centre = if nom == "Pub_Toit" then cf * CFrame.new(0, Z_ECRAN_TOIT * k, 0.05 * k) else cf * CFrame.new(0, 0, 0.05 * k)
	ecranPub(support, centre, e[1] * sx * k, e[2] * k, eclaire)
	return support
end

local PORTAILS = {
	{ id = "TempleGele", x = -66, ouvert = false },
	{ id = "VilleEnvahie", x = -22, ouvert = true },
	{ id = "NeoShibuya", x = 22, ouvert = false },
	{ id = "CoeurDeLaFaille", x = 66, ouvert = false },
}
local Z_PORTAIL = -115
local Y_TERRASSE = 6
local Y_ESTRADE = Y_TERRASSE + 1.5
local Y_ANNEAU = Y_ESTRADE + 10.5

morceau("Portes", function(f)

	part(f, Vector3.new(184, 10, 46), P(0, Y_TERRASSE - 5, -117), hex("8A919C"), M.DiamondPlate).Name = "Terrasse"

	gardeCorps(f, Vector3.new(-92, Y_TERRASSE, -94.5), Vector3.new(-15, Y_TERRASSE, -94.5), C.neon)
	gardeCorps(f, Vector3.new(15, Y_TERRASSE, -94.5), Vector3.new(92, Y_TERRASSE, -94.5), C.neon)
	gardeCorps(f, Vector3.new(-91.5, Y_TERRASSE, -94.5), Vector3.new(-91.5, Y_TERRASSE, -140), C.neon)
	gardeCorps(f, Vector3.new(91.5, Y_TERRASSE, -94.5), Vector3.new(91.5, Y_TERRASSE, -140), C.neon)

	for i = -4, 4 do
		local x = i * 20
		local h = 26 + ((i * 7) % 5) * 3
		part(f, Vector3.new(6, h, 4), P(x, Y_TERRASSE + h / 2, -139), C.pierre, M.Slate)
		deco(part(f, Vector3.new(4, 3, 3), P(x + dr(-1, 1), Y_TERRASSE + h + 1, -139) * CFrame.Angles(dr(-0.4, 0.4), 0, dr(-0.5, 0.5)), C.pierreClaire, M.Slate))
	end
	for i = -4, 3 do
		local x = i * 20 + 10
		if i ~= -2 then
			part(f, Vector3.new(14, 4, 4), P(x, Y_TERRASSE + 24, -139), C.pierre, M.Slate)
		else
			deco(part(f, Vector3.new(14, 4, 4), P(x, Y_TERRASSE + 2.5, -134) * CFrame.Angles(0.1, 0.25, 0.32), C.pierre, M.Slate), true)
		end
	end
	for _, info in PORTAILS do
		local p = modele(f, info.id)
		local allume = info.ouvert and C.neon or C.eteint

		local cfE = P(info.x, Y_TERRASSE + 0.75, Z_PORTAIL - 3)
		for k = 0, 3 do
			part(p, Vector3.new(22 * math.tan(math.pi / 8) + 0.1, 1.5, 22), cfE * CFrame.Angles(0, k * math.pi / 4, 0), C.metal, M.DiamondPlate)
		end
		cercleNeon(p, cfE * CFrame.new(0, 0.77, 0) * CFrame.Angles(0, math.pi / 8, 0), 10.6, 0.2, 8, allume)

		for s = -1, 1, 2 do
			part(p, Vector3.new(3, 4, 4), P(info.x + s * 8.5, Y_ESTRADE + 2, Z_PORTAIL) * CFrame.Angles(0, 0, s * 0.35), C.metal, M.Metal)
		end

		local cfA = P(info.x, Y_ANNEAU, Z_PORTAIL) * CFrame.Angles(math.rad(90), 0, 0)
		for k = 0, 23 do
			local a = k * 2 * math.pi / 24
			part(p, Vector3.new(2.9, 2, 2.4), cfA * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -9), k % 2 == 0 and C.metal or C.metalUse, M.Metal)
			if k % 6 == 0 then
				part(p, Vector3.new(1.4, 2.6, 3.6), cfA * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -10.6), C.metal, M.Metal)
			end
		end
		cercleNeon(p, cfA * CFrame.new(0, 1.25, 0), 10, 0.35, 24, allume)
		cercleNeon(p, cfA * CFrame.new(0, -1.25, 0), 10, 0.35, 24, allume)

		local interieur = modele(p, "AnneauInterieur")
		cercleNeon(interieur, cfA, 8, 0.6, 24, info.ouvert and C.faille or C.eteint)
		for k = 0, 5 do
			neon(interieur, Vector3.new(0.5, 0.7, 1.6), cfA * CFrame.Angles(0, k * math.pi / 3, 0) * CFrame.new(0, 0, -7.4), info.ouvert and C.cyan or C.eteint)
		end
		interieur.WorldPivot = P(info.x, Y_ANNEAU, Z_PORTAIL)
		tag(interieur, "NexusTourne", { Vitesse = info.ouvert and -40 or -6, Axe = "Z" })

		local surface = cylindre(p, 0.4, 15.5, cfA, info.ouvert and C.faille or C.vide, info.ouvert and M.Neon or M.Glass)
		deco(surface)
		surface.Name = "Surface"
		if info.ouvert then
			surface.Transparency = 0.15
			lumiere(surface, C.faille, 30, 2.5)
			tag(surface, "NexusPulse", { Periode = 2.5, Min = 0.6 })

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

			local coeur = neon(p, Vector3.new(0.3, 5, 5), P(info.x, Y_ANNEAU, Z_PORTAIL + 0.25) * CFrame.Angles(0, math.rad(90), 0), C.orange)
			coeur.Shape = Enum.PartType.Cylinder
			coeur.Transparency = 0.5
			tag(coeur, "NexusPulse", { Periode = 1.3, Min = 0.5 })
		else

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

		cercleNeon(p, P(info.x, Y_TERRASSE + 0.12, -103), 8, 0.25, 32, info.ouvert and C.cyan or C.eteint)
		for k = 0, 2 do
			local z = -97 - k * 4
			for s = -1, 1, 2 do
				neon(p, Vector3.new(0.3, 0.1, 3), P(info.x + s * 1, Y_TERRASSE + 0.12, z) * CFrame.Angles(0, s * math.rad(45), 0), info.ouvert and C.cyan or C.eteint)
			end
		end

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

	for _, x in { -88, -44, 0, 44, 88 } do
		lampadaire(f, Vector3.new(x, Y_TERRASSE, -98), 8)
	end
	enseigne(f, "PORTES DES FAILLES", Vector3.new(0, 44, -132), Vector3.new(0, 44, 0), 64, 8)
end)






morceau("Forge", function(f)
	part(f, Vector3.new(60, 4, 60), P(-104, -2, 0), hex("9C8F80"), M.Slate).Name = "Sol"
	local FORGE = game:GetService("ServerStorage").DecorModels.Nexus:FindFirstChild("Forge")
	if not (FORGE and FORGE:FindFirstChild("Usine")) then
		return
	end

	local pivot = CFrame.lookAt(V(-86, 0, 0), V(-85, 0, 0))
	local usine = FORGE.Usine:Clone()
	usine:PivotTo(pivot)
	usine.Parent = f
	local function L(x: number, y: number, z: number): CFrame
		return pivot * CFrame.new(x, y, z)
	end
	if usine:FindFirstChild("Beton") then
		(usine.Beton :: MeshPart).MaterialVariant = "NexusBeton"
	end
	local ancres = usine.Ancres


	local function lampe(nom: string, cf: CFrame, sorte: string, couleur: Color3, portee: number, eclat: number, angle: number?): Part
		local p = part(f, Vector3.new(1, 1, 0.2), cf, couleur, M.SmoothPlastic)
		p.Name = nom
		p.Transparency = 1
		deco(p)
		local l = Instance.new(sorte) :: any
		l.Color = couleur
		l.Range = portee
		l.Brightness = eclat
		l.Shadows = false
		if angle then
			l.Face = Enum.NormalId.Front
			l.Angle = angle
		end
		l.Parent = p
		return p
	end
	local feu = hex("FF7A2F")


	tag(lampe("LueurFour", L(15.5, 3.5, 3.6), "PointLight", feu, 11, 6), "NexusFeu", { Min = 0.55, Vitesse = 5 })
	tag(lampe("LueurFond", L(11, 6, 4.5), "PointLight", hex("E8A05A"), 8, 3), "NexusFeu", { Min = 0.5, Vitesse = 3 })
	tag(lampe("LueurPorte", L(14.5, 6.5, 1.0) * CFrame.Angles(math.rad(-50), 0, 0), "SurfaceLight", feu, 14, 1, 55), "NexusFeu", { Min = 0.6, Vitesse = 4 })

	lampe("LumiereGuichet", L(0, 4.2, -4), "PointLight", hex("DCEBFF"), 10, 0.9)

	local lampeQuai = neon(f, Vector3.new(3, 0.3, 0.3), L(14.5, 11.35, -0.9), C.cyan)
	lampeQuai.Name = "LampeQuai"
	lumiere(lampeQuai, C.cyan, 10, 1.2)
	for _, x in { 13.2, 15.8 } do
		deco(part(f, Vector3.new(0.2, 0.2, 0.7), L(x, 11.35, -0.45), C.metal, M.Metal)).Name = "EquerreQuai"
	end
	local ecranPos = L(2.2, 6.8, -0.3).Position
	local ecran = ecranHolo(f, CFrame.lookAt(ecranPos, ecranPos + pivot.LookVector), 2.2, 1.4, "テツ\nFORGE 24H")
	ecran.Name = "EcranGuichet"

	lampe("LumiereAnnexe", L(-15, 10, -2), "PointLight", hex("8FA6C8"), 14, 0.5)
	tag(lampe("LueurSheds", L(8, 21, 17), "PointLight", hex("E8A05A"), 18, 0.6), "NexusFeu", { Min = 0.5, Vitesse = 2 })


	local balise = usine:FindFirstChild("Neon_Balise") :: BasePart?
	if balise then
		for _, x in { 17, 9 } do
			local a = Instance.new("Attachment")
			a.Name = "Balise"
			a.WorldPosition = L(x, 36.3, 26.1).Position
			a.Parent = balise
			local l = Instance.new("PointLight")
			l.Color = C.alerte
			l.Range = 12
			l.Brightness = 3
			l.Shadows = false
			l.Parent = a
		end
		tag(balise, "NexusClignote", { Periode = 1.6, Allume = 0.2 })
	end


	for k, nom in { "Ancre_Fumee1", "Ancre_Fumee2" } do
		local ancre = ancres:FindFirstChild(nom) :: Attachment?
		if not ancre then
			continue
		end
		local bouche = part(f, Vector3.new(2.4, 0.2, 2.4), CFrame.new(ancre.WorldPosition), C.metal, M.SmoothPlastic)
		bouche.Name = "Fumee" .. k
		bouche.Transparency = 1
		deco(bouche)
		local fumee = particules(bouche, {
			Texture = "rbxasset://textures/particles/smoke_main.dds",

			LightEmission = 0.15,
			LightInfluence = 0.3,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, hex("C9784A")),
				ColorSequenceKeypoint.new(0.18, hex("8C7F78")),
				ColorSequenceKeypoint.new(1, hex("5E5652")),
			}),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.65), NumberSequenceKeypoint.new(1, 1) }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 11) }),
			Lifetime = NumberRange.new(7, 10),
			Rate = 3,
			Speed = NumberRange.new(3, 5),
			SpreadAngle = Vector2.new(12, 12),
			Acceleration = Vector3.new(0, 0.4, 0) + pivot.RightVector * 0.8,
			RotSpeed = NumberRange.new(-15, 15),
			Rotation = NumberRange.new(0, 360),
			EmissionDirection = Enum.NormalId.Top,
		})
		fumee.Name = "Fumee"
		local braises = particules(bouche, {
			Color = ColorSequence.new(hex("FFB15A"), feu),
			Size = NumberSequence.new(0.25, 0),
			Lifetime = NumberRange.new(1.8, 3),
			Rate = 6,
			Speed = NumberRange.new(5, 9),
			SpreadAngle = Vector2.new(25, 25),
			Acceleration = Vector3.new(0, -2, 0) + pivot.RightVector * 1.2,
			EmissionDirection = Enum.NormalId.Top,
		})
		braises.Name = "Braises"

		tag(lampe("LueurCheminee" .. k, CFrame.new(ancre.WorldPosition + Vector3.new(0, 1, 0)), "PointLight", feu, 8, 1.2), "NexusFeu", { Min = 0.4, Vitesse = 3 })
	end


	local PLACES = {
		Four = "Ancre_Four",
		Enclume = "Ancre_Enclume",
		PontRoulant = "Ancre_PontRoulant",
		Reacteur = "Ancre_Reacteur",
		Enseigne_Nom = "Ancre_EnseigneNom",
		Enseigne_Kana = "Ancre_EnseigneKana",
		MarteauPilon = Vector3.new(23, 0, -4.5),
		BrasRobot = Vector3.new(7.5, 0, -4),
		Cuve = Vector3.new(-9, 0, -3.5),
		Ratelier = Vector3.new(-21, 0, -0.7),
	}
	local poses: { [string]: Model } = {}
	for nom, ou in PLACES do
		local src = FORGE:FindFirstChild(nom)
		if not (src and src:IsA("Model")) then
			continue
		end
		local cf
		if typeof(ou) == "string" then
			local a = ancres:FindFirstChild(ou) :: Attachment?
			if not a then
				continue
			end
			cf = a.WorldCFrame
		else
			cf = L(ou.X, ou.Y, ou.Z)
		end
		local m = src:Clone()
		m:PivotTo(cf)
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
			end
		end
		m.Parent = f
		poses[nom] = m
	end



	local function mobile(m: Model?, noms: { string }, nomMobile: string): Model?
		if not m then
			return nil
		end
		local morceaux = {}
		for _, n in noms do
			local d = m:FindFirstChild(n, true)
			if d then
				table.insert(morceaux, d)
			end
		end
		if #morceaux == 0 then
			return nil
		end
		local g = modele(m, nomMobile)
		for _, d in morceaux do
			d.Parent = g
		end
		g.WorldPivot = (morceaux[1] :: any):IsA("Model") and (morceaux[1] :: Model):GetPivot() or (morceaux[1] :: BasePart).CFrame
		return g
	end
	local chariot = mobile(poses.PontRoulant, { "Chariot", "Creuset" }, "Mobile_Chariot")
	if chariot then
		tag(chariot, "NexusVaVient", { Amplitude = 4, Periode = 9, Axe = "X" })
	end
	local tete = mobile(poses.MarteauPilon, { "Tete" }, "Mobile_Tete")
	if tete then
		tag(tete, "NexusFrappe", { Course = 2.5, Periode = 2.4, Axe = "Y", Gerbe = 30 })
		local point = part(tete, Vector3.new(1, 0.2, 1), tete:GetPivot(), feu, M.SmoothPlastic)
		point.Name = "Impact"
		point.Transparency = 1
		deco(point)
		particules(point, {
			Color = ColorSequence.new(hex("FFD27A"), feu),
			Size = NumberSequence.new(0.3, 0),
			Lifetime = NumberRange.new(0.4, 0.9),
			Rate = 0,
			Speed = NumberRange.new(10, 18),
			SpreadAngle = Vector2.new(70, 70),
			Acceleration = Vector3.new(0, -40, 0),
		}).Name = "Etincelles"
	end
	for k, n in { "Bras_1", "Bras_2" } do
		local b = mobile(poses.BrasRobot, { n }, "Mobile_" .. n)
		if b then
			tag(b, "NexusBalance", { Angle = 18, Periode = 6, Axe = "Z", Phase = k * 0.3 })
		end
	end
	if poses.Reacteur then
		for _, p in poses.Reacteur:GetDescendants() do
			if p:IsA("BasePart") and p.Material == M.Neon then
				tag(p, "NexusPulse", { Periode = 2.6, Min = 0.5 })
			end
		end
	end
	local nomEns = poses.Enseigne_Nom
	if nomEns then
		tag(nomEns:FindFirstChild("Lettre_3") or nomEns, "NexusGresille", { Frequence = 0.2 })
		lampe("LumiereEnseigne", ancres.Ancre_EnseigneNom.WorldCFrame * CFrame.new(0, 0, -1.5), "PointLight", feu, 20, 1)
	end
	if poses.Enseigne_Kana then
		lampe("LumiereKana", ancres.Ancre_EnseigneKana.WorldCFrame * CFrame.new(0, 0, -1.5), "PointLight", C.cyan, 14, 0.9)
	end
end)




local VARIANTES_MURS = game:GetService("ServerStorage").DecorModels.Nexus.Kit:FindFirstChild("Variantes")
local function habillerMur(p: MeshPart)
	local dossier = VARIANTES_MURS and VARIANTES_MURS:FindFirstChild(p.Name)
	local actuelle = p:FindFirstChildOfClass("SurfaceAppearance")
	if not (dossier and actuelle) then
		return
	end
	local pos = p:GetPivot().Position
	local n = #dossier:GetChildren()
	local k = (math.floor(pos.X / 2) * 7 + math.floor(pos.Y / 2) * 3 + math.floor(pos.Z / 2) * 13) % n + 1
	local sa = (dossier:FindFirstChild("Variante_" .. k) or dossier:GetChildren()[1]):Clone()
	sa.Name = "SurfaceAppearance"
	sa.Color = actuelle.Color
	actuelle:Destroy()
	sa.Parent = p
end






local FACADE_KIT = game:GetService("ServerStorage").DecorModels.Nexus.Kit:FindFirstChild("Facade")
local IMAGES_FACADE = {
	enseignes = { "rbxassetid://134330953792474", "rbxassetid://96772386571590", "rbxassetid://102103313175303" },
	affiches = { "rbxassetid://111210528040886", "rbxassetid://123215795661073", "rbxassetid://126219217886022" },
}
local function fouillisFacade(m: Instance, o: CFrame, s: number, etages: number, sousPub: (number) -> boolean)
	if not FACADE_KIT then
		return
	end
	local q = o.Position
	local r = Random.new(math.floor(q.X * 7.3) * 92821 + math.floor(q.Z * 3.1) * 68917 + math.floor(q.Y))
	local function piece(nom: string, cf: CFrame)
		local c = FACADE_KIT[nom]:Clone()
		c:PivotTo(cf)
		c.Parent = m
	end
	local haut = 6 * (etages + 1) + 1.9

	if r:NextNumber() < 0.8 then
		local x = ({ 2, -2, 5.6, -5.6 })[r:NextInteger(1, 4)] * s
		for e = 0, etages do
			if not sousPub(e) then
				piece("Tuyau", o * CFrame.new(x, e * 6, 0))
			end
		end
	end

	for e = 1, etages do
		if not sousPub(e) and r:NextNumber() < 0.3 then
			piece("Clim", o * CFrame.new(({ 4, 0, -4 })[r:NextInteger(1, 3)] * s, e * 6 + 0.6, 0))
		end
	end

	if r:NextNumber() < 0.5 then
		piece("Grille", o * CFrame.new(4.9 * s, 4.5, 0))
	end
	if r:NextNumber() < 0.45 then
		piece("Boitier", o * CFrame.new(4.9 * s, 2.6, 0))
	elseif r:NextNumber() < 0.7 then
		local a = Instance.new("Part")
		a.Name = "Affiche"
		a.Anchored, a.CanCollide, a.CanQuery, a.CastShadow = true, false, false, false
		a.Transparency = 1
		a.Size = Vector3.new(1.6 * math.min(s, 1.2), 2.4, 0.05)
		a.CFrame = o * CFrame.new(4.9 * s, 2.2, -0.04) * CFrame.Angles(0, 0, math.rad(r:NextNumber(-4, 4)))
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Front
		d.Texture = IMAGES_FACADE.affiches[r:NextInteger(1, 3)]
		d.Color3 = Color3.new(0.55, 0.55, 0.6)
		d.Parent = a
		a.Parent = m
	end

	if etages >= 1 and r:NextNumber() < 0.35 then
		local e = r:NextInteger(1, etages)
		if not sousPub(e) then
			local x = ({ 2, -2 })[r:NextInteger(1, 2)] * s
			local b = Instance.new("Part")
			b.Name = "EnseigneVerticale"
			b.Anchored, b.CanCollide, b.CanQuery = true, false, false
			b.Material = Enum.Material.SmoothPlastic
			b.Color = Color3.fromRGB(14, 10, 22)
			b.Size = Vector3.new(1, 3, 0.32)
			b.CFrame = o * CFrame.new(x, e * 6 + 3.0, -0.17)
			local g = Instance.new("SurfaceGui")
			g.Face = Enum.NormalId.Front
			g.LightInfluence = 0
			g.Brightness = 1.6
			g.CanvasSize = Vector2.new(128, 384)
			local im = Instance.new("ImageLabel")
			im.Size = UDim2.fromScale(1, 1)
			im.BackgroundTransparency = 1
			im.Image = IMAGES_FACADE.enseignes[r:NextInteger(1, 3)]
			im.Parent = g
			g.Parent = b
			b.Parent = m
		end
	end

	if r:NextNumber() < 0.45 then
		piece("Parabole", o * CFrame.new(r:NextNumber(-4, 4) * s, haut - 0.2, 0.6) * CFrame.Angles(0, math.rad(r:NextNumber(-35, 35)), 0))
	end

	local nb = if etages >= 2 then r:NextInteger(0, 2) else 0
	if nb > 0 then
		local ancre = Instance.new("Part")
		ancre.Name = "Cables"
		ancre.Anchored, ancre.CanCollide, ancre.CanQuery, ancre.CanTouch = true, false, false, false
		ancre.Transparency = 1
		ancre.Size = Vector3.new(0.2, 0.2, 0.2)
		ancre.CFrame = o
		for _ = 1, nb do
			local e = r:NextInteger(1, etages)
			local y = e * 6 + 5.6
			local fleche = r:NextNumber(0.5, 1.1)
			for k = 0, r:NextInteger(1, 2) do
				local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
				local z = -0.3 - 0.1 * k

				a0.CFrame = CFrame.new(-6 * s, y - 0.12 * k, z) * CFrame.Angles(0, 0, -math.pi / 2)
				a1.CFrame = CFrame.new(6 * s, y - 0.12 * k, z) * CFrame.Angles(0, 0, -math.pi / 2)
				a0.Parent, a1.Parent = ancre, ancre
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = a0, a1
				b.CurveSize0 = (fleche + 0.2 * k) * 1.33
				b.CurveSize1 = -(fleche + 0.2 * k) * 1.33
				b.Width0, b.Width1 = 0.09, 0.09
				b.Segments = 12
				b.FaceCamera = true
				b.Color = ColorSequence.new(Color3.fromRGB(14, 14, 18))
				b.LightInfluence = 1
				b.Transparency = NumberSequence.new(0)
				b.Parent = ancre
			end
		end
		ancre.Parent = m
	end
end







morceau("Boutique", function(f)
	bruler(15)
	part(f, Vector3.new(60, 4, 60), P(104, -2, 0), hex("98A2AC"), M.Pavement).Name = "Sol"
	local rngK = Random.new(GRAINE * 17)
	local BOUTIQUE = game:GetService("ServerStorage").DecorModels.Nexus:FindFirstChild("Boutique")
	if not (BOUTIQUE and BOUTIQUE:FindFirstChild("Konbini")) then
		return
	end

	local pivot = CFrame.lookAt(V(97.5, 0, 2), V(96.5, 0, 2))
	local konbini = BOUTIQUE.Konbini:Clone()
	konbini:PivotTo(pivot)
	konbini.Parent = f
	local function L(x: number, y: number, z: number): CFrame
		return pivot * CFrame.new(x, y, z)
	end


	local KIT_B = game:GetService("ServerStorage").DecorModels.Nexus.Kit
	local teinte = hex("5D6576")
	local etages = { { "Details_Etage3", "Details_Etage1", "Details_Etage2" }, { "Details_Etage1", "Details_Etage4", "Details_Etage3" } }
	local fenetres = { hex("DCEBFF"), hex("DCEBFF"), C.chaud, hex("DCEBFF"), C.cyan }
	for e, variantes in etages do
		for k, x in { -12, 0, 12 } do
			local oe = L(x, 9 + (e - 1) * 6, 0)
			local mur = KIT_B.Mur_Etage:Clone()
			mur:PivotTo(oe)
			mur.SurfaceAppearance.Color = teinte
			habillerMur(mur)
			mur.Parent = konbini
			local det = KIT_B[variantes[k]]:Clone()
			det:PivotTo(oe)
			det.Parent = konbini
			for _, bx in { -4, 0, 4 } do
				if rngK:NextNumber() < 0.7 then
					local c = fenetres[rngK:NextInteger(1, #fenetres)]
					neon(konbini, Vector3.new(2.2, 2.6, 0.05), oe * CFrame.new(-bx, 3.0, 0.66), c).Transparency = rngK:NextNumber(0.05, 0.35)
				end
			end
		end
	end
	for _, x in { -12, 0, 12 } do
		local cor = KIT_B.Mur_Corniche:Clone()
		cor:PivotTo(L(x, 21, 0))
		cor.SurfaceAppearance.Color = teinte
		habillerMur(cor)
		cor.Parent = konbini
	end
	for _, p in konbini:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
		end
	end
	konbini.Konbini_Beton.MaterialVariant = "NexusBeton"


	local bloc = part(f, Vector3.new(36, 23, 18.4), L(0, 11.5, 8.8), C.metal, M.SmoothPlastic)
	bloc.Name = "Collision"
	bloc.Transparency = 1
	bloc.CastShadow = false


	local function lampe(nom: string, cf: CFrame, sorte: string, couleur: Color3, portee: number, eclat: number, angle: number?)
		local p = part(f, Vector3.new(6, 1, 0.2), cf, couleur, M.SmoothPlastic)
		p.Name = nom
		p.Transparency = 1
		deco(p)
		local l = Instance.new(sorte) :: any
		l.Color = couleur
		l.Range = portee
		l.Brightness = eclat
		l.Shadows = false
		if angle then
			l.Face = Enum.NormalId.Front
			l.Angle = angle
		end
		l.Parent = p
		return p
	end
	local froid = hex("DCEBFF")
	for _, x in { -11.5, 11.5 } do
		lampe("LumiereVitrine", L(x, 3, -0.2), "SurfaceLight", froid, 22, 2.2, 85)
		lampe("LumiereInterieur", L(x, 4.5, 2.2), "PointLight", froid, 9, 1.5)
	end
	lampe("LumiereGuichet", L(0, 5.5, -1.5), "PointLight", froid, 10, 1.2)
	lampe("LumiereBandeau", L(0, 7.6, -1.6) * CFrame.Angles(math.rad(-35), 0, 0), "SurfaceLight", C.chaud, 18, 1.4, 80)


	local ancres = konbini.Ancres
	local function poser(nom: string, ancre: string): Model?
		local modeleN = BOUTIQUE:FindFirstChild(nom)
		if not modeleN then
			return nil
		end
		local e = modeleN:Clone()
		e:PivotTo(ancres[ancre].WorldCFrame)
		e.Parent = f
		return e
	end
	local nomEns = poser("Enseigne_Nom", "Ancre_EnseigneNom")
	if nomEns then
		tag(nomEns:FindFirstChild("Lettre_6") or nomEns, "NexusGresille", { Frequence = 0.25 })
		lampe("LumiereEnseigne", ancres.Ancre_EnseigneNom.WorldCFrame * CFrame.new(0, 1.5, -1.5), "PointLight", C.rose, 22, 1.2)
	end
	local kana = poser("Enseigne_Kana", "Ancre_EnseigneKana")
	if kana then
		tag(kana:FindFirstChild("Lettre_4") or kana, "NexusGresille", { Frequence = 0.15 })
		lampe("LumiereKana", ancres.Ancre_EnseigneKana.WorldCFrame * CFrame.new(0, 6, -1.5), "PointLight", C.cyan, 14, 1)
	end
	local picto = poser("Picto_Ramen", "Ancre_Picto")
	if picto and picto:FindFirstChild("Neon_3") then
		tag(picto.Neon_3, "NexusPulse", { Periode = 2.4, Min = 0.35 })
	end


	local reflets = { C.chaud, C.rose, C.chaud, C.cyan, hex("DCEBFF"), C.rose }
	for k = 1, 6 do
		local x, z = rngK:NextNumber(-15, 15), rngK:NextNumber(-12, -4.5)
		if math.abs(x) < 6.5 and z > -6 then
			z -= 3
		end
		local w, d = rngK:NextNumber(2.5, 5), rngK:NextNumber(2, 4)
		local eau = part(f, Vector3.new(w, 0.04, d), L(x, 0.02, z) * CFrame.Angles(0, rngK:NextNumber(-0.4, 0.4), 0), hex("15161C"), M.Glass)
		eau.Name = "Flaque"
		eau.Reflectance = 0.45
		eau.Transparency = 0.15
		deco(eau)
		local reflet = neon(f, Vector3.new(w * 0.35, 0.02, d * 0.8), L(x + rngK:NextNumber(-0.6, 0.6), 0.05, z), reflets[k])
		reflet.Transparency = 0.82
	end


	local ABORDS = BOUTIQUE:FindFirstChild("Abords")
	if ABORDS then
		local function abord(nom: string, cf: CFrame)
			local src = ABORDS:FindFirstChild(nom)
			if src then
				local o = src:Clone()
				o:PivotTo(cf)
				o.Parent = f
				return o
			end
			return nil
		end
		local function Ly(x: number, y: number, z: number, lacet: number): CFrame
			return L(x, y, z) * CFrame.Angles(0, math.rad(lacet), 0)
		end

		abord("Distributeur", Ly(-20.4, 0, -0.4, 0))
		abord("Poubelle", Ly(-24.6, 0, -0.2, 8))
		abord("Sacs", Ly(-24.2, 0, -4.2, -20))

		abord("Caisses", Ly(15.6, 0, -2.6, -6))
		abord("Cartons", Ly(20.8, 0, -1.4, 14))

		abord("Tabouret", Ly(-2.4, 0, -4.4, 12))
		abord("Tabouret", Ly(2.2, 0, -4.6, -25))
		abord("Chevalet", Ly(-7.2, 0, -5.8, -18))

		for k, x in { -5.2, 5.2 } do
			local lt = abord("Lanterne", L(x, 6.5, -1.9))
			if lt then
				tag(lt, "NexusBalance", { Angle = 4, Periode = 5, Axe = "X", Phase = k * 0.37 })
			end
		end

		for _, x in { -6, 18 } do
			local gl = abord("Guirlande", L(x, 10.7, -3))
			if gl and x > 0 then
				tag(gl:FindFirstChild("Guirlande_Neon_1") or gl, "NexusPulse", { Periode = 3.2, Min = 0.6 })
			end
		end
		local distrib = f:FindFirstChild("Distributeur")
		if distrib then
			tag(distrib:FindFirstChild("Distributeur_Neon_1") or distrib, "NexusGresille", { Frequence = 0.08 })
		end
	end
end)


morceau("Dechetterie", function(f)
	part(f, Vector3.new(64, 4, 54), P(90, -2, 85), hex("8E8A80"), M.Concrete).Name = "Sol"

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
		part(f, Vector3.new(7, 2.5, 7), P(centre.X, 1.2, centre.Z), C.metal, M.CorrodedMetal)
		for _ = 1, 2 do
			local casse = neon(f, Vector3.new(dr(0.3, 0.6), 0.2, dr(1.5, 3)), P(centre.X + dr(-3, 3), dr(1.5, 3), centre.Z + dr(-3, 3)) * CFrame.Angles(dr(-1, 1), dr(0, 3), dr(-1, 1)), dchance(0.5) and C.neon or C.faille)
			tag(casse, "NexusGresille", { Frequence = 1.5 })
		end
	end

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

	part(f, Vector3.new(18, 1, 4), P(93, 3.5, 100), C.metal, M.Metal)
	for _, x in { 86, 93, 100 } do
		part(f, Vector3.new(0.8, 3, 3.6), P(x, 1.5, 100), C.metal, M.Metal)
	end
	for k = 0, 3 do
		local objet = part(f, Vector3.new(dr(1.4, 2.4), dr(1, 2), dr(1.4, 2.4)), CFrame.lookAt(V(85, 5, 100), V(100, 5, 100)), dchance(0.5) and C.metalUse or C.rouille, M.CorrodedMetal)
		deco(objet)
		tag(objet, "NexusTapis", { Vitesse = 3, Longueur = 15, Phase = k / 4 })
	end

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


morceau("Entrainement", function(f)
	local cf = P(ENT.X, 0, ENT.Z)
	cylindre(f, 2, 56, cf * CFrame.new(0, -3, 0), C.vide, M.Slate).Name = "Arene"

	couronne(f, cf, 28, 29.5, -1.33, 2, 40, C.pierreClaire, M.Slate)
	couronne(f, cf, 29.5, 31, -0.67, 3, 40, C.pierreClaire, M.Slate)
	couronne(f, cf, 31, 38, 0, 4, 40, C.pierre, M.Slate)
	cercleNeon(f, cf * CFrame.new(0, -1.95, 0), 27.8, 0.2, 40, C.cyan)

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
	end

	ecranHolo(f, CFrame.lookAt(V(ENT.X, 7, ENT.Z - 36), V(ENT.X, 7, ENT.Z)), 12, 5, "DPS\n—")
	part(f, Vector3.new(0.8, 5, 0.8), P(ENT.X - 5, 2.5, ENT.Z - 36.3), C.metal, M.Metal)
	part(f, Vector3.new(0.8, 5, 0.8), P(ENT.X + 5, 2.5, ENT.Z - 36.3), C.metal, M.Metal)

	for i = 1, 4 do
		cylindre(f, 0.3, 3, cf * CFrame.new(-12 + (i - 1) * 8, -1.85, -16), C.metal, M.Metal)
	end
	cercleNeon(f, cf * CFrame.new(0, -1.9, 0), 3, 0.2, 16, C.faille)

	for _, a in { 20, 160, 200, 340 } do
		local r2 = math.rad(a)
		lampadaire(f, Vector3.new(ENT.X + math.sin(r2) * 34, 0, ENT.Z - math.cos(r2) * 34))
	end
	enseigne(f, "ENTRAÎNEMENT", Vector3.new(ENT.X + 24, 12, ENT.Z - 30), Vector3.new(0, 12, 0), 24, 4)
end)
local KIT = game:GetService("ServerStorage"):WaitForChild("DecorModels"):WaitForChild("Nexus"):WaitForChild("Kit")
local VARIANTES_ETAGE = { "Details_Etage1", "Details_Etage2", "Details_Etage3", "Details_Etage4" }
local FACADES_NUIT = game:GetService("ServerStorage").DecorModels.Nexus.FacadesNuit:GetChildren()
local function immeuble(f: Instance, x: number, z: number, w: number, d: number, h: number, detail: boolean, ancres: { Vector3 })
	local m = modele(f, "Immeuble")
	local base = -0.1
	if detail then
		part(m, Vector3.new(w + .3, 0.7, d + .3), P(x, 0.15, z), C.trottoir, M.Concrete)
		base = 0.5
		h = 7.9 + 6 * math.max(1, math.floor((h - 7.9) / 6))
	end
	local couleur = au(BETONS)
	part(m, Vector3.new(w, h, d), P(x, base + h / 2, z), couleur, dchance(0.35) and M.Plaster or M.Concrete)
	local loin = math.sqrt(x * x + z * z) > 190
	local teinteFenImm = au(FENETRES_NUIT)
	local faces = { { Vector3.new(0, 0, -1), w }, { Vector3.new(0, 0, 1), w }, { Vector3.new(-1, 0, 0), d }, { Vector3.new(1, 0, 0), d } }
	for _, fc in faces do
		local n, largeur = fc[1], fc[2]
		local cx, cz = x + n.X * w / 2, z + n.Z * d / 2

		local fcf = CFrame.lookAt(V(cx, base, cz), V(cx + n.X, base, cz + n.Z))
local versRue=detail and (n==normal or (n.X==1 and math.abs(cx+24)<3) or (n.X==-1 and math.abs(cx-10)<3) or (n.Z==-1 and math.abs(cz-49)<3) or (n.Z==1 and math.abs(cz-26)<3))
		local etages = math.floor((h - 5) / 6)
		if versRue then


			local s = largeur / 12
			local function module(nom: string, cf: CFrame, teinte: Color3?): MeshPart
				local p = KIT[nom]:Clone()
				p.Size = Vector3.new(p.Size.X * s, p.Size.Y, p.Size.Z)
				p:PivotTo(cf)
				if teinte then
					p.SurfaceAppearance.Color = teinte
				end
				habillerMur(p)
				p.Parent = m
				return p
			end
			local teinte = Color3.new(math.min(1, couleur.R * 1.6), math.min(1, couleur.G * 1.6), math.min(1, couleur.B * 1.6))
			local o = fcf * CFrame.new(0, 0, -1)




			local echoppe = dchance(0.55)
			local boutique = echoppe or rngP:NextNumber() < 0.45
			module("Mur_Rdc", o, teinte)
			module(boutique and "Details_RdcEchoppe" or "Details_RdcRideau", o)
			if boutique then
				local couleurVitrine
				if echoppe then
					couleurVitrine = dchance(0.6) and C.chaud or C.cyan
				else
					couleurVitrine = pau({ C.chaud, C.chaud, C.cyan, C.rose, hex("DCEBFF") })
				end
				local vitrine = neon(m, Vector3.new(7.4 * s, 3.2, 0.05), o * CFrame.new(0.4 * s, 2.3, 0.74), couleurVitrine)
				vitrine.Transparency = 0.6
				if rngP:NextNumber() < 0.5 then
					local lum = Instance.new("SurfaceLight")
					lum.Face = Enum.NormalId.Front
					lum.Color = couleurVitrine
					lum.Range = 14
					lum.Brightness = 1.6
					lum.Angle = 80
					lum.Shadows = false
					lum.Parent = vitrine
				end
			end
			panneau(m, au(MOTS), o * CFrame.new(0.4 * s, boutique and 5.45 or 5.4, -0.55), 5.2 * s, 0.95, au(NEONS), dchance(0.3))


			local teinteFen = teinteFenImm


			local pubNom, pubE0, pubE1
			if etages >= 2 and rngP:NextNumber() < 0.22 then
				local choix = { "Pub_Facade1" }
				if etages >= 3 then
					table.insert(choix, "Pub_Facade2")
				end
				if etages >= 4 then
					table.insert(choix, "Pub_Banniere")
				end
				pubNom = pau(choix)
				local n = if pubNom == "Pub_Facade1" then 1 elseif pubNom == "Pub_Facade2" then 2 else 3
				pubE0 = rngP:NextInteger(2, etages - n + 1)
				pubE1 = pubE0 + n - 1
			end
			local function sousPub(e: number): boolean
				return pubE0 ~= nil and e >= pubE0 and e <= pubE1
			end
			for e = 1, etages do
				local oe = o * CFrame.new(0, e * 6, 0)
				module("Mur_Etage", oe, teinte)
				local variante = au(VARIANTES_ETAGE)
				if not sousPub(e) then
					module(variante, oe)
				end
				local eteint = dchance(0.15)
				for _, bx in { -4, 0, 4 } do
					if not eteint and dchance(0.65) then
						local c = if dchance(0.8) then teinteFen else au(FENETRES)
						local tr = dr(0.05, 0.35)
						if not sousPub(e) then
							neon(m, Vector3.new(2.2 * s, 2.6, 0.05), oe * CFrame.new(-bx * s, 3.0, 0.66), c).Transparency = tr
						end
					end
				end
			end
			module("Mur_Corniche", o * CFrame.new(0, 6 + etages * 6, 0), teinte)
			fouillisFacade(m, o, s, etages, sousPub)
			if dchance(0.25) then
				graffiti(m, o * CFrame.new(dchance(0.5) and 2 or -2, 6.9, -0.03), au(TAGS))
			end

			if etages >= 2 and largeur >= 9 and dchance(0.45) then
				local e = rngD:NextInteger(1, etages - 1)
				local u = dr(-largeur / 2 + 3.3, largeur / 2 - 3.3)
				local cc = o * CFrame.new(u, e * 6 + 1.2, 0)
				local libre = not (sousPub(e) or sousPub(e + 1))
				if libre then
					local cab = KIT.Cabane:Clone()
					cab:PivotTo(cc)
					cab.Parent = m
				end
				if dchance(0.7) then
					local c = au(FENETRES)
					if libre then
						neon(m, Vector3.new(1.4, 1.0, 0.05), cc * CFrame.new(-1.0, 2.6, -3.36), c).Transparency = 0.2
					end
				end
			end

			if etages >= 1 and dchance(0.4) then
				local e = rngD:NextInteger(1, etages)
				local lb = math.min(largeur - 2, 6)
				local bcf = fcf * CFrame.new(dr(-largeur / 2 + lb / 2 + 0.5, largeur / 2 - lb / 2 - 0.5), e * 6, -2)
				local balcon = modele(m, "Balcon")
				part(balcon, Vector3.new(lb, 0.3, 2), bcf, C.betonSombre, M.Concrete)
				deco(part(balcon, Vector3.new(lb, 1.2, 0.15), bcf * CFrame.new(0, 0.75, -0.95), C.metal, M.DiamondPlate))
				deco(part(balcon, Vector3.new(lb, 0.05, 0.05), bcf * CFrame.new(0, 2.6, -0.6), C.vide, M.SmoothPlastic))
				for k = 1, 3 do
					deco(part(balcon, Vector3.new(dr(0.8, 1.4), dr(1, 1.6), 0.08), bcf * CFrame.new(-lb / 2 + k * lb / 4, 2, -0.6), au(BACHES), M.Fabric))
				end
				if sousPub(e) then
					balcon:Destroy()
				end
			end

			if dchance(0.5) then
				local u = (dchance(0.5) and 1 or -1) * (largeur / 2 - 0.5)
				deco(cylindre(m, h, 0.5, fcf * CFrame.new(u, h / 2, -1.35), C.metalUse, M.Metal), true)
			end

			if h > 16 and dchance(0.35) then
				local hv = dr(7, 11)
				local u = (dchance(0.5) and 1 or -1) * (largeur / 2 - 0.6)
				enseigneVerticale(m, au(MOTS), fcf * CFrame.new(u, dr(8, math.min(h - hv / 2 - 1, 18)) + hv / 2, -2.6), hv, au(NEONS))
			end


			local ax, ay = dr(-largeur / 3, largeur / 3), dr(9, math.min(h - 2, 24))
			local az = if pubE0 and ay > pubE0 * 6 - 1 and ay < (pubE1 + 1) * 6 + 1 then -2.8 else -1.3
			table.insert(ancres, (fcf * CFrame.new(ax, ay, az)).Position)
			if pubNom then
				local yc = (pubE0 + pubE1 + 1) * 3
				local largeurEcran = if pubNom == "Pub_Banniere" then nil else math.min(largeur - 3.6, 10)
				posePub(m, pubNom, o * CFrame.new(0, yc, -ECRANS_PUB[pubNom][3]), largeurEcran, nil, true)
			end
		elseif etages > 0 and dchance(0.85) then


			local panneauFen = FACADES_NUIT[rngD:NextInteger(1, #FACADES_NUIT)]:Clone()
			local hf = etages * 6
			panneauFen.Size = Vector3.new(largeur * 0.9, hf, panneauFen.Size.Z)
			panneauFen.CFrame = fcf * CFrame.new(0, 6 + hf / 2 - 0.5, -0.06)
			panneauFen.Color = if dchance(0.8) then teinteFenImm else au(FENETRES_NUIT)
			panneauFen.Transparency = dr(0.05, 0.3)
			panneauFen.Parent = m
		end
	end

	local toit = base + h
	if detail then
		if dchance(0.45) then
			local cx, cz = x + dr(-w / 4, w / 4), z + dr(-d / 4, d / 4)
			local citerne = KIT.Citerne:Clone()
			citerne:PivotTo(P(cx, toit, cz) * CFrame.Angles(0, dr(0, 3), 0))
			citerne.Parent = m
		end
		if dchance(0.4) then
			local lc, pc = math.min(w - 2, dr(4, 7)), math.min(d - 2, dr(4, 6))
			local cf = P(x + dr(-1, 1), toit + 2, z + dr(-1, 1)) * CFrame.Angles(0, dr(-0.2, 0.2), 0)
			part(m, Vector3.new(lc, 4, pc), cf, au(TOLES), M.Metal)
			deco(part(m, Vector3.new(lc + 1, 0.25, pc + 1), cf * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0, math.rad(6)), C.metal, M.Metal))
		end
		if dchance(0.35) then
			deco(part(m, Vector3.new(0.3, dr(5, 10), 0.3), P(x + dr(-w / 3, w / 3), toit + 3.5, z + dr(-d / 3, d / 3)), C.metal, M.Metal))
		end
	end

	local dc = math.sqrt(x * x + z * z)

	if (detail and dc < 170 and rngP:NextNumber() < 0.25) or (not detail and dc < 300 and h > 30 and rngP:NextNumber() < 0.08) then
		local k = if detail then pr(0.75, 0.95) else pr(1.1, 1.5)
local versCentre=normal or Vector3.new(-x,0,-z).Unit
		local recul = math.max(0, math.min(w, d) / 2 - 3.4 * k)
		local pied = V(x, toit, z) - versCentre * recul
		posePub(m, "Pub_Toit", CFrame.lookAt(pied, pied + versCentre), nil, k, dc < 200)
	end
	if h > 60 then
		local feu = neon(m, Vector3.new(0.8, 0.8, 0.8), P(x, toit + 0.6, z), C.alerte)
		tag(feu, "NexusPulse", { Periode = 2, Min = 0.1, Phase = dr(0, 1) })
	end
end
morceau("Ciel",function(f)
	local TOURS = game:GetService("ServerStorage").DecorModels.Nexus.Tours
	local FEN_A = { hex("DCEBFF"), hex("DCEBFF"), hex("BFD8FF"), hex("FFD9A8") }
	local FEN_B = { C.rose, C.rose, C.cyan, hex("B07CFF") }
	local ARETES = { C.cyan, C.rose, C.faille, C.neon }

	local GRADIN1_TOURS = { 150, 210, 110, 260, 90 }
	local n = 0
	for rang, info in { { 16, 360, 440 }, { 12, 520, 640 } } do
		for i = 1, info[1] do
			local a = (i + (rang == 2 and 0.5 or 0)) / info[1] * 2 * math.pi + r(-0.06, 0.06)
			local nord = math.abs(math.atan2(math.sin(a), math.cos(a))) < math.rad(22)
			if nord then
				continue
			end
			n += 1
			local dd = r(info[2], info[3])
			local x, z = math.sin(a) * dd, -math.cos(a) * dd
			local modeleTour = n % 5 + 1
			local tour = TOURS["Tour" .. modeleTour]:Clone()
			tour.Name = "TourHaute" .. n
			local echelle = r(0.8, 1.25) * (rang == 2 and 1.15 or 1)
			tour:ScaleTo(echelle)
			tour:PivotTo(CFrame.lookAt(V(x, -0.1, z), V(0, -0.1, 0)) * CFrame.Angles(0, math.rad(au({ 0, 90, 180, 270 }) + r(-8, 8)), 0))
			tour.Corps.Color = hex("14162A")
			tour.FenetresA.Color = au(FEN_A)
			tour.FenetresB.Color = au(FEN_B)
			au(ARETES)
			tour.Neon:Destroy()
			tour.Parent = f

			if rngP:NextNumber() < 0.5 then
				local piv = tour:GetPivot()
				local versC = ((CENTRE_POS - piv.Position) * Vector3.new(1, 0, 1)).Unit
				local face, meilleur = Vector3.zAxis, -2
				for _, nl in { Vector3.zAxis, -Vector3.zAxis, Vector3.xAxis, -Vector3.xAxis } do
					local d = piv:VectorToWorldSpace(nl):Dot(versC)
					if d > meilleur then
						face, meilleur = nl, d
					end
				end
				local largeurFace = if face.X ~= 0 then tour.Corps.Size.Z else tour.Corps.Size.X
				local demi = (if face.X ~= 0 then tour.Corps.Size.X else tour.Corps.Size.Z) / 2
				local h1 = GRADIN1_TOURS[modeleTour] * echelle

				local k = math.min(largeurFace * pr(0.45, 0.6) / 15.4, h1 * 0.75 / 25.4)
				local y = pr(12.7 * k + 8, h1 - 12.7 * k - 3)
				local pos = piv:PointToWorldSpace(face * (demi + 2.1 * k)) + Vector3.new(0, y, 0)
				local normale = piv:VectorToWorldSpace(face)
				posePub(tour, "Pub_Geant", CFrame.lookAt(pos, pos + normale), nil, k, false)
			end
		end
	end

	local failleCiel = modele(f, "FailleCiel")
	local x, y = -40, 0
	for k = 1, 9 do
		local nx, ny = x + r(15, 25), y + r(-14, 14)
		local a = Vector3.new(x, 200 + y, -520)
		local b = Vector3.new(nx, 200 + ny, -520)
		local l = (b - a).Magnitude
		local epaisseur = 6 - math.abs(k - 5) * 0.9
		neon(failleCiel, Vector3.new(l, epaisseur, 2), CFrame.lookAt(CENTRE_POS + (a + b) / 2, CENTRE_POS + b) * CFrame.Angles(0, math.rad(90), 0), C.failleIntense)
		local halo = neon(failleCiel, Vector3.new(l + 4, epaisseur * 3, 1), CFrame.lookAt(CENTRE_POS + (a + b) / 2 + Vector3.new(0, 0, -3), CENTRE_POS + b + Vector3.new(0, 0, -3)) * CFrame.Angles(0, math.rad(90), 0), C.faille)
		halo.Transparency = 0.7
		x, y = nx, ny
	end
	tag(failleCiel, "NexusPulse", { Periode = 6, Min = 0.6 })
end)

local function place(name,x,z,scale,X,Z,y,offset)
 local m=preview[name]
 if m:FindFirstChild("Sol") then m.Sol:Destroy() end
 m.WorldPivot=P(x,0,z)
 m:ScaleTo(scale)
 m:PivotTo(P(X,y or .24,Z)*CFrame.Angles(0,offset or 0,0))
end
place("Forge",-86,0,.76,-118,-5)
place("Boutique",97.5,2,.81,91,13)
place("Portes",0,-115,.72,-7.2,-109,1.68)
place("Dechetterie",90,85,.69,-124,69,.22,math.pi/2)
place("Entrainement",-90,85,.53,76,140,1.3)
local fontaine=kit.Fontaine:Clone()
fontaine:ScaleTo(.53)
fontaine:PivotTo(P(30,.21,4))
fontaine.Parent=preview
lumiere(fontaine.Faille_Eclat,C.faille,13,1.4)
local ville=modele(preview,"Ville")
local rues=modele(preview,"Ruelles")
local ancres={}
local dirs={N=Vector3.new(0,0,-1),S=Vector3.zAxis,O=-Vector3.xAxis,E=Vector3.xAxis}
local function kept(p,col,mat)
 local a=p:Clone()
 a.Color=hex(col)
 a.Material=mat
 a.Parent=rues
 return a
end
for _,p in plan:GetDescendants() do
 if not p:IsA("BasePart") then continue end
 local k=p.Parent.Name
 local x,z=p.Position.X,p.Position.Z
 local w,h,d=p.Size.X,p.Size.Y,p.Size.Z
 if k=="Habitat" or k=="Industrie" or k=="Commerce" or k=="Faubourg" or k=="Tours" or k=="Horizon" then
  if p.Name=="Cheminee" or (x < -98 and x > -150 and z>56 and z<89) then continue end
  if p.Position.Y-h/2>1 then
   kept(p,"323039",M.CorrodedMetal)
   continue
  end
  normal=dirs[p:GetAttribute("Facade")]
  if normal then
   local extra=dr(.3,2.4)
   if math.abs(x)<40 and math.abs(z)<60 then extra+=1.3 end
   x+=normal.X*extra/2 z+=normal.Z*extra/2
   w+=math.abs(normal.X)*extra d+=math.abs(normal.Z)*extra
  end
  immeuble(ville,x,z,w,d,h,normal~=nil and math.max(w,d)>8,ancres)
  if normal then
   local pos=V(x,.37,z)+normal*((math.abs(normal.X)*w+math.abs(normal.Z)*d)/2+1.35)
   local cf=CFrame.lookAt(pos,pos+normal)
   if dchance(.55) then
    local depth=dr(2.6,5.2)
    deco(part(rues,Vector3.new(dr(6,11),.16,depth),cf*CFrame.new(0,dr(5.8,7),-depth/2)*CFrame.Angles(dr(-.12,.06),0,dr(-.08,.08)),au(TOLES),M.CorrodedMetal),true)
    caisseBois(rues,cf*CFrame.new(2,.8,-1),1.6)
    sac(rues,pos.X,pos.Z)
   end
   if dchance(.27) then graffiti(rues,cf*CFrame.new(0,3,-.25),au(TAGS)) end
  end
 elseif k=="Route" then
  local road=kept(p,"313036",M.Asphalt)
  local thin=math.min(w,d)
  local width=math.min(8,thin*.54)
  if w>d then road.Size=Vector3.new(w,h,width) else road.Size=Vector3.new(width,h,d) end
 elseif k=="Sol" or k=="Place" or k=="Passage" or k=="Trottoir" then
  kept(p,k=="Trottoir" and "524D4B" or "423E40",M.Concrete)
 elseif k=="Spawn" then
  kept(p,"413E40",M.Concrete).Transparency=1
 elseif k=="Gare" or k=="Metal" then
  kept(p,"39373B",M.DiamondPlate)
 elseif p.Name=="Mannequin" then
  kept(p,"88553D",M.Wood)
  part(rues,Vector3.new(3,.55,.55),P(x,3.8,z),C.metalUse,M.Metal)
 end
end
-- Petites constructions greffées aux pignons du boulevard.
for i,lot in {{-1,-40,10},{1,-36,12},{-1,-25,14},{1,-18,9},{-1,12,16},{1,22,10},{1,56,11},{-1,60,15},{1,80,10},{-1,86,11},{-1,131,12},{1,123,14},{1,148,15},{-1,151,10}} do
 local side,z,span=unpack(lot)
 normal=Vector3.new(-side,0,0)
 local x=-7+side*dr(11,13)
 local depth=dr(6,8)
 immeuble(ville,x,z,depth,span,if i%3==0 then 20 else 14,true,ancres)
 local cf=CFrame.lookAt(V(x,0,z),V(x,0,z)+normal)
 local front=cf*CFrame.new(0,0,-depth/2-1)
 deco(part(rues,Vector3.new(span+.7,.22,3.8),front*CFrame.new(0,6.6,-1.7)*CFrame.Angles(-.17,0,.03),au(TOLES),M.CorrodedMetal),true)
 for _,s in {-1,1} do
  part(rues,Vector3.new(.14,6,.14),front*CFrame.new(s*(span/2-.4),3,-3.3),C.metalUse,M.Metal)
 end
 if i%2==0 then
  local bulb=neon(rues,Vector3.new(2,.12,.15),front*CFrame.new(0,5.7,-2),C.chaud)
  lumiere(bulb,C.chaud,13,1.35)
 end
end
for i,a in ancres do
 local best,dist=nil,39
 for j,b in ancres do
  local length=(a-b).Magnitude
  if j>i and length>9 and length<dist then best=b dist=length end
 end
 if best then cable(rues,a,best,dr(1,3)) end
end
for _,v in {{-7,-62},{-7,-9},{-7,42},{-7,71},{-7,102},{-87,-30},{-87,11},{72,6},{72,58}} do
 local x,z=unpack(v)
 local side=if dchance(.5) then -1 else 1
 local t=if x==-7 then 8 else 5
 local cf=P(x+t*side,.36,z)*CFrame.Angles(0,side*1.57,0)
 abri(rues,cf)
 brasero(rues,x+t*side,z+5)
 for j=1,3 do
  local y=dr(11,23)
  cable(rues,V(x-t-4,y,z+j),V(x+t+4,y+dr(-2,3),z+j*1.7),dr(2,5))
 end
end
for _,q in {{-14,-52},{-1,4},{-13,96},{64,26},{-98,36},{34,40},{-65,34}} do
 epave(rues,P(q[1],.25,q[2])*CFrame.Angles(0,dr(-.32,.32),0))
end
for _,p in preview:GetDescendants() do
 if p:IsA("BasePart") then
 p.Anchored=true
 if p.Name:match("^FacadeNuit") then p.Color=p.Color:Lerp(hex("171323"),.61) p.Transparency=.52 end
 end
end
local l=game.Lighting
l.ClockTime=17.72
l.Brightness=2.3
l.Ambient=Color3.fromRGB(53,45,65)
l.OutdoorAmbient=Color3.fromRGB(86,83,115)
l.ExposureCompensation=-.32
l.FogColor=Color3.fromRGB(172,113,107)
l.ColorShift_Top=Color3.fromRGB(255,136,68)
l.FogStart=55
l.FogEnd=530
l.GlobalShadows=true
local bloom=l:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect",l)
bloom.Intensity=.33 bloom.Size=26 bloom.Threshold=1
local old=workspace:FindFirstChild("BasFonds")
if old then old:Destroy() end
plan.Parent=game.ServerStorage
preview.Parent=workspace
-- Garder la taille du personnage et les proportions du quartier.
local scale = 1.28
for _, shelter in preview.Ruelles:GetChildren() do
 if shelter.Name == "Abri" then
  for _, piece in shelter:GetChildren() do
   if piece:IsA("BasePart") then
    if piece.Material == Enum.Material.Fabric and piece.Size.X > 6 then
     piece.CFrame += Vector3.yAxis * 1.65
    elseif piece.Size.Y > 3 and piece.Size.X < .4 then
     piece.Size += Vector3.yAxis * 1.65
     piece.CFrame += Vector3.yAxis * .825
    end
   end
  end
 end
end
preview.WorldPivot = CFrame.identity
preview:ScaleTo(scale)
workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(22,5,16)*scale,Vector3.new(-8,7,-4)*scale)
return #preview:GetDescendants()
