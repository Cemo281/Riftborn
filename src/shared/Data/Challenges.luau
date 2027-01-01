--!strict
--[[
	Challenges

	Config des défis du centre d'entraînement (T2c.32) : textes, durées et seuils des notes.
	Scores entiers (un OrderedDataStore n'accepte que ça) : centièmes de seconde pour Reflexes
	(le plus petit gagne), esquives pour Esquive, points de dégâts pour Frappe (le plus grand gagne).
]]

export type Challenge = {
	id: string,
	name: string,
	rule: string, -- une phrase, affichée à la borne
	goal: string, -- où aller, affiché avant le départ
	duration: number, -- secondes au plus
	maxTouches: number?, -- le défi s'arrête à ce nombre de touches
	lowerIsBetter: boolean,
	grades: { number }, -- seuils de S, A, B, C (au-delà : D)
}

local GRADES = { "S", "A", "B", "C", "D" }

local LIST: { Challenge } = {
	{
		id = "Reflexes",
		name = "Réflexes",
		rule = "Traverse les 6 lasers en esquivant. Chaque touche ajoute 3 secondes.",
		goal = "Va au départ de la piste",
		duration = 60,
		lowerIsBetter = true,
		-- une esquive par seconde au mieux : environ 5,3 s pour un passage parfait
		grades = { 650, 800, 1100, 1600 },
	},
	{
		id = "Esquive",
		name = "Esquive",
		rule = "Esquive les coups du sparring, de plus en plus rapides. 3 touches et c'est fini.",
		goal = "Va devant le sparring",
		duration = 45,
		maxTouches = 3,
		lowerIsBetter = false,
		-- sans-faute : environ 28 coups en 45 s
		grades = { 24, 18, 12, 6 },
	},
	{
		id = "Frappe",
		name = "Frappe",
		rule = "Fais le plus de dégâts possible en 20 secondes. Ta Force ne compte pas.",
		goal = "Va devant le mannequin",
		duration = 20,
		lowerIsBetter = false,
		-- épée de départ sans perdre un coup : environ 500
		grades = { 450, 380, 290, 180 },
	},
}

local byId: { [string]: Challenge } = {}
for _, challenge in LIST do
	byId[challenge.id] = challenge
end

local Challenges = {
	LIST = LIST,
	byId = byId,
	TOUCH_PENALTY = 3, -- secondes ajoutées par laser touché (Reflexes)
	COUNTDOWN = 3, -- secondes entre l'arrivée au départ et le signal
	JOIN_TIME = 60, -- secondes pour rejoindre le départ
}

-- `a` est-il un meilleur score que `b` ?
function Challenges.isBetter(challenge: Challenge, a: number, b: number): boolean
	if challenge.lowerIsBetter then
		return a < b
	end
	return a > b
end

function Challenges.grade(challenge: Challenge, score: number): string
	for i, limit in challenge.grades do
		if score == limit or Challenges.isBetter(challenge, score, limit) then
			return GRADES[i]
		end
	end
	return GRADES[#GRADES]
end

-- Score lisible : « 6,42 s », « 23 esquives », « 480 pts ».
function Challenges.format(challenge: Challenge, score: number): string
	if challenge.id == "Reflexes" then
		return (("%.2f s"):format(score / 100):gsub("%.", ","))
	elseif challenge.id == "Esquive" then
		return ("%d esquive%s"):format(score, if score > 1 then "s" else "")
	end
	return ("%d pts"):format(score)
end

return table.freeze(Challenges)
