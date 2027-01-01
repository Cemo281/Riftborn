--!strict
--[[
	Remotes

	Crée (côté serveur) et récupère (côté client) tous les RemoteEvents du jeu, au même endroit.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Liste de tous les RemoteEvents du jeu. Ajouter un Remote = ajouter son nom ici.
local EVENT_NAMES = {
	"AttackRequest", -- C -> S : le joueur veut attaquer
	"DamageDealt", -- S -> C : afficher un nombre de dégâts
	"DashRequest", -- C -> S : le joueur esquive (le serveur valide et rend invincible)
	"PlayerDataChanged", -- S -> C : copie des données du joueur (niveau, XP, or, points, stats), envoyée à chaque changement
	"AllocateStat", -- C -> S : (statId, nombre) dépenser des points de stats
	"ResetStats", -- C -> S : remettre les stats à zéro (rend tous les points)
	"ReturnToNexus", -- C -> S : quitter la mission en cours et rentrer au Nexus
	"DropReady", -- C -> S : la scène de largage est prête chez ce joueur
	"DropStart", -- S -> C : (heure serveur, { { player, ground } }) le groupe saute, dans cet ordre
	"DropDone", -- C -> S : atterri, ou scène passée : le personnage peut bouger
	"ChallengeRequest", -- C -> S : (id) lancer un défi du centre d'entraînement ; sans id : abandonner
	"ChallengeState", -- S -> C : état du défi du joueur (détail dans ChallengeService)
}

local FOLDER_NAME = "Remotes"

local Remotes = {}

-- Appelé une seule fois par le serveur, au démarrage.
function Remotes.init()
	assert(RunService:IsServer(), "Remotes.init doit être appelé par le serveur")
	assert(not ReplicatedStorage:FindFirstChild(FOLDER_NAME), "Remotes.init appelé deux fois")

	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in EVENT_NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	-- On range le dossier à la fin : le client voit tous les Remotes d'un coup.
	folder.Parent = ReplicatedStorage
end

-- Serveur et client : récupère un RemoteEvent par son nom.
-- Côté client, attend qu'il soit arrivé du serveur.
function Remotes.get(name: string): RemoteEvent
	assert(table.find(EVENT_NAMES, name), "Remote inconnu : " .. name)
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
