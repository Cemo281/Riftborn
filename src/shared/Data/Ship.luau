--!strict
--[[
	Ship

	Durées du vaisseau de transport (secondes), communes au serveur (HubService, TravelService,
	WaveService) et aux scènes côté joueur (ShipController).
]]

local Ship = {
	-- Départ du Nexus
	DEPART_TIME = 5.5, -- du compte à rebours fini jusqu'à la fin de la scène
	SEND_DELAY = 3.5, -- le changement de serveur est demandé avant la fin : il met un moment à venir
	RETURN_TIME = 8.5, -- le vaisseau suivant est posé, le cercle est de nouveau ouvert

	-- Largage au-dessus de la map
	DROP_TIME = 6, -- ajouté à l'attente avant la vague 1
}

return Ship
