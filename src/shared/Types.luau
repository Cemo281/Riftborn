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

-- Un coup du combo d'une arme.
export type ComboHit = {
	damage: number, -- multiplicateur des dégâts de base (1 = normal)
	knockback: number, -- vitesse du recul de l'ennemi, en studs/s (0 = pas de recul)
	delay: number?, -- secondes entre la demande et les dégâts : le temps que la lame arrive (0 par défaut)
}

export type WeaponConfig = {
	displayName: string,
	rarity: RarityId,
	baseDamage: number,
	range: number, -- en studs, devant le joueur
	cooldown: number, -- en secondes entre deux attaques
	combo: { ComboHit }, -- les coups enchaînés, dans l'ordre (le dernier est le coup final)
	comboWindow: number, -- en secondes après le cooldown : au-delà, le combo repart au coup 1
}

-- Charge du mini-boss Brisecoque.
export type ChargeConfig = {
	minRange: number, -- distance minimale du joueur pour charger (studs)
	maxRange: number, -- distance maximale du joueur pour charger (studs)
	windup: number, -- durée du signal avant la charge (s)
	distance: number, -- longueur de la charge (studs)
	speed: number, -- vitesse pendant la charge (studs/s)
	hitRadius: number, -- un joueur à cette distance de lui pendant la charge est touché (studs)
	damage: number, -- dégâts de la charge (avant le multiplicateur de la vague)
	cooldown: number, -- temps entre deux charges (s)
}

-- Aspiration puis onde de choc du boss Capitaine Vortex.
export type VortexConfig = {
	triggerRange: number, -- un joueur doit être à cette distance pour qu'il lance l'attaque (studs)
	cooldown: number, -- temps entre deux attaques (s)
	pullWindup: number, -- durée du signal avant l'aspiration (s)
	pullRadius: number, -- les joueurs à cette distance sont attirés (studs)
	pullDuration: number, -- durée de l'aspiration (s)
	pullSpeed: number, -- vitesse d'attraction (studs/s), plus faible que la marche : on peut s'éloigner
	shockWindup: number, -- durée du signal avant l'onde de choc (s)
	shockRadius: number, -- rayon de l'onde de choc (studs)
	shockDamage: number, -- dégâts de l'onde (avant le multiplicateur de la vague)
}

export type EnemyConfig = {
	displayName: string,
	maxHealth: number,
	damage: number,
	walkSpeed: number,
	attackRange: number, -- en studs
	attackCooldown: number, -- en secondes
	xp: number, -- XP donnée à chaque joueur en mission quand il meurt (avant le bonus de vague)
	gold: number, -- or donné à chaque joueur en mission (avant le bonus de vague)
	-- Ennemis normaux seulement (les boss n'en ont pas) :
	firstWave: number?, -- première vague où il peut apparaître
	spawnWeight: number?, -- part des ennemis de la vague (plus c'est grand, plus il y en a)
	knockbackResistance: number?, -- 0 = recule normalement (par défaut), 1 = ne recule pas (boss)
	-- Boss seulement :
	behavior: string?, -- module de ServerScriptService.Enemies.Bosses (sinon : EnemyAI)
	charge: ChargeConfig?, -- Brisecoque
	vortex: VortexConfig?, -- Capitaine Vortex
}

-- M3 : données d'un joueur, sauvegardées par DataService (clé "Player_<UserId>").
-- Ajouter un champ = incrémenter `version` et écrire sa migration dans DataService.
export type StatId = "Force" | "Esprit" | "Energie" | "Vitalite" | "Agilite"

export type PlayerData = {
	version: number, -- 1
	level: number, -- 1 au départ
	xp: number, -- XP dans le niveau en cours
	gold: number,
	points: number, -- points de stats pas encore dépensés
	stats: { [StatId]: number }, -- points dépensés dans chaque stat (0 au départ)
}

export type WaveConfig = {
	wave: number,
	enemies: { [string]: number }, -- clé de l'ennemi -> nombre
	boss: string?, -- clé du boss de la vague, s'il y en a un
	healthMultiplier: number,
	damageMultiplier: number,
}

return {}
