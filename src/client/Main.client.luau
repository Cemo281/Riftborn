--[[
	Main (point d'entrée client)

	Démarre tous les controllers du joueur (entrées, interface, effets).
	Le client n'a aucune autorité : il affiche et envoie des demandes au serveur.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Controllers = script.Parent:WaitForChild("Controllers")
local CombatController = require(Controllers:WaitForChild("CombatController"))
local EffectsController = require(Controllers:WaitForChild("EffectsController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local MovementController = require(Controllers:WaitForChild("MovementController"))
local NexusDecor = require(Controllers:WaitForChild("NexusDecor"))

-- Attend que le serveur ait créé les Remotes avant de lancer les controllers.
Remotes.get("AttackRequest")
CombatController.init()
EffectsController.init()
HudController.init()
MovementController.init()
NexusDecor.init()
-- Flou de course (Controllers/RunBlurController) coupé : jugé moche, à retravailler.

print("[Riftborn] Client démarré")
