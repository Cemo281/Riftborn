--!strict
--[[
	CombatController

	Envoie la demande d'attaque au clic, joue l'animation du coup du combo (SwordAnimations)
	et pousse le personnage vers l'avant. Sans outil en main, les coups de poing (FistCombat) prennent le relais.
	Ne calcule aucun dégât : le serveur suit lui-même le combo.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Fists = require(ReplicatedStorage.Shared.Data.Fists)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)
local FistCombat = require(script.Parent.FistCombat)
local SwordAnimations = require(script.Parent.SwordAnimations)

local player = Players.LocalPlayer

local CombatController = {}

-- Un coup du combo vu par le client : son, tour sur soi-même, et l'animation de Roblox
-- (script « Animate ») gardée tant que le coup n'a pas sa propre animation publiée.
type SwingStyle = { toolanim: string, sound: string, spin: boolean }

-- Les 4 coups du combo (l'animation fait elle-même tourner le corps).
local SWING_STYLES: { SwingStyle } = {
	{ toolanim = "Slash", sound = "SwordSlash", spin = false },
	{ toolanim = "Slash", sound = "SwordSlash", spin = false },
	{ toolanim = "Slash", sound = "SwordSlash", spin = false },
	{ toolanim = "Lunge", sound = "SwordLunge", spin = false },
}

-- Élan vers l'avant à chaque coup (studs), plus grand au coup final.
local LUNGE_DISTANCE = 2.2
local FINISHER_LUNGE_DISTANCE = 3.5
-- Mains nues : l'animation fait déjà un pas, on pousse à peine.
local PUNCH_LUNGE_DISTANCE = 0.5
local PUNCH_FINISHER_LUNGE_DISTANCE = 0.8
local LUNGE_DURATION = 0.12 -- secondes
local SPIN_DURATION = 0.25 -- secondes pour le tour complet du coup final
-- Rayon du corps pour les murs : l'élan s'arrête avant de toucher un obstacle.
local BODY_RADIUS = 1.2

local attackRequest: RemoteEvent
local lastAttack = 0
local comboWeapon: Types.WeaponConfig? = nil -- arme du combo en cours
local comboIndex = 0 -- dernier coup joué (le serveur garde son propre compte)

-- Animation et son du coup. Sans animation à nous, le script « Animate » du personnage
-- (fourni par Roblox) joue la sienne quand il voit une valeur « toolanim » dans l'outil.
local function playSwing(tool: Tool, style: SwingStyle, index: number)
	local character = player.Character
	if not (character and SwordAnimations.play(character, index)) then
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = style.toolanim
		anim.Parent = tool
	end

	local handle = tool:FindFirstChild("Handle")
	local sound = handle and handle:FindFirstChild(style.sound)
	if sound and sound:IsA("Sound") then
		sound:Play()
	end
end

-- Pousse le personnage vers l'avant (et le fait tourner au coup final).
-- Le client possède la physique de son personnage : le mouvement est répliqué aux autres.
local function lunge(distance: number, spin: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and humanoid and root and root:IsA("BasePart")) then
		return
	end

	local look = root.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 0.01 then
		return
	end
	forward = forward.Unit
	local startYaw = CFrame.lookAt(Vector3.zero, forward)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	local duration = if spin then math.max(LUNGE_DURATION, SPIN_DURATION) else LUNGE_DURATION
	local moved = 0
	local blocked = false
	local elapsed = 0
	if spin then
		humanoid.AutoRotate = false -- sinon l'Humanoid remet le personnage face à la marche
	end

	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt)
		elapsed = math.min(elapsed + dt, duration)
		if not root.Parent or humanoid.Health <= 0 then
			connection:Disconnect()
			humanoid.AutoRotate = true
			return
		end

		-- Avance : on vérifie d'abord qu'aucun mur n'est devant (on ne traverse rien).
		local position = root.Position
		if not blocked and moved < distance then
			local step = math.min(distance * math.min(elapsed / LUNGE_DURATION, 1) - moved, distance - moved)
			if step > 0 then
				local hit = workspace:Spherecast(position, BODY_RADIUS, forward * (step + 0.1), params)
				if hit then
					blocked = true
					step = math.max(hit.Distance - 0.1, 0)
				end
				position += forward * step
				moved += step
			end
		end

		-- Orientation : face à l'avant, ou un tour complet pendant le coup final.
		local rotation = startYaw
		if spin and elapsed < duration then
			rotation = startYaw * CFrame.Angles(0, -2 * math.pi * (elapsed / duration), 0)
		end
		if spin or moved > 0 then
			root.CFrame = CFrame.new(position) * rotation
		end

		if elapsed >= duration then
			connection:Disconnect()
			humanoid.AutoRotate = true
		end
	end)
end

-- Demande un coup au serveur si le cooldown est passé. Renvoie le numéro du coup, ou nil si c'est trop tôt.
local function tryAttack(weapon: Types.WeaponConfig): number?
	-- Le client attend aussi le cooldown : pas d'animation pour un coup que le serveur refuserait.
	local now = os.clock()
	if now - lastAttack < weapon.cooldown then
		return nil
	end
	-- Même règle que le serveur : arme changée, pause trop longue ou combo fini, on repart au coup 1.
	if weapon ~= comboWeapon or now - lastAttack > weapon.cooldown + weapon.comboWindow or comboIndex >= #weapon.combo then
		comboIndex = 1
	else
		comboIndex += 1
	end
	comboWeapon = weapon
	lastAttack = now
	attackRequest:FireServer()
	return comboIndex
end

local function punch()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not (character and humanoid) or humanoid.Health <= 0 or character:FindFirstChildOfClass("Tool") then
		return -- avec un outil en main, c'est lui qui répond au clic
	end
	if playerGui and playerGui:FindFirstChild("EcranTitre") then
		return
	end
	local weapon = Weapons[Fists.WEAPON_ID]
	local index = tryAttack(weapon)
	if index then
		FistCombat.play(character, index)
		lunge(if index == #weapon.combo then PUNCH_FINISHER_LUNGE_DISTANCE else PUNCH_LUNGE_DISTANCE, false)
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
		local index = tryAttack(weapon)
		if not index then
			return
		end
		local swingIndex = (index - 1) % #SWING_STYLES + 1
		local style = SWING_STYLES[swingIndex]
		local isFinisher = index == #weapon.combo
		playSwing(tool, style, swingIndex)
		lunge(if isFinisher then FINISHER_LUNGE_DISTANCE else LUNGE_DISTANCE, style.spin)
	end)
end

local function isWeapon(child: Instance): boolean
	return child:IsA("Tool") and child:GetAttribute("WeaponId") ~= nil
end

-- Garde : tant qu'une arme est en main (rangée dans le personnage).
local function updateStance(character: Model)
	local armed = false
	for _, child in character:GetChildren() do
		armed = armed or isWeapon(child)
	end
	SwordAnimations.setStance(character, armed)
end

local function onCharacterAdded(character: Model)
	-- Une arme en main est rangée dans le personnage.
	character.ChildAdded:Connect(function(child)
		hookTool(child)
		if isWeapon(child) then
			FistCombat.stop(character)
			updateStance(character)
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if isWeapon(child) then
			updateStance(character)
		end
	end)
	for _, child in character:GetChildren() do
		hookTool(child)
	end
	-- L'arme est souvent déjà en main à l'apparition, avant que l'Animator existe côté client :
	-- on l'attend avant de mettre la garde.
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:WaitForChild("Animator", 10) then
			updateStance(character)
			FistCombat.prepare(character)
			-- Juste après l'apparition, la garde ne démarre pas toujours (vu en test) :
			-- on revérifie un peu plus tard (sans effet si elle tourne déjà).
			task.wait(1)
			if character.Parent then
				updateStance(character)
			end
		end
	end)
end

function CombatController.init()
	attackRequest = Remotes.get("AttackRequest")
	SwordAnimations.init()
	FistCombat.init()

	-- Coup de poing : mêmes commandes que pour une arme (clic, gâchette droite, toucher l'écran).
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2) then
			punch()
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(_, processed)
		if not processed then
			punch()
		end
	end)

	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		onCharacterAdded(player.Character)
	end
end

return CombatController
