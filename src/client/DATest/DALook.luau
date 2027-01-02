--!strict
--[[
	DALook

	Applique et retire le look « Réaliste + encre » de la zone de test : lumière, matières, contours,
	persos, reflets et pluie. Chaque valeur changée est notée avant, puis remise telle quelle.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DAConfig = require(script.Parent.DAConfig)

local DALook = {}

local actif = false
local passage = 0 -- change à chaque application ou retrait : arrête un habillage en cours
local anciens: { { inst: Instance, prop: string, valeur: any, pose: any } } = {}
local crees: { Instance } = {}
local liens: { RBXScriptConnection } = {}
local faits: { [Instance]: boolean } = {}

local function regler(inst: Instance, prop: string, valeur: any)
	local avant = (inst :: any)[prop];
	(inst :: any)[prop] = valeur
	table.insert(anciens, { inst = inst, prop = prop, valeur = avant, pose = (inst :: any)[prop] })
end

local function creer(classe: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(classe :: any) :: any
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	table.insert(crees, inst)
	return inst
end

local function eclairage()
	for prop, valeur in DAConfig.Lighting do
		regler(Lighting, prop, valeur)
	end
	for _, c in Lighting:GetChildren() do
		if c:IsA("BloomEffect") or c:IsA("ColorCorrectionEffect") then
			regler(c, "Enabled", false)
		elseif c:IsA("Atmosphere") or c:IsA("Sky") then
			regler(c, "Parent", nil)
		end
	end
	local ciel = DAConfig.Ciel
	creer("Sky", {
		SkyboxFt = ciel.cote, SkyboxBk = ciel.cote, SkyboxLf = ciel.cote, SkyboxRt = ciel.cote, SkyboxUp = ciel.haut, SkyboxDn = ciel.bas,
		CelestialBodiesShown = false, StarCount = 0,
	}, Lighting)
	creer("Atmosphere", DAConfig.Atmosphere, Lighting)
	creer("ColorCorrectionEffect", DAConfig.ColorCorrection, Lighting)
	creer("BloomEffect", DAConfig.Bloom, Lighting)
end

local function contour(modele: Instance)
	if DAConfig.Options.contours then
		creer("Highlight", {
			Name = "DA_Contour", FillTransparency = 1, OutlineColor = DAConfig.Contour.couleur,
			OutlineTransparency = DAConfig.Contour.transparence, DepthMode = Enum.HighlightDepthMode.Occluded, Adornee = modele,
		}, modele)
	end
end

local function decor(part: BasePart)
	if faits[part] or not DAConfig.Options.matieres then
		return
	end
	local m = DAConfig.Matieres[part.Material]
	local _, _, v = part.Color:ToHSV()
	if m then
		faits[part] = true
		local h, s = part.Color:ToHSV()
		local t = DAConfig.Teinte
		regler(part, "Color", Color3.fromHSV(h, s * t.saturation, t.valeurMin + (t.valeurMax - t.valeurMin) * v))
		regler(part, "Material", m.base)
		regler(part, "MaterialVariant", m.variante)
	elseif part.Material ~= Enum.Material.Neon and part.Transparency < 1 then
		faits[part] = true
		regler(part, "Color", Color3.fromHSV(0.58, 0.12, v * 0.35))
	end
end

-- Habits grisés, peau cendrée, yeux rouges : textures simples, lisibles par la silhouette.
local function possede(modele: Model)
	local tete = modele:WaitForChild("Head", 10) :: BasePart?
	for _, d in modele:GetDescendants() do
		if d:IsA("Decal") then
			regler(d, "Transparency", 1) -- pas de visage souriant : deux yeux rouges
		elseif d:IsA("Clothing") then
			regler(d, "Color3", DAConfig.Persos.vetement)
		elseif d:IsA("SpecialMesh") and d.Parent and d.Parent.Name == "Handle" then
			regler(d, "VertexColor", Vector3.new(0.3, 0.32, 0.36))
		elseif d:IsA("BasePart") and d.Name ~= "Handle" and not string.find(d.Name, "^Coque") then
			regler(d, "Color", DAConfig.Persos.peau)
		end
	end
	local coque = modele:FindFirstChild("Coque")
	if coque then
		for _, c in coque:GetChildren() do
			regler(c, "Transparency", 0)
		end
	else
		contour(modele)
	end
	if tete then
		for _, x in { -0.21, 0.21 } do
			local oeil = creer("Part", {
				Name = "DA_Oeil", Size = DAConfig.Persos.oeil, Color = DAConfig.Couleurs.possede, Material = Enum.Material.Neon,
				CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Massless = true,
				CFrame = tete.CFrame * CFrame.new(x, 0.12, -0.6),
			}, modele)
			creer("WeldConstraint", { Part0 = tete, Part1 = oeil }, oeil)
		end
	end
end

-- Les deux tranchants en cyan : la couleur du joueur reste visible entre deux coups.
local function filLame(modele: Instance)
	local poignee = modele:WaitForChild("Epee"):WaitForChild("Handle") :: BasePart
	local pointe = poignee:GetAttribute("Pointe") :: Vector3
	local e, debut = DAConfig.Combat.filLame, DAConfig.Combat.trainee.debut
	local fil = creer("Part", {
		Name = "DA_Fil", Size = Vector3.new(e.X, e.Y, pointe.Magnitude * (1 - debut)), Color = DAConfig.Couleurs.joueur, Material = Enum.Material.Neon,
		CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Massless = true,
		CFrame = poignee.CFrame * CFrame.lookAt(pointe * (1 + debut) / 2, pointe),
	}, modele)
	creer("WeldConstraint", { Part0 = poignee, Part1 = fil }, fil)
end

local function lampes(zone: Instance)
	local c = DAConfig.ContreJour
	for _, p in zone:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "ContreJour" then
			creer("SpotLight", {
				Face = Enum.NormalId.Front, Color = c.couleur, Brightness = c.fond.brillance,
				Range = c.fond.portee, Angle = c.fond.angle, Shadows = true,
			}, p)
		end
	end
	local support = creer("Part", {
		Name = "DA_ContreJourSuiveur", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Transparency = 1, Size = Vector3.one * 0.2,
	}, workspace)
	creer("PointLight", { Color = c.couleur, Brightness = c.suit.brillance, Range = c.suit.portee, Shadows = false }, support)
	local combat = zone:WaitForChild("Persos"):WaitForChild("Possede1")
	table.insert(liens, RunService.PreRender:Connect(function()
		local cible = (combat :: Model):GetPivot().Position
		local vers = (cible - workspace.CurrentCamera.CFrame.Position) * Vector3.new(1, 0, 1)
		if vers.Magnitude > 0.1 then
			support.Position = cible + vers.Unit * c.suit.distance + Vector3.new(0, c.suit.hauteur, 0)
		end
	end))
end

local function enseignes(zone: Instance)
	local reflets: { { part: BasePart, pied: Vector3 } } = {}
	local r, e = DAConfig.Reflets, DAConfig.Enseignes
	local sol = zone:WaitForChild("Sol") :: BasePart
	local hautSol = sol.Position.Y + sol.Size.Y / 2
	for _, p in zone:GetDescendants() do
		if not (p:IsA("BasePart") and p:GetAttribute("Neon")) then
			continue
		end
		local couleur = (DAConfig.Couleurs :: any)[p:GetAttribute("Neon")]
		for _, d in p:GetDescendants() do
			if d:IsA("SurfaceGui") then
				regler(d, "Brightness", e.brillance)
			elseif d:IsA("TextLabel") then
				regler(d, "TextColor3", couleur)
			elseif d:IsA("BasePart") then
				regler(d, "Color", couleur)
			end
		end
		if DAConfig.Options.lumieres then
			creer("PointLight", { Color = couleur, Brightness = e.lumiere, Range = e.portee, Shadows = false }, p)
		end
		if DAConfig.Options.reflets then
			local plaque = creer("Part", {
				Name = "DA_Reflet", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
				Transparency = 1, Size = Vector3.new(r.largeur, 0.05, r.longueur),
			}, workspace)
			local gui = creer("SurfaceGui", {
				Face = Enum.NormalId.Top, LightInfluence = 0, Brightness = r.brillance, CanvasSize = Vector2.new(128, 512),
			}, plaque)
			creer("ImageLabel", {
				Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = r.image, ImageColor3 = couleur, ImageTransparency = r.transparence,
			}, gui)
			table.insert(reflets, { part = plaque, pied = Vector3.new(p.Position.X, hautSol + r.hauteur, p.Position.Z) })
		end
	end
	table.insert(liens, RunService.PreRender:Connect(function()
		local cam = workspace.CurrentCamera.CFrame.Position
		for _, f in reflets do
			local vers = (cam - f.pied) * Vector3.new(1, 0, 1)
			if vers.Magnitude > 0.1 then
				-- bord « haut » de l'image (-Z de la plaque) au pied du néon, le reste vers la caméra
				local dir = vers.Unit
				f.part.CFrame = CFrame.lookAt(f.pied + dir * r.longueur / 2, f.pied)
			end
		end
	end))
end

local function pluie()
	local c = DAConfig.Pluie
	local nuage = creer("Part", {
		Name = "DA_Pluie", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1,
		Size = Vector3.new(c.cote, 1, c.cote),
	}, workspace)
	creer("ParticleEmitter", {
		Texture = DAConfig.Reflets.image, Color = ColorSequence.new(Color3.fromRGB(196, 212, 228)), Rate = c.debit,
		Lifetime = NumberRange.new(0.42), Speed = NumberRange.new(c.vitesse), SpreadAngle = Vector2.new(1.5, 1.5),
		EmissionDirection = Enum.NormalId.Bottom, Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
		Size = NumberSequence.new(c.taille), Squash = NumberSequence.new(3), Transparency = NumberSequence.new(c.transparence),
		LightEmission = 0.1, LightInfluence = 0.7,
	}, nuage)
	table.insert(liens, RunService.PreRender:Connect(function()
		local cam = workspace.CurrentCamera.CFrame
		nuage.Position = cam.Position + cam.LookVector * Vector3.new(1, 0, 1) * 18 + Vector3.new(0, c.hauteur, 0)
	end))
end

function DALook.estActif(): boolean
	return actif
end

function DALook.appliquer(zone: Instance)
	if actif then
		return
	end
	actif = true
	passage += 1
	eclairage()
	local decors = zone:WaitForChild("Decor")
	local function voir(d: Instance)
		if d:IsA("BasePart") then
			decor(d)
		elseif d:IsA("Light") or d:IsA("Fire") then
			regler(d, "Enabled", false) -- pas d'autre couleur vive que les deux néons
		end
	end
	for _, d in decors:GetDescendants() do
		voir(d)
	end
	table.insert(liens, decors.DescendantAdded:Connect(voir)) -- le streaming amène le décor petit à petit
	decor(zone:WaitForChild("Sol") :: BasePart)

	for _, modele in zone:WaitForChild("Persos"):GetChildren() do
		if modele.Name == "Joueur" then
			filLame(modele)
			contour(modele)
		else
			possede(modele :: Model)
		end
	end
	local perso = Players.LocalPlayer.Character
	if perso then
		contour(perso)
	end
	if DAConfig.Options.lumieres then
		lampes(zone)
	end
	enseignes(zone)
	if DAConfig.Options.pluie then
		pluie()
	end
end

-- Aperçu sur le Nexus -------------------------------------------------------------------
-- Les couleurs et les matières du Nexus ne bougent pas : on ajoute la saleté là où elle se dépose
-- (pied des murs, sous les toits et les fenêtres) et un contour noir léger sur les bâtiments.

local MURS = { Corps = true, Part = true, Angle = true, Cadre = true }

local function plaque(dossier: Instance, milieu: Vector3, normale: Vector3, largeur: number, hauteur: number, image: string, transparence: number)
	local p = creer("Part", {
		Name = "DA_Salete", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1,
		Size = Vector3.new(largeur, hauteur, 0.05), CFrame = CFrame.lookAlong(milieu + normale * 0.06, normale),
	})
	creer("Texture", {
		Face = Enum.NormalId.Front, Texture = image, Transparency = transparence,
		StudsPerTileU = DAConfig.Nexus.salete.tuile, StudsPerTileV = hauteur,
		OffsetStudsU = (milieu.X * 7.3 + milieu.Z * 3.1) % DAConfig.Nexus.salete.tuile, -- deux murs voisins ne se répètent pas
	}, p)
	p.Parent = dossier
end

local function arete(dossier: Instance, a: Vector3, b: Vector3)
	local e = DAConfig.Nexus.arete
	creer("Part", {
		Name = "DA_Arete", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Material = Enum.Material.SmoothPlastic, Color = DAConfig.Contour.couleur,
		Size = Vector3.new(e, e, (b - a).Magnitude),
		CFrame = CFrame.lookAt((a + b) / 2, b, if math.abs((b - a).Unit.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis),
	}, dossier)
end

-- Dégradés : une paire de couleurs par immeuble, choisie par sa place (toujours la même d'une partie à l'autre).
type Degrade = { bas: Color3, haut: Color3 }
type Teinte = { d: Degrade?, lueur: Degrade, pied: number, hauteur: number }
local teintes: { [Instance]: Teinte } = {}

local function chaud(c: Color3): boolean
	local h, s = c:ToHSV()
	return s > 0.15 and h > 0.01 and h < 0.19
end

local function melange(d: Degrade, t: number): Color3
	return d.bas:Lerp(d.haut, math.clamp(t, 0, 1))
end

local function neon(c: Color3): Color3
	local n = DAConfig.Nexus.degrade
	local doux = c:Lerp(Color3.fromRGB(190, 196, 214), n.pale)
	return Color3.new(doux.R * n.neon, doux.G * n.neon, doux.B * n.neon)
end

-- nil : immeuble sans orange, il garde ses couleurs
local function teinteDe(immeuble: Model): Teinte
	local t = teintes[immeuble]
	if t then
		return t
	end
	local orange = false
	for _, p in immeuble:GetChildren() do
		if p:IsA("BasePart") and chaud(p.Color) then
			local _, s = p.Color:ToHSV()
			if p.Material == Enum.Material.Neon or (MURS[p.Name] and s > 0.3) then
				orange = true
				break
			end
		end
	end
	local cf, taille = immeuble:GetBoundingBox()
	local liste = DAConfig.Nexus.degrades
	local i = (math.floor(cf.X / 36) + 2 * math.floor(cf.Z / 36)) % #liste + 1
	local neuf: Teinte = { d = if orange then liste[i] else nil, lueur = liste[i], pied = cf.Y - taille.Y / 2, hauteur = math.max(taille.Y, 1) }
	teintes[immeuble] = neuf
	return neuf
end

-- Lueur posée sur un grand mur : le dégradé, plus fort au pied
local function voile(dossier: Instance, milieu: Vector3, normale: Vector3, largeur: number, hauteur: number, d: Degrade, discret: boolean)
	local n = DAConfig.Nexus.degrade
	local p = creer("Part", {
		Name = "DA_Voile", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1,
		Size = Vector3.new(largeur, hauteur, 0.05), CFrame = CFrame.lookAlong(milieu + normale * 0.03, normale),
	})
	local gui = creer("SurfaceGui", {
		Face = Enum.NormalId.Front, LightInfluence = 0, Brightness = 1, CanvasSize = Vector2.new(64, 256), MaxDistance = 260,
	}, p)
	local cadre = creer("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1) }, gui)
	creer("UIGradient", {
		Rotation = 90, Color = ColorSequence.new(d.haut, d.bas), Transparency = if discret then NumberSequence.new(0.97, n.voileDiscret) else NumberSequence.new(n.voileHaut, n.voileBas),
	}, cadre)
	p.Parent = dossier
end

local filtre = OverlapParams.new()
filtre.MaxParts = 8
local function libre(cf: CFrame, taille: Vector3, sauf: BasePart): boolean
	for _, q in workspace:GetPartBoundsInBox(cf, taille, filtre) do
		if q ~= sauf and q.Transparency < 0.5 and q.Size.X * q.Size.Y * q.Size.Z > 15 then
			return false
		end
	end
	return true
end

local function salir(dossier: Instance, p: BasePart, solY: number)
	local c = DAConfig.Nexus.salete
	local fenetre = p.Name == "Fenetres"
	local cf, t = p.CFrame, p.Size
	local axes = { { cf.RightVector, t.X }, { cf.UpVector, t.Y }, { cf.LookVector, t.Z } }
	table.sort(axes, function(a, b)
		return math.abs(a[1].Y) > math.abs(b[1].Y)
	end)
	local haut = axes[1]
	if math.abs(haut[1].Y) < 0.99 or haut[2] < 2 then
		return
	end
	local bas, sommet = p.Position.Y - haut[2] / 2, p.Position.Y + haut[2] / 2
	local centre = p.Position
	-- les façades courbes sont des MeshPart : leur boîte dépasse de la vraie forme, pas d'arête dessus
	local bloc = p:IsA("Part") and p.Shape == Enum.PartType.Block
	local faces: { { n: Vector3, d: number, l: number } } = {}
	if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
		local r = t.Y / 2
		for k = 1, c.facesAngle do
			local a = k / c.facesAngle * 2 * math.pi
			table.insert(faces, { n = Vector3.new(math.cos(a), 0, math.sin(a)), d = r, l = 2 * r * math.tan(math.pi / c.facesAngle) })
		end
	else
		for i, autre in { [2] = 3, [3] = 2 } do
			if axes[autre][2] >= 2 then
				table.insert(faces, { n = axes[i][1], d = axes[i][2] / 2, l = axes[autre][2] })
				table.insert(faces, { n = -axes[i][1], d = axes[i][2] / 2, l = axes[autre][2] })
			end
		end
	end
	for _, f in faces do
		local mur = centre + f.n * f.d
		local function poser(y: number, h: number, image: string, transparence: number)
			local m = Vector3.new(mur.X, y, mur.Z)
			if libre(CFrame.lookAlong(m + f.n * 0.6, f.n), Vector3.new(f.l * 0.4, h * 0.3, 0.3), p) then
				plaque(dossier, m, f.n, f.l, h, image, transparence)
			end
		end
		if fenetre then
			if bas > solY + 4 then
				poser(bas - c.hauteurFenetre / 2, c.hauteurFenetre, c.coulures, c.transparenceFenetre)
			end
			continue
		end
		local immeuble = p.Parent
		if bloc and haut[2] > 15 and f.l > 3 and immeuble and immeuble.Name == "Immeuble" then
			local t = teinteDe(immeuble :: Model)
			-- seulement les murs qu'on peut voir : rien de collé devant, en bas ou en haut
			local vu = false
			local large = f.n:Cross(Vector3.yAxis)
			for _, k in { 0.3, 0.75 } do
				for _, x in { -0.35, 0, 0.35 } do
					local m = Vector3.new(mur.X, bas + (sommet - bas) * k, mur.Z) + f.n * 2.5 + large * (f.l * x)
					vu = vu or libre(CFrame.lookAlong(m, f.n), Vector3.new(1, 1, 3), p)
				end
			end
			if not vu then
				continue
			end
			voile(dossier, Vector3.new(mur.X, (bas + sommet) / 2, mur.Z), f.n, f.l, sommet - bas, t.lueur, t.d == nil)
		end
		if bas < solY + 2 and haut[2] > 4 then
			local h = math.min(c.hauteurBas, haut[2])
			poser(math.max(bas, solY) + h / 2, h, c.bas, c.transparenceBas)
		end
		local cote = f.n:Cross(Vector3.yAxis)
		local devant = mur + f.n * 0.03
		if haut[2] > 3 and bloc then
			for _, s in { -1, 1 } do
				-- vrai coin seulement : rien qui prolonge le mur de ce côté
				local bout = mur + cote * s * (f.l / 2 + 0.5) - f.n * 0.5
				if libre(CFrame.lookAlong(bout, f.n), Vector3.new(1.2, haut[2] * 0.3, 1.2), p) then
					local pied = devant + cote * s * f.l / 2
					arete(dossier, Vector3.new(pied.X, math.max(bas, solY), pied.Z), Vector3.new(pied.X, sommet, pied.Z))
				end
			end
		end
		if sommet > solY + 4 and p:IsA("Part") and libre(CFrame.new(centre.X, sommet + 0.7, centre.Z), Vector3.new(0.5, 0.4, 0.5), p) then
			local bord = Vector3.new(devant.X, sommet, devant.Z)
			arete(dossier, bord - cote * f.l / 2, bord + cote * f.l / 2)
		end
		if sommet > solY + 12 and haut[2] > 4 and libre(CFrame.new(centre.X, sommet + 0.7, centre.Z), Vector3.new(0.5, 0.4, 0.5), p) then
			local h = math.min(c.hauteurToit, haut[2])
			poser(sommet - h / 2, h, c.coulures, c.transparenceToit)
		end
	end
end

-- Un contour par bâtiment, pour les plus proches seulement : Highlight coûte cher et son nombre est limité.
local function contoursBatiments(batiments: { Model })
	local c = DAConfig.Nexus.contour
	local pool: { any } = {}
	for i = 1, math.min(c.nombre, #batiments) do
		pool[i] = creer("Highlight", {
			Name = "DA_ContourBatiment", FillTransparency = 1, OutlineColor = DAConfig.Contour.couleur, OutlineTransparency = c.transparence,
			DepthMode = Enum.HighlightDepthMode.Occluded, Enabled = false,
		}, workspace)
	end
	local prochain = 0
	table.insert(liens, RunService.Heartbeat:Connect(function()
		if os.clock() < prochain then
			return
		end
		prochain = os.clock() + 0.5
		local cam = workspace.CurrentCamera.CFrame.Position
		local proches = {}
		for _, b in batiments do
			local d = (b:GetPivot().Position - cam).Magnitude
			if b.Parent and d < c.portee then
				table.insert(proches, { b = b, d = d })
			end
		end
		table.sort(proches, function(x, y)
			return x.d < y.d
		end)
		-- garder les contours déjà posés : en changer à chaque fois ferait clignoter
		local voulus: { [Instance]: boolean } = {}
		for i = 1, math.min(#pool, #proches) do
			voulus[proches[i].b] = true
		end
		local libres = {}
		for _, h in pool do
			if h.Adornee and voulus[h.Adornee] then
				voulus[h.Adornee] = nil
			else
				h.Enabled, h.Adornee = false, nil
				table.insert(libres, h)
			end
		end
		for b in voulus do
			local h = table.remove(libres)
			if h then
				h.Adornee, h.Enabled = b, true
			end
		end
	end))
end

-- Lampes, affiches jaunes et passages piétons en trop.
local FEUX = { "Flamme", "Brais", "Brasero", "Four", "Lingot", "Creuset", "Cuve", "Enclume", "Pilon", "Chemin", "Fut", "Incendies", "VilleEnvahie" }
local function estFeu(d: Instance): boolean
	local chemin = d:GetFullName()
	for _, feu in FEUX do
		if string.find(chemin, feu, 1, true) then
			return true
		end
	end
	return false
end

local function retire(d: Instance): boolean
	local n = DAConfig.Nexus
	if n.retires[d.Name] and d.Parent and d.Parent.Name == "Patine" then
		return true
	end
	local chemin = d:GetFullName()
	for _, scene in n.scenesRetirees do
		if string.find(chemin, scene, 1, true) then
			return true
		end
	end
	return false
end

-- Dégradé d'un lieu (forge, déchetterie...) ; ailleurs, celui de l'immeuble le plus proche
local function degradeProche(d: Instance, pos: Vector3): Degrade
	local n = DAConfig.Nexus
	for lieu, i in n.lieux do
		if d:FindFirstAncestor(lieu) then
			return n.degrades[i]
		end
	end
	local mieux, distance = n.degrades[2], 45
	local ville = workspace:FindFirstChild("Nexus") and workspace.Nexus.Decor:FindFirstChild("Ville")
	for _, b in if ville then ville:GetChildren() else {} do
		if b.Name == "Immeuble" then
			local ecart = ((b:GetPivot().Position - pos) * Vector3.new(1, 0, 1)).Magnitude
			if ecart < distance then
				local t = teinteDe(b)
				if t.d then
					mieux, distance = t.d, ecart
				end
			end
		end
	end
	return mieux
end

local function salirSol(d: BasePart, teinte: Color3)
	local c = d.Color
	regler(d, "Color", Color3.new(c.R * teinte.R, c.G * teinte.G, c.B * teinte.B))
end

local function retoucher(d: Instance)
	local n = DAConfig.Nexus
	if retire(d) then
		if d:IsA("BasePart") then
			regler(d, "Transparency", 1)
			regler(d, "CanCollide", false)
			regler(d, "CastShadow", false)
		elseif d:IsA("Light") or d:IsA("SurfaceGui") then
			regler(d, "Enabled", false)
		end
		return
	end
	local immeuble = if d.Parent and d.Parent.Name == "Immeuble" then d.Parent :: Model else nil
	if immeuble and d:IsA("BasePart") then
		local t = teinteDe(immeuble)
		if t.d then
			local ton = melange(t.d, (d.Position.Y - t.pied) / t.hauteur)
			if d.Material == Enum.Material.Neon and chaud(d.Color) then
				regler(d, "Color", neon(ton))
				return
			elseif MURS[d.Name] and d.Material ~= Enum.Material.Neon and d.Material ~= Enum.Material.Glass then
				local _, _, v = d.Color:ToHSV() -- même clarté qu'avant : le mur change de couleur, pas de lumière
				local h, s = ton:ToHSV()
				regler(d, "Color", d.Color:Lerp(Color3.fromHSV(h, s * n.degrade.saturationMur, v), n.degrade.mur))
			end
		end
	end
	if d:IsA("BasePart") and d.Material ~= Enum.Material.Neon and d.Material ~= Enum.Material.Glass then
		local groupe = d.Parent
		if groupe and groupe.Name == "Marquage" then
			salirSol(d, n.sol.peinture)
		elseif groupe and (groupe.Name == "Chaussees" or groupe.Name == "Rues") then
			salirSol(d, n.sol.pave)
		end
	end
	if d:IsA("BasePart") and d.Material == Enum.Material.Neon and d.Parent then
		if d.Parent.Name == "Place" then -- verre des projecteurs de la statue
			regler(d, "Color", n.statue.couleur)
		elseif chaud(d.Color) and not estFeu(d) then
			regler(d, "Color", neon(degradeProche(d, d.Position).bas))
		end
	end
	if d:IsA("Light") then
		local l = n.lampes
		local h, s = d.Color:ToHSV()
		local support = d:FindFirstAncestorWhichIsA("BasePart")
		local nom = support and support.Name or ""
		local orange = s > 0.2 and h > 0.02 and h < 0.16
		if orange and estFeu(d) then
			return
		end
		local ton = if orange and support then degradeProche(d, support.Position).bas else nil
		if d:FindFirstAncestor("Place") then
			if d:IsA("SpotLight") then -- projecteurs de la statue ; l'éclat de la faille ne change pas
				regler(d, "Color", n.statue.couleur)
				regler(d, "Brightness", n.statue.brillance)
				regler(d, "Range", n.statue.portee)
				regler(d, "Angle", n.statue.angle)
			end
		elseif nom == "Reflet" or nom == "Pub" then
			regler(d, "Color", ton or l.cyan)
			regler(d, "Brightness", d.Brightness * l.forceNeon)
			regler(d, "Range", d.Range * l.porteeNeon)
		elseif orange or string.find(d:GetFullName(), "Rues.Lampadaires", 1, true) then
			regler(d, "Color", ton or l.reverbere)
			regler(d, "Brightness", d.Brightness * (if ton then l.forceApplique else l.forceReverbere))
			regler(d, "Range", math.min(60, d.Range * l.porteeReverbere))
			if d:IsA("SpotLight") then -- les lampadaires seulement : une douzaine d'ombres
				regler(d, "Shadows", true)
			end
			if not ton and support and support.Material == Enum.Material.Neon then
				regler(support, "Color", l.ampoule)
			end
		end
	elseif d:IsA("TextLabel") and chaud(d.TextColor3) and d:FindFirstAncestor("Rues") then -- panneau de rue de la forge
		regler(d, "TextColor3", neon(n.degrades[n.lieux.Forge].bas))
	elseif d.Name == "Flaque" and d:IsA("BasePart") then
		regler(d, "Color", n.lampes.flaque)
	elseif d:IsA("Decal") then
		if n.affichesRetirees[d.Texture] then
			regler(d, "Transparency", 1)
		end
	elseif (d.Name == "Zebre" or d.Name == "Eclat") and d:IsA("BasePart") then -- Eclat : peinture écaillée des bandes
		local ici = Vector2.new(d.Position.X, d.Position.Z)
		for _, c in n.passages do
			if (ici - Vector2.new(c.X, c.Y)).Magnitude < c.Z then
				return
			end
		end
		regler(d, "Transparency", 1)
	end
end

function DALook.appliquerNexus(map: Instance)
	local perso = Players.LocalPlayer.Character
	if actif or not perso then
		return
	end
	actif = true
	passage += 1
	local moi = passage
	for prop, valeur in DAConfig.Nexus.lumiere do
		regler(Lighting, prop, valeur)
	end
	local bloom = Lighting:FindFirstChildWhichIsA("BloomEffect")
	if bloom then
		for prop, valeur in DAConfig.Nexus.bloom do
			regler(bloom, prop, valeur)
		end
	end
	local ciel = Lighting:FindFirstChildWhichIsA("Sky")
	if ciel then
		for prop, valeur in DAConfig.Nexus.ciel do
			regler(ciel, prop, valeur)
		end
	end
	for _, d in map:GetDescendants() do
		if d.Name == "Immeuble" and d:IsA("Model") then
			teinteDe(d) -- avant de changer la moindre couleur
		end
	end
	for _, d in map:GetDescendants() do
		retoucher(d)
	end
	table.insert(liens, map.DescendantAdded:Connect(function(d)
		task.wait(0.1) -- NexusDecor relève d'abord l'état d'origine des lampes animées
		if passage == moi then
			retoucher(d)
		end
	end))
	contour(perso)
	local kuzu = map:FindFirstChild("Kuzu", true)
	if kuzu then
		contour(kuzu)
	end
	local ici = perso:GetPivot().Position
	local decorNexus = map:WaitForChild("Decor")
	local batiments: { Model } = {}
	for _, lieu in { "Ville", "Forge", "Boutique", "Dechetterie" } do
		for _, b in decorNexus:WaitForChild(lieu):GetChildren() do
			if b:IsA("Model") and (b.Name == "Immeuble" or b.Name == "Usine" or b.Name == "Epicerie" or b.Name == "Hall") then
				table.insert(batiments, b)
			end
		end
	end
	contoursBatiments(batiments)
	local dossier = creer("Folder", { Name = "DA_SaleteNexus" }, workspace)
	-- Deux projecteurs de plus derrière la statue : ceux de devant, tournés d'un demi-tour
	local place = decorNexus:WaitForChild("Place")
	local centre = CFrame.new(DAConfig.Nexus.centrePlace)
	for _, p in place:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Projecteur" or p:FindFirstChildWhichIsA("SpotLight")) then
			local double = p:Clone()
			double.CFrame = centre * CFrame.Angles(0, math.pi, 0) * centre:Inverse() * p.CFrame
			double.Parent = dossier
			table.insert(crees, double)
		end
	end
	local sol = decorNexus:WaitForChild("Rues"):WaitForChild("Carrefour") :: BasePart
	local solY = sol.Position.Y + sol.Size.X / 2
	local faitsImage = 0
	for _, b in batiments do
		if (b:GetPivot().Position - ici).Magnitude > DAConfig.Nexus.rayon then
			continue
		end
		for _, d in b:GetDescendants() do
			if not (d:IsA("BasePart") and (MURS[d.Name] or d.Name == "Fenetres")) or d.Transparency > 0.1 then
				continue
			elseif d.Material == Enum.Material.Glass or (d.Material == Enum.Material.Neon and d.Name ~= "Fenetres") then
				continue
			end
			salir(dossier, d, solY)
			faitsImage += 1
			if faitsImage % DAConfig.Nexus.parImage == 0 then
				RunService.Heartbeat:Wait()
				if passage ~= moi then
					return
				end
			end
		end
	end
end

function DALook.retirer()
	if not actif then
		return
	end
	actif = false
	passage += 1
	for _, l in liens do
		l:Disconnect()
	end
	for i = #crees, 1, -1 do
		crees[i]:Destroy()
	end
	for i = #anciens, 1, -1 do
		local a = anciens[i]
		pcall(function() -- une pièce sortie du streaming peut être détruite
			-- éclairage déjà changé par le jeu (départ en mission) : ne pas l'écraser
			if a.inst ~= Lighting or (a.inst :: any)[a.prop] == a.pose then
				(a.inst :: any)[a.prop] = a.valeur
			end
		end)
	end
	table.clear(liens)
	table.clear(crees)
	table.clear(anciens)
	table.clear(faits)
	table.clear(teintes)
end

return DALook
