--!strict
--[[
	Missions

	Config des portails de mission du Nexus : une entrée par portail
	(clé = nom du Model dans Workspace.Nexus.Jeu.Portails).
		displayName : nom affiché sur le panneau du portail
		map         : nom de la map dans Workspace (qui contient Jeu.PlayerSpawn et Jeu.SpawnPoints)
		sealed      : portail scellé (mission pas encore jouable)
		countdown   : secondes de compte à rebours quand un joueur entre dans le cercle
		maxPlayers  : joueurs max qui partent ensemble
]]

export type MissionConfig = {
	displayName: string,
	map: string,
	sealed: boolean,
	countdown: number,
	maxPlayers: number,
}

local COUNTDOWN = 10
local MAX_PLAYERS = 4

local Missions: { [string]: MissionConfig } = {
	VilleEnvahie = {
		displayName = "Ville envahie",
		map = "VilleEnvahie",
		sealed = false,
		countdown = COUNTDOWN,
		maxPlayers = MAX_PLAYERS,
	},
	NeoShibuya = {
		displayName = "Néo-Shibuya",
		map = "NeoShibuya",
		sealed = true,
		countdown = COUNTDOWN,
		maxPlayers = MAX_PLAYERS,
	},
	TempleGele = {
		displayName = "Temple gelé",
		map = "TempleGele",
		sealed = true,
		countdown = COUNTDOWN,
		maxPlayers = MAX_PLAYERS,
	},
	CoeurDeLaFaille = {
		displayName = "Cœur de la faille",
		map = "CoeurDeLaFaille",
		sealed = true,
		countdown = COUNTDOWN,
		maxPlayers = MAX_PLAYERS,
	},
}

return Missions
