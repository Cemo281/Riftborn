--[[
	Riftborn : poser le centre d'entraînement (T2c.31) au bout de la rue de la Fêlure.

	À lancer par le MCP (execute_luau, contexte Edit, verrou Studio pris), sur un Nexus déjà construit par
	tools/map/nexus.luau, après avoir inséré l'asset 129186206215625 (tools/blender_centre.py, v13) dans Workspace
	sous le nom CentreImport. Se relance sans risque : l'ancien centre est remplacé (CentreImport n'est alors utile
	que si ServerStorage.DecorModels.Nexus.CentreEntrainement n'existe pas encore).

	Le script range le modèle, retire les immeubles qui occupent la place et l'ancienne arène, pose le centre, ses
	collisions, ses lumières, ses écrans, et déplace les repères Nexus.Jeu.Entrainement (noms du contrat gardés).
	Étape à part, après nexus.luau : retirer les îlots du plan changerait le tirage de toute la ville.

	Repère du modèle : pivot au sol, au milieu de la façade (−Z). (x, y, z) Blender -> (−x, z, y).
	Les tables PIECES et ROLES viennent du json de l'export ; tailles et centres y sont exacts (l'import est réduit).
]]
local V = Vector3.new
local M = Enum.Material
local CENTRE_POS = V(-2000, 100, 0)
local REPERE = CFrame.new(CENTRE_POS + V(-178, 0, 22)) * CFrame.Angles(0, -math.pi / 2, 0)

-- base, studs par carreau, couleur, relief, rugosité
local TEXTURES = {
	Panneau = { M.Concrete, 12, 76578827051151, 77688463123972, 139489591222422 },
	Hexa = { M.DiamondPlate, 5, 116419043063325, 118199867756839, 88215733275390 },
	Acier = { M.Metal, 5, 118883284671716, 113355889778973, 125779908560819 },
	Banche = { M.Concrete, 12, 125790742180182, 110907092947975, 124232589500455 },
	Beton = { M.Concrete, 10, 96161746549751, 91146003874833, 124103680315429 },
	Parquet = { M.WoodPlanks, 12, 134253296352609, 130909657642798, 105087814692704 },
	Soie = { M.Fabric, 4, 77073600744999, 73805653921295, 140152532388925 },
	SolPoli = { M.Concrete, 20, 111721355638020, 100837941736210, 104563123743971 },
}
-- couleur, matière, transparence, reflet, texture
local ROLES = {
	Acier = { "AEB9CE", M.Metal, 0, 0, "Acier" },
	Acier2 = { "58637C", M.DiamondPlate, 0, 0, "Hexa" },
	Alu = { "8696AC", M.Metal, 0, 0, "Acier" },
	Ambre = { "E8A05A", M.Neon, 0, 0, nil },
	Banniere = { "6949DB", M.Fabric, 0, 0, "Soie" },
	Beton = { "B0B7C5", M.Concrete, 0, 0, "Beton" },
	Beton2 = { "6A738A", M.Concrete, 0, 0, "Banche" },
	Blanc = { "DCEBFF", M.Neon, 0, 0, nil },
	Cadre = { "232838", M.SmoothPlastic, 0, 0, nil },
	Coeur = { "B9F4FF", M.Neon, 0, 0, nil },
	CoeurV = { "D2B8FF", M.Neon, 0, 0, nil },
	Cuivre = { "C98148", M.Metal, 0, 0, "Acier" },
	Cuve = { "1FC8E0", M.SmoothPlastic, 0.74, 0.05, nil },
	CuveV = { "8A3FFF", M.SmoothPlastic, 0.7, 0.05, nil },
	Dalle = { "31384F", M.DiamondPlate, 0, 0, "Hexa" },
	Ecran = { "151033", M.SmoothPlastic, 0, 0, nil },
	Fond = { "14162A", M.SmoothPlastic, 0, 0, nil },
	Holo = { "49D0FF", M.Neon, 0.55, 0, nil },
	LED = { "4EAECA", M.Neon, 0, 0, nil },
	Labo = { "E2EBFB", M.Concrete, 0, 0, "Panneau" },
	Labo2 = { "424D6E", M.Concrete, 0, 0, "Panneau" },
	Parquet = { "C07C48", M.WoodPlanks, 0, 0, "Parquet" },
	Rose = { "FF3FA8", M.Neon, 0, 0, nil },
	Sol = { "7F818A", M.Concrete, 0, 0, "SolPoli" },
	Sol2 = { "4C5068", M.Concrete, 0, 0, "SolPoli" },
	Verre = { "1C3166", M.Glass, 0, 0.2, nil },
	Vert = { "3FD98A", M.Neon, 0, 0, nil },
	Violet = { "7A4DFF", M.Neon, 0, 0, nil },
	Vitre = { "9FDCFF", M.SmoothPlastic, 0.86, 0, nil },
}
-- centre, taille, rôle
local PIECES = {
	Facade_Beton2 = { V(0, 33.5, 4.015), V(140, 67, 8.03), "Beton2" },
	Facade_Alu = { V(0, 44.75, 1.31), V(140, 58.5, 6.82), "Alu" },
	Facade_Cadre = { V(0, 33.5, 0.73), V(140, 67, 14.54), "Cadre" },
	Facade_Fond = { V(0, 37.6, 1.195), V(133.4, 45.2, 2.51), "Fond" },
	Facade_LED = { V(0, 30.125, -1.86), V(133.4, 44.85, 3.72), "LED" },
	Facade_Violet = { V(0, 37.35, -16.5941), V(135.44, 74.7, 42.8118), "Violet" },
	Facade_Ambre = { V(0, 8.25, 2.55), V(43.2, 10.5, 0.1), "Ambre" },
	Facade_Blanc = { V(0, 31.6155, 1.85), V(44, 59.231, 10.5), "Blanc" },
	Facade_Acier = { V(0, 32.45, 0), V(137, 64.9, 10.8), "Acier" },
	Facade_Acier2 = { V(0, 35, 1), V(92, 70, 14), "Acier2" },
	Facade_Ecran = { V(0, 39.7, -1.425), V(77.4, 46.4, 1.25), "Ecran" },
	Facade_Labo = { V(0, 16.5, -3.75), V(133.4, 33, 5.5), "Labo" },
	Facade_Labo2 = { V(0, 29.5, -3.25), V(133.4, 59, 6.5), "Labo2" },
	Hall_Beton = { V(0, 20.5, 93.5), V(140, 41, 169), "Beton" },
	Hall_Beton2 = { V(0, 22.5, 93), V(140, 45, 170), "Beton2" },
	Hall_Sol = { V(0, 0, 89), V(140, 0.05, 178), "Sol" },
	Hall_Alu = { V(0, 16.5, 93), V(140, 33, 170), "Alu" },
	Hall_Cadre = { V(0, 22.5, 93), V(140, 45, 170), "Cadre" },
	Hall_Verre = { V(0, 36, 93), V(140, 6, 170), "Verre" },
	Hall_Banniere = { V(-67.8, 24.4, 92.6), V(0.05, 13.2, 140.6), "Banniere" },
	Hall_LED = { V(0, 16.61, 93), V(138.96, 32.58, 170), "LED" },
	Hall_Violet = { V(0, 13.24, 91.925), V(62.1, 26.32, 167.85), "Violet" },
	Hall_Blanc = { V(0, 1.24, 91), V(16.1, 0.05, 16.1), "Blanc" },
	Hall_Vert = { V(-12, 5, 164.5), V(92, 6.8, 20), "Vert" },
	Hall_Acier2 = { V(-46, 15.75, 87.95), V(44.8, 31.5, 150.9), "Acier2" },
	Hall_Ecran = { V(-20.7031, 19.7, 96.575), V(95.4062, 31.6, 158.85), "Ecran" },
	Hall_Parquet = { V(0, 1.265, 91), V(28, 0.13, 28), "Parquet" },
	Hall_Labo = { V(0, 5.5, 93), V(140, 11, 170), "Labo" },
	Hall_Labo2 = { V(19.7104, 17.3, 93), V(100.579, 31.4, 170), "Labo2" },
	Hall_Dalle = { V(-2.2, 0.6, 92), V(132.4, 1.2, 164), "Dalle" },
	Hall_Rose = { V(48, 0.14, 91), V(32, 0.05, 140), "Rose" },
	Hall_Vitre = { V(-54.9, 3.2, 83), V(27, 4, 140), "Vitre" },
	Toit_Beton = { V(0, 36, 93), V(71, 3, 170), "Beton" },
	Toit_Beton2 = { V(0, 23.25, 93.025), V(140.07, 46.5, 170.05), "Beton2" },
	Toit_Alu = { V(0, 39.9, 92.5), V(140.174, 9.8, 148), "Alu" },
	Toit_Cadre = { V(0, 39.5, 93), V(140, 11, 170), "Cadre" },
	Toit_Violet = { V(0, 34, 91), V(54, 0.05, 54), "Violet" },
	Toit_Blanc = { V(0, 38.85, 92.5), V(116, 0.3, 147.6), "Blanc" },
	Labo_Alu = { V(-15.44, 26.3, 53.06), V(43.28, 35.4, 76.28), "Alu" },
	Labo_Cadre = { V(0, 18.8482, 92.9824), V(139.8, 37.6964, 163.665), "Cadre" },
	Labo_Fond = { V(37.6, 1.35, 11.14), V(11.8, 1.1, 0.05), "Fond" },
	Labo_LED = { V(-0.33, 15.8275, 92.3239), V(139.18, 31.545, 164.692), "LED" },
	Labo_Violet = { V(0.155, 17.275, 93.0554), V(138.21, 34.45, 163.831), "Violet" },
	Labo_Blanc = { V(0.94, 12.89, 91.9199), V(134.68, 22.92, 163.84), "Blanc" },
	Labo_Vert = { V(66.82, 4.9, 100.775), V(0.05, 7.9, 107.95), "Vert" },
	Labo_Sol2 = { V(-4.5, 0.015, 83.5), V(81, 0.05, 147), "Sol2" },
	Labo_Acier = { V(0.976, 17.725, 91.755), V(134.272, 32.55, 163.81), "Acier" },
	Labo_Acier2 = { V(1.25, 22.5, 91.9561), V(137.5, 45, 165.912), "Acier2" },
	Labo_Ecran = { V(0.1, 17.595, 91.55), V(138.4, 28.99, 160.6), "Ecran" },
	Labo_Labo = { V(0.03, 16.3, 92.725), V(139.94, 32.6, 165.45), "Labo" },
	Labo_Labo2 = { V(0.03, 16.3, 84.225), V(139.94, 32.6, 151.85), "Labo2" },
	Labo_Rose = { V(40, 8.9054, 85), V(58.3, 17.7009, 150), "Rose" },
	Labo_Vitre = { V(62.5, 19.1, 85), V(0.05, 10.6, 150), "Vitre" },
	Labo_Cuve = { V(66.6, 5.8, 84.95), V(4.2, 8.8, 111.8), "Cuve" },
	Labo_CuveV = { V(0.85, 17.7, 105.437), V(135.7, 32.6, 137.975), "CuveV" },
	Labo_Holo = { V(53.15, 4.65, 17), V(5.3, 0.9, 2), "Holo" },
	Labo_Coeur = { V(66.6, 5.825, 84.95), V(0.756, 6.125, 108.356), "Coeur" },
	Labo_CoeurV = { V(1.219, 17.4438, 105.106), V(131.518, 29.3625, 133.868), "CoeurV" },
	Cyber_Cadre = { V(-0.136, 20.0316, 93), V(135.972, 39.1937, 170), "Cadre" },
	Cyber_LED = { V(0, 7.93, 93.3), V(135.8, 15.14, 167.28), "LED" },
	Cyber_Violet = { V(0, 11.79, 84.12), V(135.8, 20.52, 152.24), "Violet" },
	Cyber_Ambre = { V(0, 36.7, 92), V(103, 0.05, 94.8329), "Ambre" },
	Cyber_Acier = { V(0, 22.5, 93.3), V(141.8, 37.8, 170.6), "Acier" },
	Cyber_Acier2 = { V(0, 19.3, 93.1), V(140.8, 38.6, 170.2), "Acier2" },
	Cyber_Cuivre = { V(0, 35.4, 93), V(136.2, 0.866, 170), "Cuivre" },
	Cyber_Rose = { V(48, 1.525, 91), V(26.5958, 2.75, 134.596), "Rose" },
	Nom_Blanc = { V(0, 39.5, -4.3764), V(41.165, 5.4141, 0.3872), "Blanc" },
}

-- planches d'images (tools/ecrans_centre.py)
local PLANCHES = { 92761013845171, 139771393083114, 118782986835276, 117454004793920, 132235811043931 }
-- planche, x, y, largeur, hauteur en pixels
local TUILES = {
	Impact = { 1, 0, 0, 1024, 464 },
	Faille = { 1, 0, 464, 1024, 464 },
	Reflexe = { 2, 0, 0, 1024, 464 },
	Cardio = { 2, 0, 464, 1024, 464 },
	Corps = { 3, 0, 0, 448, 512 },
	Radar = { 3, 448, 0, 448, 512 },
	Spectre = { 3, 0, 512, 448, 512 },
	Suivi = { 3, 448, 512, 448, 512 },
	Records = { 4, 0, 0, 1024, 360 },
	Box = { 4, 0, 360, 512, 244 },
	Cube = { 4, 512, 360, 512, 235 },
	Boissons = { 4, 0, 610, 256, 414 },
	Console = { 4, 256, 610, 256, 402 },
	Logo = { 5, 0, 0, 512, 512 }, -- tools/logo_centre.py
}
-- x, y, z (repère Blender), largeur, hauteur, sens, penché, tuile
local ECRANS = {
	{ 0, 175.94, 26, 54, 19, 0, 0, "Records" },
	{ 68.041, 21.75, 15.292, 9.2, 4.4, -90, 8, "Box" },
	{ 68.041, 39.25, 15.292, 9.2, 4.4, -90, 8, "Box" },
	{ 68.041, 56.75, 15.292, 9.2, 4.4, -90, 8, "Box" },
	{ 68.041, 74.25, 15.292, 9.2, 4.4, -90, 8, "Box" },
	{ 68.041, 91.75, 15.292, 9.2, 4.4, -90, 8, "Box" },
	{ 68.041, 109.25, 15.292, 9.2, 4.4, -90, 8, "Box" },
	{ 68.041, 126.75, 15.292, 9.2, 4.4, -90, 8, "Box" },
	{ 68.041, 144.25, 15.292, 9.2, 4.4, -90, 8, "Box" },
	{ -67.34, 34.85, 5.2, 1.4, 2.2, 90, 0, "Console" },
	{ -67.34, 68.25, 5.2, 1.4, 2.2, 90, 0, "Console" },
	{ -67.34, 101.65, 5.2, 1.4, 2.2, 90, 0, "Console" },
	{ -67.34, 135.05, 5.2, 1.4, 2.2, 90, 0, "Console" },
	{ -69.24, 18.15, 20.4, 11, 4.98, 90, 0, "Faille" },
	{ -69.24, 34.85, 20.4, 11, 4.98, 90, 0, "Reflexe" },
	{ -69.24, 51.55, 20.4, 11, 4.98, 90, 0, "Cardio" },
	{ -69.24, 68.25, 20.4, 11, 4.98, 90, 0, "Impact" },
	{ -69.24, 84.95, 20.4, 11, 4.98, 90, 0, "Faille" },
	{ -69.24, 101.65, 20.4, 11, 4.98, 90, 0, "Reflexe" },
	{ -69.24, 118.35, 20.4, 11, 4.98, 90, 0, "Cardio" },
	{ -69.24, 135.05, 20.4, 11, 4.98, 90, 0, "Impact" },
	{ -69.24, 151.75, 20.4, 11, 4.98, 90, 0, "Faille" },
	{ -68.94, 18.15, 29.6, 11, 4.98, 90, 0, "Reflexe" },
	{ -68.94, 51.55, 29.6, 11, 4.98, 90, 0, "Cardio" },
	{ -68.94, 84.95, 29.6, 11, 4.98, 90, 0, "Impact" },
	{ -68.94, 118.35, 29.6, 11, 4.98, 90, 0, "Faille" },
	{ -68.94, 151.75, 29.6, 11, 4.98, 90, 0, "Reflexe" },
	{ 69.04, 34.85, 25.5, 6.8, 7.77, -90, 0, "Corps" },
	{ 69.04, 68.25, 25.5, 6.8, 7.77, -90, 0, "Radar" },
	{ 69.04, 101.65, 25.5, 6.8, 7.77, -90, 0, "Spectre" },
	{ 69.04, 135.05, 25.5, 6.8, 7.77, -90, 0, "Suivi" },
	{ 69.04, 168.45, 25.5, 6.8, 7.77, -90, 0, "Corps" },
	{ 0, 82.741, 27.988, 14, 6.42, 0, 12, "Cube" },
	{ 8.259, 91, 27.988, 14, 6.42, 90, 12, "Cube" },
	{ 0, 99.259, 27.988, 14, 6.42, 180, 12, "Cube" },
	{ -8.259, 91, 27.988, 14, 6.42, 270, 12, "Cube" },
	{ -42.4, 11.31, 5.2, 2.6, 4.2, 180, 0, "Boissons" },
	{ -38, 11.31, 5.2, 2.6, 4.2, 180, 0, "Boissons" },
	{ -33.6, 11.31, 5.2, 2.6, 4.2, 180, 0, "Boissons" },
}

local function hex(s: string): Color3
	return Color3.fromHex(s)
end
local nexus = workspace.Nexus
local decor = nexus.Decor
local MODELES = game:GetService("ServerStorage").DecorModels.Nexus

-- 1. Matières -------------------------------------------------------------------------------
local MaterialService = game:GetService("MaterialService")
for nom, d in TEXTURES do
	local v = MaterialService:FindFirstChild("Centre_" .. nom) or Instance.new("MaterialVariant")
	v.Name = "Centre_" .. nom
	v.BaseMaterial = d[1]
	v.StudsPerTile = d[2]
	v.ColorMap = "rbxassetid://" .. d[3]
	v.NormalMap = "rbxassetid://" .. d[4]
	v.RoughnessMap = "rbxassetid://" .. d[5]
	v.Parent = MaterialService
end

-- 2. Modèle rangé dans ServerStorage ----------------------------------------------------------
local import = workspace:FindFirstChild("CentreImport")
if import then
	local source = {}
	for _, d in import:GetDescendants() do
		assert(not d:IsA("LuaSourceContainer"), "script dans l'import")
		if d:IsA("MeshPart") then
			source[d.Name] = d
		end
	end
	local m = Instance.new("Model")
	m.Name = "CentreEntrainement"
	for nom, r in PIECES do
		local role = assert(ROLES[r[3]], r[3])
		local p = assert(source[nom], "pièce absente : " .. nom):Clone()
		p:ClearAllChildren()
		p.Name = nom
		p.Size = r[2]
		p.CFrame = CFrame.new(r[1])
		p.Color = hex(role[1])
		p.TextureID = ""
		p.Material = role[2]
		p.MaterialVariant = if role[5] then "Centre_" .. role[5] else ""
		p.Transparency = role[3]
		p.Reflectance = role[4]
		p.RenderFidelity = Enum.RenderFidelity.Precise
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		-- le toit et les murs portent l'ombre (la nuit du Nexus vient d'en haut) ; le reste n'en a pas besoin
		p.CastShadow = nom == "Toit_Beton2" or nom == "Facade_Beton2" or nom == "Facade_Beton"
		p.Parent = m
	end
	m.WorldPivot = CFrame.new()
	m:SetAttribute("Asset", 129186206215625)
	if MODELES:FindFirstChild("CentreEntrainement") then
		MODELES.CentreEntrainement:Destroy()
	end
	m.Parent = MODELES
	import:Destroy()
end

-- 3. Faire la place : immeubles et décor sur l'emprise du hall et de l'esplanade ---------------------
local function touche(b: BasePart): boolean
	local l = REPERE:ToObjectSpace(b.CFrame)
	local s = b.Size / 2
	local r, u, k = l.RightVector, l.UpVector, l.LookVector
	local hx = math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(k.X) * s.Z
	local hz = math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(k.Z) * s.Z
	local ax = math.abs(l.X) - hx
	return (l.Z + hz > -1 and l.Z - hz < 179 and ax < 71) or (l.Z + hz > -38 and l.Z - hz < 0 and ax < 46)
end
local retires, orphelins = {}, 0
for _, m in decor.Ville:GetDescendants() do
	if m.Name == "Immeuble" and m:IsA("Model") then
		for _, b in m:GetDescendants() do
			if b:IsA("BasePart") and touche(b) then
				table.insert(retires, m)
				break
			end
		end
	end
end
local boites = {}
for _, m in retires do
	local cf, t = m:GetBoundingBox()
	table.insert(boites, { cf, t / 2 + V(1.5, 1.5, 1.5) })
	m:Destroy()
end
-- tuyaux, climatiseurs, affiches… accrochés à un immeuble retiré
for _, b in decor.Ville:GetDescendants() do
	if b:IsA("BasePart") and not b:FindFirstAncestor("Immeuble") and b.Size.Magnitude < 40 then
		for _, bo in boites do
			local l = bo[1]:PointToObjectSpace(b.Position)
			if math.abs(l.X) < bo[2].X and math.abs(l.Y) < bo[2].Y and math.abs(l.Z) < bo[2].Z then
				orphelins += 1
				b:Destroy()
				break
			end
		end
	end
end
decor.Entrainement:ClearAllChildren() -- l'ancienne arène, ou l'ancien centre

-- 4. Pose ---------------------------------------------------------------------------------
local f = decor.Entrainement
local centre = MODELES.CentreEntrainement:Clone()
centre:PivotTo(REPERE)
centre.Parent = f

local function dossier(nom: string): Folder
	local d = Instance.new("Folder")
	d.Name = nom
	d.Parent = f
	return d
end
-- pavé invisible donné dans le repère de Blender (x, y, z : z est la hauteur)
local collisions = dossier("Collisions")
local function col(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, tour: number?): Part
	local p = Instance.new("Part")
	p.Name = "Collision"
	p.Anchored = true
	p.Transparency = 1
	p.CastShadow = false
	p.CanTouch = false
	p.Size = V(x1 - x0, z1 - z0, y1 - y0)
	p.CFrame = REPERE * CFrame.new(-(x0 + x1) / 2, (z0 + z1) / 2, (y0 + y1) / 2) * CFrame.Angles(0, tour or 0, 0)
	p.Parent = collisions
	return p
end
local function disque(x: number, y: number, r: number, h: number)
	local p = col(x - h / 2, x + h / 2, y - r, y + r, h / 2 - r, h / 2 + r)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = REPERE * CFrame.new(-x, h / 2, y) * CFrame.Angles(0, 0, math.pi / 2)
end
local CY, BOX, CERCLES, ARCHES = 91, {}, { 37, 73, 109, 145 }, {}
for i = 0, 7 do
	BOX[i + 1] = 21.75 + 17.5 * i
end
for i = 0, 5 do
	ARCHES[i + 1] = -26 + 15 * i
end
col(-70, 70, 0, 178, -2, 0) -- sol
col(-72, -70, 0, 180, -2, 47) -- murs
col(70, 72, 0, 180, -2, 47)
col(-72, 72, 178, 180, -2, 47)
for _, s in { -1, 1 } do -- façade et piédroits du portail
	local function cote(a: number, b: number, y0: number, y1: number, h: number)
		col(math.min(s * a, s * b), math.max(s * a, s * b), y0, y1, 0, h)
	end
	cote(22, 70, 0, 8, 57)
	cote(22, 30, -6.5, 0, 33)
	cote(19.2, 22, 2.6, 5.4, 20.5) -- vantaux blindés
	cote(30, 70, -3.9, 0, 13)
	for _, x in { 31.6, 40.6, 49.6, 58.6, 67.6 } do -- contreforts
		cote(x - 0.9, x + 0.9, -5.4, 0, 15)
	end
end
col(-22, 22, 0, 8, 26, 65)
col(-22, 22, -6.5, 0, 26, 33) -- linteau
col(-70, -64.3, 28, 160, 0, 13) -- cuves et serveurs
col(-70, -62.5, 10, 160, 13, 25.4) -- galerie vitrée
disque(0, CY, 31, 1.2) -- arène
for k = 0, 2 do -- gradins
	local r0, h = 35.5 + 3.4 * k, 1.6 * (k + 1)
	for i = 0, 11 do
		local t = math.rad(48 + 84 * (i + 0.5) / 12)
		local rm, l = r0 + 1.7, 2 * (r0 + 3.4) * math.tan(math.rad(3.5))
		local p = col(0, l, 0, 3.4, 0, h)
		p.CFrame = REPERE * CFrame.new(-rm * math.cos(t), h / 2, CY + rm * math.sin(t)) * CFrame.Angles(0, t - math.pi / 2, 0)
	end
end
for i = 0, 8 do -- cloisons des box
	local y = 13 + 17.5 * i
	col(40.3, 68.4, y - 0.3, y + 0.3, 0, 9)
end
for _, y in BOX do
	col(42, 70, y - 8.2, y + 8.2, 0, 0.3)
end
for _, y in CERCLES do -- bornes des cercles d'esquive
	for k = 0, 3 do
		local t = math.pi / 4 + k * math.pi / 2
		local x, z = -48 + 18 * math.cos(t), y + 18 * math.sin(t)
		col(x - 0.7, x + 0.7, z - 0.7, z + 0.7, 0, 2.9)
	end
end
for _, y in { 154.4, 174 } do -- rails et montants de la piste de dash
	col(-34, 58, y, y + 0.6, 0, 1.8)
end
for _, x in ARCHES do
	col(x - 0.7, x + 0.7, 154, 155.4, 0, 9)
	col(x - 0.7, x + 0.7, 173.6, 175, 0, 9)
	col(x - 0.7, x + 0.7, 154, 175, 9, 10)
end
for _, x in { -64, 64 } do -- colonnes de faille
	col(x - 3, x + 3, 168.5, 174.5, 0, 35)
end
col(23.6, 34.4, 25.2, 28.8, 0, 3.6) -- borne des défis et son écran
col(26, 32, 27.2, 27.7, 3.6, 7.6)
for _, x in { -25.5, 25.5 } do -- socles des hologrammes
	disque(x, 13, 2.8, 1.2)
end
col(-61, -47, 15.7, 18.3, 0, 4) -- scanner : table, puis les deux côtés de l'anneau
col(-55.6, -52.4, 12.1, 14.2, 0, 10.5)
col(-55.6, -52.4, 19.8, 21.9, 0, 10.5)
col(-44, -31.2, 8, 11.2, 0, 8.4) -- distributeurs
for _, y in { 16, 24 } do
	col(-32, -20, y, y + 2.4, 0, 1.8) -- bancs
end
for _, x in { 33, 37 } do
	col(x - 1.1, x + 1.1, 13.9, 16.1, 2.6, 8.6) -- sacs
end
for _, x in { 31, 39 } do
	col(x - 0.3, x + 0.3, 9, 9.6, 0, 12)
	col(x - 0.3, x + 0.3, 20.4, 21, 0, 12)
end

-- esplanade : le dallage du seuil continue jusqu'à la façade
local esplanade = col(-46, 46, -39.6, 0, -2, 0)
esplanade.Name = "Esplanade"
esplanade.Parent = f
esplanade.Transparency = 0
esplanade.Color = hex("8A909C")
esplanade.Material = M.Pavement
if MaterialService:FindFirstChild("Ville_Dalles") then
	esplanade.MaterialVariant = "Ville_Dalles"
end

-- 5. Écrans ---------------------------------------------------------------------------------
local ecrans = dossier("Ecrans")
local VIOLET, CYAN, BLANC = hex("9B6BFF"), hex("5CE1FF"), hex("DCEBFF")
local SARPANCH = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local KANJI = Font.fromEnum(Enum.Font.GothamBlack)
-- centre (repère Blender), largeur, hauteur, sens de la face (degrés : 0 = vers la rue), lignes { texte, y, hauteur, couleur, police }
local function ecran(x: number, y: number, z: number, l: number, h: number, sens: number, lignes, penche: number?, tuile: string?, teinte: Color3?)
	local p = Instance.new("Part")
	p.Name = "Ecran"
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Size = V(l, h, 0.05)
	p.CFrame = REPERE * CFrame.new(-x, z, y) * CFrame.Angles(0, math.rad(sens), 0) * CFrame.Angles(-math.rad(penche or 0), 0, 0)
	local function gui(ordre: number, pixels: number): SurfaceGui
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = pixels
		g.LightInfluence = 0
		g.Brightness = 1.3
		g.MaxDistance = 250
		g.ZOffset = ordre
		g.Parent = p
		return g
	end
	if tuile then
		local t = TUILES[tuile]
		local im = Instance.new("ImageLabel")
		im.BackgroundTransparency = 1
		im.Size = UDim2.fromScale(1, 1)
		im.Image = "rbxassetid://" .. PLANCHES[t[1]]
		im.ImageRectOffset = Vector2.new(t[2], t[3])
		im.ImageRectSize = Vector2.new(t[4], t[5])
		im.ImageColor3 = teinte or Color3.new(1, 1, 1)
		im.Parent = gui(0, math.min(100, t[4] / l))
	end
	if #lignes > 0 then
		-- TextScaled s'arrête à 100 pixels : la ligne la plus haute de l'écran doit y tenir
		local haute = 0
		for _, li in lignes do
			haute = math.max(haute, li[3] * h)
		end
		local g = gui(1, math.min(50, 100 / haute))
		for _, li in lignes do
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Position = UDim2.fromScale(0.04, li[2])
			t.Size = UDim2.fromScale(0.92, li[3])
			t.Text = li[1]
			t.TextColor3 = li[4]
			t.FontFace = li[5] or SARPANCH
			t.TextScaled = true
			t.Parent = g
		end
	end
	p.Parent = ecrans
	return p
end
local function textes(tuile: string, y: number)
	if tuile == "Box" then
		return { { "BOX " .. math.round((y - BOX[1]) / 17.5) + 1, 0.2, 0.55, CYAN } }
	end
	return {}
end
for _, e in ECRANS do
	local p = ecran(e[1], e[2], e[3], e[4], e[5], e[6], textes(e[8], e[2]), e[7], e[8])
	if e[8] == "Records" then -- le classement est écrit par RecordService
		local ancien = nexus.Jeu.Entrainement:FindFirstChild("EcranRecords")
		if ancien then
			ancien:Destroy()
		end
		p.Name = "EcranRecords"
		p.Parent = nexus.Jeu.Entrainement
	end
	if e[8] == "Cube" then -- le logo devant le fond de l'écran
		local t = math.rad(e[6])
		ecran(e[1] + 0.08 * math.sin(t), e[2] - 0.08 * math.cos(t), e[3], 5.4, 5.4, e[6], {}, e[7], "Logo")
	end
end
for x, mot in { [-36.1] = { "訓", "練", "所" }, [36.1] = { "心", "技", "体" } } do
	for i, c in mot do
		ecran(x, -2.2, 42 - 10 * (i - 1), 5, 6, 0, { { c, 0, 1, BLANC, KANJI } })
	end
end
ecran(29, 27.05, 5.6, 5.4, 3.4, 0, { { "DÉFIS", 0.1, 0.5, CYAN }, { "CHOISIS LE TIEN", 0.64, 0.24, BLANC } })
for i, c in { "心", "技", "体" } do
	ecran(67.6, 25.8 + 66.8 * (i - 1), 25.5, 6, 6, -90, { { c, 0, 1, BLANC, KANJI } })
end
for _, x in { -25.5, 25.5 } do -- logos flottants au-dessus des socles de l'entrée
	ecran(x, 12.97, 6.6, 6, 6, 0, {}, 0, "Logo", hex("18B4E8"))
	ecran(x, 13.03, 6.6, 6, 6, 180, {}, 0, "Logo", hex("18B4E8"))
end

-- 6. Lumières (sans ombres) --------------------------------------------------------------------
local lumieres = dossier("Lumieres")
local function lampe(x: number, y: number, z: number, couleur: string, portee: number, eclat: number)
	local p = col(x - 0.5, x + 0.5, y - 0.5, y + 0.5, z - 0.5, z + 0.5)
	p.Name = "Lampe"
	p.CanCollide, p.CanQuery = false, false
	p.Parent = lumieres
	local l = Instance.new("PointLight")
	l.Color = hex(couleur)
	l.Range = portee
	l.Brightness = eclat
	l.Shadows = false
	l.Parent = p
end
for _, y in { 28, 70, 112, 154 } do
	lampe(-30, y, 26, "CFE0FF", 50, 0.75)
	lampe(36, y, 26, "DCE8FF", 52, 1.1)
end
lampe(0, CY, 21, "E4DBFF", 44, 2)
lampe(0, 30, 24, "C9C4FF", 44, 1)
for i, y in { 35, 68, 102, 135 } do
	lampe(-62, y, 6, if i % 2 == 0 then "3FD8F0" else "B060FF", 18, 0.8)
end
lampe(0, -14, 20, "B9A8FF", 46, 1.4)

-- étincelles qui montent dans les cuves
local function etincelles(x: number, y: number, r: number, z0: number, z1: number, couleur: string, debit: number)
	local p = col(x - r * 0.6, x + r * 0.6, y - r * 0.6, y + r * 0.6, z0, z0 + 0.2)
	p.Name = "Etincelles"
	p.CanCollide, p.CanQuery = false, false
	p.Parent = lumieres
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(hex(couleur))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.28), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0.25)
	e.Speed = NumberRange.new((z1 - z0) / 4.5)
	e.Lifetime = NumberRange.new(3, 4.2)
	e.SpreadAngle = Vector2.zero
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = debit
	e.Parent = p
end
for i, yc in { 34.85, 68.25, 101.65, 135.05 } do
	for k, dy in { -3.7, 3.7 } do
		local violet = (i - 1 + k - 1) % 2 == 1
		etincelles(-66.6, yc + dy, 2.1, 2.2, 9.6, if violet then "C9A8FF" else "A8F0FF", 5)
	end
end
for _, x in { -64, 64 } do
	etincelles(x, 171.5, 3, 4, 33, "C9A8FF", 12)
end

-- 7. Repères de jeu (contrat : Mannequins, Zone, Lasers, Depart, EcranRecords ; Stations.Defis) -------------------------------------------------------
local ent = nexus.Jeu.Entrainement
ent.Mannequins:ClearAllChildren()
-- `vers` : direction du regard dans le repère de Blender
local function emplacement(nom: string, x: number, y: number, z: number, vx: number, vy: number)
	local p = col(x - 1, x + 1, y - 1, y + 1, z, z + 1)
	p.Name = nom
	p.CanCollide, p.CanQuery = false, false
	local dir = REPERE:VectorToWorldSpace(V(-vx, 0, vy))
	p.CFrame = CFrame.lookAt(p.Position, p.Position + dir)
	p.Parent = ent.Mannequins
end
for i, y in BOX do
	emplacement("Mannequin" .. i, 62, y, 0.6, -1, 0)
end
for i, y in CERCLES do
	emplacement("Sparring" .. i, -48, y, 0.2, 1, 0)
end
-- lasers de la piste : axe X du repère = sens de la piste, Laser1 au départ
for _, nom in { "Lasers", "Depart" } do
	if ent:FindFirstChild(nom) then
		ent[nom]:Destroy()
	end
end
local lasers = Instance.new("Folder")
lasers.Name = "Lasers"
lasers.Parent = ent
local function repere(nom: string, parent: Instance, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number): Part
	local p = col(x0, x1, y0, y1, z0, z1)
	p.Name = nom
	p.CanCollide, p.CanQuery = false, false
	p.Parent = parent
	return p
end
for i, x in ARCHES do
	repere("Laser" .. i, lasers, x - 0.1, x + 0.1, 155.4, 173.6, 0.5, 8.5)
end
repere("Depart", ent, -32.5, -30.5, 163.5, 165.5, 0, 0.2)
-- borne des défis : invite de StationController, sur le volume du comptoir
local stations = nexus.Jeu.Stations
if stations:FindFirstChild("Defis") then
	stations.Defis:Destroy()
end
local borne = Instance.new("Model")
borne.Name = "Defis"
borne.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
borne.Parent = stations
borne.PrimaryPart = repere("Comptoir", borne, 23.5, 34.5, 25.1, 28.9, 0, 3.7)
local zone = ent.Zone
zone.Shape = Enum.PartType.Block
zone.Size = V(140, 45, 170)
zone.CFrame = REPERE * CFrame.new(0, 22.5, 93)

local n = 0
for _, m in decor.Ville:GetDescendants() do
	if m.Name == "Immeuble" then
		n += 1
	end
end
return ("centre posé : %d immeubles retirés, %d pièces accrochées retirées, %d immeubles restants"):format(#retires, orphelins, n)
