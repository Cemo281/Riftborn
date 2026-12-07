--!strict
--[[
	RunWind (T2b.10)

	Tourbillon de vent 2D autour du joueur quand il court (référence : course.mp4).
	Un coup de vent bref à chaque appui, un plus fort au démarrage de la course.
	Image : coups de pinceau blancs déchiquetés + arc au sol, tournée vers la caméra,
	accrochée au personnage (elle le suit pendant sa courte vie).
	Effet local : seul le joueur qui court le voit.
]]

local RunService = game:GetService("RunService")

local RunWind = {}

-- Image publiée du tourbillon (tools/vent_tourbillon.py). Vide = pas encore publiée :
-- dans Studio on montre une fumée de base pour tester, en jeu publié on ne montre rien.
local TEXTURE = ""
local STUDIO_FALLBACK = "rbxasset://textures/particles/smoke_main.dds"

local STEP_TRANSPARENCY = 0.35 -- coup de vent à chaque appui : discret
local START_TRANSPARENCY = 0.05 -- au démarrage de la course : bien visible
local LIFETIME = 0.18 -- secondes
local SIZE = 7 -- studs : du sol jusqu'aux épaules

local function texture(): string?
	if TEXTURE ~= "" then
		return TEXTURE
	end
	return if RunService:IsStudio() then STUDIO_FALLBACK else nil
end

-- Un coup de vent autour de `root` (HumanoidRootPart). `strong` : version du démarrage.
function RunWind.burst(root: BasePart, strong: boolean?)
	local image = texture()
	if not image then
		return
	end
	local start = if strong then START_TRANSPARENCY else STEP_TRANSPARENCY

	local attachment = Instance.new("Attachment")
	attachment.Name = "RunWind"
	attachment.Position = Vector3.new(0, -0.4, 0.3) -- centré sur le corps, un peu derrière
	attachment.Parent = root

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = image
	emitter.Orientation = Enum.ParticleOrientation.FacingCamera
	emitter.LockedToPart = true -- suit le coureur
	emitter.Rate = 0
	emitter.Speed = NumberRange.new(0)
	emitter.Lifetime = NumberRange.new(LIFETIME)
	emitter.Rotation = NumberRange.new(-8, 8)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, SIZE * 0.85),
		NumberSequenceKeypoint.new(1, SIZE * 1.1),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, start),
		NumberSequenceKeypoint.new(0.5, start + (1 - start) * 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.LightInfluence = 0 -- blanc franc, quel que soit l'éclairage
	emitter.LightEmission = 0.15
	emitter.Parent = attachment
	emitter:Emit(if strong then 2 else 1)

	task.delay(LIFETIME + 0.1, function()
		attachment:Destroy()
	end)
end

return RunWind
