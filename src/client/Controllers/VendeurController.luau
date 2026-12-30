--!strict
--[[
	VendeurController

	Kuzu, le ferrailleur de la déchetterie (docs/NEXUS.md § 5.5). Deux choses :
	- le personnage (modèle avec le tag `Vendeur`) : respiration, tête tournée vers le joueur tout proche ;
	- le dialogue : une réplique et trois choix, en bas de l'écran. « Vendre mes objets » passe la main à
	  StationController, qui ouvre la fenêtre du stand. Rien n'est vendu ici : le serveur le fera quand le
	  butin et l'inventaire existeront.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local VendeurController = {}

local TAG = "Vendeur"
local IDLE = "rbxassetid://180435571" -- repos R6 de Roblox
local LOOK_DISTANCE = 22
local MAX_YAW, MAX_PITCH = math.rad(60), math.rad(20)
local LETTERS_PER_SECOND = 55
local NECK = CFrame.new(0, 1, 0)

local ACCUEIL = {
	"Entre, entre. Ce que la faille recrache, moi, je le rachète.",
	"Tiens, encore vivant ! Montre-moi ce que tu ramènes.",
	"Pose ça sur la balance, qu'on regarde.",
}
local EXPLICATION =
	"KUZU YARD. Tu ramènes de la ferraille des invasions, je la pèse, je la paie, et la presse s'occupe du reste."

local player = Players.LocalPlayer

local function animer(modele: Instance)
	local controller = modele:WaitForChild("AnimationController", 10)
	local animator = controller and controller:WaitForChild("Animator", 10)
	local torse = modele:WaitForChild("Torso", 10)
	local cou = torse and torse:WaitForChild("Neck", 10)
	if not (animator and animator:IsA("Animator") and torse and torse:IsA("BasePart") and cou and cou:IsA("Motor6D")) then
		return
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = IDLE
	local piste = animator:LoadAnimation(animation)
	piste.Looped = true
	piste:Play()

	local base = cou.C0.Rotation
	local yaw, pitch = 0, 0
	local connexion: RBXScriptConnection
	connexion = RunService.PreRender:Connect(function(dt)
		if not modele:IsDescendantOf(workspace) then
			connexion:Disconnect()
			return
		end
		local tete = player.Character and player.Character:FindFirstChild("Head")
		local butYaw, butPitch = 0, 0
		if tete and tete:IsA("BasePart") then
			local vers = torse.CFrame:PointToObjectSpace(tete.Position) - Vector3.new(0, 1.5, 0)
			if vers.Magnitude < LOOK_DISTANCE and vers.Z < 0 then
				butYaw = math.clamp(math.atan2(-vers.X, -vers.Z), -MAX_YAW, MAX_YAW)
				butPitch = math.clamp(math.asin(vers.Unit.Y), -MAX_PITCH, MAX_PITCH)
			end
		end
		local k = 1 - math.exp(-6 * dt)
		yaw += (butYaw - yaw) * k
		pitch += (butPitch - pitch) * k
		cou.C0 = NECK * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * base
	end)
end

export type Options = {
	screen: ScreenGui,
	counter: BasePart,
	maxDistance: number,
	onSell: () -> (),
	onClose: () -> (), -- appelé une fois, quelle que soit la fermeture
}

-- Ouvre le dialogue ; renvoie la fonction qui le ferme.
function VendeurController.talk(options: Options): (boolean?) -> ()
	local panneau, contenu = UiStyle.panel(options.screen, {
		name = "Dialogue_Kuzu",
		size = UDim2.new(0.94, 0, 0, 206),
		position = UDim2.new(0.5, 0, 1, -24),
		anchor = Vector2.new(0.5, 1),
		cut = 20,
		transparency = 0.03,
	})
	UiStyle.new("UISizeConstraint", { MaxSize = Vector2.new(820, 206) }, panneau)
	UiStyle.title(contenu, "Kuzu", {
		Position = UDim2.fromOffset(26, 16),
		Size = UDim2.new(1, -52, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local replique = UiStyle.text(contenu, "", {
		Name = "Replique",
		Position = UDim2.fromOffset(26, 50),
		Size = UDim2.new(1, -52, 0, 58),
		TextScaled = false,
		TextSize = 22,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local ecriture: Tween?
	local function dire(texte: string)
		if ecriture then
			ecriture:Cancel()
		end
		local n = utf8.len(texte) or #texte
		replique.Text = texte
		replique.MaxVisibleGraphemes = 0
		local tween = TweenService:Create(
			replique,
			TweenInfo.new(n / LETTERS_PER_SECOND, Enum.EasingStyle.Linear),
			{ MaxVisibleGraphemes = n }
		)
		ecriture = tween
		tween:Play()
	end

	local connexions: { RBXScriptConnection } = {}
	local ferme = false
	local function fermer(instant: boolean?)
		if ferme then
			return
		end
		ferme = true
		for _, connexion in connexions do
			connexion:Disconnect()
		end
		local choisi = GuiService.SelectedObject
		if choisi and choisi:IsDescendantOf(panneau) then
			GuiService.SelectedObject = nil
		end
		if instant then
			panneau:Destroy()
		else
			UiStyle.slideOut(panneau, Vector2.new(0, 20), 0.2, function()
				panneau:Destroy()
			end)
		end
		options.onClose()
	end

	local choix = UiStyle.new("Frame", {
		Name = "Choix",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 22, 1, -84),
		Size = UDim2.new(1, -44, 0, 64),
		ZIndex = 4,
	}, contenu)
	UiStyle.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, choix)
	local function bouton(nom: string, ordre: number, texte: string, action: () -> ())
		UiStyle.button(choix, texte, action, {
			Name = nom,
			LayoutOrder = ordre,
			Size = UDim2.new(1 / 3, -8, 0, 64),
		})
	end
	bouton("Vendre", 1, "Vendre", function()
		if not ferme then
			fermer(true)
			options.onSell()
		end
	end)
	bouton("Question", 2, "C'est quoi, ici ?", function()
		dire(EXPLICATION)
	end)
	bouton("Partir", 3, "À plus tard", function()
		fermer(false)
	end)

	table.insert(connexions, UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			fermer(false)
		end
	end))
	table.insert(connexions, RunService.Heartbeat:Connect(function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if
			not options.counter.Parent
			or not (root and root:IsA("BasePart"))
			or (root.Position - options.counter.Position).Magnitude > options.maxDistance
		then
			fermer(false)
		end
	end))

	dire(ACCUEIL[math.random(#ACCUEIL)])
	UiStyle.slideIn(panneau, Vector2.new(0, 24), 0.25)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = choix:FindFirstChild("Vendre") :: GuiObject?
	end
	return fermer
end

function VendeurController.init()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(animer)
	for _, modele in CollectionService:GetTagged(TAG) do
		task.spawn(animer, modele)
	end
end

return VendeurController
