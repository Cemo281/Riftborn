--!strict
--[[
	Animations

	IDs des animations R15 du joueur, par section. Chaque section appartient à une seule tâche
	(voir docs/TASKS.md) : on n'ajoute des entrées que dans la section de sa tâche.
	Une valeur "" = pas encore publiée : le code garde alors l'animation de base de Roblox.

	Depuis le 2026-12-19, les joueurs sont en R15 (CharacterService). Sauf mention contraire, ces
	animations sont converties du R6 par tools/r6_vers_r15.py : bras d'un seul bloc (style R6), genoux
	qui plient un peu à la marche et à la course. Sources R6 dans
	Documents\Roblox\Riftborn-uploads\animations (forum/, epee-4coups/, roulade/), sorties dans r15/.
	Les anciens ID R6 sont gardés en commentaire pour revenir en arrière.
]]

local Animations = {
	-- T2b.10 : marche et course
	Locomotion = {
		-- Marche, marche à l'épée et garde (Combat.stance) : faites dans Blender en R15 par
		-- tools/marche_epee_r15.py (sources animations/marche-epee/).
		walk = "rbxassetid://118027779981498", -- avant : "rbxassetid://123540559819488" (R6 : "rbxassetid://116091487536422")
		walkSword = "rbxassetid://76650233724324", -- marche, épée en main
		-- Course : sprint V6, faite dans Blender (tools/sprint_r15_v6.py, source animations/SprintV6.rbxmx).
		run = "rbxassetid://127333501584051", -- avant : V5 "rbxassetid://93497930888187", "rbxassetid://122527725278642" (R6 : "rbxassetid://104151157365963")
		-- Repos sans arme : ReposHybride (R15), publié le 2026-12-22. Source : tools/export_repos_hybride.py.
		idle = "rbxassetid://123872654393689", -- "" : repos de base de Roblox
	},

	-- T2b.11 : combo d'épée (un coup par entrée, dans l'ordre du combo)
	Combat = {
		-- Épée émoussée, faite directement en R15 (tools/combo_epee_r15.py). Avant : 82376549741853,
		-- 111338600170155, 131543511557710, 89001749403105 (converties du R6).
		swing1 = "rbxassetid://77090069950082",
		swing2 = "rbxassetid://115977032747349",
		swing3 = "rbxassetid://99689001068189",
		swing4 = "rbxassetid://122324059788129",
		stance = "rbxassetid://134530461721888", -- garde, épée en main ; avant : "rbxassetid://107788052334535" ; R6 : "rbxassetid://121339130297209"
	},

	-- T2b.16 : katana (tools/combo_katana_r15.py), 5 coups et pose de repos
	Katana = {
		slash1 = "rbxassetid://100500431244835", -- horizontale gauche -> droite
		slash2 = "rbxassetid://132104062621735", -- montante bas droite -> haut gauche
		slash3 = "rbxassetid://122876958288279", -- tombante haut gauche -> bas droite
		slash4 = "rbxassetid://99430387786999", -- tombante haut droite -> bas gauche
		slash5 = "rbxassetid://96987669676382", -- grande horizontale, pose tenue
		stance = "rbxassetid://77886690368800", -- repos, katana en main
	},

	-- T2b.13 : combo à mains nues (réglages dans Data/Fists)
	Fists = {
		punch1 = "rbxassetid://130976232749701", -- direct du gauche
		punch2 = "rbxassetid://124840341800591", -- direct du droit
		punch3 = "rbxassetid://120815502687046", -- crochet du gauche
		punch4 = "rbxassetid://136337489031773", -- poing écrasé vers le sol
	},

	-- T3.9 : largage du vaisseau (tools/largage_r15.py)
	Drop = {
		fall = "rbxassetid://133243138486590", -- plongeon puis salto, 1,3 s ; la dernière pose est tenue jusqu'au sol
		land = "rbxassetid://95665340284143", -- atterrissage une main au sol, 0,9 s
	},

	-- T2b.12 : roulade (esquive)
	Roll = {
		roll = "rbxassetid://111145409825361", -- R6 : "rbxassetid://113571775273578"
	},
}

return table.freeze(Animations)
