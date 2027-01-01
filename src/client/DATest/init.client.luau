--!strict
--[[
	DATest (test visuel, branche test-da)

	Touches : P = aller dans la zone de test ou revenir, N = avant / après, J = flash oui / non.
	Au Nexus, N montre la DA sur le Nexus lui-même (aperçu local, rien n'est changé dans la map).
	Tant que la zone Workspace.DA_Test n'existe pas, ce script ne fait rien. Réglages : DAConfig.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DAConfig = require(script.DAConfig)
local DACombat = require(script.DACombat)
local DALook = require(script.DALook)
local InputActions = require(script.Parent:WaitForChild("Controllers"):WaitForChild("InputActions"))

local joueur = Players.LocalPlayer
local zone = workspace:WaitForChild("DA_Test", 30)
if not zone then
	return
end
local arrivee: CFrame = zone:GetAttribute("Arrivee")
local retour: CFrame? = nil
local dedans = false
local occupe = false
local barre: ScreenGui

local function boutons()
	barre = Instance.new("ScreenGui")
	barre.Name = "DATest"
	barre.ResetOnSpawn = false
	barre.Enabled = false
	local ligne = Instance.new("Frame")
	ligne.AnchorPoint = Vector2.new(0.5, 0)
	ligne.Position = UDim2.new(0.5, 0, 0, 6)
	ligne.Size = UDim2.fromOffset(480, 34)
	ligne.BackgroundTransparency = 1
	ligne.Parent = barre
	local liste = Instance.new("UIListLayout")
	liste.FillDirection = Enum.FillDirection.Horizontal
	liste.HorizontalAlignment = Enum.HorizontalAlignment.Center
	liste.Padding = UDim.new(0, 6)
	liste.Parent = ligne
	barre.Parent = joueur:WaitForChild("PlayerGui")
	return ligne
end

local function bouton(ligne: Frame, texte: string, action: () -> ())
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(150, 34)
	b.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
	b.BackgroundTransparency = 0.35
	b.BorderSizePixel = 0
	b.TextColor3 = Color3.fromRGB(215, 222, 230)
	b.Font = Enum.Font.BuilderSans
	b.TextSize = 16
	b.Text = texte
	b.Activated:Connect(action)
	b.Parent = ligne
end

local function racine(): BasePart?
	local perso = joueur.Character
	return perso and perso:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function sortir()
	dedans = false
	DACombat.arreter()
	DALook.retirer()
	barre.Enabled = false
end

-- Le sol arrive par le streaming : on tient le joueur en l'air jusque-là.
local function poser(but: CFrame)
	pcall(function()
		joueur:RequestStreamAroundAsync(but.Position, 5)
	end)
	local fin = os.clock() + 12
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { joueur.Character :: Instance }
	repeat
		local r = racine()
		if r then
			r.CFrame = but
			r.AssemblyLinearVelocity = Vector3.zero
		end
		RunService.Heartbeat:Wait()
	until workspace:Raycast(but.Position, Vector3.new(0, -12, 0), params) or os.clock() > fin
end

local function basculerZone()
	local r = racine()
	if occupe or not r then
		return
	end
	occupe = true
	if dedans then
		sortir()
		poser(retour or arrivee)
	else
		DALook.retirer() -- aperçu du Nexus
		retour = r.CFrame
		poser(arrivee)
		workspace.CurrentCamera.CFrame = CFrame.lookAt(arrivee.Position + Vector3.new(0, 5, 12), arrivee.Position)
		dedans = true
		DALook.appliquer(zone)
		DACombat.demarrer(zone, DALook.estActif)
		barre.Enabled = true
	end
	occupe = false
end

local function basculerLook()
	if occupe then
		return
	elseif DALook.estActif() then
		DALook.retirer()
	elseif dedans then
		DALook.appliquer(zone)
	elseif joueur:GetAttribute("Zone") ~= "Mission" and workspace:FindFirstChild("Nexus") then
		DALook.appliquerNexus(workspace.Nexus)
	end
end

local function basculerFlash()
	DAConfig.Options.flash = not DAConfig.Options.flash
end

local ligne = boutons()
bouton(ligne, "Avant / après (N)", basculerLook)
bouton(ligne, "Flash oui / non (J)", basculerFlash)
bouton(ligne, "Quitter (P)", basculerZone)
InputActions.bind("DATestZone", { DAConfig.Touches.zone }, basculerZone)
InputActions.bind("DATestBascule", { DAConfig.Touches.bascule }, basculerLook)
InputActions.bind("DATestFlash", { DAConfig.Touches.flash }, basculerFlash)

-- Sortie par un autre chemin (mort, mission, retour au Nexus) : l'éclairage du jeu revient.
joueur:GetAttributeChangedSignal("Zone"):Connect(function()
	if dedans or DALook.estActif() then
		sortir()
	end
end)
while true do
	task.wait(0.5)
	local r = racine()
	if dedans and not occupe and (not r or (r.Position - arrivee.Position).Magnitude > DAConfig.Rayon) then
		sortir()
	end
end
