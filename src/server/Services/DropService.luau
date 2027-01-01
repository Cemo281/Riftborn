--!strict
--[[
	DropService

	Saut d'équipe : le groupe d'une mission saute du même vaisseau, l'un après l'autre.
	- WaveService inscrit chaque joueur (`expect`) : son client prépare la scène (attribut `Largage`),
	  puis répond `DropReady`.
	- Quand tous sont prêts, ou Ship.DROP_GROUP_WAIT secondes après le premier, le saut part
	  (`DropStart` : heure serveur, joueurs dans l'ordre du saut, place de chacun au sol). Un joueur
	  en retard sautera seul.
	- Le serveur garde les personnages au sol, ancrés : chaque client calcule la même trajectoire pour
	  tout le groupe (ShipController). Ils sont libérés à `DropDone` (atterri, ou scène passée), et au
	  plus tard à la fin de la scène.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ship = require(ReplicatedStorage.Shared.Data.Ship)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local LEAD = 0.3 -- secondes entre l'annonce et le début : elle arrive chez tous avant
local RELEASE_MARGIN = 2 -- secondes après la scène, pour un client qui ne répond plus

local DropService = {}

local waiting: { Player } = {} -- dans l'ordre d'inscription, qui est l'ordre du saut
local ready: { [Player]: boolean } = {}
local round = 0 -- change à chaque départ : annule l'attente précédente
local flying: { [Player]: BasePart } = {}
local launchHandler: ((duration: number) -> ())? = nil

-- Appelé à chaque départ avec la durée de la scène (WaveService retient la vague).
function DropService.setLaunchHandler(handler: (duration: number) -> ())
	launchHandler = handler
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function release(player: Player)
	local root = flying[player]
	flying[player] = nil
	if root and root.Parent then
		root.Anchored = false
	end
end

local function launch()
	round += 1
	local jumpers: { { player: Player, ground: CFrame } } = {}
	for index = #waiting, 1, -1 do
		local player = waiting[index]
		local root = getRoot(player)
		if ready[player] and root then
			table.remove(waiting, index)
			ready[player] = nil
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = true
			flying[player] = root
			table.insert(jumpers, 1, { player = player, ground = root.CFrame })
		end
	end
	if #jumpers == 0 then
		return
	end
	local duration = LEAD + Ship.DROP_SCENE + (#jumpers - 1) * Ship.DROP_STAGGER
	local startAt = workspace:GetServerTimeNow() + LEAD
	for _, jumper in jumpers do
		Remotes.get("DropStart"):FireClient(jumper.player, startAt, jumpers)
		local root = flying[jumper.player]
		task.delay(duration + RELEASE_MARGIN, function()
			if flying[jumper.player] == root then
				release(jumper.player)
			end
		end)
	end
	if launchHandler then
		launchHandler(duration)
	end
end

-- Part si tout le monde est prêt ; sinon laisse un moment aux autres.
local function check()
	local count = 0
	for _, player in waiting do
		if ready[player] then
			count += 1
		end
	end
	if count == 0 then
		return
	elseif count == #waiting then
		launch()
	elseif count == 1 then
		local current = round
		task.delay(Ship.DROP_GROUP_WAIT, function()
			if round == current then
				launch()
			end
		end)
	end
end

-- Ce joueur arrive par le vaisseau.
function DropService.expect(player: Player)
	if not table.find(waiting, player) then
		table.insert(waiting, player)
	end
	player:SetAttribute("Largage", workspace:GetServerTimeNow())
end

-- Il ne saute plus (parti, ou rentré au Nexus).
function DropService.forget(player: Player)
	release(player)
	ready[player] = nil
	local index = table.find(waiting, player)
	if index then
		table.remove(waiting, index)
		check() -- les autres n'attendaient peut-être que lui
	end
end

function DropService.init()
	Remotes.get("DropReady").OnServerEvent:Connect(function(player)
		if table.find(waiting, player) and not ready[player] and getRoot(player) then
			ready[player] = true
			check()
		end
	end)
	Remotes.get("DropDone").OnServerEvent:Connect(release)
	Players.PlayerRemoving:Connect(DropService.forget)
end

return DropService
