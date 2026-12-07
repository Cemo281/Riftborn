--!strict
--[[
	Enemies

	Config des ennemis et des boss : PV, dégâts, vitesse, portée et table de drops.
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
		firstWave = 1,
		spawnWeight = 3,
	},
}

return table.freeze(Enemies)
