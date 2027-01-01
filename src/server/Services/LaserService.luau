--!strict
--[[
	LaserService

	Lasers de la piste de dash du centre d'entraînement (docs/NEXUS.md § 5.6) : un rideau de rayons
	par repère `Nexus.Jeu.Entrainement.Lasers.Laser1` à `Laser6` (axe X du repère = sens de la piste).
	- Traversé pendant une esquive : rien, le rideau passe au cyan un instant.
	- Touché sans esquive (ou esquive partie trop tôt) : faibles dégâts, jamais mortels, éclair blanc.

	Le serveur suit la position des joueurs image par image : un rideau ne peut pas être sauté entre
	deux mesures, le passage est calculé sur le segment parcouru.

	  LaserService.Crossed : (player, numéro)   -- le joueur est passé de l'autre côté
	  LaserService.Touched : (player, numéro)   -- le joueur a pris le laser
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatService = require(ServerScriptService.Services.CombatService)
local MovementService = require(ServerScriptService.Services.MovementService)

local DAMAGE = 8 -- comme un coup de sparring
local TOUCH_DEPTH = 0.6 -- demi-épaisseur du rideau, mesurée depuis le centre du joueur
local HIT_INTERVAL = 1 -- secondes entre deux touches du même laser
local DASH_GRACE = 0.15 -- la position du joueur arrive un peu après sa demande d'esquive
local MAX_STEP = 30 -- au-delà entre deux images, c'est une téléportation
local FLASH_TIME = 0.35
local BEAMS = 4 -- rayons par rideau

local RED = Color3.fromHex("FF1E14") -- rouge franc : le rouge des alertes (FF3B5C) vire au rose en néon
local CYAN = Color3.fromHex("5CE1FF")
local WHITE = Color3.fromHex("DCEBFF")

type Gate = { index: number, frame: CFrame, half: Vector3, parts: { BasePart }, flash: number }

local LaserService = {}

local crossed = Instance.new("BindableEvent")
local touched = Instance.new("BindableEvent")
LaserService.Crossed = crossed.Event
LaserService.Touched = touched.Event

local gates: { Gate } = {}
local lastPosition: { [Player]: Vector3 } = {}
local lastHit: { [Player]: { [number]: number } } = {}

local function beam(parent: Instance, size: Vector3, cf: CFrame, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = "Rayon"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.Neon
	part.Color = RED
	part.Transparency = transparency
	part.Size = size
	part.CFrame = cf
	part.Parent = parent
	return part
end

local function createGate(marker: BasePart, index: number, folder: Folder)
	local size = marker.Size
	local parts: { BasePart } = {}
	for i = 1, BEAMS do
		local y = -size.Y / 2 + size.Y * (i - 0.5) / BEAMS
		table.insert(parts, beam(folder, Vector3.new(0.16, 0.16, size.Z), marker.CFrame * CFrame.new(0, y, 0), 0))
	end
	-- voile léger : le rideau se voit aussi de face
	table.insert(parts, beam(folder, Vector3.new(0.05, size.Y, size.Z), marker.CFrame, 0.9))
	gates[index] = { index = index, frame = marker.CFrame, half = size / 2, parts = parts, flash = 0 }
end

local function flash(gate: Gate, color: Color3)
	gate.flash += 1
	local token = gate.flash
	for _, part in gate.parts do
		part.Color = color
	end
	task.delay(FLASH_TIME, function()
		if gate.flash == token then
			for _, part in gate.parts do
				part.Color = RED
			end
		end
	end)
end

local function touch(player: Player, humanoid: Humanoid, gate: Gate)
	local hits = lastHit[player]
	if not hits then
		hits = {}
		lastHit[player] = hits
	end
	local now = os.clock()
	if now - (hits[gate.index] or -math.huge) < HIT_INTERVAL then
		return
	end
	hits[gate.index] = now
	local amount = math.min(DAMAGE, humanoid.Health - 1)
	if amount > 0 then
		CombatService.damageHumanoid(humanoid, amount)
	end
	flash(gate, WHITE)
	touched:Fire(player, gate.index)
end

local function check(player: Player, humanoid: Humanoid, from: Vector3, to: Vector3)
	local safe = MovementService.isDashing(player, DASH_GRACE)
	for _, gate in gates do
		local a, b = gate.frame:PointToObjectSpace(from), gate.frame:PointToObjectSpace(to)
		local through = (a.X < 0) ~= (b.X < 0)
		if not through and math.abs(b.X) > TOUCH_DEPTH then
			continue
		end
		local point = if through then a:Lerp(b, a.X / (a.X - b.X)) else b
		if math.abs(point.Y) > gate.half.Y + 1 or math.abs(point.Z) > gate.half.Z then
			continue -- à côté de la piste, ou par-dessus l'arche
		end
		if not safe then
			touch(player, humanoid, gate)
		end
		if through then
			if safe then
				flash(gate, CYAN)
			end
			crossed:Fire(player, gate.index)
		end
	end
end

local function step()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (humanoid and humanoid.Health > 0 and root and root:IsA("BasePart")) then
			lastPosition[player] = nil
			continue
		end
		local to = root.Position
		local from = lastPosition[player]
		lastPosition[player] = to
		if from and (to - from).Magnitude < MAX_STEP then
			check(player, humanoid, from, to)
		end
	end
end

local function setup()
	local ent = workspace:WaitForChild("Nexus"):WaitForChild("Jeu"):WaitForChild("Entrainement")
	local markers = ent:WaitForChild("Lasers", 10)
	if not markers then
		warn("[Lasers] Nexus.Jeu.Entrainement.Lasers introuvable : piste sans lasers")
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "LasersPiste"
	for index = 1, #markers:GetChildren() do
		local marker = markers:FindFirstChild("Laser" .. index)
		if marker and marker:IsA("BasePart") then
			createGate(marker, index, folder)
		end
	end
	folder.Parent = workspace
	RunService.Heartbeat:Connect(step)
	print(("[Lasers] %d lasers sur la piste"):format(#gates))
end

function LaserService.count(): number
	return #gates
end

function LaserService.init()
	Players.PlayerRemoving:Connect(function(player)
		lastPosition[player] = nil
		lastHit[player] = nil
	end)
	task.spawn(setup)
end

return LaserService
