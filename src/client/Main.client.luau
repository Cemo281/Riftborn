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
local RunBlurController = require(Controllers:WaitForChild("RunBlurController"))

-- Attend que le serveur ait créé les Remotes avant de lancer les controllers.
Remotes.get("AttackRequest")
CombatController.init()
EffectsController.init()
HudController.init()
MovementController.init()
RunBlurController.init()

print("[Riftborn] Client démarré")
