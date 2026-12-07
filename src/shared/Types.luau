--!strict
--[[
	Types

	Types Luau partagés : données joueur, arme, ennemi, vague… Aide l'autocomplétion et le mode --!strict.
]]

-- Noms des raretés (une faute de frappe devient une erreur dans l'éditeur).
export type RarityId = "Commun" | "Rare" | "Epique" | "Legendaire" | "Mythique"

export type RarityConfig = {
	displayName: string,
	order: number, -- 1 = la plus commune
	color: Color3,
	damageMultiplier: number,
}

export type WeaponConfig = {
	displayName: string,
	rarity: RarityId,
	baseDamage: number,
	range: number, -- en studs, devant le joueur
	cooldown: number, -- en secondes entre deux attaques
}

export type EnemyConfig = {
	displayName: string,
	maxHealth: number,
	damage: number,
	walkSpeed: number,
	attackRange: number, -- en studs
	attackCooldown: number, -- en secondes
	-- Ennemis normaux seulement (les boss n'en ont pas) :
	firstWave: number?, -- première vague où il peut apparaître
	spawnWeight: number?, -- part des ennemis de la vague (plus c'est grand, plus il y en a)
	knockbackResistance: number?, -- 0 = recule normalement (par défaut), 1 = ne recule pas (boss)
}

export type WaveConfig = {
	wave: number,
	enemies: { [string]: number }, -- clé de l'ennemi -> nombre
	boss: string?, -- clé du boss de la vague, s'il y en a un
	healthMultiplier: number,
	damageMultiplier: number,
}

return {}
