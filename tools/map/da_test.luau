--[[
	Riftborn : construit la zone de test de DA « Réaliste + encre » (Workspace.DA_Test).

	À lancer par le MCP (execute_luau, Edit, verrou Studio pris). Relançable : il remplace DA_Test et les
	MaterialVariant DA_*, et ne touche à rien d'autre (les immeubles de VilleEnvahie sont copiés).
	Pour tout retirer : supprimer Workspace.DA_Test et MaterialService.DA_*.
	La coque (asset 131845346233427) vient de Blender : rig R6 du projet, corps 2016 gonflé de 0,06, faces retournées.
]]

local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local O = Vector3.new(-900, 110, 3000) -- dessus du sol ; loin du Nexus et de la Ville envahie
local AUTEUR = 11827260048 -- avatar du joueur factice
local COQUE = 131845346233427

local MATIERES = {
	{ nom = "DA_Beton", base = Enum.Material.Concrete, tuile = 15, cartes = { 75270347573173, 106206142709600, 78860613726555 } },
	{ nom = "DA_Metal", base = Enum.Material.Metal, tuile = 9, cartes = { 72682634239631, 105566965261064, 80307146662252 } },
	{ nom = "DA_Sol", base = Enum.Material.Asphalt, tuile = 22, cartes = { 85515992357383, 114491095367279, 93528484665391 } },
}

for _, m in MATIERES do
	local v = MaterialService:FindFirstChild(m.nom) or Instance.new("MaterialVariant")
	v.Name, v.BaseMaterial, v.StudsPerTile = m.nom, m.base, m.tuile
	v.ColorMap, v.NormalMap, v.RoughnessMap = "rbxassetid://" .. m.cartes[1], "rbxassetid://" .. m.cartes[2], "rbxassetid://" .. m.cartes[3]
	v.Parent = MaterialService
end

local ancienne = workspace:FindFirstChild("DA_Test")
if ancienne then
	ancienne:Destroy()
end
local zone = Instance.new("Folder")
zone.Name = "DA_Test"
local decor, persos = Instance.new("Folder"), Instance.new("Folder")
decor.Name, persos.Name = "Decor", "Persos"
decor.Parent, persos.Parent = zone, zone
zone:SetAttribute("Arrivee", CFrame.new(O + Vector3.new(3, 3.2, 26)))

local function piece(nom, taille, cf, matiere, couleur, parent)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Material, p.Color = nom, taille, cf, matiere, couleur
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

piece("Sol", Vector3.new(84, 4, 90), CFrame.new(O - Vector3.new(0, 2, 0)), Enum.Material.Asphalt, Color3.fromRGB(92, 94, 98), zone)

-- Immeubles en ruine de la Ville envahie -------------------------------------------------

local function boite(m)
	local mn, mx = Vector3.one * 1e9, Vector3.one * -1e9
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local c, s = p.CFrame, p.Size / 2
			local r, u, l = c.RightVector * s.X, c.UpVector * s.Y, c.LookVector * s.Z
			local e = r:Abs() + u:Abs() + l:Abs()
			mn, mx = mn:Min(c.Position - e), mx:Max(c.Position + e)
		end
	end
	return mn, mx
end

-- quartier, rang, centre x/z de l'emprise, tour (degrés)
local IMMEUBLES = {
	{ "Quartier1", 14, -28, 20, 0 },
	{ "Quartier2", 7, -29, -21, 0 },
	{ "Quartier0", 5, 27, -20, 0 },
	{ "Quartier3", 18, 24, 18, 0 },
}
for _, i in IMMEUBLES do
	local source = workspace.VilleEnvahie[i[1]]:GetChildren()[i[2]]
	assert(source and source.Name == "Immeuble", "immeuble introuvable : " .. i[1])
	local m = source:Clone()
	for _, d in m:GetDescendants() do
		local plante = d:IsA("BasePart") and (d.Material == Enum.Material.LeafyGrass or d.Material == Enum.Material.Grass)
		if plante or d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	m:PivotTo(CFrame.Angles(0, math.rad(i[5]), 0) * m:GetPivot())
	local mn, mx = boite(m)
	local c = (mn + mx) / 2
	m:PivotTo(m:GetPivot() + Vector3.new(O.X + i[3] - c.X, O.Y - 0.6 - mn.Y, O.Z + i[4] - c.Z))
	m.Parent = decor
end

local epave = workspace.VilleEnvahie.Rue1:FindFirstChild("Epave"):Clone()
for _, d in epave:GetDescendants() do
	if d:IsA("BasePart") and d.Material == Enum.Material.LeafyGrass or d:IsA("LuaSourceContainer") then
		d:Destroy()
	end
end
do
	epave:PivotTo(CFrame.Angles(0, math.rad(62), 0) * epave:GetPivot())
	local mn, mx = boite(epave)
	local c = (mn + mx) / 2
	epave:PivotTo(epave:GetPivot() + Vector3.new(O.X + 8 - c.X, O.Y - mn.Y, O.Z - 26 - c.Z))
	epave.Parent = decor
end

-- Gravats et pan de mur écroulé : la ruelle reste libre au milieu.
local rng = Random.new(7)
local gravats = Instance.new("Model")
gravats.Name = "Gravats"
for _, tas in { { -12, -8, 14 }, { 12, 6, 12 }, { -11, 14, 9 }, { 11, -12, 12 }, { -6, -36, 12 }, { 14, 34, 8 } } do
	for _ = 1, tas[3] do
		local s = rng:NextNumber(0.5, 2.6)
		local taille = Vector3.new(s * rng:NextNumber(0.8, 1.6), s * rng:NextNumber(0.35, 0.8), s * rng:NextNumber(0.7, 1.3))
		local x, z = tas[1] + rng:NextNumber(-3.2, 3.2), tas[2] + rng:NextNumber(-4, 4)
		local a = CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.3), rng:NextNumber(-0.5, 0.5))
		piece("Gravat", taille, CFrame.new(O + Vector3.new(x, taille.Y * 0.3, z)) * a, Enum.Material.Concrete, Color3.fromRGB(128, 128, 126), gravats)
	end
end
for i = 1, 5 do
	local h = ({ 9, 6.5, 4, 7.5, 3 })[i]
	piece("Muret", Vector3.new(4.4, h, 1.2), CFrame.new(O + Vector3.new(-17 + i * 4.2, h / 2 - 0.3, -42)) * CFrame.Angles(0, 0, rng:NextNumber(-0.05, 0.05)),
		Enum.Material.Concrete, Color3.fromRGB(120, 121, 122), gravats)
end
gravats.Parent = decor
for i, z in { -30, 2, 30 } do
	local cote = if i == 2 then 1 else -1
	piece("Tole", Vector3.new(0.3, 7, 8), CFrame.new(O + Vector3.new(cote * 14.6, 3.3, z)) * CFrame.Angles(0, 0, cote * -0.12),
		Enum.Material.CorrodedMetal, Color3.fromRGB(116, 104, 96), decor)
end

-- Deux enseignes : cyan du côté du joueur, rouge du côté des possédés ---------------------

local function enseigne(nom, texte, neon, x, z)
	local sens = math.sign(x)
	local socle = piece(nom, Vector3.new(3.4, 11, 0.7), CFrame.new(O + Vector3.new(x, 12.5, z)), Enum.Material.Metal, Color3.fromRGB(24, 26, 30), zone)
	socle:SetAttribute("Neon", neon)
	piece("Bras", Vector3.new(4, 0.3, 0.3), CFrame.new(O + Vector3.new(x + sens * 3, 16, z)), Enum.Material.Metal, Color3.fromRGB(60, 62, 66), decor)
	for _, dx in { -1.78, 1.78 } do
		piece("Tube", Vector3.new(0.16, 11, 0.2), socle.CFrame * CFrame.new(dx, 0, 0), Enum.Material.Neon, Color3.fromRGB(190, 190, 190), socle)
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Face, g.LightInfluence, g.Brightness = face, 0, 1
		g.CanvasSize = Vector2.new(93, 300)
		local lettres = utf8.len(texte)
		local i = 0
		for _, code in utf8.codes(texte) do
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size, t.Position = UDim2.fromScale(1, 1 / lettres), UDim2.fromScale(0, i / lettres)
			t.Text, t.Font, t.TextScaled = utf8.char(code), Enum.Font.GothamBold, true
			t.TextColor3 = Color3.fromRGB(230, 230, 230)
			t.Parent = g
			i += 1
		end
		g.Parent = socle
	end
end
enseigne("EnseigneCyan", "ホテル", "joueur", 11.5, 10)
enseigne("EnseigneRouge", "危険", "possede", -11.5, -16)

for _, l in { { -6, 15, -46, 4 }, { 9, 11, -44, -6 } } do
	local de = O + Vector3.new(l[1], l[2], l[3])
	local p = piece("ContreJour", Vector3.one * 0.5, CFrame.lookAt(de, O + Vector3.new(l[4], 2, -4)), Enum.Material.SmoothPlastic, Color3.new(), zone)
	p.Transparency, p.CanCollide = 1, false
end

-- Persos --------------------------------------------------------------------------------

local function figer(m, position, regard)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide = false
		end
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m.PrimaryPart = m.HumanoidRootPart
	local h = m:FindFirstChildOfClass("Humanoid")
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local p = O + position
	-- tout le modèle bouge : hors du Workspace, les membres ne suivent pas la racine
	local but = CFrame.lookAt(p, Vector3.new(O.X + regard.X, p.Y, O.Z + regard.Z))
	m:PivotTo(but * m.PrimaryPart.CFrame:ToObjectSpace(m:GetPivot()))
	m.Parent = persos
end

local desc = Players:GetHumanoidDescriptionFromUserIdAsync(AUTEUR)
for _, champ in { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
	desc[champ] = 0
end
local joueur = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
joueur.Name = "Joueur"
for _, d in joueur:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		d:Destroy()
	end
end
do
	local outil = ServerStorage.WeaponModels.Epee
	local epee = Instance.new("Model")
	epee.Name = "Epee"
	local copie = outil:Clone()
	for _, c in copie:GetChildren() do
		if c:IsA("BasePart") then
			c.Parent = epee
		end
	end
	for _, d in epee:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Massless = true
		end
	end
	local poignee = epee.Handle
	poignee:SetAttribute("Pointe", Vector3.new(0, 0, 2)) -- bout de la lame, dans le repère de la poignée
	epee.Parent = joueur
	local prise = Instance.new("Weld")
	prise.Name = "RightGrip"
	prise.Part0, prise.Part1 = joueur.RightHand, poignee
	prise.C0, prise.C1 = joueur.RightHand.RightGripAttachment.CFrame, outil.Grip
	prise.Parent = joueur.RightHand
end
local hanche = joueur.Humanoid.HipHeight + joueur.HumanoidRootPart.Size.Y / 2
figer(joueur, Vector3.new(-1, hanche, 7), Vector3.new(-1, 0, -20))

local coque = AssetService:LoadAssetAsync(COQUE)
-- 1 au contact, 2 en coque inversée juste à côté, 5 au fond de la ruelle
local PLACES = { { -1, 2.6, -1, 20 }, { 5, 1, 0, 14 }, { -7.5, -5, -2, 14 }, { 3, -13, 0, 12 }, { -2, -35, 0, 10 } }
for i, c in PLACES do
	local m = ServerStorage.EnemyModels.PirateDeFaille:Clone()
	m.Name = "Possede" .. i
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Animator") then
			d:Destroy()
		end
	end
	if i <= 2 then -- 1 et 2 sans accessoires : même silhouette pour comparer Highlight et coque
		for _, a in m:GetChildren() do
			if a:IsA("Accessory") then
				a:Destroy()
			end
		end
	end
	figer(m, Vector3.new(c[1], 3, c[2]), Vector3.new(c[3], 0, c[4]))
	if i == 2 then
		local groupe = Instance.new("Model")
		groupe.Name = "Coque"
		-- taille et décalage par rapport au centre du membre, relevés dans Blender
		for nom, t in {
			["Torso"] = { Vector3.new(1.9335, 2.3707, 1.2331), Vector3.new(0, -0.1195, -0.039) },
			["Head"] = { Vector3.new(1.3264, 1.3224, 1.3264), Vector3.zero },
			["Left Arm"] = { Vector3.new(0.9417, 2.4626, 0.88), Vector3.new(0.1815, -0.3364, 0.0184) },
			["Right Arm"] = { Vector3.new(0.9417, 2.4626, 0.88), Vector3.new(-0.1815, -0.3364, 0.0184) },
			["Left Leg"] = { Vector3.new(0.9564, 2.3907, 1.3604), Vector3.new(0.0472, 0.1446, -0.1328) },
			["Right Leg"] = { Vector3.new(0.9564, 2.3907, 1.3604), Vector3.new(-0.0472, 0.1446, -0.1328) },
		} do
			local source
			for _, d in coque:GetDescendants() do
				if d:IsA("MeshPart") and string.find(d.Name, "Coque_" .. string.gsub(nom, " ", ""), 1, true) then
					source = d
				end
			end
			local p = source:Clone()
			p:ClearAllChildren()
			p.Name, p.Size, p.CFrame = "Coque_" .. nom, t[1], m[nom].CFrame * CFrame.new(t[2])
			p.Color, p.Material = Color3.new(), Enum.Material.SmoothPlastic
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, false, true
			p.Transparency = 1 -- rendue visible par la DA
			local w = Instance.new("Weld")
			w.Part0, w.Part1 = m[nom], p
			w.C0 = CFrame.new(t[2])
			w.Parent = p
			p.Parent = groupe
		end
		groupe.Parent = m
	end
end
coque:Destroy()

zone.Parent = workspace
local n = 0
for _, d in zone:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return ("DA_Test construite : %d pièces, pointe %s"):format(n, tostring(joueur.Epee.Handle:GetAttribute("Pointe")))
