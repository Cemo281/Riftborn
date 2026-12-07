--!strict
--[[
	Animations

	IDs des animations R6 du joueur, par section. Chaque section appartient à une seule tâche
	(voir docs/TASKS.md) : on n'ajoute des entrées que dans la section de sa tâche.
	Une valeur "" = pas encore publiée : le code garde alors l'animation de base de Roblox.
]]

local Animations = {
	-- T2b.10 : marche et course
	Locomotion = {
		walk = "rbxassetid://120155682100676",
		run = "rbxassetid://100222651126430",
	},

	-- T2b.11 : combo d'épée (un coup par entrée, dans l'ordre du combo)
	Combat = {
		swing1 = "91511277267723",
		swing2 = "84030277604202",
		swing3 = "116676477254683",
		stance = "140047914620448", -- garde, épée en main
	},

	-- T2b.12 : roulade (esquive)
	Roll = {
		roll = "",
	},
}

return table.freeze(Animations)
