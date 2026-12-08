--!strict
--[[
	Vfx

	Couleurs et textures des effets d'épée (SlashEffects, PackEffects, EffectsController).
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

	-- Effets repris de la banque ReplicatedStorage.VFX (PackEffects) : nom de l'effet dans la banque.
	pack = {
		rise = "Slash Genshin Pack", -- coup 3 : demi-cercles, onde et éclats de la tranche montante
		slam = "GiganticCrush", -- coup 4 : choc au sol
		slamHit = "BasicHit", -- coup 4 : gros impact (bloc AttachmentBig)
	},

	textures = {
		slashTrail = "77215219985602", -- croissant : fil brillant au bord extérieur + filets de vitesse
		slashGlow = "123031321751682", -- lueur large et douce du croissant
		windLines = "113297257777925", -- filets de vent fins
		glow = "127307168143828", -- lueur ronde
		impactStar = "87383796629865", -- éclat d'impact en rayons
		ring = "88275489781120", -- anneau d'onde
		spark = "89977176281735", -- étincelle étirée
		slashArc = "126319175831934", -- entaille en croissant à l'impact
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
