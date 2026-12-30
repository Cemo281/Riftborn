--!strict
--[[
	Swings

	Coups d'arme vus par les clients : animation, élan, traînée, sons et effets, par arme (clé de Weapons)
	et dans l'ordre du combo. Les dégâts et leur délai restent dans Weapons.
	Instants en secondes depuis le début du clip ; ceux de l'épée sortent de tools/combo_epee_r15.py.
]]

local Animations = require(script.Parent.Animations)

export type Lunge = { distance: number, delay: number, duration: number } -- studs, s, s

export type Swing = {
	animation: string,
	length: number, -- durée du clip, retour en garde compris
	link: number, -- le coup suivant peut partir ; après, marcher coupe le retour en garde
	trail: { number }, -- fenêtre de la traînée : début, fin
	lunge: Lunge, -- les pieds de l'animation sont calés sur cet élan : changer les deux ensemble
	sound: string, -- souffle de la lame
	slam: string?, -- la lame touche le sol à la fin de la traînée : son du choc
}

-- Aspect de la traînée et de l'impact (SlashEffects, EffectsController).
export type Look = {
	width: number, -- largeur de la traînée (studs)
	center: number, -- centre de la traînée par rapport à la pointe (studs, < 0 : sur la lame)
	color: Color3,
	transparency: number, -- au plus visible
	lifetime: number,
	rich: boolean, -- lueur, filets de vent, images fantômes, éclat à la pointe
	cut: boolean, -- entaille nette sur la cible (sinon choc sourd : étincelles et poussière)
	spark: Color3,
	impactSound: string,
	impactVolume: number,
}

export type WeaponSwings = { look: Look, hits: { Swing } }

local STEP: Lunge = { distance = 1.4, delay = 0.117, duration = 0.117 }

local Swings: { [string]: WeaponSwings } = {
	-- Épée émoussée : lourde et simple, peu d'effets.
	Epee = {
		look = {
			width = 2.6, center = -0.6, color = Color3.fromRGB(225, 229, 238), transparency = 0.05, lifetime = 0.18,
			rich = false, cut = false, spark = Color3.fromRGB(255, 190, 120),
			impactSound = "rbxassetid://126745789848202", impactVolume = 0.7,
		},
		hits = {
			{ animation = Animations.Combat.swing1, length = 0.833, link = 0.5, trail = { 0.167, 0.3 }, lunge = STEP, sound = "rbxassetid://132877336462993" },
			{ animation = Animations.Combat.swing2, length = 0.833, link = 0.5, trail = { 0.167, 0.3 }, lunge = STEP, sound = "rbxassetid://129953275892720" },
			{ animation = Animations.Combat.swing3, length = 0.867, link = 0.5, trail = { 0.167, 0.3 }, lunge = STEP, sound = "rbxassetid://74698062635944" },
			{
				animation = Animations.Combat.swing4, length = 1.033, link = 0.65, trail = { 0.283, 0.367 },
				lunge = { distance = 2.4, delay = 0.167, duration = 0.167 },
				sound = "rbxassetid://79304197606424", slam = "rbxassetid://90711343195747",
			},
		},
	},
}
-- Pas encore de combo à elles : elles prennent celui de l'épée.
Swings.Katana = Swings.Epee
Swings.Lance = Swings.Epee

return table.freeze(Swings)
