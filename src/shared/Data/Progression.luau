--!strict
--[[
	Progression

	Courbe d'XP, points de stats par niveau et effet de chaque stat (Force, Esprit, Énergie, Vitalité, Agilité).
	Lu par le serveur (ProgressionService) et par le client (écran des stats).
]]

local Types = require(script.Parent.Parent.Types)

export type StatInfo = {
	id: Types.StatId,
	displayName: string,
	effect: string, -- effet en clair ; %s = valeur pour les points dépensés
	perPoint: number, -- effet d'un point (dans l'unité de `effect`)
	cap: number?, -- effet maximal, s'il y en a un
}

local STATS: { StatInfo } = {
	{ id = "Force", displayName = "Force", effect = "+%s %% de dégâts des armes", perPoint = 2 },
	{ id = "Vitalite", displayName = "Vitalité", effect = "+%s PV max", perPoint = 5 },
	{ id = "Agilite", displayName = "Agilité", effect = "+%s %% de vitesse", perPoint = 0.5, cap = 25 },
	{ id = "Esprit", displayName = "Esprit", effect = "Puissance de l'Écho (bientôt)", perPoint = 0 },
	{ id = "Energie", displayName = "Énergie", effect = "Dégâts des Fruits (bientôt)", perPoint = 0 },
}

local byId: { [string]: StatInfo } = {}
for _, info in STATS do
	byId[info.id] = table.freeze(info)
end

local Progression = {
	MAX_LEVEL = 100,
	POINTS_PER_LEVEL = 3,
	-- Récompenses d'un ennemi : multipliées par 1 + REWARD_PER_WAVE × (vague − 1).
	REWARD_PER_WAVE = 0.05,
	BASE_HEALTH = 100,
	-- Les 5 stats, dans l'ordre de l'écran.
	STATS = table.freeze(STATS),
}

-- XP à gagner pour passer du niveau n au niveau n + 1.
function Progression.xpForLevel(level: number): number
	return math.round(50 * level ^ 1.5)
end

-- Multiplicateur des récompenses d'un ennemi tué à cette vague.
function Progression.rewardMultiplier(wave: number): number
	return 1 + Progression.REWARD_PER_WAVE * (math.max(wave, 1) - 1)
end

-- La stat de cet identifiant, ou nil s'il est inconnu (accepte n'importe quoi : vient du réseau).
function Progression.getStat(id: any): StatInfo?
	if typeof(id) ~= "string" then
		return nil
	end
	return byId[id]
end

-- Effet total de `points` dans la stat, plafonné s'il le faut.
function Progression.statEffect(id: Types.StatId, points: number): number
	local info = byId[id]
	local value = info.perPoint * points
	return if info.cap then math.min(value, info.cap) else value
end

-- Effets des stats utilisés par le jeu.
function Progression.damageMultiplier(stats: { [Types.StatId]: number }): number
	return 1 + Progression.statEffect("Force", stats.Force or 0) / 100
end

function Progression.maxHealth(stats: { [Types.StatId]: number }): number
	return Progression.BASE_HEALTH + Progression.statEffect("Vitalite", stats.Vitalite or 0)
end

function Progression.speedMultiplier(stats: { [Types.StatId]: number }): number
	return 1 + Progression.statEffect("Agilite", stats.Agilite or 0) / 100
end

return table.freeze(Progression)
