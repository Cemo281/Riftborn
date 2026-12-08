--[[
	Riftborn : appliquer ou retirer l'ambiance de la Ville envahie dans Lighting.

	À lancer par le MCP (execute_luau, Edit, verrou Studio pris). Changer MODE ci-dessous :
	  - "ville"     : sauvegarde l'éclairage actuel dans ServerStorage.EclairageArchipel (une seule fois),
	                  puis copie Workspace.VilleEnvahie.Ambiance dans Lighting.
	  - "archipel"  : remet l'éclairage sauvegardé. Obsolète : l'archipel et sa sauvegarde ont été
	                  supprimés le 2026-12-08, l'éclairage de la ville est celui de la place.
	Plus tard, un MapService fera la même chose en jeu quand la ville deviendra l'arène.
]]

local MODE = "ville"

local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")

local PROPRIETES = {
	"ClockTime",
	"Brightness",
	"ExposureCompensation",
	"Ambient",
	"OutdoorAmbient",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
}

local function estEffet(c: Instance): boolean
	return c:IsA("Atmosphere") or c:IsA("Sky") or c:IsA("PostEffect")
end

-- Les nuages (Clouds) vivent dans Workspace.Terrain ; le reste dans Lighting.
local function appliquer(source: Instance)
	for k, v in source:GetAttributes() do
		Lighting[k] = v
	end
	for _, c in Lighting:GetChildren() do
		if estEffet(c) then
			c:Destroy()
		end
	end
	for _, c in workspace.Terrain:GetChildren() do
		if c:IsA("Clouds") then
			c:Destroy()
		end
	end
	for _, c in source:GetChildren() do
		local copy = c:Clone()
		if copy:IsA("Clouds") then
			-- Le modèle est désactivé (sinon Roblox voit deux nuages et peut garder le mauvais).
			copy.Enabled = true
			copy.Parent = workspace.Terrain
		else
			copy.Parent = Lighting
		end
	end
end

if MODE == "ville" then
	if not ServerStorage:FindFirstChild("EclairageArchipel") then
		local sauvegarde = Instance.new("Configuration")
		sauvegarde.Name = "EclairageArchipel"
		for _, k in PROPRIETES do
			sauvegarde:SetAttribute(k, Lighting[k])
		end
		for _, c in Lighting:GetChildren() do
			if estEffet(c) then
				c:Clone().Parent = sauvegarde
			end
		end
		local nuages = workspace.Terrain:FindFirstChildOfClass("Clouds")
		if nuages then
			nuages:Clone().Parent = sauvegarde
		end
		sauvegarde.Parent = ServerStorage
	end
	appliquer(workspace.VilleEnvahie.Ambiance)
	return "Ambiance de la ville appliquée"
else
	local sauvegarde = ServerStorage:FindFirstChild("EclairageArchipel")
	assert(sauvegarde, "Pas d'éclairage sauvegardé dans ServerStorage.EclairageArchipel")
	appliquer(sauvegarde)
	return "Éclairage de l'Archipel remis"
end
