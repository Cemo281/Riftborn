--[[
	Riftborn : assembler le hall de la déchetterie KUZU YARD dans ServerStorage.DecorModels.Nexus.DechetterieHall.

	À lancer par le MCP (execute_luau, contexte Edit, verrou Studio pris), après avoir inséré l'asset
	140170345038937 (tools/blender_dechetterie_hall.py) dans Workspace sous le nom DechetterieImport. Ensuite,
	tools/map/nexus.luau (section 6 bis) pose les modèles dans la cour.
	Une pièce : centre (repère Roblox du modèle, (−x, z, y) de Blender), taille, couleur, matière, transparence.
	Modèles : Portique, les trois tas (pivot au centre, au sol), Hall, Logo (pivots au sol, au milieu de la façade ; Logo : à son centre) et Kuzu, le
	ferrailleur : un corps R6 invisible (Motor6D, AnimationController) habillé par les pièces soudées à chaque membre.
]]
local V = Vector3.new
local M = Enum.Material
local PIECES = {
	TasGrand_Cadre = { V(-0.125, 3.2, 0.594), V(18.017, 6.4, 17.247), "2A3040", M.SmoothPlastic, 0 },
	TasGrand_Rouille = { V(0.727, 4.122, -0.582), V(18.534, 9.209, 21.623), "7A4A2E", M.CorrodedMetal, 0 },
	TasGrand_Vert = { V(6.851, 4.545, -2.352), V(0.109, 0.247, 0.427), "2BFF5E", M.Neon, 0 },
	TasGrand_Suie = { V(1.235, 4.833, -0.599), V(18.774, 9.77, 21.457), "1E1F26", M.SmoothPlastic, 0 },
	TasGrand_Acier = { V(0.684, 4.472, -0.006), V(19.552, 9.833, 22.827), "8A94A3", M.Metal, 0 },
	TasGrand_Rouille2 = { V(-0.252, 2.909, -0.109), V(20.547, 7.655, 22.368), "5E3A2A", M.CorrodedMetal, 0 },
	TasGrand_Cuivre = { V(0.287, 2.518, -0.486), V(20.331, 6.248, 19.714), "B87045", M.Metal, 0 },
	TasGrand_CarroR = { V(1.2, 4.706, 0.8), V(20.033, 10.569, 18.705), "A63D32", M.SmoothPlastic, 0 },
	TasGrand_CarroV = { V(0.966, 3.495, -1.212), V(18.436, 8.423, 22.079), "2F6F73", M.SmoothPlastic, 0 },
	TasGrand_CarroJ = { V(0.105, 4.938, 0.955), V(19.97, 9.801, 18.64), "C79A3A", M.SmoothPlastic, 0 },
	TasGrand_CarroB = { V(1.349, 3.445, 0.881), V(18.385, 7.663, 19.78), "5B6B80", M.SmoothPlastic, 0 },
	TasGrand_Email = { V(2.406, 3.374, -0.378), V(16.442, 8.471, 19.74), "C9CDD2", M.SmoothPlastic, 0 },
	TasGrand_Gomme = { V(1.274, 4.428, -0.171), V(20.412, 9.514, 20.812), "1B1C20", M.SmoothPlastic, 0 },
	TasMoyen_Cadre = { V(-0.538, 2.431, 0.37), V(12.653, 4.862, 11.143), "2A3040", M.SmoothPlastic, 0 },
	TasMoyen_Rouille = { V(-0.798, 2.971, -0.101), V(17.913, 6.651, 12.786), "7A4A2E", M.CorrodedMetal, 0 },
	TasMoyen_Vert = { V(-4.756, 4.19, 0.502), V(0.18, 0.27, 0.428), "2BFF5E", M.Neon, 0 },
	TasMoyen_Suie = { V(-0.734, 3.404, -0.77), V(15.106, 6.912, 13.424), "1E1F26", M.SmoothPlastic, 0 },
	TasMoyen_Acier = { V(0.307, 3.081, 0.367), V(17.004, 7.618, 15.399), "8A94A3", M.Metal, 0 },
	TasMoyen_Rouille2 = { V(-0.217, 2.478, -0.643), V(17.61, 6.054, 13.168), "5E3A2A", M.CorrodedMetal, 0 },
	TasMoyen_Cuivre = { V(-1.744, 2.325, 0.387), V(11.839, 4.91, 11.481), "B87045", M.Metal, 0 },
	TasMoyen_CarroR = { V(-1.323, 3.249, -0.175), V(14.873, 7.575, 13.194), "A63D32", M.SmoothPlastic, 0 },
	TasMoyen_CarroV = { V(-3.512, 2.12, 0.976), V(10.725, 6.212, 11.729), "2F6F73", M.SmoothPlastic, 0 },
	TasMoyen_CarroJ = { V(-0.498, 2.94, -0.396), V(16.544, 7.156, 13.941), "C79A3A", M.SmoothPlastic, 0 },
	TasMoyen_CarroB = { V(-1.285, 3.023, 0.876), V(14.152, 7.013, 12.819), "5B6B80", M.SmoothPlastic, 0 },
	TasMoyen_Email = { V(-1.219, 2.388, -0.923), V(15.318, 5.168, 13.122), "C9CDD2", M.SmoothPlastic, 0 },
	TasMoyen_Gomme = { V(-0.024, 3.274, -0.257), V(13.554, 6.524, 13.341), "1B1C20", M.SmoothPlastic, 0 },
	TasPetit_Cadre = { V(-0.129, 0.92, 0.248), V(7.346, 1.84, 7.17), "2A3040", M.SmoothPlastic, 0 },
	TasPetit_Rouille = { V(0.93, 0.945, -0.242), V(9.05, 2.301, 8.425), "7A4A2E", M.CorrodedMetal, 0 },
	TasPetit_Suie = { V(0.851, 1.379, 0.032), V(6.77, 2.863, 7.603), "1E1F26", M.SmoothPlastic, 0 },
	TasPetit_Acier = { V(-1.132, 1.592, 0.475), V(7.524, 3.566, 6.094), "8A94A3", M.Metal, 0 },
	TasPetit_Rouille2 = { V(0.524, 1.009, -0.03), V(8.651, 2.877, 8.949), "5E3A2A", M.CorrodedMetal, 0 },
	TasPetit_Cuivre = { V(0.83, 1.649, 0.886), V(5.604, 2.574, 6.125), "B87045", M.Metal, 0 },
	TasPetit_CarroR = { V(-0.63, 1.505, -0.251), V(7.753, 3.675, 7.559), "A63D32", M.SmoothPlastic, 0 },
	TasPetit_CarroV = { V(-0.485, 0.944, -0.494), V(8.562, 2.335, 6.387), "2F6F73", M.SmoothPlastic, 0 },
	TasPetit_CarroJ = { V(1.333, 1.153, -0.343), V(6.115, 2.246, 3.439), "C79A3A", M.SmoothPlastic, 0 },
	TasPetit_CarroB = { V(2.352, 1.349, -0.649), V(3.533, 2.501, 4.158), "5B6B80", M.SmoothPlastic, 0 },
	TasPetit_Email = { V(-0.378, 0.172, 0.988), V(8.641, 2.351, 7.075), "C9CDD2", M.SmoothPlastic, 0 },
	TasPetit_Gomme = { V(2.494, 2.19, 0.229), V(5.52, 4.138, 3.325), "1B1C20", M.SmoothPlastic, 0 },
	Portique_Corps = { V(0, 5.8, 0), V(22.2, 10.4, 3), "909BA9", M.SmoothPlastic, 0 },
	Portique_Corps2 = { V(0, 2.275, 5.381), V(14.878, 3.25, 6.244), "758293", M.SmoothPlastic, 0 },
	Portique_Alu = { V(0, 8.835, 0.24), V(23.8, 15.17, 3.68), "758396", M.Metal, 0 },
	Portique_Cadre = { V(0, 8.35, 3.585), V(22.56, 16.7, 10.67), "2A3040", M.SmoothPlastic, 0 },
	Portique_Fond = { V(0, 8.55, 3.35), V(23.2, 15.3, 9.74), "14162A", M.SmoothPlastic, 0 },
	Portique_Rayures = { V(0, 3.35, 3.725), V(20.5, 4.9, 10.53), "E0B020", M.SmoothPlastic, 0 },
	Portique_Vert = { V(0, 10.505, 3.651), V(23.88, 11.71, 10.483), "2BFF5E", M.Neon, 0 },
	Portique_Blanc = { V(0, 11.35, 0), V(23.48, 0.74, 2.78), "DCEBFF", M.Neon, 0 },
	Portique_Ambre = { V(0, 11.55, -0.2), V(23.44, 11.5, 3.14), "E8A05A", M.Neon, 0 },
	Portique_Ecran = { V(9.3, 6.5, -1.77), V(0.9, 1.4, 0.05), "2E8BFF", M.Neon, 0 },
	PortiqueNom_Lettre_1 = { V(9.74, 14.095, -1.355), V(2.594, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueNom_Lettre_2 = { V(7.13, 14.095, -1.355), V(2.606, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueNom_Lettre_3 = { V(4.526, 14.095, -1.355), V(2.606, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueNom_Lettre_4 = { V(1.922, 14.095, -1.355), V(2.606, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueNom_Lettre_5 = { V(-2.035, 14.095, -1.355), V(2.38, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueNom_Lettre_6 = { V(-4.382, 14.094, -1.355), V(2.314, 3.15, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueNom_Lettre_7 = { V(-7.13, 14.095, -1.355), V(2.606, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueNom_Lettre_8 = { V(-9.702, 14.095, -1.355), V(2.541, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueDos_Lettre_1 = { V(-9.74, 14.095, 1.355), V(2.594, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueDos_Lettre_2 = { V(-7.13, 14.095, 1.355), V(2.606, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueDos_Lettre_3 = { V(-4.526, 14.095, 1.355), V(2.606, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueDos_Lettre_4 = { V(-1.922, 14.095, 1.355), V(2.606, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueDos_Lettre_5 = { V(2.035, 14.095, 1.355), V(2.38, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueDos_Lettre_6 = { V(4.382, 14.094, 1.355), V(2.314, 3.15, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueDos_Lettre_7 = { V(7.13, 14.095, 1.355), V(2.606, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	PortiqueDos_Lettre_8 = { V(9.702, 14.095, 1.355), V(2.541, 3.147, 0.165), "2BFF5E", M.Neon, 0 },
	Hall_Corps = { V(0, 6.8, 8.5), V(26, 13.6, 17), "909BA9", M.SmoothPlastic, 0 },
	Hall_Corps2 = { V(0, 7.4, 8.625), V(26, 14.8, 16.75), "758293", M.SmoothPlastic, 0 },
	Hall_Alu = { V(0, 9.18, 8.36), V(26.64, 17.64, 17.92), "758396", M.Metal, 0 },
	Hall_Cadre = { V(0, 9.2, 8.365), V(26.2, 18.4, 17.43), "2A3040", M.SmoothPlastic, 0 },
	Hall_Fond = { V(-0.4, 8.35, 4.74), V(21.2, 14.3, 10.48), "14162A", M.SmoothPlastic, 0 },
	Hall_Vitre = { V(0, 4.05, 3.225), V(25.9, 6.7, 6.35), "7290B2", M.Glass, 0.75 },
	Hall_Sol = { V(0, 0.05, 8.275), V(25.8, 0.05, 16.55), "4A505C", M.Concrete, 0 },
	Hall_Tole = { V(0, 1.76, 6.65), V(24, 3.42, 9.3), "4E5665", M.DiamondPlate, 0 },
	Hall_Rayures = { V(0, 5.81, 4.799), V(15.12, 11.48, 10.337), "E0B020", M.SmoothPlastic, 0 },
	Hall_Bois = { V(0, 4.15, 16.5), V(8.4, 3.1, 0.05), "8A6A48", M.Wood, 0 },
	Hall_Rouille = { V(0, 4.023, 9.565), V(24.86, 7.046, 13.73), "7A4A2E", M.CorrodedMetal, 0 },
	Hall_PieceA = { V(0, 3.059, 12.387), V(24.86, 5.118, 8.086), "C8553A", M.SmoothPlastic, 0 },
	Hall_PieceB = { V(0, 4.149, 13.772), V(24.86, 7.297, 5.316), "3F7FA6", M.SmoothPlastic, 0 },
	Hall_PieceC = { V(0, 4.024, 11.84), V(24.86, 7.047, 9.18), "D9A93A", M.SmoothPlastic, 0 },
	Hall_Vert = { V(0, 7.725, 8.48), V(26.66, 15.35, 17.7), "2BFF5E", M.Neon, 0 },
	Hall_Blanc = { V(0, 10.785, 8.5), V(26.36, 1.09, 17.36), "DCEBFF", M.Neon, 0 },
	Hall_Ambre = { V(0, 10.275, 8.5), V(26.32, 14.05, 17.32), "E8A05A", M.Neon, 0 },
	Hall_Ecran = { V(0, 8.3, 16.28), V(8, 3.8, 0.05), "2E8BFF", M.Neon, 0 },
	Hall_Cuir = { V(0, 3.188, 16.39), V(0.566, 0.515, 0.12), "5A3A28", M.Fabric, 0 },
	Hall_Gomme = { V(0, 5.575, 11.729), V(24.68, 10.05, 9.422), "1B1C20", M.SmoothPlastic, 0 },
	HallNom_Lettre_1 = { V(5.67, 13.635, -0.635), V(2.274, 2.746, 0.147), "E8A05A", M.Neon, 0 },
	HallNom_Lettre_2 = { V(3.527, 13.634, -0.635), V(2.02, 2.748, 0.147), "E8A05A", M.Neon, 0 },
	HallNom_Lettre_3 = { V(1.134, 13.635, -0.635), V(2.274, 2.746, 0.147), "E8A05A", M.Neon, 0 },
	HallNom_Lettre_4 = { V(-1.134, 13.635, -0.635), V(2.274, 2.746, 0.147), "E8A05A", M.Neon, 0 },
	HallNom_Lettre_5 = { V(-3.277, 13.634, -0.635), V(2.02, 2.748, 0.147), "E8A05A", M.Neon, 0 },
	HallNom_Lettre_6 = { V(-5.821, 13.635, -0.635), V(1.972, 2.746, 0.147), "E8A05A", M.Neon, 0 },
	Logo_Vert = { V(0.015, 0.15, 0), V(4.493, 4.6, 0.5), "2BFF5E", M.Neon, 0 },
	Logo_Blanc = { V(0, 0, 0), V(6.6, 1.372, 6.456), "DCEBFF", M.Neon, 0 },
	Logo_Ambre = { V(0, 0, 0), V(7.2, 1.126, 7.111), "E8A05A", M.Neon, 0 },
	Kuzu_Head_Cadre = { V(0, 4.68, -0.62), V(1.12, 0.514, 0.26), "2A3040", M.SmoothPlastic, 0 },
	Kuzu_Head_Vert = { V(0, 4.68, -0.765), V(0.96, 0.361, 0.05), "2BFF5E", M.Neon, 0 },
	Kuzu_Head_Peau = { V(0, 4.5, -0.096), V(1.38, 1, 1.391), "B98A68", M.SmoothPlastic, 0 },
	Kuzu_Head_Barbe = { V(0, 3.755, -0.441), V(1.28, 1.409, 1.182), "D9DCE0", M.SmoothPlastic, 0 },
	Kuzu_Head_Cuir = { V(0, 4.7, 0), V(1.27, 0.17, 1.27), "5A3A28", M.Fabric, 0 },
	Kuzu_Head_Echarpe = { V(0, 5.269, 0.02), V(1.36, 0.759, 1.36), "B8452F", M.Fabric, 0 },
	Kuzu_Torso_Alu = { V(-0.633, 2.577, -0.655), V(0.934, 1.754, 0.57), "758396", M.Metal, 0 },
	Kuzu_Torso_Rayures = { V(0, 2.925, -0.84), V(1.24, 1.87, 0.26), "E0B020", M.SmoothPlastic, 0 },
	Kuzu_Torso_Bois = { V(-0.35, 2.85, -0.89), V(0.6, 0.5, 0.1), "8A6A48", M.Wood, 0 },
	Kuzu_Torso_PieceA = { V(0.95, 1.95, -0.55), V(0.3, 0.5, 0.36), "C8553A", M.SmoothPlastic, 0 },
	Kuzu_Torso_Cuir = { V(0, 3.08, -0.175), V(1.82, 1.92, 1.35), "5A3A28", M.Fabric, 0 },
	Kuzu_Torso_Tissu = { V(0, 3, -0.115), V(2.04, 2, 1.27), "3E5A52", M.Fabric, 0 },
	Kuzu_Torso_Echarpe = { V(0.099, 3.66, 0.062), V(1.658, 1.003, 1.504), "B8452F", M.Fabric, 0 },
	Kuzu_Torso_Gomme = { V(0, 2.12, -0.05), V(2.14, 0.2, 1.7), "1B1C20", M.SmoothPlastic, 0 },
	Kuzu_Left_Arm_Alu = { V(-1.593, 3.966, 0), V(0.724, 0.575, 0.72), "758396", M.Metal, 0 },
	Kuzu_Left_Arm_Peau = { V(-1.5, 2.75, 0), V(0.9, 0.5, 0.9), "B98A68", M.SmoothPlastic, 0 },
	Kuzu_Left_Arm_Cuir = { V(-1.5, 2.285, 0), V(1.14, 0.67, 1.14), "5A3A28", M.Fabric, 0 },
	Kuzu_Left_Arm_Tissu = { V(-1.5, 3.45, 0), V(1.06, 1.12, 1.06), "3E5A52", M.Fabric, 0 },
	Kuzu_Left_Arm_Gomme = { V(-1.62, 3.98, 0), V(1.254, 0.932, 1.42), "1B1C20", M.SmoothPlastic, 0 },
	Kuzu_Right_Arm_Alu = { V(1.45, 3.25, 0), V(0.9, 2, 0.951), "758396", M.Metal, 0 },
	Kuzu_Right_Arm_Cadre = { V(1.5, 2.368, 0), V(0.72, 1.103, 0.88), "2A3040", M.SmoothPlastic, 0 },
	Kuzu_Right_Arm_Rayures = { V(1.5, 3.2, 0), V(0.62, 0.75, 0.62), "E0B020", M.SmoothPlastic, 0 },
	Kuzu_Right_Arm_Vert = { V(1.93, 3.75, 0), V(0.08, 0.48, 0.457), "2BFF5E", M.Neon, 0 },
	Kuzu_Right_Arm_Gomme = { V(1.225, 3.101, 0.378), V(0.202, 1.012, 0.214), "1B1C20", M.SmoothPlastic, 0 },
	Kuzu_Left_Leg_Alu = { V(-0.5, 0.71, -0.595), V(0.8, 1.38, 0.27), "758396", M.Metal, 0 },
	Kuzu_Left_Leg_Cadre = { V(-0.5, 1.3, 0), V(0.98, 1.4, 1), "2A3040", M.SmoothPlastic, 0 },
	Kuzu_Left_Leg_Cuir = { V(-0.47, 1.72, -0.62), V(0.9, 0.8, 0.1), "5A3A28", M.Fabric, 0 },
	Kuzu_Left_Leg_Gomme = { V(-0.5, 0.32, -0.08), V(1.04, 0.64, 1.24), "1B1C20", M.SmoothPlastic, 0 },
	Kuzu_Right_Leg_Alu = { V(0.5, 0.2, -0.66), V(0.8, 0.36, 0.14), "758396", M.Metal, 0 },
	Kuzu_Right_Leg_Cadre = { V(0.5, 1.3, 0), V(0.98, 1.4, 1), "2A3040", M.SmoothPlastic, 0 },
	Kuzu_Right_Leg_Cuir = { V(0.47, 1.72, -0.62), V(0.9, 0.8, 0.1), "5A3A28", M.Fabric, 0 },
	Kuzu_Right_Leg_Gomme = { V(0.5, 0.7, -0.08), V(1.04, 1.4, 1.24), "1B1C20", M.SmoothPlastic, 0 },
}
local GROUPES = { Portique = "Portique", PortiqueNom = "Portique", PortiqueDos = "Portique", TasGrand = "TasGrand", TasMoyen = "TasMoyen", TasPetit = "TasPetit", Hall = "Hall", HallNom = "Hall", Logo = "Logo", Kuzu = "Kuzu" }

local import = workspace.DechetterieImport
local source = {}
for _, d in import:GetDescendants() do
	assert(not d:IsA("LuaSourceContainer"), "script dans l'import")
	if d:IsA("MeshPart") then
		source[d.Name] = d
	end
end

local dossier = Instance.new("Folder")
dossier.Name = "DechetterieHall"
dossier:SetAttribute("Asset", 140170345038937)
local modeles = {}
for _, nom in { "Portique", "TasGrand", "TasMoyen", "TasPetit", "Hall", "Logo", "Kuzu" } do
	local m = Instance.new("Model")
	m.Name = nom
	m.WorldPivot = CFrame.new()
	m.Parent = dossier
	modeles[nom] = m
end

-- Kuzu : corps R6 standard, pieds en y = 0, regard vers −Z. Invisible : les pièces Blender l'habillent.
local kuzu = modeles.Kuzu
local membres = {}
for nom, r in {
	HumanoidRootPart = { V(2, 2, 1), V(0, 3, 0) },
	Torso = { V(2, 2, 1), V(0, 3, 0) },
	Head = { V(1.2, 1.2, 1.2), V(0, 4.5, 0) },
	["Left Arm"] = { V(1, 2, 1), V(-1.5, 3, 0) },
	["Right Arm"] = { V(1, 2, 1), V(1.5, 3, 0) },
	["Left Leg"] = { V(1, 2, 1), V(-0.5, 1, 0) },
	["Right Leg"] = { V(1, 2, 1), V(0.5, 1, 0) },
} do
	local p = Instance.new("Part")
	p.Name = nom
	p.Size = r[1]
	p.CFrame = CFrame.new(r[2])
	p.Transparency = 1
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Massless = nom ~= "HumanoidRootPart"
	p.Anchored = nom == "HumanoidRootPart"
	p.Parent = kuzu
	membres[nom] = p
end
local AVANT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0).Rotation
local DROITE = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0).Rotation
local GAUCHE = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0).Rotation
for _, j in {
	{ "RootJoint", "HumanoidRootPart", "Torso", AVANT, V(0, 0, 0), V(0, 0, 0) },
	{ "Neck", "Torso", "Head", AVANT, V(0, 1, 0), V(0, -0.5, 0) },
	{ "Right Shoulder", "Torso", "Right Arm", DROITE, V(1, 0.5, 0), V(-0.5, 0.5, 0) },
	{ "Left Shoulder", "Torso", "Left Arm", GAUCHE, V(-1, 0.5, 0), V(0.5, 0.5, 0) },
	{ "Right Hip", "Torso", "Right Leg", DROITE, V(1, -1, 0), V(0.5, 1, 0) },
	{ "Left Hip", "Torso", "Left Leg", GAUCHE, V(-1, -1, 0), V(-0.5, 1, 0) },
} do
	local m = Instance.new("Motor6D")
	m.Name = j[1]
	m.C0 = CFrame.new(j[5]) * j[4]
	m.C1 = CFrame.new(j[6]) * j[4]
	m.Part0, m.Part1 = membres[j[2]], membres[j[3]]
	m.Parent = membres[j[2]]
end
Instance.new("Animator", Instance.new("AnimationController", kuzu))
kuzu.PrimaryPart = membres.HumanoidRootPart
membres.HumanoidRootPart.PivotOffset = CFrame.new(0, -3, 0) -- pivot aux pieds

for nom, r in PIECES do
	local groupe = GROUPES[nom:match("^(%a+)_")]
	local p = assert(source[nom], "pièce absente : " .. nom):Clone()
	p:ClearAllChildren()
	p.Size = r[2]
	p.CFrame = CFrame.new(r[1])
	p.Color = Color3.fromHex(r[3])
	if groupe:find("^Tas") and r[4] ~= M.Neon then
		p.Color = p.Color:Lerp(Color3.fromHex("14162A"), 0.3) -- ferraille ternie : les projecteurs la brûlaient
	end
	p.Material = r[4]
	p.TextureID = ""
	p.Transparency = r[5]
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = r[4] ~= M.Neon and r[5] == 0
	if groupe == "Kuzu" then
		local membre, role = nom:match("^Kuzu_(.+)_(%w+)$")
		p.Name = role
		p.Anchored = false
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = membres[(membre:gsub("_", " "))], p
		w.Parent = p
	else
		p.Name = nom:gsub("^%a+Nom_", ""):gsub("^%a+_(%a+)$", "%1")
		p.Anchored = true
	end
	p.Parent = modeles[groupe]
end
local F = game:GetService("ServerStorage").DecorModels.Nexus
if F:FindFirstChild("DechetterieHall") then
	F.DechetterieHall:Destroy()
end
dossier.Parent = F
import:Destroy()
return "hall assemblé"
