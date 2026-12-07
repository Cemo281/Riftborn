--!strict
--[[
	CombatService

	Valide les attaques des joueurs (cooldown, portée) et applique tous les dégâts du jeu, joueurs comme ennemis.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)
local Rarities = require(ReplicatedStorage.Shared.Data.Rarities)
local RateLimit = require(ServerScriptService.Util.RateLimit)

-- Largeur et hauteur de la zone de frappe (sa profondeur = la portée de l'arme).
local HITBOX_WIDTH = 5
local HITBOX_HEIGHT = 6

-- Le client attend déjà le cooldown ; la marge absorbe les petits écarts du réseau.
local COOLDOWN_TOLERANCE = 0.9

local attackLimiter = RateLimit.new()
local damageDealt: RemoteEvent

-- Arme donnée à chaque apparition (en M4 : l'arme équipée dans la sauvegarde).
local STARTING_WEAPON = "Epee"

local CombatService = {}

-- Copie le modèle de l'arme dans le sac du joueur et renvoie le Tool.
local function giveWeapon(player: Player, weaponId: string): Tool
	local config = Weapons[weaponId]
	local template = ServerStorage.WeaponModels:FindFirstChild(weaponId)
	assert(config, "Arme inconnue dans Weapons : " .. weaponId)
	assert(template and template:IsA("Tool"), "Modèle manquant dans WeaponModels : " .. weaponId)

	local tool = template:Clone()
	tool.Name = config.displayName -- nom affiché dans la barre d'objets
	tool:SetAttribute("WeaponId", weaponId) -- clé de config, lue par le client et le serveur
	tool.Parent = player:WaitForChild("Backpack")
	return tool
end

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local tool = giveWeapon(player, STARTING_WEAPON)
	humanoid:EquipTool(tool) -- l'arme est directement en main
end

-- Renvoie les Humanoids touchés par une frappe de `range` studs devant le personnage.
local function findTargets(character: Model, root: BasePart, range: number): { Humanoid }
	-- Boîte placée devant le joueur : son centre est à range/2 devant lui.
	local boxCFrame = root.CFrame * CFrame.new(0, 0, -range / 2)
	local boxSize = Vector3.new(HITBOX_WIDTH, HITBOX_HEIGHT, range)

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character } -- on ne se frappe pas soi-même

	local targets: { Humanoid } = {}
	for _, part in workspace:GetPartBoundsInBox(boxCFrame, boxSize, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if
			humanoid
			and humanoid.Health > 0
			and not table.find(targets, humanoid) -- un ennemi a plusieurs parties : une seule fois
			and not Players:GetPlayerFromCharacter(model) -- pas de PvP dans le MVP
		then
			table.insert(targets, humanoid)
		end
	end
	return targets
end

-- Le client dit seulement « j'attaque » : tout le reste est vérifié et calculé ici.
local function onAttackRequest(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and humanoid and root and root:IsA("BasePart")) or humanoid.Health <= 0 then
		return -- pas de personnage, ou joueur mort
	end

	-- L'arme réellement en main côté serveur (on ne croit pas le client).
	local tool = character:FindFirstChildOfClass("Tool")
	local weaponId = tool and tool:GetAttribute("WeaponId")
	local weapon = if typeof(weaponId) == "string" then Weapons[weaponId] else nil
	if not weapon then
		return -- aucune arme en main
	end

	if not attackLimiter:tryUse(player, weapon.cooldown * COOLDOWN_TOLERANCE) then
		return -- trop tôt : cooldown pas fini
	end

	local damage = weapon.baseDamage * Rarities[weapon.rarity].damageMultiplier
	for _, target in findTargets(character, root, weapon.range) do
		CombatService.damageHumanoid(target, damage)
		-- Le joueur qui frappe voit le nombre de dégâts au-dessus de la cible.
		local position = (target.Parent :: Model):GetPivot().Position + Vector3.new(0, 2, 0)
		damageDealt:FireClient(player, position, damage)
	end
end

-- Seul point d'entrée des dégâts du jeu (joueurs et ennemis).
function CombatService.damageHumanoid(humanoid: Humanoid, amount: number)
	if humanoid.Health <= 0 then
		return
	end
	-- Esquive en cours (attribut posé par MovementService) : aucun dégât.
	local character = humanoid.Parent
	if character and character:GetAttribute("Invincible") == true then
		return
	end
	humanoid:TakeDamage(amount)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

function CombatService.init()
	damageDealt = Remotes.get("DamageDealt")
	Remotes.get("AttackRequest").OnServerEvent:Connect(onAttackRequest)

	Players.PlayerAdded:Connect(onPlayerAdded)
	-- Les joueurs déjà là avant le démarrage du service (fréquent en Studio).
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return CombatService
