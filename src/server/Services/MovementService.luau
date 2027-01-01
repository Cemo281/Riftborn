--!strict
--[[
	MovementService

	Valide les esquives (dash) : cooldown par joueur, puis invincibilité courte.
	Pendant l'invincibilité, le personnage porte l'attribut `Invincible = true`,
	et CombatService.damageHumanoid ignore les dégâts.
	L'élan lui-même est appliqué par le client (il possède la physique de son personnage).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RateLimit = require(ServerScriptService.Util.RateLimit)

-- Réglages
local DASH_COOLDOWN = 1 -- secondes entre deux esquives (donné au client par l'attribut DashCooldown)
local DASH_TOLERANCE = 0.1 -- marge pour le décalage réseau entre deux demandes
local INVINCIBLE_DURATION = 0.3 -- secondes d'invincibilité par esquive

local MovementService = {}

local dashLimiter = RateLimit.new()

-- Numéro de la dernière esquive par personnage : une ancienne fin d'invincibilité
-- ne doit pas couper une esquive plus récente.
local dashToken: { [Model]: number } = {}

-- Heure (os.clock) de la dernière esquive acceptée de chaque joueur.
local lastDash: { [Player]: number } = {}

local function onDashRequest(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	if not dashLimiter:tryUse(player, DASH_COOLDOWN - DASH_TOLERANCE) then
		return
	end

	if dashToken[character] == nil then
		-- On oublie le personnage quand il quitte le jeu (mort, réapparition, départ).
		character.AncestryChanged:Connect(function()
			if not character.Parent then
				dashToken[character] = nil
			end
		end)
	end
	local token = (dashToken[character] or 0) + 1
	dashToken[character] = token
	lastDash[player] = os.clock()

	character:SetAttribute("Invincible", true)
	task.delay(INVINCIBLE_DURATION, function()
		if dashToken[character] == token then
			character:SetAttribute("Invincible", nil)
		end
	end)
end

-- Le joueur esquive-t-il, ou a-t-il fini depuis moins de `grace` secondes ?
function MovementService.isDashing(player: Player, grace: number): boolean
	return os.clock() - (lastDash[player] or -math.huge) <= INVINCIBLE_DURATION + grace
end

-- Le joueur a-t-il lancé une esquive depuis l'heure `since` (os.clock) ?
function MovementService.hasDashedSince(player: Player, since: number): boolean
	return (lastDash[player] or -math.huge) >= since
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("DashCooldown", DASH_COOLDOWN)
end

function MovementService.init()
	Remotes.get("DashRequest").OnServerEvent:Connect(onDashRequest)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		lastDash[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return MovementService
