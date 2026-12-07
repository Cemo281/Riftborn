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
		run = "rbxassetid://122049332427091",
	},

	-- T2b.11 : combo d'épée (un coup par entrée, dans l'ordre du combo)
	Combat = {
		swing1 = "129794196345961",
		swing2 = "105447475681742",
		swing3 = "114672651744817",
		stance = "140047914620448", -- garde, épée en main
	},

	-- T2b.12 : roulade (esquive)
	Roll = {
		roll = "",
	},
}

return table.freeze(Animations)
