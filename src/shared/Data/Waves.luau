--!strict
--[[
	Waves

	Config des vagues : nombre et types d'ennemis, mini-boss et boss, formules de montée de la difficulté.
]]

local Types = require(script.Parent.Parent.Types)
local Enemies = require(script.Parent.Enemies)

local Waves = {
	FIRST_WAVE_DELAY = 5, -- secondes avant la vague 1
	PAUSE_DURATION = 5, -- secondes entre deux vagues
	SPAWN_INTERVAL = 0.6, -- secondes entre deux apparitions
	MAX_ALIVE = 10, -- ennemis en vie en même temps (les autres attendent)
	-- Un ennemi qui poursuit sans avancer pendant ce temps (coincé dans le décor malgré les sauts
	-- et les nouveaux chemins) est ramené à un portail, avec ses PV : sinon la vague ne finit jamais.
	STUCK_RESCUE_TIME = 15, -- secondes
}

-- Nombre d'ennemis : 3 à la vague 1, +1 par vague, 25 au maximum.
local BASE_COUNT = 3
local COUNT_PER_WAVE = 1
local MAX_COUNT = 25

-- Chaque vague ajoute 12 % de PV et 6 % de dégâts (vague 20 : PV x3,3 ; dégâts x2,1).
-- La formule continue après la vague 20 : la difficulté monte sans fin.
local HEALTH_PER_WAVE = 0.12
local DAMAGE_PER_WAVE = 0.06

-- Boss : mini-boss aux vagues 5, 15, 25… et boss aux vagues 10, 20, 30…
local MINIBOSS = "Brisecoque"
local BOSS = "CapitaineVortex"

local function bossFor(wave: number): string?
	if wave % 10 == 5 then
		return MINIBOSS
	elseif wave % 10 == 0 then
		return BOSS
	end
	return nil
end

-- Calcule le contenu d'une vague. Ajouter un ennemi avec `firstWave` et `spawnWeight`
-- dans Enemies suffit pour qu'il apparaisse dans les vagues.
function Waves.get(wave: number): Types.WaveConfig
	local total = math.min(BASE_COUNT + (wave - 1) * COUNT_PER_WAVE, MAX_COUNT)

	-- Ennemis déjà débloqués à cette vague.
	local ids: { string } = {}
	local totalWeight = 0
	for id, config in Enemies do
		if config.firstWave and config.spawnWeight and config.firstWave <= wave then
			table.insert(ids, id)
			totalWeight += config.spawnWeight
		end
	end
	table.sort(ids) -- même ordre à chaque fois

	-- Partage du total selon les poids. Le reste va à l'ennemi le plus basique.
	local enemies: { [string]: number } = {}
	local assigned = 0
	local basicId: string? = nil
	for _, id in ids do
		local config = Enemies[id]
		local count = math.floor(total * (config.spawnWeight :: number) / totalWeight)
		enemies[id] = count
		assigned += count
		if not basicId or (config.firstWave :: number) < (Enemies[basicId].firstWave :: number) then
			basicId = id
		end
	end
	if basicId then
		enemies[basicId] += total - assigned
	end

	return {
		wave = wave,
		enemies = enemies,
		boss = bossFor(wave),
		healthMultiplier = 1 + (wave - 1) * HEALTH_PER_WAVE,
		damageMultiplier = 1 + (wave - 1) * DAMAGE_PER_WAVE,
	}
end

return table.freeze(Waves)
