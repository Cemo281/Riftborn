--[[
	Riftborn : assembler l'usine TETSU FORGE v5 dans ServerStorage.DecorModels.Nexus.Forge.Usine.

	À lancer par le MCP (execute_luau, contexte Edit, verrou Studio pris), après avoir inséré l'asset
	123868393746542 (tools/blender_forge_usine.py) dans Workspace sous le nom ForgeV5Import.
	L'ancienne usine est gardée sous le nom Usine_v4 : ses ancres et ses collisions servent de base.
	Ensuite, relancer tools/map/nexus.luau pour la poser. Une pièce : centre (repère Roblox du modèle,
	(−x, z, y) de Blender), couleur, matière, transparence, reflectance. L'import arrive agrandi : on
	retrouve l'échelle avec la largeur de Corps (44,5).
]]
local V = Vector3.new
local M = Enum.Material
local PIECES = {
	Corps = { V(0.05, 16.7, 12.95), "909BA9", M.SmoothPlastic },
	Corps2 = { V(0.15, 12.1, 17), "758293", M.SmoothPlastic },
	Alu = { V(-0.86, 18.275, 12.95), "758396", M.Metal },
	Cadre = { V(-0.92, 18.025, 13.165), "2A3040", M.SmoothPlastic },
	Fond = { V(14.5, 5, 3), "14162A", M.SmoothPlastic },
	Verre = { V(0.14, 9.925, 15), "1C3166", M.Glass, 0, 0.25 },
	Vitre = { V(-8.3, 4.35, 5.69), "7290B2", M.Glass, 0.6, 0.1 },
	Lumiere = { V(0.25, 9.925, 9.6), "B8703C", M.Neon },
	LED = { V(-0.87, 13.375, 12.94), "4EAECA", M.Neon },
	Neon_LedOrange = { V(7.885, 16.88, 10.915), "FF7A2F", M.Neon },
	Neon_Balise = { V(13, 36.25, 26.1), "FF3B5C", M.Neon },
	Rayures = { V(14.685, 3.88, -0.44), "E0B020", M.SmoothPlastic },
	Ecran = { V(0.5, 18.7, 2.98), "2E8BFF", M.Neon },
}
local F = game:GetService("ServerStorage").DecorModels.Nexus.Forge
assert(not F:FindFirstChild("Usine_v4"), "usine v5 déjà assemblée")
local import = workspace.ForgeV5Import
local source = {}
for _, d in import:GetDescendants() do
	if d:IsA("MeshPart") then
		source[d.Name] = d
	end
end
local k = 44.5 / source.Usine_Corps.Size.X
local usine = Instance.new("Model")
usine.Name = "Usine"
local ancres = F.Usine.Ancres:Clone()
ancres.Parent = usine
for nom, r in PIECES do
	local p = source["Usine_" .. nom]:Clone()
	p:ClearAllChildren()
	p.Name = nom
	p.Size *= k
	p.CFrame = CFrame.new(r[1])
	p.Color = Color3.fromHex(r[2])
	p.Material = r[3]
	p.TextureID = ""
	p.Transparency = r[4] or 0
	p.Reflectance = r[5] or 0
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = r[3] ~= M.Neon and nom ~= "Vitre"
	p.Parent = usine
end
local collisions = F.Usine.Collisions:Clone()
for _, c in collisions:GetChildren() do
	if math.abs(c.Size.X - 14) < 0.01 then
		-- annexe : l'angle avant (−X, −Z) est arrondi, rayon 4
		local h = c.Size.Y
		c.Size, c.CFrame = V(10, h, 22), CFrame.new(-13, h / 2, 11)
		local flanc = c:Clone()
		flanc.Size, flanc.CFrame = V(4, h, 18), CFrame.new(-20, h / 2, 13)
		flanc.Parent = collisions
		local rond = c:Clone()
		rond.Shape = Enum.PartType.Cylinder
		rond.Size, rond.CFrame = V(h, 8, 8), CFrame.new(-18, h / 2, 4) * CFrame.Angles(0, 0, math.rad(90))
		rond.Parent = collisions
	end
end
collisions.Parent = usine
usine.PrimaryPart = ancres
usine.WorldPivot = F.Usine:GetPivot()
usine:SetAttribute("Asset", 123868393746542)
F.Usine.Name = "Usine_v4"
usine.Parent = F
import:Destroy()
return "usine v5 assemblée"
