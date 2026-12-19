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
		-- Marche et course R6 de godofsun95 (devforum « R6 Run/Walk Animations »), choisies par le
		-- développeur le 2026-12-19 ; fichier vérifié (aucun script), seules les KeyframeSequence
		-- ont été republiées. Durées : marche 0,817 s, course 0,567 s.
		-- Marche précédente (Blender, rig du projet) : "rbxassetid://120974630851973"
		walk = "rbxassetid://136048653555831", -- essai R15 (R6 : "rbxassetid://116091487536422")
		-- Course précédente (Blender, rig du projet) : "rbxassetid://76622449205577"
		run = "rbxassetid://88638033979510", -- essai R15 (R6 : "rbxassetid://104151157365963")
	},

	-- T2b.11 : combo d'épée (un coup par entrée, dans l'ordre du combo)
	Combat = {
		swing1 = "rbxassetid://91109047696981",
		swing2 = "rbxassetid://109814499776728",
		swing3 = "rbxassetid://108290980207877",
		swing4 = "rbxassetid://71511660352271",
		stance = "rbxassetid://121339130297209", -- garde, épée en main
	},

	-- T2b.12 : roulade (esquive)
	Roll = {
		roll = "rbxassetid://113571775273578",
	},
}

return table.freeze(Animations)
