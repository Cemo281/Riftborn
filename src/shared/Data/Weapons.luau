--!strict
--[[
	Weapons

	Config des armes : dégâts, portée, cooldown, combo, rareté, recette et coût d'amélioration. Ajouter une arme = ajouter une entrée.
]]

local Types = require(script.Parent.Parent.Types)

local Weapons: { [string]: Types.WeaponConfig } = {
	Epee = {
		displayName = "Épée",
		rarity = "Commun",
		baseDamage = 10,
		range = 8,
		cooldown = 0.5,
		-- 5 coups, comme la vidéo de référence (combat/epee.mp4)
		combo = {
			{ damage = 1, knockback = 20 },
			{ damage = 1, knockback = 20 },
			{ damage = 1, knockback = 20 },
			{ damage = 1, knockback = 20 },
			{ damage = 1.5, knockback = 45 }, -- coup final : plus fort, recul plus grand
		},
		comboWindow = 0.6,
	},
	Katana = {
		displayName = "Katana",
		rarity = "Rare",
		baseDamage = 14,
		range = 8,
		cooldown = 0.6,
		combo = {
			{ damage = 1, knockback = 18 },
			{ damage = 1, knockback = 18 },
			{ damage = 1.6, knockback = 40 },
		},
		comboWindow = 0.6,
	},
	Lance = {
		displayName = "Lance",
		rarity = "Rare",
		baseDamage = 16,
		range = 11, -- plus longue portée, mais plus lente
		cooldown = 0.9,
		combo = {
			{ damage = 1, knockback = 25 },
			{ damage = 1, knockback = 25 },
			{ damage = 1.5, knockback = 55 },
		},
		comboWindow = 0.7,
	},
}

-- table.freeze : la config est en lecture seule, aucun script ne peut la modifier par erreur.
return table.freeze(Weapons)
