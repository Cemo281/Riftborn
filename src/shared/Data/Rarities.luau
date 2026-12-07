--!strict
--[[
	Rarities

	Raretés (Commun, Rare, Épique, Légendaire, Mythique) : ordre, couleur et multiplicateur.
]]

local Types = require(script.Parent.Parent.Types)

local Rarities: { [Types.RarityId]: Types.RarityConfig } = {
	Commun = { displayName = "Commun", order = 1, color = Color3.fromRGB(200, 200, 200), damageMultiplier = 1 },
	Rare = { displayName = "Rare", order = 2, color = Color3.fromRGB(70, 140, 255), damageMultiplier = 1.1 },
	Epique = { displayName = "Épique", order = 3, color = Color3.fromRGB(170, 80, 255), damageMultiplier = 1.25 },
	Legendaire = { displayName = "Légendaire", order = 4, color = Color3.fromRGB(255, 170, 40), damageMultiplier = 1.5 },
	Mythique = { displayName = "Mythique", order = 5, color = Color3.fromRGB(255, 60, 90), damageMultiplier = 2 },
}

return table.freeze(Rarities)
