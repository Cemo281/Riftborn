--!strict
--[[
	CharacterService

	Fait apparaître les joueurs en R6 (6 blocs), avec l'apparence de leur propre avatar.
	Le réglage R6 de la place étant introuvable dans Studio, on construit nous-mêmes le
	personnage : un modèle R6 tiré de l'avatar du joueur est posé un instant comme
	« StarterCharacter », puis LoadCharacter l'utilise. Roblox ajoute alors lui-même les
	scripts de base (Animate R6, Health) et le place au point d'apparition, comme d'habitude.

	Essai R15 (2026-12-19) : RIG_TYPE = R15. Roblox respecte alors les proportions de
	l'avatar de chaque joueur (largeur, taille) ; les animations sont converties du R6
	(tools/r6_vers_r15.py : bras d'un bloc, genoux qui plient un peu). L'affinage ci-dessous
	ne s'applique qu'en R6.

	Corps affiné : le R6 de base est large. Torse, bras et jambes sont amincis pour tout le
	monde (même hauteur), d'après les proportions de l'avatar du développeur (largeur 86 %,
	profondeur 93 %). Les articulations, les attachments et les accessoires suivent ; la
	HumanoidRootPart garde sa taille (collisions et coups inchangés).
]]

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

-- Corps en blocs pour tout le monde : on ignore les parties de corps et la tête de l'avatar
-- (formes arrondies), on garde vêtements, couleurs, accessoires et visage.
local BLOCKY_BODY = true
local BODY_PART_FIELDS = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
-- Packs d'animations de l'avatar (R15) : ignorés, tout le monde a le style Riftborn
-- (nos animations, plus celles de base de Roblox pour le saut, la chute, l'escalade).
local ANIMATION_FIELDS = {
	"IdleAnimation", "WalkAnimation", "RunAnimation", "JumpAnimation",
	"FallAnimation", "ClimbAnimation", "SwimAnimation",
}

-- Type de corps des joueurs. R15 : proportions de l'avatar respectées ; R6 : corps affiné ci-dessous.
local RIG_TYPE = Enum.HumanoidRigType.R15

-- Corps affiné (1 = R6 de base). La hauteur ne change pas : les animations restent justes.
local BODY_WIDTH = 0.86 -- de gauche à droite
local BODY_DEPTH = 0.93 -- d'avant en arrière
local SLIM_PARTS = { "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

local CharacterService = {}

-- Apparence de chaque joueur, chargée une seule fois (appel réseau).
local descriptions: { [Player]: HumanoidDescription } = {}
-- Un seul « StarterCharacter » à la fois : deux apparitions simultanées passent l'une après l'autre.
local busy = false
-- Joueurs dont l'apparition est en cours : une 2e demande (mort juste avant la vague suivante) est ignorée.
local loading: { [Player]: boolean } = {}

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
	local animationFields = description :: any
	for _, field in ANIMATION_FIELDS do
		animationFields[field] = 0
	end
	-- Appel réseau raté : pas gardé, on réessaie à la prochaine apparition. Joueur parti : rien à garder.
	if (ok or player.UserId <= 0) and player.Parent == Players then
		descriptions[player] = description
	end
	return description
end

-- Amincit un rig R6 (pas encore dans le Workspace) : tailles, attachments, puis toutes les
-- soudures (Motor6D des membres, soudures des accessoires) pour que tout reste collé.
local function slimRig(rig: Model)
	local slimmed: { [BasePart]: boolean } = {}
	local function scalePosition(p: Vector3): Vector3
		return Vector3.new(p.X * BODY_WIDTH, p.Y, p.Z * BODY_DEPTH)
	end
	for _, name in SLIM_PARTS do
		local part = rig:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Size = scalePosition(part.Size)
			slimmed[part] = true
			for _, child in part:GetChildren() do
				if child:IsA("Attachment") then
					child.Position = scalePosition(child.Position)
				end
			end
		end
	end
	-- Une soudure garde son décalage dans le repère de chaque pièce : on ne change que la
	-- position du côté d'une pièce amincie.
	local function scaleJoint(cframe: CFrame, part: BasePart?): CFrame
		if part and slimmed[part] then
			return CFrame.new(scalePosition(cframe.Position)) * cframe.Rotation
		end
		return cframe
	end
	for _, joint in rig:GetDescendants() do
		if joint:IsA("JointInstance") then
			joint.C0 = scaleJoint(joint.C0, joint.Part0)
			joint.C1 = scaleJoint(joint.C1, joint.Part1)
		end
	end
end

-- Fait apparaître le joueur (R6 ou R15, voir RIG_TYPE). Bloque jusqu'à ce que le personnage existe.
function CharacterService.load(player: Player)
	if loading[player] then
		while loading[player] do
			task.wait()
		end
		return
	end
	loading[player] = true
	local description = getDescription(player)

	while busy do
		task.wait()
	end
	busy = true

	local ok, err = pcall(function()
		local rig = Players:CreateHumanoidModelFromDescription(description, RIG_TYPE)
		if RIG_TYPE == Enum.HumanoidRigType.R6 then
			slimRig(rig)
		end
		rig.Name = "StarterCharacter"
		rig.Parent = StarterPlayer
		local loaded, loadError = pcall(player.LoadCharacter, player)
		rig:Destroy()
		if not loaded then
			error(loadError, 0)
		end
	end)

	busy = false
	loading[player] = nil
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
