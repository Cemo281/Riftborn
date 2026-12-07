--!strict
--[[
	Vfx

	Couleurs et textures des effets d'épée (SlashEffects, EffectsController).
	Textures : dessinées par tools/vfx_textures.py, publiées sur Roblox ; l'ID va ici.
	ID "" = pas encore publiée : le jeu prend la texture de secours de Roblox (moins belle).
]]

local Vfx = {
	colors = {
		core = Color3.fromRGB(255, 255, 255), -- cœur du croissant, éclairs
		glow = Color3.fromRGB(150, 190, 255), -- lueur autour (bleu acier pâle)
		spark = Color3.fromRGB(205, 225, 255), -- étincelles
		dust = Color3.fromRGB(215, 215, 222), -- poussière au sol
	},

	textures = {
		slashTrail = "", -- croissant : fil brillant au bord extérieur + filets de vitesse
		slashGlow = "", -- lueur large et douce du croissant
		windLines = "", -- filets de vent fins
		glow = "", -- lueur ronde
		impactStar = "", -- éclat d'impact en rayons
		ring = "", -- anneau d'onde
		spark = "", -- étincelle étirée
		slashArc = "", -- entaille en croissant à l'impact
	},
}

-- Textures de secours (fournies avec Roblox) tant que les nôtres ne sont pas publiées.
local FALLBACK = {
	glow = "rbxasset://textures/particles/sparkles_main.dds",
	impactStar = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	slashArc = "rbxasset://textures/particles/sparkles_main.dds",
}

-- Texture à utiliser pour `name` (ID publié, sinon secours, sinon "" = pas de texture).
function Vfx.texture(name: string): string
	local id = (Vfx.textures :: { [string]: string })[name]
	if id and id ~= "" then
		return if string.find(id, "://") then id else "rbxassetid://" .. id
	end
	return (FALLBACK :: { [string]: string })[name] or ""
end

return table.freeze(Vfx)
