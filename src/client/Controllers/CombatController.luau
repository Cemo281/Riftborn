--!strict
--[[
	CombatController

	Envoie la demande d'attaque au clic et joue l'animation de l'arme. Ne calcule aucun dégât.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local player = Players.LocalPlayer

local CombatController = {}

local attackRequest: RemoteEvent
local lastAttack = 0

-- Animation et son du coup. Le script « Animate » du personnage (fourni par Roblox)
-- joue le coup d'épée quand il voit une valeur « toolanim » dans l'outil.
local function playSwing(tool: Tool)
	local anim = Instance.new("StringValue")
	anim.Name = "toolanim"
	anim.Value = "Slash"
	anim.Parent = tool

	local handle = tool:FindFirstChild("Handle")
	local sound = handle and handle:FindFirstChild("SwordSlash")
	if sound and sound:IsA("Sound") then
		sound:Play()
	end
end

-- Armes déjà branchées. On retire l'arme de la table quand elle est détruite.
-- (Pas de table « faible » ici : avec des Instances, Luau peut la vider trop tôt.)
local hookedTools: { [Instance]: boolean } = {}

local function hookTool(child: Instance)
	if not child:IsA("Tool") or child:GetAttribute("WeaponId") == nil then
		return
	end
	if hookedTools[child] then
		return -- déjà branchée (l'arme a été rangée puis ressortie)
	end
	hookedTools[child] = true
	child.Destroying:Connect(function()
		hookedTools[child] = nil
	end)

	-- Activated : le joueur clique (ou touche l'écran) avec l'arme en main.
	local tool = child :: Tool
	tool.Activated:Connect(function()
		local weapon = Weapons[tool:GetAttribute("WeaponId") :: string]
		if not weapon then
			return
		end
		-- Le client attend aussi le cooldown : pas d'animation pour un coup que le serveur refuserait.
		local now = os.clock()
		if now - lastAttack < weapon.cooldown then
			return
		end
		lastAttack = now

		playSwing(tool)
		attackRequest:FireServer()
	end)
end

local function onCharacterAdded(character: Model)
	-- Une arme en main est rangée dans le personnage.
	character.ChildAdded:Connect(hookTool)
	for _, child in character:GetChildren() do
		hookTool(child)
	end
end

function CombatController.init()
	attackRequest = Remotes.get("AttackRequest")

	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		onCharacterAdded(player.Character)
	end
end

return CombatController
