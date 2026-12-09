--!strict
--[[
	NexusDecor

	Côté client :
	  1. anime le décor du Nexus d'après les tags posés par tools/map/nexus.luau (docs/NEXUS.md § 6) ;
	  2. applique l'éclairage de la zone où se trouve le joueur local (attribut `Zone` du joueur :
	     "Nexus" ou sans attribut -> Nexus.Ambiance, "Mission" -> VilleEnvahie.Ambiance), avec un court fondu.

	Tags (sur une Part, ou sur un Model animé autour de son pivot ; axes = ceux de la pièce) :
	  NexusTourne    Vitesse (°/s, 20), Axe ("Y")
	  NexusFlotte    Amplitude (1), Periode (4 s)
	  NexusPulse     Periode (2 s), Min (0,4)       couleur et lumières qui respirent
	  NexusGresille  Frequence (0,3)                 petits sauts par seconde
	  NexusTapis     Vitesse (4), Longueur (10)      avance le long de son −Z puis revient au départ
	  NexusBalance   Angle (25°), Periode (6 s), Axe ("Y")
	Rien n'est animé à plus de 250 studs de la caméra. Les morceaux qui arrivent ou repartent
	avec le streaming sont pris et lâchés automatiquement.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local NexusDecor = {}

local DISTANCE_MAX = 250
local FONDU = 1.2
local TAGS = { "NexusTourne", "NexusFlotte", "NexusPulse", "NexusGresille", "NexusTapis", "NexusBalance" }
local MOUVEMENT = { "NexusTourne", "NexusFlotte", "NexusTapis", "NexusBalance", "NexusGresille" }

-- Animation du décor ------------------------------------------------------------------

type Piece = {
	part: BasePart,
	offset: CFrame, -- position de la pièce dans le repère du pivot
	color: Color3,
	transparency: number,
	lights: { { light: Light, brightness: number } },
	guis: { SurfaceGui },
}

type Entree = {
	inst: Instance,
	pivot: CFrame, -- pivot d'origine
	pieces: { Piece },
	phase: number,
	bouge: boolean,
	pulse: boolean,
	gresille: boolean,
	glitchFin: number,
	glitchDecalage: Vector3,
	glitchProchain: number,
}

local entrees: { [Instance]: Entree } = {}

local function attr(inst: Instance, nom: string, defaut: any): any
	local v = inst:GetAttribute(nom)
	if v == nil then
		return defaut
	end
	return v
end

local function axe(nom: string): Vector3
	if nom == "X" then
		return Vector3.xAxis
	elseif nom == "Z" then
		return Vector3.zAxis
	end
	return Vector3.yAxis
end

local function lire(inst: Instance): Entree?
	local pivot: CFrame
	local parts: { BasePart } = {}
	if inst:IsA("BasePart") then
		pivot = inst.CFrame
		table.insert(parts, inst)
	elseif inst:IsA("Model") then
		pivot = inst:GetPivot()
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
	else
		return nil
	end
	if #parts == 0 then
		return nil
	end
	local pieces: { Piece } = {}
	for _, p in parts do
		local lights = {}
		local guis = {}
		for _, l in p:GetChildren() do
			if l:IsA("Light") then
				table.insert(lights, { light = l, brightness = l.Brightness })
			elseif l:IsA("SurfaceGui") then
				table.insert(guis, l)
			end
		end
		table.insert(pieces, {
			part = p,
			offset = pivot:ToObjectSpace(p.CFrame),
			color = p.Color,
			transparency = p.Transparency,
			lights = lights,
			guis = guis,
		})
	end
	local bouge = false
	for _, nom in MOUVEMENT do
		if inst:HasTag(nom) then
			bouge = true
		end
	end
	local pos = pivot.Position
	return {
		inst = inst,
		pivot = pivot,
		pieces = pieces,
		-- déphasage : attribut Phase, sinon tiré de la position (deux voisins ne bougent pas ensemble)
		phase = attr(inst, "Phase", (math.sin(pos.X * 12.9898 + pos.Z * 78.233) * 43758.5453) % 1),
		bouge = bouge,
		pulse = inst:HasTag("NexusPulse"),
		gresille = inst:HasTag("NexusGresille"),
		glitchFin = 0,
		glitchDecalage = Vector3.zero,
		glitchProchain = 0,
	}
end

-- Remet la pièce dans son état d'origine (avant de la relire ou de la lâcher).
local function restaurer(e: Entree)
	for _, pc in e.pieces do
		if pc.part.Parent then
			pc.part.CFrame = e.pivot * pc.offset
			pc.part.Color = pc.color
			pc.part.Transparency = pc.transparency
			for _, l in pc.lights do
				l.light.Brightness = l.brightness
			end
			for _, g in pc.guis do
				g.Enabled = true
			end
		end
	end
end

local function retirer(inst: Instance)
	local e = entrees[inst]
	if e then
		restaurer(e)
		entrees[inst] = nil
	end
end

local function ajouter(inst: Instance)
	retirer(inst)
	local e = lire(inst)
	if e then
		entrees[inst] = e
	end
end

local function mouvement(e: Entree, t: number): CFrame
	local inst = e.inst
	local cf = e.pivot
	if inst:HasTag("NexusFlotte") then
		local periode = attr(inst, "Periode", 4)
		local amplitude = attr(inst, "Amplitude", 1)
		cf = cf + Vector3.new(0, amplitude * math.sin((t / periode + e.phase) * 2 * math.pi), 0)
	end
	if inst:HasTag("NexusTapis") then
		local vitesse = attr(inst, "Vitesse", 4)
		local longueur = attr(inst, "Longueur", 10)
		cf = cf * CFrame.new(0, 0, -((t * vitesse + e.phase * longueur) % longueur))
	end
	if inst:HasTag("NexusTourne") then
		local vitesse = attr(inst, "Vitesse", 20)
		cf = cf * CFrame.fromAxisAngle(axe(attr(inst, "Axe", "Y")), math.rad(vitesse * t))
	end
	if inst:HasTag("NexusBalance") then
		local angle = attr(inst, "Angle", 25)
		local periode = attr(inst, "Periode", 6)
		local a = math.rad(angle) * math.sin((t / periode + e.phase) * 2 * math.pi)
		cf = cf * CFrame.fromAxisAngle(axe(attr(inst, "Axe", "Y")), a)
	end
	if e.gresille then
		if t >= e.glitchProchain then
			-- sauts au hasard : en moyenne `Frequence` par seconde
			local frequence = math.max(attr(inst, "Frequence", 0.3), 0.01)
			e.glitchProchain = t - math.log(1 - math.random()) / frequence
			e.glitchFin = t + 0.06 + math.random() * 0.1
			e.glitchDecalage = Vector3.new((math.random() - 0.5) * 0.6, (math.random() - 0.5) * 0.3, 0)
		end
		if t < e.glitchFin then
			cf = cf * CFrame.new(e.glitchDecalage)
		end
	end
	return cf
end

local partsAMouvoir: { BasePart } = {}
local cfAMouvoir: { CFrame } = {}

local function pas()
	local camera = workspace.CurrentCamera
	if not camera or next(entrees) == nil then
		return
	end
	local t = os.clock()
	local oeil = camera.CFrame.Position
	table.clear(partsAMouvoir)
	table.clear(cfAMouvoir)
	for inst, e in entrees do
		if (e.pivot.Position - oeil).Magnitude > DISTANCE_MAX then
			continue
		end
		if e.bouge then
			local cf = mouvement(e, t)
			for _, pc in e.pieces do
				table.insert(partsAMouvoir, pc.part)
				table.insert(cfAMouvoir, cf * pc.offset)
			end
		end
		if e.pulse or e.gresille then
			local k = 1
			if e.pulse then
				local periode = attr(inst, "Periode", 2)
				local mini = attr(inst, "Min", 0.4)
				k = mini + (1 - mini) * (0.5 + 0.5 * math.sin((t / periode + e.phase) * 2 * math.pi))
			end
			local eteint = e.gresille and t < e.glitchFin
			for _, pc in e.pieces do
				if e.pulse then
					pc.part.Color = Color3.new(pc.color.R * k, pc.color.G * k, pc.color.B * k)
					for _, l in pc.lights do
						l.light.Brightness = l.brightness * k
					end
				end
				if e.gresille then
					pc.part.Transparency = if eteint then math.min(1, pc.transparency + 0.5) else pc.transparency
					for _, g in pc.guis do
						g.Enabled = not eteint
					end
				end
			end
		end
	end
	if #partsAMouvoir > 0 then
		workspace:BulkMoveTo(partsAMouvoir, cfAMouvoir, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function aUnTag(inst: Instance): boolean
	for _, nom in TAGS do
		if inst:HasTag(nom) then
			return true
		end
	end
	return false
end

local function brancherTags()
	for _, nom in TAGS do
		for _, inst in CollectionService:GetTagged(nom) do
			if not entrees[inst] then
				ajouter(inst)
			end
		end
		CollectionService:GetInstanceAddedSignal(nom):Connect(function(inst)
			-- un Model arrive d'un bloc (streaming Atomic) : on attend la fin de l'image pour avoir ses enfants
			task.defer(function()
				if inst.Parent then
					ajouter(inst)
				end
			end)
		end)
		CollectionService:GetInstanceRemovedSignal(nom):Connect(function(inst)
			if not inst.Parent then
				entrees[inst] = nil -- reparti avec le streaming
			elseif aUnTag(inst) then
				ajouter(inst) -- un seul tag retiré : on relit les autres
			else
				retirer(inst)
			end
		end)
	end
	RunService.RenderStepped:Connect(pas)
end

-- Éclairage selon la zone -----------------------------------------------------------------

local PROPRIETES_EFFETS: { [string]: { string } } = {
	Atmosphere = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" },
	BloomEffect = { "Intensity", "Size", "Threshold" },
	ColorCorrectionEffect = { "Brightness", "Contrast", "Saturation", "TintColor" },
	Clouds = { "Cover", "Density", "Color" },
}
-- Un fondu de ClockTime ferait passer le soleil par midi : on la change d'un coup.
local INSTANTANE = { ClockTime = true }

local tweens: { Tween } = {}
local zoneAppliquee: string? = nil

local function source(zone: string): Instance?
	local map = workspace:FindFirstChild(if zone == "Mission" then "VilleEnvahie" else "Nexus")
	return map and map:FindFirstChild("Ambiance")
end

local function estEffet(c: Instance): boolean
	return c:IsA("Atmosphere") or c:IsA("Sky") or c:IsA("PostEffect") or c:IsA("Clouds")
end

local function tween(inst: Instance, buts: { [string]: any })
	local tw = TweenService:Create(inst, TweenInfo.new(FONDU, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), buts)
	table.insert(tweens, tw)
	tw:Play()
end

local function appliquer(zone: string, instantane: boolean): boolean
	local src = source(zone)
	if not src then
		return false
	end
	for _, tw in tweens do
		tw:Cancel()
	end
	table.clear(tweens)
	zoneAppliquee = zone

	-- propriétés de Lighting
	local lighting: any = Lighting
	local buts = {}
	for k, v in src:GetAttributes() do
		if instantane or INSTANTANE[k] then
			lighting[k] = v
		else
			buts[k] = v
		end
	end
	if next(buts) then
		tween(Lighting, buts)
	end

	-- effets : on garde un effet de chaque classe et on fait glisser ses réglages
	local voulus: { [string]: Instance } = {}
	for _, c in src:GetChildren() do
		voulus[c.ClassName] = c
	end
	local presents: { [string]: Instance } = {}
	for _, cont in { Lighting, workspace.Terrain } :: { Instance } do
		for _, c in cont:GetChildren() do
			if not estEffet(c) then
				continue
			end
			if voulus[c.ClassName] and not presents[c.ClassName] then
				presents[c.ClassName] = c
			elseif c:IsA("Clouds") and not presents.Clouds then
				-- pas de nuages dans cette zone : on les efface en douceur (le Terrain les garde)
				presents.Clouds = c
				if instantane then
					c.Enabled = false
				else
					tween(c, { Cover = 0 })
					task.delay(FONDU, function()
						if zoneAppliquee == zone then
							c.Enabled = false
						end
					end)
				end
			else
				c:Destroy()
			end
		end
	end
	for classe, modele in voulus do
		local cible = presents[classe]
		local props = PROPRIETES_EFFETS[classe]
		if cible and props and not instantane then
			local b = {}
			for _, p in props do
				b[p] = (modele :: any)[p]
			end
			local c: any = cible
			if classe == "Clouds" and not c.Enabled then
				c.Cover = 0
			end
			c.Enabled = true
			tween(cible, b)
		else
			if cible then
				cible:Destroy()
			end
			local copie = modele:Clone()
			if copie:IsA("Clouds") then
				copie.Enabled = true
				copie.Parent = workspace.Terrain
			else
				copie.Parent = Lighting
			end
		end
	end
	return true
end

local function zoneDuJoueur(): string
	return if Players.LocalPlayer:GetAttribute("Zone") == "Mission" then "Mission" else "Nexus"
end

local function brancherEclairage()
	local function maj(instantane: boolean)
		local zone = zoneDuJoueur()
		if zone ~= zoneAppliquee then
			appliquer(zone, instantane)
		end
	end
	Players.LocalPlayer:GetAttributeChangedSignal("Zone"):Connect(function()
		maj(false)
	end)
	-- la map ou son ambiance peut arriver après le joueur
	local function surveiller(map: Instance)
		if map.Name ~= "Nexus" and map.Name ~= "VilleEnvahie" then
			return
		end
		map.ChildAdded:Connect(function(c)
			if c.Name == "Ambiance" and zoneAppliquee ~= zoneDuJoueur() then
				maj(true)
			end
		end)
		if zoneAppliquee ~= zoneDuJoueur() then
			maj(true)
		end
	end
	for _, c in workspace:GetChildren() do
		surveiller(c)
	end
	workspace.ChildAdded:Connect(surveiller)
	maj(true)
end

-- Filtre des quartiers ---------------------------------------------------------------------
-- Au Nexus, plus le joueur s'éloigne de la place, plus l'image est terne et un peu sombre ;
-- près de la place, un peu plus lumineuse. Mêmes distances que l'usure du sol (tools/map/nexus.luau).
-- Effet à part, posé sur la caméra : l'éclairage de zone ci-dessus ne le touche pas.

local FILTRE_DEBUT, FILTRE_FIN = 55, 165
local FILTRE_CENTRE = { Brightness = 0.03, Contrast = 0, Saturation = 0.04, Teinte = Color3.new(1, 1, 1) }
local FILTRE_BORD = { Brightness = -0.06, Contrast = 0.05, Saturation = -0.2, Teinte = Color3.fromRGB(238, 232, 224) }

local function brancherFiltre()
	local filtre = Instance.new("ColorCorrectionEffect")
	filtre.Name = "FiltreQuartier"
	local actuel = 0 -- 0 = centre, 1 = bord
	local poids = 0 -- part du filtre appliquée (0 hors du Nexus)
	RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		if filtre.Parent ~= camera then
			filtre.Parent = camera
		end
		local nexus = workspace:FindFirstChild("Nexus")
		local centre = nexus and nexus:GetAttribute("Centre")
		local voulu = 0
		local actif = typeof(centre) == "Vector3" and zoneDuJoueur() == "Nexus"
		if actif then
			local perso = Players.LocalPlayer.Character
			local racine = perso and perso:FindFirstChild("HumanoidRootPart") :: BasePart?
			local pos = if racine then racine.Position else camera.Focus.Position
			local d = Vector2.new(pos.X - centre.X, pos.Z - centre.Z).Magnitude
			local t = math.clamp((d - FILTRE_DEBUT) / (FILTRE_FIN - FILTRE_DEBUT), 0, 1)
			voulu = t * t * (3 - 2 * t)
		end
		local a = 1 - math.exp(-dt * 2) -- glisse en ~1 s
		actuel += (voulu - actuel) * a
		poids += ((if actif then 1 else 0) - poids) * a
		local c, b = FILTRE_CENTRE, FILTRE_BORD
		filtre.Brightness = poids * (c.Brightness + (b.Brightness - c.Brightness) * actuel)
		filtre.Contrast = poids * (c.Contrast + (b.Contrast - c.Contrast) * actuel)
		filtre.Saturation = poids * (c.Saturation + (b.Saturation - c.Saturation) * actuel)
		filtre.TintColor = Color3.new(1, 1, 1):Lerp(c.Teinte:Lerp(b.Teinte, actuel), poids)
	end)
end

function NexusDecor.init()
	brancherTags()
	brancherEclairage()
	brancherFiltre()
end

return NexusDecor
