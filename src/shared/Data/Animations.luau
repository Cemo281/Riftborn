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
		-- Marche faite dans Blender sur le rig du projet (skill marche-roblox-blender,
		-- Riftborn-modeles/animations/marche/marche.blend, tools/blender_r6.py puis tools/blender_r6_rbxmx.py).
		-- Marche précédente (poses de LocomotionAnimations) : "rbxassetid://120155682100676"
		walk = "rbxassetid://120974630851973",
		-- Course faite dans Blender (skill course-roblox-blender, tools/blender_r6_rbxmx.py).
		-- Course précédente (v9, poses de LocomotionAnimations) : "rbxassetid://112126339725888"
		run = "rbxassetid://76622449205577",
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
