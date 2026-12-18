--!strict
--[[
	Enemies

	Config des ennemis et des boss : PV, dégâts, vitesse, portée, récompenses (XP, or) et table de drops.
	Récompenses : partagées, chaque joueur en mission reçoit tout, × (1 + 0,05 × (vague − 1)).
	Les PV et les dégâts sont multipliés par ceux de la vague (voir Waves).
]]

local Types = require(script.Parent.Parent.Types)

local Enemies: { [string]: Types.EnemyConfig } = {
	PirateDeFaille = {
		displayName = "Pirate de faille",
		maxHealth = 50, -- 5 coups d'Épée
		damage = 8,
		walkSpeed = 12, -- le joueur court à 16 : on peut le distancer
		attackRange = 5,
		attackCooldown = 1.5,
		xp = 10,
		gold = 4,
		firstWave = 1,
		spawnWeight = 3,
	},

	-- Rapide et fragile : il rattrape presque le joueur, mais tombe en 3 coups.
	MousseDeFaille = {
		displayName = "Mousse de faille",
		maxHealth = 25,
		damage = 5,
		walkSpeed = 15,
		attackRange = 4,
		attackCooldown = 1,
		xp = 6,
		gold = 3,
		firstWave = 3,
		spawnWeight = 2,
	},

	-- Lente et résistante : elle frappe fort, il faut tourner autour.
	BruteDeFaille = {
		displayName = "Brute de faille",
		maxHealth = 150,
		damage = 18,
		walkSpeed = 8,
		attackRange = 6.5,
		attackCooldown = 2.2,
		xp = 25,
		gold = 10,
		firstWave = 6,
		spawnWeight = 1,
		knockbackResistance = 0.6,
	},

	-- Mini-boss (vagues 5, 15, 25…) : charge en ligne droite.
	Brisecoque = {
		displayName = "Quartier-maître Brisecoque",
		maxHealth = 400,
		damage = 12,
		walkSpeed = 11,
		attackRange = 7,
		attackCooldown = 1.6,
		xp = 150,
		gold = 60,
		knockbackResistance = 0.85,
		behavior = "Brisecoque",
		charge = {
			minRange = 10,
			maxRange = 45,
			windup = 1,
			distance = 40,
			speed = 45,
			hitRadius = 5,
			damage = 25,
			cooldown = 6,
		},
	},

	-- Boss (vagues 10, 20, 30…) : aspiration puis onde de choc.
	CapitaineVortex = {
		displayName = "Capitaine Vortex",
		maxHealth = 1200,
		damage = 15,
		walkSpeed = 10,
		attackRange = 9,
		attackCooldown = 1.8,
		xp = 500,
		gold = 200,
		knockbackResistance = 1,
		behavior = "CapitaineVortex",
		vortex = {
			triggerRange = 30,
			cooldown = 7,
			pullWindup = 0.8,
			pullRadius = 30,
			pullDuration = 2.5,
			pullSpeed = 9,
			shockWindup = 1.2,
			shockRadius = 14,
			shockDamage = 35,
		},
	},
}

return table.freeze(Enemies)
