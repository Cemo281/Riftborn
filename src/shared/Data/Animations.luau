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
		run = "rbxassetid://121406696097201",
	},

	-- T2b.11 : combo d'épée (un coup par entrée, dans l'ordre du combo)
	Combat = {
		swing1 = "92421006924959",
		swing2 = "86727074055081",
		swing3 = "99932929797123",
		stance = "109439835560818", -- garde, épée en main
	},

	-- T2b.12 : roulade (esquive)
	Roll = {
		roll = "",
	},
}

return table.freeze(Animations)
