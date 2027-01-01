--!strict
--[[
	Ship

	Durées du vaisseau de transport (secondes), communes au serveur (HubService, TravelService,
	WaveService, DropService) et aux scènes côté joueur (ShipController).
]]

local Ship = {
	-- Départ du Nexus
	DEPART_TIME = 5.5, -- du compte à rebours fini jusqu'à la fin de la scène
	SEND_DELAY = 3.5, -- le changement de serveur est demandé avant la fin : il met un moment à venir
	RETURN_TIME = 8.5, -- le vaisseau suivant est posé, le cercle est de nouveau ouvert

	-- Largage au-dessus de la map
	DROP_TIME = 7, -- ajouté à l'attente avant la vague 1
	DROP_SCENE = 6.3, -- la scène, pour un joueur seul
	DROP_STAGGER = 0.35, -- écart entre deux sauts du groupe
	DROP_GROUP_WAIT = 4, -- attente au plus des joueurs pas encore prêts, après le premier
}

return Ship
