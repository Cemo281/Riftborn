--!strict
--[[
	Movement

	Vitesses de déplacement du joueur (T2b.10).
	La marche reste à 16 (vitesse de base de Roblox) : l'équilibrage des ennemis en dépend.
]]

local Movement = {
	walkSpeed = 16, -- sans appui
	runSpeed = 24, -- en tenant Shift (clavier) ou L3 (manette), ou bouton à l'écran sur mobile
}

return table.freeze(Movement)
