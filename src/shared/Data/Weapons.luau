--!strict
--[[
	Weapons

	Config des armes : dégâts, portée, cooldown, combo, rareté, recette et coût d'amélioration. Ajouter une arme = ajouter une entrée.
]]

local Types = require(script.Parent.Parent.Types)

local Weapons: { [string]: Types.WeaponConfig } = {
	-- Mains nues : utilisées quand aucun outil n'est en main. Rapides, mais faibles et de courte portée.
	Poings = {
		displayName = "Poings",
		rarity = "Commun",
		baseDamage = 5,
		range = 6.5,
		cooldown = 0.33,
		-- direct gauche, direct droit, crochet gauche, poing écrasé
		combo = {
			{ damage = 1, knockback = 12 },
			{ damage = 1, knockback = 12 },
			{ damage = 1.2, knockback = 18 },
			{ damage = 2, knockback = 45 },
		},
		comboWindow = 0.5,
	},
	Epee = {
		displayName = "Épée émoussée",
		rarity = "Commun",
		baseDamage = 10,
		range = 8,
		cooldown = 0.5,
		-- knockback : 9 = 1,35 stud, à peu près le pas du joueur (1,4) : la cible reste à portée du coup suivant.
		-- delay : un peu avant l'image où la lame touche (0,22 s et 0,37 s), le réseau fait le reste.
		-- 4 coups : diagonale, arc horizontal, tranche montante, coup final abattu au sol
		combo = {
			{ damage = 1, knockback = 9, delay = 0.17 },
			{ damage = 1, knockback = 9, delay = 0.17 },
			{ damage = 1.2, knockback = 12, delay = 0.17 },
			{ damage = 1.8, knockback = 50, delay = 0.32 }, -- coup final : plus fort, recul plus grand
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
