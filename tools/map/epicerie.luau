--[[
	Riftborn : assembler l'épicerie RIFT-MART dans ServerStorage.DecorModels.Nexus.Boutique.Epicerie.

	À lancer par le MCP (execute_luau, contexte Edit, verrou Studio pris), après avoir inséré l'asset
	128705000316537 (tools/blender_epicerie.py) dans Workspace sous le nom EpicerieImport. Ensuite, relancer
	tools/map/nexus.luau pour la poser. L'ancien konbini reste rangé à côté (Boutique.Konbini).
	Une pièce : centre (repère Roblox du modèle, (−x, z, y) de Blender), couleur, matière, transparence,
	reflectance. L'import arrive agrandi : on retrouve l'échelle avec la largeur de Epicerie_Corps (40,2).
	Onigiri et Anneau sont deux sous-modèles : ils tournent autour de l'ancre Ancre_Onigiri.
]]
local V = Vector3.new
local M = Enum.Material
local PIECES = {
	Epicerie_Corps = { V(0, 8.75, 7.9), "909BA9", M.SmoothPlastic, 0, 0 },
	Epicerie_Corps2 = { V(0, 8.75, 10.125), "758293", M.SmoothPlastic, 0, 0 },
	Epicerie_Alu = { V(0, 12.25, 7.9), "758396", M.Metal, 0, 0 },
	Epicerie_Cadre = { V(0, 8.75, 8.415), "2A3040", M.SmoothPlastic, 0, 0 },
	Epicerie_Fond = { V(1.66, 9.25, 4.69), "14162A", M.SmoothPlastic, 0, 0 },
	Epicerie_Verre = { V(11.355, 8, 9), "1C3166", M.Glass, 0, 0.25 },
	Epicerie_Vitre = { V(-3.45, 3.325, 4.55), "7290B2", M.Glass, 0.75, 0.05 },
	Epicerie_Interieur = { V(-3.45, 3.3, 5.4), "C9D0D8", M.SmoothPlastic, 0, 0 },
	Epicerie_LED = { V(0, 9.7, 7.89), "4EAECA", M.Neon, 0, 0 },
	Epicerie_Blanc = { V(0, 8.3635, 8.85), "DCEBFF", M.Neon, 0, 0 },
	Epicerie_Rose = { V(0, 12.43, 8.485), "FF4FD8", M.Neon, 0, 0 },
	Epicerie_Ambre = { V(3.19, 8.515, 4.145), "E8A05A", M.Neon, 0, 0 },
	Epicerie_EcranRose = { V(0.105, 9.175, 5), "A8307F", M.Neon, 0, 0 },
	Epicerie_Ecran = { V(12.4, 15.25, 6.98), "2E8BFF", M.Neon, 0, 0 },
	Epicerie_StoreRose = { V(1.25, 3.3, -1.56), "C2417F", M.Fabric, 0, 0 },
	Epicerie_StoreBlanc = { V(-6.465, 4.315, -1.71), "D8DCE4", M.Fabric, 0, 0 },
	Epicerie_Cageot = { V(-8.26, 1.93, -1.575), "8A6A48", M.Wood, 0, 0 },
	Epicerie_ProduitA = { V(0.93, 2.9328, 3.485), "E8603A", M.SmoothPlastic, 0, 0 },
	Epicerie_ProduitB = { V(0.1997, 3.0197, 3.485), "3FA7D6", M.SmoothPlastic, 0, 0 },
	Epicerie_ProduitC = { V(0.255, 2.9038, 3.485), "F2D04A", M.SmoothPlastic, 0, 0 },
	Epicerie_ProduitD = { V(1.0438, 3.0203, 3.485), "4CC26A", M.SmoothPlastic, 0, 0 },
	Epicerie_Delave = { V(1.2356, 2.8968, 1.24), "85607A", M.Fabric, 0, 0 },
	Epicerie_Rouille = { V(2.0634, 2.7294, 0.9732), "6E4A34", M.CorrodedMetal, 0, 0 },
	Epicerie_Ruban = { V(1.4828, 2.8837, 1.385), "B9AB82", M.SmoothPlastic, 0, 0 },
	Epicerie_Nori = { V(-0.1, 2.24, -1.97), "1E3A46", M.SmoothPlastic, 0, 0 },
	Onigiri_LED = { V(-15, 21.3536, 5), "4EAECA", M.Neon, 0, 0 },
	Onigiri_Rose = { V(-15, 20.78, 5), "FF4FD8", M.Neon, 0, 0 },
	Onigiri_Riz = { V(-15, 21.3375, 5), "E4EEFF", M.SmoothPlastic, 0, 0 },
	Onigiri_Nori = { V(-15, 20.1775, 5), "1E3A46", M.SmoothPlastic, 0, 0 },
	Anneau_LED = { V(-15, 20.9, 5), "4EAECA", M.Neon, 0, 0 },
	Anneau_Rose = { V(-15, 20.9, 5), "FF4FD8", M.Neon, 0, 0 },
}
local ANCRES = {
	Ancre_EnseigneNom = V(4.9, 9, -0.32),
	Ancre_EnseigneKana = V(-22.2, 5.4, 9),
	Ancre_Picto = V(-12.4, 8.25, -0.3),
	Ancre_Onigiri = V(-15, 20.9, 5),
}
local F = game:GetService("ServerStorage").DecorModels.Nexus.Boutique
local import = workspace.EpicerieImport
local source = {}
for _, d in import:GetDescendants() do
	assert(not d:IsA("LuaSourceContainer"), "script dans l'import")
	if d:IsA("MeshPart") then
		source[d.Name] = d
	end
end
local k = 40.2 / source.Epicerie_Corps.Size.X
local epicerie = Instance.new("Model")
epicerie.Name = "Epicerie"
local ancres = Instance.new("Part")
ancres.Name = "Ancres"
ancres.Size = V(0.1, 0.1, 0.1)
ancres.CFrame = CFrame.new()
ancres.Transparency = 1
ancres.Anchored = true
ancres.CanCollide, ancres.CanTouch, ancres.CanQuery, ancres.CastShadow = false, false, false, false
ancres.Parent = epicerie
for nom, pos in ANCRES do
	local a = Instance.new("Attachment")
	a.Name = nom
	a.Position = pos
	a.Parent = ancres
end
local groupes = { Epicerie = epicerie }
for _, nom in { "Onigiri", "Anneau" } do
	local m = Instance.new("Model")
	m.Name = nom
	m.WorldPivot = CFrame.new(ANCRES.Ancre_Onigiri)
	m.Parent = epicerie
	groupes[nom] = m
end
for nom, r in PIECES do
	local groupe, role = nom:match("^(%a+)_(%w+)$")
	local p = assert(source[nom], "pièce absente : " .. nom):Clone()
	p:ClearAllChildren()
	p.Name = role
	p.Size *= k
	p.CFrame = CFrame.new(r[1])
	p.Color = Color3.fromHex(r[2])
	p.Material = r[3]
	p.TextureID = ""
	p.Transparency = r[4]
	p.Reflectance = r[5]
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = r[3] ~= M.Neon and role ~= "Vitre"
	p.Parent = groupes[groupe]
end
epicerie.PrimaryPart = ancres
epicerie:SetAttribute("Asset", 128705000316537)
if F:FindFirstChild("Epicerie") then
	F.Epicerie:Destroy()
end
epicerie.Parent = F
import:Destroy()
return "épicerie assemblée, échelle " .. k
