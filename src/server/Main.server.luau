--[[
	Main (point d'entrée serveur)

	Démarre tous les services du jeu dans le bon ordre :
	DataService d'abord (les autres ont besoin des données joueur), puis les autres.
	Aucune logique de jeu ici : ce script ne fait que lancer les services.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(ServerScriptService.Services.DataService)
local CharacterService = require(ServerScriptService.Services.CharacterService)
local CombatService = require(ServerScriptService.Services.CombatService)
local EnemyService = require(ServerScriptService.Services.EnemyService)
local MovementService = require(ServerScriptService.Services.MovementService)
local DropService = require(ServerScriptService.Services.DropService)
local WaveService = require(ServerScriptService.Services.WaveService)
local TravelService = require(ServerScriptService.Services.TravelService)
local HubService = require(ServerScriptService.Services.HubService)
local TrainingService = require(ServerScriptService.Services.TrainingService)
local LaserService = require(ServerScriptService.Services.LaserService)
local RecordService = require(ServerScriptService.Services.RecordService)
local ChallengeService = require(ServerScriptService.Services.ChallengeService)
local ProgressionService = require(ServerScriptService.Services.ProgressionService)

-- Les Remotes d'abord : les services et les clients en ont besoin.
Remotes.init()
DataService.init()
CharacterService.init()
ProgressionService.init()
CombatService.init()
MovementService.init()
EnemyService.init()
DropService.init()
WaveService.init()
TravelService.init()
TrainingService.init()
LaserService.init()
RecordService.init()
ChallengeService.init()
HubService.init() -- en dernier : fait apparaître les joueurs au Nexus

print("[Riftborn] Serveur démarré")
