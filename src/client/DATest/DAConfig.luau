--!strict
--[[
	DAConfig

	Tous les réglages du test de DA « Réaliste + encre » (zone Workspace.DA_Test, construite par
	tools/map/da_test.luau). Rien ici ne touche le reste du jeu : tout s'applique en entrant dans la zone
	et se remet en sortant.
]]

local CYAN = Color3.fromHex("#19E6FF")
local ROUGE = Color3.fromHex("#FF2448")
local ENCRE = Color3.fromRGB(4, 5, 8)

local DAConfig = {
	Couleurs = { joueur = CYAN, possede = ROUGE, encre = ENCRE },

	Touches = {
		zone = Enum.KeyCode.P, -- aller dans la zone, puis revenir
		bascule = Enum.KeyCode.N, -- avant / après
		flash = Enum.KeyCode.J, -- flash oui / non
	},
	Rayon = 140, -- au-delà (studs), la DA se coupe et l'éclairage du jeu revient

	-- Coupables un par un (mesures, mobile)
	Options = { flash = true, pluie = true, contours = true, reflets = true, lumieres = true, matieres = true },

	-- LightingStyle (Realistic voulu) n'est pas modifiable en jeu : Studio > Explorer > Lighting >
	-- Properties > LightingStyle. C'est un réglage de toute la place, le test ne le change pas.
	Lighting = {
		ClockTime = 12,
		GeographicLatitude = -33, -- soleil pâle, au fond de la ruelle : il éclaire les persos de dos
		Brightness = 2,
		ShadowSoftness = 0.12, -- ombres assez nettes
		GlobalShadows = true,
		Ambient = Color3.fromRGB(88, 93, 100),
		OutdoorAmbient = Color3.fromRGB(112, 119, 128),
		ColorShift_Top = Color3.fromRGB(10, 16, 24),
		ColorShift_Bottom = Color3.new(0, 0, 0),
		ExposureCompensation = 0.35,
		EnvironmentDiffuseScale = 0.7,
		EnvironmentSpecularScale = 0.8,
	} :: { [string]: any },
	Atmosphere = {
		Density = 0.34, Offset = 0.15, Haze = 1.5, Glare = 0,
		Color = Color3.fromRGB(152, 158, 166), Decay = Color3.fromRGB(96, 102, 110),
	} :: { [string]: any },
	Ciel = { cote = "rbxassetid://99470279717342", haut = "rbxassetid://126264093986110", bas = "rbxassetid://100315782905262" },
	ColorCorrection = {
		Saturation = -0.35, Contrast = 0.22, Brightness = -0.02, TintColor = Color3.fromRGB(232, 242, 255),
	} :: { [string]: any },
	Bloom = { Intensity = 0.35, Size = 18, Threshold = 1.6 } :: { [string]: any },

	-- Matière de base -> MaterialVariant hachurée (créées dans MaterialService par tools/map/da_test.luau)
	Matieres = {
		[Enum.Material.Concrete] = { base = Enum.Material.Concrete, variante = "DA_Beton" },
		[Enum.Material.Brick] = { base = Enum.Material.Concrete, variante = "DA_Beton" },
		[Enum.Material.Plaster] = { base = Enum.Material.Concrete, variante = "DA_Beton" },
		[Enum.Material.Slate] = { base = Enum.Material.Concrete, variante = "DA_Beton" },
		[Enum.Material.Metal] = { base = Enum.Material.Metal, variante = "DA_Metal" },
		[Enum.Material.CorrodedMetal] = { base = Enum.Material.Metal, variante = "DA_Metal" },
		[Enum.Material.Asphalt] = { base = Enum.Material.Asphalt, variante = "DA_Sol" },
	} :: { [Enum.Material]: { base: Enum.Material, variante: string } },
	-- La couleur des pièces teinte la texture : presque grise, jamais très sombre.
	Teinte = { saturation = 0.12, valeurMin = 0.62, valeurMax = 0.95 },

	-- Aperçu sur le Nexus (touche N hors de la zone) : couleurs, néons et ciel du Nexus gardés.
	Nexus = {
		-- Ville dystopique dans le noir : on voit où l'on marche, rien ne brille. Ombres bleu nuit, réverbères et fenêtres froids, néons qui débordent
		-- sur les murs et le sol. L'orange ne reste qu'autour des vrais feux (forge, bougies, braseros).
		lumiere = {
			-- peu de lumière sans source (faux soleil = Brightness) : juste de quoi se déplacer
			Ambient = Color3.fromRGB(42, 46, 62),
			OutdoorAmbient = Color3.fromRGB(58, 64, 88),
			ColorShift_Top = Color3.fromRGB(20, 23, 38),
			ColorShift_Bottom = Color3.fromRGB(12, 20, 30),
			Brightness = 0.2,
			ExposureCompensation = 0,
			EnvironmentDiffuseScale = 0.3,
			FogColor = Color3.fromRGB(13, 16, 30), -- le lointain se fond dans le ciel
			FogStart = 25,
			FogEnd = 300,
		} :: { [string]: any },
		-- Même ciel, très sombre (tools/ciel_da.py)
		ciel = {
			SkyboxFt = "rbxassetid://93285584004100", SkyboxBk = "rbxassetid://93237520154005", SkyboxLf = "rbxassetid://95038135289767",
			SkyboxRt = "rbxassetid://127989994249039", SkyboxUp = "rbxassetid://116570351763253",
		} :: { [string]: any },
		bloom = { Intensity = 0.2, Size = 18, Threshold = 1.1 } :: { [string]: any },
		lampes = {
			-- lampadaires et lampes de rue : bleu-gris froid, atténué
			reverbere = Color3.fromRGB(186, 204, 232), forceReverbere = 4, forceApplique = 1.15, porteeReverbere = 1.5,
			ampoule = Color3.fromRGB(206, 220, 242), -- ampoule allumée : on doit voir d'où vient la lumière
			flaque = Color3.fromRGB(98, 104, 112), -- sa tache au sol
			fenetre = Color3.fromRGB(96, 103, 113), -- fenêtres, vitrines et liserés jaunes des immeubles
			rose = Color3.fromRGB(255, 84, 176), cyan = Color3.fromRGB(56, 208, 255), -- reflets des vitrines et des pubs
			forceNeon = 1.1, porteeNeon = 1.3,
		},
		centrePlace = Vector3.new(-2000, 100, 0),
		-- Statue : 4 projecteurs visibles (2 devant, 2 derrière), blanc chaud, serrés sur elle seule
		statue = { couleur = Color3.fromRGB(255, 232, 190), brillance = 3, portee = 26, angle = 58 },
		-- Décor retiré : lierre des murs et stand de vivres
		retires = { Lierre = true, Tige = true, Racine = true }, -- pièces de Nexus.Patine
		scenesRetirees = { "Habitants.Ravitaillement" },
		-- L'orange est remplacé par un dégradé par immeuble, du pied (bas) au toit (haut). Deux voisins
		-- n'ont pas le même. Il ne reste d'orange que les vraies flammes.
		degrades = {
			{ bas = Color3.fromRGB(226, 70, 160), haut = Color3.fromRGB(98, 58, 214) }, -- rose -> violet
			{ bas = Color3.fromRGB(56, 176, 226), haut = Color3.fromRGB(38, 62, 186) }, -- cyan -> bleu nuit
			{ bas = Color3.fromRGB(128, 74, 226), haut = Color3.fromRGB(40, 88, 206) }, -- violet -> bleu
			{ bas = Color3.fromRGB(64, 112, 232), haut = Color3.fromRGB(136, 66, 206) }, -- bleu -> violet
		},
		lieux = { Forge = 1, Dechetterie = 2, Boutique = 3, Portes = 4, Entrainement = 2 }, -- dégradé des lieux
		degrade = {
			neon = 0.62, pale = 0.34, -- fenêtres et liserés : force, puis part de gris clair (un néon pur fait plastique)
			mur = 0.55, saturationMur = 0.42, -- part de la couleur dans la teinte des murs, et sa saturation
			voileBas = 0.66, voileHaut = 0.84, -- transparence de la lueur posée sur les façades
			voileDiscret = 0.9, -- immeubles sans orange : juste assez pour ne pas être un bloc noir
		},
		-- Sol sali (couleur multipliée) : peinture blanche, puis trottoirs, bordures et chaussée
		sol = { peinture = Color3.fromRGB(160, 153, 138), pave = Color3.fromRGB(205, 198, 186) },
		affichesRetirees = { ["rbxassetid://111210528040886"] = true }, -- SOMA, jaune
		-- Passages piétons gardés (centre en X et Z, puis demi-longueur) ; tous les autres sont cachés.
		passages = {
			Vector3.new(-2010.9, 18.7, 12.6), Vector3.new(-1990.1, -18.6, 10.4), -- autour de la statue
			Vector3.new(-1962.1, 52.5, 8.5), Vector3.new(-2021.3, -83.1, 8.5), Vector3.new(-2092, 22, 5.5), -- une par rue
		},
		rayon = 170, -- studs autour du joueur au moment où l'aperçu s'allume
		salete = {
			bas = "rbxassetid://93026376311952", -- crasse au pied des murs
			coulures = "rbxassetid://92127745316119", -- sous les toits et les fenêtres
			tuile = 26, -- largeur d'une répétition (studs)
			hauteurBas = 7, hauteurToit = 9, hauteurFenetre = 4,
			transparenceBas = 0.1, transparenceToit = 0.05, transparenceFenetre = 0.3,
			facesAngle = 10, -- plaques autour d'un angle rond
		},
		-- Contour des bâtiments : plus léger que celui des persos (0 = plein, 1 = invisible)
		contour = { transparence = 0.3, nombre = 12, portee = 120 },
		arete = 0.13, -- épaisseur (studs) des arêtes tracées à l'encre : toits et coins
		parImage = 40, -- murs traités par image (évite l'à-coup)
	},

	Contour = { couleur = ENCRE, transparence = 0 },

	Persos = {
		vetement = Color3.fromRGB(112, 124, 165), -- teinte des habits des possédés
		peau = Color3.fromRGB(70, 75, 82),
		oeil = Vector3.new(0.2, 0.09, 0.06),
	},

	-- Lumière froide derrière les persos. `suit` : lampe qui reste du côté opposé à la caméra.
	ContreJour = {
		couleur = Color3.fromRGB(176, 208, 236),
		fond = { brillance = 7, portee = 58, angle = 100 }, -- spots posés (pièces « ContreJour »)
		suit = { brillance = 2.4, portee = 15, distance = 6, hauteur = 5 },
	},
	Enseignes = { brillance = 1.5, lumiere = 0.6, portee = 12 },

	-- Images lumineuses posées au sol ; elles pointent vers la caméra, comme un vrai reflet.
	Reflets = { image = "rbxassetid://75432425682032", largeur = 5.5, longueur = 17, brillance = 1.4, transparence = 0.45, hauteur = 0.06 },

	Pluie = { debit = 260, vitesse = 95, hauteur = 26, cote = 56, taille = 0.5, transparence = 0.72 },

	Combat = {
		-- Trois coups de l'épée (numéros dans Shared/Data/Swings) ; impact en secondes dans le clip.
		coups = {
			{ swing = 1, impact = 0.23, arret = 0.05, recul = 1.4 },
			{ swing = 2, impact = 0.23, arret = 0.05, recul = 1.4 },
			{ swing = 4, impact = 0.37, arret = 0.15, recul = 2.4, flash = true },
		},
		filLame = Vector2.new(0.57, 0.05), -- plaque cyan dans la lame : elle dépasse à peine et souligne les deux tranchants
		pause = 0.55, -- garde tenue après le dernier coup
		retour = 1.1, -- retour à la place de départ
		imagesPossedes = 15, -- images par seconde des possédés
		flash = 0.06, -- durée du flash noir et blanc
		trainee = { duree = 0.16, bord = 0.3, debut = 0.3 }, -- bord noir (studs) ; début sur la lame (0 garde, 1 pointe)
	},
}

return DAConfig
