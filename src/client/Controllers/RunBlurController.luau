--!strict
--[[
	RunBlurController

	Flou de mouvement des bras et des jambes pendant la course, pour donner une impression de vitesse.
	Derrière chaque membre, quelques copies de plus en plus transparentes reprennent les poses
	des instants précédents. Elles sont placées par rapport au buste ACTUEL : seul le balancier
	des membres laisse un flou, pas le déplacement du personnage.
	Chaque client le fait pour tous les personnages proches (les autres joueurs le voient donc aussi).
	Purement visuel : les copies n'ont aucune collision et ne sont touchées par aucun rayon.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Movement = require(ReplicatedStorage.Shared.Data.Movement)

-- Réglages
local LIMBS_R6 = { "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
local LIMBS_R15 = {
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
}
local GHOST_DELAYS = { 0.025, 0.05, 0.075 } -- secondes de retard de chaque copie
local GHOST_TRANSPARENCY = { 0.55, 0.72, 0.86 } -- à pleine course
local GHOST_SCALE = 0.96 -- un peu plus petites que le membre : pas de scintillement quand elles se superposent
local GHOST_TINT = Color3.fromRGB(235, 235, 255) -- mélangée à la couleur du membre : un peu plus clair
local TINT_AMOUNT = 0.35
local MIN_ANGLE = math.rad(4) -- copie cachée si le membre n'a presque pas bougé
local RUN_THRESHOLD = Movement.runSpeed - 3 -- studs/s au sol à partir desquels le flou apparaît
local FADE_SPEED = 6 -- apparition / disparition du flou (par seconde)
local MAX_DISTANCE = 120 -- studs de la caméra au-delà desquels on ne calcule rien
local HISTORY_TIME = 0.12 -- secondes de poses gardées

type Sample = { time: number, offset: CFrame }
type LimbBlur = {
	part: BasePart,
	history: { Sample },
	ghosts: { BasePart },
}
type CharacterBlur = {
	character: Model,
	torso: BasePart,
	root: BasePart,
	limbs: { LimbBlur },
	strength: number, -- 0 = pas de flou, 1 = pleine course
}

local RunBlurController = {}

local folder: Folder
local blurs: { [Model]: CharacterBlur } = {}

local function makeGhost(limb: BasePart): BasePart
	local ghost = Instance.new("Part")
	ghost.Name = limb.Name .. "Blur"
	ghost.Size = limb.Size * GHOST_SCALE
	ghost.Color = limb.Color:Lerp(GHOST_TINT, TINT_AMOUNT)
	ghost.Material = Enum.Material.SmoothPlastic
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanTouch = false
	ghost.CanQuery = false
	ghost.CastShadow = false
	ghost.Transparency = 1
	ghost.Parent = folder
	return ghost
end

local function removeBlur(character: Model)
	local blur = blurs[character]
	if not blur then
		return
	end
	blurs[character] = nil
	for _, limb in blur.limbs do
		for _, ghost in limb.ghosts do
			ghost:Destroy()
		end
	end
end

local function addBlur(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (root and root:IsA("BasePart") and humanoid and humanoid:IsA("Humanoid")) or blurs[character] then
		return -- pas un personnage, ou déjà suivi
	end
	-- R6 : membres d'un bloc autour du Torso ; R15 : chaque pièce des membres autour de l'UpperTorso.
	local isR15 = humanoid.RigType == Enum.HumanoidRigType.R15
	local torso = character:WaitForChild(if isR15 then "UpperTorso" else "Torso", 10)
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local limbs: { LimbBlur } = {}
	for _, name in if isR15 then LIMBS_R15 else LIMBS_R6 do
		local part = character:WaitForChild(name, 10)
		if part and part:IsA("BasePart") then
			local ghosts = {}
			for _ in GHOST_DELAYS do
				table.insert(ghosts, makeGhost(part))
			end
			table.insert(limbs, { part = part, history = {}, ghosts = ghosts })
		end
	end
	if not character.Parent or blurs[character] then
		-- détruit (ou déjà suivi) pendant l'attente
		for _, limb in limbs do
			for _, ghost in limb.ghosts do
				ghost:Destroy()
			end
		end
		return
	end
	blurs[character] = { character = character, torso = torso, root = root, limbs = limbs, strength = 0 }
	character.Destroying:Connect(function()
		removeBlur(character)
	end)
	character.AncestryChanged:Connect(function()
		if not character.Parent then
			removeBlur(character)
		end
	end)
end

-- Pose du membre (par rapport au buste) il y a `delay` secondes, ou nil si l'historique est trop court.
local function offsetAt(history: { Sample }, time: number): CFrame?
	for i = #history, 2, -1 do
		local a, b = history[i - 1], history[i]
		if a.time <= time then
			local span = b.time - a.time
			local alpha = if span > 0 then math.clamp((time - a.time) / span, 0, 1) else 1
			return a.offset:Lerp(b.offset, alpha)
		end
	end
	return nil
end

local function isRunning(blur: CharacterBlur): boolean
	local humanoid = blur.character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or humanoid.FloorMaterial == Enum.Material.Air then
		return false
	end
	local velocity = blur.root.AssemblyLinearVelocity
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude >= RUN_THRESHOLD
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

local function update(dt: number)
	local now = os.clock()
	local camera = workspace.CurrentCamera
	local cameraPosition = if camera then camera.CFrame.Position else Vector3.zero
	table.clear(parts)
	table.clear(cframes)

	for _, blur in blurs do
		local near = (blur.root.Position - cameraPosition).Magnitude <= MAX_DISTANCE
		local target = if near and isRunning(blur) then 1 else 0
		blur.strength = math.clamp(blur.strength + math.sign(target - blur.strength) * FADE_SPEED * dt, 0, 1)

		local torsoCFrame = blur.torso.CFrame
		for _, limb in blur.limbs do
			local history = limb.history
			if blur.strength <= 0 then
				-- Rien à afficher : on vide l'historique et on cache les copies.
				if #history > 0 then
					table.clear(history)
					for _, ghost in limb.ghosts do
						ghost.Transparency = 1
					end
				end
				continue
			end

			local offset = torsoCFrame:ToObjectSpace(limb.part.CFrame)
			table.insert(history, { time = now, offset = offset })
			while #history > 2 and now - history[1].time > HISTORY_TIME do
				table.remove(history, 1)
			end

			for i, ghost in limb.ghosts do
				local past = offsetAt(history, now - GHOST_DELAYS[i])
				local angle = if past then select(2, (past.Rotation:Inverse() * offset.Rotation):ToAxisAngle()) else 0
				if past and math.abs(angle) >= MIN_ANGLE then
					ghost.Transparency = 1 - (1 - GHOST_TRANSPARENCY[i]) * blur.strength
					table.insert(parts, ghost)
					table.insert(cframes, torsoCFrame * past)
				else
					ghost.Transparency = 1
				end
			end
		end
	end

	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		task.spawn(addBlur, character)
	end)
	if player.Character then
		task.spawn(addBlur, player.Character)
	end
end

function RunBlurController.init()
	folder = Instance.new("Folder")
	folder.Name = "RunBlur"
	-- Rangé sous la caméra : visible seulement par ce client, ignoré par le reste du jeu.
	folder.Parent = workspace.CurrentCamera

	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		if player.Character then
			removeBlur(player.Character)
		end
	end)
	-- Juste avant le rendu : les membres ont la pose qui va être affichée.
	RunService:BindToRenderStep("RunBlur", Enum.RenderPriority.Camera.Value + 2, update)
end

return RunBlurController
