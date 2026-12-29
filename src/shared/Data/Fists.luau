--!strict
--[[
	Fists

	Combo à mains nues : animations, sons et instants des effets de chaque coup, dans l'ordre du combo.
	Dégâts, portée et cooldown : entrée « Poings » de Weapons. ID des animations : Animations, section Fists.
	Sources : Documents\Roblox\Riftborn-modeles\animations\combo-poings (30 images/s ; image n → (n - 1) / 30 s),
	converties par tools/rbxanim_rbxmx.py.
]]

local Animations = require(script.Parent.Animations)

export type FistHit = {
	animation: string,
	length: number, -- durée de l'animation, retour en garde compris (s)
	hand: string, -- main qui frappe
	trail: { number }, -- fenêtre de la traînée : début, fin (s)
	impact: number, -- instant de l'éclat (s)
	size: number, -- taille des effets
	side: Vector3, -- axe du 2e ruban de la traînée, dans le repère de la main (visible de profil)
	swingSound: string,
	impactSound: string,
	finisher: boolean?, -- coup écrasé : couleur de la faille et onde au sol
}

local HITS: { FistHit } = {
	{ -- direct du gauche
		animation = Animations.Fists.punch1, length = 0.7, hand = "LeftHand",
		trail = { 0.067, 0.167 }, impact = 0.133, size = 0.8, side = Vector3.zAxis,
		swingSound = "rbxassetid://95153568290998", impactSound = "rbxassetid://96096843329876",
	},
	{ -- direct du droit
		animation = Animations.Fists.punch2, length = 0.7, hand = "RightHand",
		trail = { 0.067, 0.167 }, impact = 0.133, size = 1, side = Vector3.zAxis,
		swingSound = "rbxassetid://108819030869082", impactSound = "rbxassetid://90374703672904",
	},
	{ -- crochet du gauche
		animation = Animations.Fists.punch3, length = 0.7, hand = "LeftHand",
		trail = { 0.067, 0.2 }, impact = 0.167, size = 1.05, side = Vector3.yAxis,
		swingSound = "rbxassetid://126770294445586", impactSound = "rbxassetid://101616870794342",
	},
	{ -- poing écrasé vers le sol
		animation = Animations.Fists.punch4, length = 0.867, hand = "RightHand",
		trail = { 0.2, 0.333 }, impact = 0.3, size = 1.2, side = Vector3.yAxis,
		swingSound = "rbxassetid://88732563242791", impactSound = "rbxassetid://117682751717158",
		finisher = true,
	},
}

return table.freeze({
	WEAPON_ID = "Poings", -- clé dans Weapons, utilisée quand aucun outil n'est en main
	HITS = HITS,
})
