--!strict
--[[
	CombatService

	Valide les attaques des joueurs (cooldown, portée, combo), applique le recul des ennemis
	et tous les dégâts du jeu, joueurs comme ennemis.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local Fists = require(ReplicatedStorage.Shared.Data.Fists)
local Rarities = require(ReplicatedStorage.Shared.Data.Rarities)
local RateLimit = require(ServerScriptService.Util.RateLimit)

-- Largeur et hauteur de la zone de frappe (sa profondeur = la portée de l'arme).
-- Assez large pour toucher sans être collé ; elle commence au centre du joueur : rien derrière lui.
local HITBOX_WIDTH = 7
local HITBOX_HEIGHT = 7

-- Durée de la poussée du recul : distance parcourue = vitesse du coup × durée.
local KNOCKBACK_DURATION = 0.15

-- Le client attend déjà le cooldown ; la marge absorbe les petits écarts du réseau.
local COOLDOWN_TOLERANCE = 0.9

local attackLimiter = RateLimit.new()
local damageDealt: RemoteEvent

-- Combo suivi par le serveur (on ne croit pas le numéro du coup que verrait le client).
type ComboState = { weaponId: string, index: number, lastHit: number }
local combos: { [Player]: ComboState } = {}

-- Arme donnée à chaque apparition (en M4 : l'arme équipée dans la sauvegarde).
local STARTING_WEAPON = "Epee"
-- Armes en plus dans le sac, seulement dans Studio : pour les essayer avant de pouvoir les obtenir en jeu.
local STUDIO_WEAPONS = { "Katana" }

local CombatService = {}

-- (player, humanoid, damage) : un coup de joueur a porté (défis du centre d'entraînement).
local hitEvent = Instance.new("BindableEvent")
CombatService.Hit = hitEvent.Event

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
	if RunService:IsStudio() then
		for _, weaponId in STUDIO_WEAPONS do
			giveWeapon(player, weaponId)
		end
	end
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

-- Renvoie le numéro du coup (1, 2, 3…) de cette attaque et avance le combo du joueur.
local function nextComboHit(player: Player, weaponId: string, comboLength: number, cooldown: number, comboWindow: number): number
	local now = os.clock()
	local state = combos[player]
	if not state or state.weaponId ~= weaponId or now - state.lastHit > cooldown + comboWindow or state.index >= comboLength then
		-- arme changée, pause trop longue ou combo terminé : on repart du coup 1
		state = { weaponId = weaponId, index = 1, lastHit = now }
	else
		state = { weaponId = weaponId, index = state.index + 1, lastHit = now }
	end
	combos[player] = state
	return state.index
end

-- Pousse l'ennemi dans la direction du coup. Sa résistance vient de sa config (boss : peu ou pas de recul).
local function applyKnockback(target: Humanoid, from: Vector3, speed: number)
	local model = target.Parent :: Model
	local root = model.PrimaryPart
	if not root or speed <= 0 then
		return
	end

	local enemyId = model:GetAttribute("EnemyId")
	local config = if typeof(enemyId) == "string" then Enemies[enemyId] else nil
	local resistance = math.clamp(config and config.knockbackResistance or 0, 0, 1)
	speed *= 1 - resistance
	if speed <= 0 then
		return
	end

	-- Direction horizontale du joueur vers l'ennemi.
	local offset = root.Position - from
	local direction = Vector3.new(offset.X, 0, offset.Z)
	if direction.Magnitude < 0.01 then
		return
	end
	direction = direction.Unit

	-- Un seul recul à la fois : un nouveau coup remplace le précédent.
	local previous = root:FindFirstChild("Knockback")
	if previous then
		previous:Destroy()
	end

	-- LinearVelocity : plus fort que la marche de l'Humanoid pendant la poussée, sans toucher à la gravité.
	local attachment = root:FindFirstChild("RootAttachment") or root:FindFirstChildOfClass("Attachment")
	if not attachment then
		return
	end
	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "Knockback"
	velocity.Attachment0 = attachment :: Attachment
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	velocity.PrimaryTangentAxis = Vector3.xAxis
	velocity.SecondaryTangentAxis = Vector3.zAxis
	velocity.PlaneVelocity = Vector2.new(direction.X, direction.Z) * speed
	velocity.MaxForce = 1e5
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.Parent = root
	task.delay(KNOCKBACK_DURATION, function()
		velocity:Destroy()
	end)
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
	-- Sans aucun outil en main, il se bat à mains nues.
	local weaponId = if tool then tool:GetAttribute("WeaponId") else Fists.WEAPON_ID
	local weapon = if typeof(weaponId) == "string" then Weapons[weaponId] else nil
	if not weapon then
		return -- un outil qui n'est pas une arme
	end

	if not attackLimiter:tryUse(player, weapon.cooldown * COOLDOWN_TOLERANCE) then
		return -- trop tôt : cooldown pas fini
	end

	local comboIndex = nextComboHit(player, weaponId :: string, #weapon.combo, weapon.cooldown, weapon.comboWindow)
	local hit = weapon.combo[comboIndex]
	local damage = weapon.baseDamage * Rarities[weapon.rarity].damageMultiplier * hit.damage
	-- Bonus de Force (attribut posé par ProgressionService ; 1 si absent).
	local strength = player:GetAttribute("DamageMultiplier")
	if typeof(strength) == "number" and strength > 0 then
		damage *= strength
	end

	-- Les dégâts tombent quand la lame arrive, pas au clic. Mort ou arme rangée entre-temps : rien.
	if hit.delay then
		task.wait(hit.delay)
		if humanoid.Health <= 0 or not root.Parent or character:FindFirstChildOfClass("Tool") ~= tool then
			return
		end
	end
	for _, target in findTargets(character, root, weapon.range) do
		CombatService.damageHumanoid(target, damage)
		applyKnockback(target, root.Position, hit.knockback)
		-- Le joueur qui frappe voit le nombre de dégâts au-dessus de la cible.
		-- 3e argument (facultatif, ajouté à la fin) : le numéro du coup dans le combo.
		local position = (target.Parent :: Model):GetPivot().Position + Vector3.new(0, 2, 0)
		damageDealt:FireClient(player, position, damage, comboIndex)
		hitEvent:Fire(player, target, damage)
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
	Players.PlayerRemoving:Connect(function(player)
		combos[player] = nil
	end)
	-- Les joueurs déjà là avant le démarrage du service (fréquent en Studio).
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return CombatService
