--[[
	Main (point d'entrée client)

	Démarre tous les controllers du joueur (entrées, interface, effets).
	Le client n'a aucune autorité : il affiche et envoie des demandes au serveur.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Controllers = script.Parent:WaitForChild("Controllers")
local AlertsController = require(Controllers:WaitForChild("AlertsController"))
local ChallengeController = require(Controllers:WaitForChild("ChallengeController"))
local CombatController = require(Controllers:WaitForChild("CombatController"))
local EffectsController = require(Controllers:WaitForChild("EffectsController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local MovementController = require(Controllers:WaitForChild("MovementController"))
local NexusDecor = require(Controllers:WaitForChild("NexusDecor"))
local PortalController = require(Controllers:WaitForChild("PortalController"))
local ShipController = require(Controllers:WaitForChild("ShipController"))
local StationController = require(Controllers:WaitForChild("StationController"))
local StatsController = require(Controllers:WaitForChild("StatsController"))
local TabsController = require(Controllers:WaitForChild("TabsController"))
local TitleController = require(Controllers:WaitForChild("TitleController"))
local TravelController = require(Controllers:WaitForChild("TravelController"))
local VendeurController = require(Controllers:WaitForChild("VendeurController"))
local WeaponBarController = require(Controllers:WaitForChild("WeaponBarController"))

-- L'écran de traversée et l'écran titre d'abord : ils s'affichent dès la connexion.
TravelController.init()
TitleController.init()

-- Attend que le serveur ait créé les Remotes avant de lancer les controllers.
Remotes.get("AttackRequest")
AlertsController.init()
ChallengeController.init()
CombatController.init()
EffectsController.init()
HudController.init()
MovementController.init()
NexusDecor.init()
PortalController.init()
ShipController.init()
StationController.init()
StatsController.init()
TabsController.init()
VendeurController.init()
WeaponBarController.init()
-- Flou de course (Controllers/RunBlurController) coupé : jugé moche, à retravailler.

print("[Riftborn] Client démarré")
