--!strict
--[[
	CharacterService

	Fait apparaître les joueurs en R6 (6 blocs), avec l'apparence de leur propre avatar.
	Le réglage R6 de la place étant introuvable dans Studio, on construit nous-mêmes le
	personnage : un modèle R6 tiré de l'avatar du joueur est posé un instant comme
	« StarterCharacter », puis LoadCharacter l'utilise. Roblox ajoute alors lui-même les
	scripts de base (Animate R6, Health) et le place au point d'apparition, comme d'habitude.
]]

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

-- Corps en blocs pour tout le monde : on ignore les parties de corps et la tête de l'avatar
-- (formes arrondies), on garde vêtements, couleurs, accessoires et visage.
local BLOCKY_BODY = true
local BODY_PART_FIELDS = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

local CharacterService = {}

-- Apparence de chaque joueur, chargée une seule fois (appel réseau).
local descriptions: { [Player]: HumanoidDescription } = {}
-- Un seul « StarterCharacter » à la fois : deux apparitions simultanées passent l'une après l'autre.
local busy = false

local function getDescription(player: Player): HumanoidDescription
	local cached = descriptions[player]
	if cached then
		return cached
	end
	local description: HumanoidDescription
	-- En test local à plusieurs joueurs, les ID sont négatifs : apparence par défaut.
	local ok, result = pcall(function()
		return Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
	end)
	if player.UserId > 0 and ok then
		description = result
	else
		description = Instance.new("HumanoidDescription")
	end
	if BLOCKY_BODY then
		local fields = description :: any
		for _, field in BODY_PART_FIELDS do
			fields[field] = 0
		end
	end
	descriptions[player] = description
	return description
end

-- Fait apparaître le joueur en R6. Bloque jusqu'à ce que le personnage existe.
function CharacterService.load(player: Player)
	local description = getDescription(player)

	while busy do
		task.wait()
	end
	busy = true

	local ok, err = pcall(function()
		local rig = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R6)
		rig.Name = "StarterCharacter"
		rig.Parent = StarterPlayer
		local loaded, loadError = pcall(player.LoadCharacter, player)
		rig:Destroy()
		if not loaded then
			error(loadError, 0)
		end
	end)

	busy = false
	if not ok then
		warn(("[Personnage] apparition de %s impossible : %s"):format(player.Name, tostring(err)))
	end
end

function CharacterService.init()
	Players.PlayerRemoving:Connect(function(player)
		descriptions[player] = nil
	end)
end

return CharacterService
