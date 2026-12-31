--[[
	Riftborn : construction du Nexus (hub), d'après docs/NEXUS.md.

	À lancer par le MCP : execute_luau, contexte Edit (prendre le verrou Studio avant).
	Le script construit le modèle hors de Workspace puis remplace Workspace.Nexus. Pas de Terrain.
	Depuis le 2026-12-09, le Nexus est une ville basse cyberpunk et pauvre (plus une plateforme dans le
	vide) : sol d'asphalte, immeubles de bidonville tout autour, marché sur la place (docs/NEXUS.md § 1).

	Repère : centre C = (−2000, 100, 0), nord = −Z, sol des zones en y = 100 (haut des dalles).
	Les coordonnées des zones sont relatives à C (voir le plan de docs/NEXUS.md § 4).

	Repères de jeu (contrat du tour 4, docs/PARALLELE.md : ne pas renommer ni déplacer sans prévenir) :
	  Nexus.Jeu.PlayerSpawn                       Part invisible, tournée vers la fontaine
	  Nexus.Jeu.CibleCamera                       Cible et paramètres de l'orbite du titre
	  Nexus.Jeu.Portails.<id>.Zone / .Panneau      id = TempleGele, VilleEnvahie, NeoShibuya, CoeurDeLaFaille
	  Nexus.Jeu.Stations.<id>.Comptoir             id = Boutique, Forge, Dechetterie
	  Nexus.Jeu.Entrainement.Mannequins (Folder de Parts), Nexus.Jeu.Entrainement.Zone
	  Nexus.Ambiance                               même format que VilleEnvahie.Ambiance

	Tags d'animation (CollectionService), lus côté client par Controllers/NexusDecor.
	Posés sur une Part ou un Model (Model : animé autour de son pivot, ModelStreamingMode Atomic).
	Les axes sont ceux de la pièce (ou du pivot du Model), pas ceux du monde.
	  NexusTourne    rotation continue           Vitesse (°/s, 20), Axe ("X", "Y" ou "Z", "Y")
	  NexusFlotte    monte et descend            Amplitude (1), Periode (4 s)
	  NexusPulse     la lumière respire          Periode (2 s), Min (0,4)
	  NexusGresille  clignote et se décale       Frequence (0,3)
	  NexusTapis     avance en boucle            Vitesse (4), Longueur (10) : le long de son −Z, puis retour
	  NexusBalance   va-et-vient autour du pivot Angle (25°), Periode (6 s), Axe ("Y")
	  NexusGrue      cycle de grue (Model avec sous-Models Fleche > Crochet) Angle (°), Descente1, Descente2, Periode (26 s)
	Attribut commun facultatif : Phase (0 à 1), pour décaler des objets qui ont le même mouvement.

	Les grands éléments seront remplacés un à un par des modèles Blender (passes T2c.9 à T2c.14,
	docs/NEXUS.md § 8), sans toucher aux repères de Nexus.Jeu.
]]

-- Options (attributs de Workspace, posés avant le lancement) :
--   NexusTemoin = true  -> seulement le tronçon témoin (place, segment C→B, Forge), construit dans
--                          Workspace.NexusTemoin à 3 000 studs au sud du Nexus, qui n'est pas touché.
local TEMOIN = workspace:GetAttribute("NexusTemoin") == true
local NOM_MODELE = if TEMOIN then "NexusTemoin" else "Nexus"
local CENTRE_POS = Vector3.new(-2000, 100, if TEMOIN then 3000 else 0)
local GRAINE = 11

-- 0. PLAN (tour 10, lot N : l'Éclair) ----------------------------------------------------------
-- Le plan « l'Éclair » (docs/NEXUS.md § 4, dessin : tools/map/plan_nexus.py) : Grand-Rue en zigzag nord-sud,
-- statue au centre de la place ronde (en 0, 0), chaque lieu au bout de l'axe d'un segment.
-- Coordonnées relatives au centre C, en studs à l'échelle du joueur (R6 = 5 studs, 1 m ≈ 3 studs, cotes dans
-- PLAN.gabarit), X est, Z sud, sol en y = 0. Les autres sections ne font que lire PLAN.
--   rues   : { nom, points = { Vector2 (x, z) }, largeur (chaussée), trottoir (de chaque côté), genre = "rue" | "venelle" | "place" }
--            (une place : points = son contour, ou 1 point + rayon)
--   contour : la ville jouable (polygone) ; limite : sa boîte
--   ilots  : { centre = Vector2, taille = Vector2 (X, Z locaux), angle, genre, hauteur = { min, max }, facades = { Vector3 } }
--   lieux  : { centre = Vector3, angle, emprise = Vector2 (X, Z locaux) }
--   depart : { spawn, regard, cible = Vector3, orbitRayon, orbitHauteur }
-- Repère d'un îlot ou d'un lieu : CFrame.new(C + centre) * CFrame.Angles(0, angle, 0) (voir PLAN.repere) :
-- son −Z est la façade principale (angle 0 = façade au nord, π/2 = à l'ouest, −π/2 = à l'est, π = au sud).
-- Personne ne construit dans l'emprise d'un lieu ni sur une rue (largeur de chaussée plus trottoirs).
local PLAN = {}
-- PLAN:DEBUT (données générées par tools/map/plan_nexus.py : modifier le script, pas ce bloc)
PLAN.rues = {
	{ nom = "Grand-Rue", genre = "rue", largeur = 22, trottoir = 7, points = { Vector2.new(0.96, -106.07), Vector2.new(-37.98, -65.83), Vector2.new(0, 0), Vector2.new(52, 72), Vector2.new(-12, 138) } },
	{ nom = "Rue de la Fêlure", genre = "rue", largeur = 14, trottoir = 4, points = { Vector2.new(0, 0), Vector2.new(-55, 4), Vector2.new(-75, 22), Vector2.new(-118, 22) } },
	{ nom = "Impasse des Lanternes", genre = "venelle", largeur = 10, trottoir = 0, points = { Vector2.new(30, 40), Vector2.new(66, 16) } },
	{ nom = "Impasse du Linge", genre = "venelle", largeur = 10, trottoir = 0, points = { Vector2.new(-22, -38), Vector2.new(16, -60) } },
	{ nom = "Impasse des Cuves", genre = "venelle", largeur = 10, trottoir = 0, points = { Vector2.new(-60, 6), Vector2.new(-66, -34) } },
	{ nom = "Impasse du Bouilleur", genre = "venelle", largeur = 10, trottoir = 0, points = { Vector2.new(22, 104), Vector2.new(56, 132) } },
	{ nom = "Place de la Statue", genre = "place", largeur = 0, trottoir = 0, points = { Vector2.new(0, 0) }, rayon = 38 },
	{ nom = "Parvis du Terminal", genre = "place", largeur = 0, trottoir = 0, points = { Vector2.new(42.69, -62.91), Vector2.new(60.49, -81.31), Vector2.new(-25.74, -164.76), Vector2.new(-43.54, -146.36) } },
	{ nom = "Cour de la Forge", genre = "place", largeur = 0, trottoir = 0, points = { Vector2.new(-82.96, -31.43), Vector2.new(-17.59, -98.98), Vector2.new(-38.57, -119.28), Vector2.new(-103.94, -51.74) } },
	{ nom = "Cour du Marteau", genre = "place", largeur = 0, trottoir = 0, points = { Vector2.new(-103.94, -51.74), Vector2.new(-88.92, -67.26), Vector2.new(-98.91, -76.92), Vector2.new(-113.93, -61.4) } },
	{ nom = "Passage des Cuves", genre = "place", largeur = 0, trottoir = 0, points = { Vector2.new(-72.05, -30.62), Vector2.new(-64.06, -38.88), Vector2.new(-70.09, -44.72), Vector2.new(-78.09, -36.46) } },
	{ nom = "Seuil du Konbini", genre = "place", largeur = 0, trottoir = 0, points = { Vector2.new(36.24, 80.92), Vector2.new(61.67, 99.06), Vector2.new(90.86, 77.98), Vector2.new(65.42, 59.84) } },
	{ nom = "Seuil de la Casse", genre = "place", largeur = 0, trottoir = 0, points = { Vector2.new(-39.32, 108.72), Vector2.new(-55.75, 125.66), Vector2.new(1.68, 181.35), Vector2.new(18.11, 164.41) } },
	{ nom = "Seuil de la Cour", genre = "place", largeur = 0, trottoir = 0, points = { Vector2.new(-116, 11), Vector2.new(-138.6, 11), Vector2.new(-138.6, 33), Vector2.new(-116, 33) } },
}
PLAN.lieux = {
	Fontaine = { centre = Vector3.new(0, 0, 0), angle = math.pi, emprise = Vector2.new(22, 22) },
	Portes = { centre = Vector3.new(37.1, 0, -143.4), angle = 2.3726, emprise = Vector2.new(124, 56) },
	Forge = { centre = Vector3.new(-87.6, 0, -116.6), angle = -2.3398, emprise = Vector2.new(72, 66) },
	Boutique = { centre = Vector3.new(86.5, 0, 102.6), angle = 0.6255, emprise = Vector2.new(60, 34) },
	Casse = { centre = Vector3.new(-49.6, 0, 176.8), angle = -0.7700, emprise = Vector2.new(84, 64) },
	Entrainement = { centre = Vector3.new(-171, 0, 22), angle = -math.pi / 2, emprise = Vector2.new(64, 64) },
}
-- genre "Coeur" = cœur d'îlot sans façade (blocs bas vus d'en haut) ; "Lointain" = hors de la ville jouable
PLAN.ilots = {
	{ centre = Vector2.new(-32.45, -124.5), taille = Vector2.new(12, 36.86), angle = -2.3398, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0.72, 0, 0.7), Vector3.new(0.7, 0, -0.72) } },
	{ centre = Vector2.new(17.65, -76.01), taille = Vector2.new(12, 28.99), angle = 0.8018, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(-0.72, 0, -0.7), Vector3.new(0.7, 0, -0.72) } },
	{ centre = Vector2.new(3.25, -70.47), taille = Vector2.new(12, 16), angle = 0.8018, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(-0.72, 0, -0.7), Vector3.new(0.72, 0, 0.7) } },
	{ centre = Vector2.new(-48.88, -31.89), taille = Vector2.new(19.91, 16), angle = -1.0475, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(0.87, 0, -0.5) } },
	{ centre = Vector2.new(-9.72, 59.12), taille = Vector2.new(20.46, 42.19), angle = -0.9453, genre = "Commerce", hauteur = { 31, 50 }, facades = {  } },
	{ centre = Vector2.new(6.3, 67.56), taille = Vector2.new(12, 32.1), angle = -0.9453, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(0.81, 0, -0.59) } },
	{ centre = Vector2.new(72.27, 30.72), taille = Vector2.new(18.43, 40.39), angle = 2.1963, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(-0.81, 0, 0.59), Vector3.new(-0.59, 0, -0.81) } },
	{ centre = Vector2.new(-15.38, 93.51), taille = Vector2.new(32.69, 24), angle = -2.3408, genre = "Habitat", hauteur = { 40, 69 }, facades = {  } },
	{ centre = Vector2.new(34.16, 142.92), taille = Vector2.new(26.66, 36.33), angle = 0.8008, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.72, 0, -0.7) } },
	{ centre = Vector2.new(21.02, 157.1), taille = Vector2.new(12, 31.21), angle = 0.8008, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(-0.7, 0, 0.72) } },
	{ centre = Vector2.new(-42.03, 28.72), taille = Vector2.new(12, 28.39), angle = 0.0726, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(-0.07, 0, -1) } },
	{ centre = Vector2.new(-84.17, -10.25), taille = Vector2.new(16.3, 31.41), angle = -2.4088, genre = "Habitat", hauteur = { 40, 69 }, facades = {  } },
	{ centre = Vector2.new(-60.63, 35.16), taille = Vector2.new(22.06, 16), angle = 0.7328, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(-0.67, 0, -0.74) } },
	{ centre = Vector2.new(-100.39, 2.6), taille = Vector2.new(18.78, 16), angle = -math.pi, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-122.16, -6.34), taille = Vector2.new(24.76, 33.88), angle = -math.pi, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(-85.16, 50.85), taille = Vector2.new(20.31, 30.89), angle = 0, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-106.87, 51.11), taille = Vector2.new(23.13, 35.42), angle = 0, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-124.44, 57.04), taille = Vector2.new(12, 41.28), angle = 0, genre = "Habitat", hauteur = { 40, 69 }, facades = {  } },
	{ centre = Vector2.new(50.55, 9.59), taille = Vector2.new(19.93, 16), angle = -2.5536, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(0.55, 0, 0.83) } },
	{ centre = Vector2.new(64.87, -16.14), taille = Vector2.new(32.44, 42.94), angle = -2.5536, genre = "Commerce", hauteur = { 31, 50 }, facades = {  } },
	{ centre = Vector2.new(21.36, -47.04), taille = Vector2.new(20.12, 16), angle = 0.5248, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(-0.5, 0, -0.87) } },
	{ centre = Vector2.new(-98.91, -29.61), taille = Vector2.new(26.48, 24), angle = -0.7690, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0.7, 0, -0.72) }, avant = { centre = Vector2.new(-94.15, -40.69), taille = Vector2.new(26.48, 39.89), angle = -1.4219, genre = "Habitat", hauteur = { 40, 69 }, facades = {  } } },
	{ centre = Vector2.new(-45.31, -157.05), taille = Vector2.new(24.91, 16), angle = -2.3398, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.72, 0, 0.7) } },
	{ centre = Vector2.new(-36.76, -187.58), taille = Vector2.new(18.86, 40.18), angle = -2.3398, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0.72, 0, 0.7) } },
	{ centre = Vector2.new(86.79, -84.77), taille = Vector2.new(24.97, 40.15), angle = 2.3726, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.72, 0, -0.7) } },
	{ centre = Vector2.new(67.85, -58.9), taille = Vector2.new(17.97, 38.34), angle = 0.8018, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.72, 0, -0.7) } },
	{ centre = Vector2.new(51.42, -49.36), taille = Vector2.new(18.59, 24), angle = 0.8018, genre = "Commerce", hauteur = { 31, 50 }, facades = {  } },
	{ centre = Vector2.new(-56.93, -45.84), taille = Vector2.new(12, 16), angle = -1.0475, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0.87, 0, -0.5), Vector3.new(-0.87, 0, 0.5) }, avant = { centre = Vector2.new(-62.55, -51.61), taille = Vector2.new(12, 16), angle = -0.6305, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0.59, 0, -0.81) } } },
	{ centre = Vector2.new(84.88, 55.66), taille = Vector2.new(26.82, 24), angle = 2.5221, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.58, 0, 0.81) } },
	{ centre = Vector2.new(23.87, 182.46), taille = Vector2.new(17.89, 32.01), angle = 0.8008, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(-0.72, 0, -0.7) } },
	{ centre = Vector2.new(-80.77, 128.18), taille = Vector2.new(24.4, 35.05), angle = -0.7700, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.72, 0, 0.7) } },
	{ centre = Vector2.new(-61.62, 106), taille = Vector2.new(20.07, 28.4), angle = -2.3408, genre = "Industrie", hauteur = { 22, 31 }, facades = {  } },
	{ centre = Vector2.new(-50.16, 92.86), taille = Vector2.new(14.75, 36.25), angle = -2.3408, genre = "Industrie", hauteur = { 22, 31 }, facades = {  } },
	{ centre = Vector2.new(-21.97, -209.02), taille = Vector2.new(30.55, 43.36), angle = -2.3398, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0.72, 0, 0.7) } },
	{ centre = Vector2.new(3.89, -224.62), taille = Vector2.new(27.83, 33.9), angle = -2.3398, genre = "Habitat", hauteur = { 40, 69 }, facades = {  } },
	{ centre = Vector2.new(31.98, -215.6), taille = Vector2.new(18.63, 33.83), angle = 2.3726, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.7, 0, 0.72) } },
	{ centre = Vector2.new(47.91, -197.01), taille = Vector2.new(30.13, 27.27), angle = 2.3726, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.7, 0, 0.72) } },
	{ centre = Vector2.new(70.18, -177.85), taille = Vector2.new(28.52, 36.71), angle = 2.3726, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.7, 0, 0.72) } },
	{ centre = Vector2.new(88.15, -157.48), taille = Vector2.new(25.65, 32.44), angle = 2.3726, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.7, 0, 0.72) } },
	{ centre = Vector2.new(104.67, -141.95), taille = Vector2.new(19.69, 29.1), angle = 2.3726, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.7, 0, 0.72) } },
	{ centre = Vector2.new(126.17, -126.27), taille = Vector2.new(33.02, 38.46), angle = 2.3726, genre = "Habitat", hauteur = { 40, 69 }, facades = {  } },
	{ centre = Vector2.new(113.25, -99.49), taille = Vector2.new(15.59, 43.71), angle = 0.8018, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.72, 0, -0.7) } },
	{ centre = Vector2.new(-116.07, -71.27), taille = Vector2.new(30.17, 16), angle = -2.3398, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.72, 0, 0.7), Vector3.new(0.7, 0, -0.72) }, avant = { centre = Vector2.new(-108.38, -68.96), taille = Vector2.new(30.17, 16), angle = -1.0475, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.87, 0, -0.5) } } },
	{ centre = Vector2.new(-129.16, -84.49), taille = Vector2.new(20.61, 29.37), angle = -0.7690, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.7, 0, -0.72) }, avant = { centre = Vector2.new(-126.86, -87.61), taille = Vector2.new(20.61, 29.37), angle = -1.0475, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.87, 0, -0.5) } } },
	{ centre = Vector2.new(-149.58, -96.46), taille = Vector2.new(25.12, 40.6), angle = -0.7690, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.7, 0, -0.72) }, avant = { centre = Vector2.new(-144.01, -104.12), taille = Vector2.new(25.12, 40.6), angle = -1.0475, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.87, 0, -0.5) } } },
	{ centre = Vector2.new(-164.15, -117.93), taille = Vector2.new(25.2, 29.94), angle = -0.7690, genre = "Industrie", hauteur = { 22, 31 }, facades = {  }, avant = { centre = Vector2.new(-151.1, -129.07), taille = Vector2.new(25.2, 29.94), angle = -1.0475, genre = "Industrie", hauteur = { 22, 31 }, facades = {  } } },
	{ centre = Vector2.new(-138.96, -138.5), taille = Vector2.new(31.39, 35.88), angle = -2.3398, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.72, 0, 0.7) }, avant = { centre = Vector2.new(-126.38, -147.99), taille = Vector2.new(31.39, 35.88), angle = -2.6183, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.5, 0, 0.87) } } },
	{ centre = Vector2.new(-118.08, -159.49), taille = Vector2.new(27.36, 35.1), angle = -2.3398, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.72, 0, 0.7) }, avant = { centre = Vector2.new(-100.74, -162.33), taille = Vector2.new(27.36, 35.1), angle = -2.6183, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.5, 0, 0.87) } } },
	{ centre = Vector2.new(-103.92, -179.6), taille = Vector2.new(20.78, 42.63), angle = -2.3398, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.72, 0, 0.7) }, avant = { centre = Vector2.new(-81.77, -177.62), taille = Vector2.new(20.78, 42.63), angle = -2.6183, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.5, 0, 0.87) } } },
	{ centre = Vector2.new(-64.84, -184.39), taille = Vector2.new(15.31, 31.43), angle = -2.6183, genre = "Industrie", hauteur = { 22, 31 }, facades = {  } },
	{ centre = Vector2.new(121.64, 67.2), taille = Vector2.new(32.15, 35.62), angle = 2.1963, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.81, 0, 0.59) } },
	{ centre = Vector2.new(137.85, 86.61), taille = Vector2.new(18.31, 39.18), angle = 2.1963, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(-0.81, 0, 0.59) } },
	{ centre = Vector2.new(121.42, 119.13), taille = Vector2.new(25.14, 28.89), angle = 0.6255, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(-0.59, 0, -0.81) } },
	{ centre = Vector2.new(103.08, 137.98), taille = Vector2.new(26.66, 33.98), angle = 0.6255, genre = "Commerce", hauteur = { 31, 50 }, facades = { Vector3.new(-0.59, 0, -0.81) } },
	{ centre = Vector2.new(83.72, 150.42), taille = Vector2.new(19.3, 37.48), angle = 0.6255, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(-0.59, 0, -0.81) } },
	{ centre = Vector2.new(15.91, 203.13), taille = Vector2.new(20.99, 37.91), angle = 0.8008, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(-0.72, 0, -0.7) } },
	{ centre = Vector2.new(-2.58, 222.55), taille = Vector2.new(32.64, 38.41), angle = 0.8008, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(-0.72, 0, -0.7) } },
	{ centre = Vector2.new(-24.65, 238.71), taille = Vector2.new(21.29, 29.21), angle = 0.8008, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(-0.72, 0, -0.7) } },
	{ centre = Vector2.new(-42.38, 256.65), taille = Vector2.new(29.16, 28.74), angle = 0.8008, genre = "Industrie", hauteur = { 22, 31 }, facades = {  } },
	{ centre = Vector2.new(-65.12, 241.72), taille = Vector2.new(22.29, 42.02), angle = -0.7700, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.7, 0, -0.72) } },
	{ centre = Vector2.new(-77.29, 221.75), taille = Vector2.new(22.99, 36.29), angle = -0.7700, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.7, 0, -0.72) } },
	{ centre = Vector2.new(-97.71, 205.18), taille = Vector2.new(29.41, 34.93), angle = -0.7700, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.7, 0, -0.72) } },
	{ centre = Vector2.new(-118.51, 190.32), taille = Vector2.new(21.15, 42.55), angle = -0.7700, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.7, 0, -0.72) } },
	{ centre = Vector2.new(-113.14, 147.75), taille = Vector2.new(23.64, 38.88), angle = -2.3408, genre = "Industrie", hauteur = { 22, 31 }, facades = { Vector3.new(0.72, 0, 0.7) } },
	{ centre = Vector2.new(-146.9, 72.29), taille = Vector2.new(30.2, 33.78), angle = 0, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-175.39, 73.48), taille = Vector2.new(26.78, 30.17), angle = 0, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-198.91, 76.46), taille = Vector2.new(20.25, 38.12), angle = 0, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-216.43, 78.73), taille = Vector2.new(14.78, 42.66), angle = 0, genre = "Habitat", hauteur = { 40, 69 }, facades = {  } },
	{ centre = Vector2.new(-224.69, 40.48), taille = Vector2.new(33.44, 34.57), angle = -math.pi / 2, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-223.54, 8.54), taille = Vector2.new(30.45, 36.29), angle = -math.pi / 2, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-221.29, -18.77), taille = Vector2.new(24.16, 27.77), angle = -math.pi / 2, genre = "Habitat", hauteur = { 40, 69 }, facades = {  } },
	{ centre = Vector2.new(-197.01, -29.72), taille = Vector2.new(18.38, 34.64), angle = -math.pi, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-174.7, -25.17), taille = Vector2.new(26.24, 27.53), angle = -math.pi, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-150.48, -26.91), taille = Vector2.new(22.21, 31.03), angle = -math.pi, genre = "Habitat", hauteur = { 40, 69 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-251, 21.37), taille = Vector2.new(8, 48), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-243, -22.63), taille = Vector2.new(8, 24), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-239, 69.37), taille = Vector2.new(16, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-223, -38.63), taille = Vector2.new(32, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-219, -46.63), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-191, -54.63), taille = Vector2.new(48, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-159, -46.63), taille = Vector2.new(48, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-159, 97.37), taille = Vector2.new(48, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-171, -114.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-159, -150.63), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-143, -54.63), taille = Vector2.new(48, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-151, -78.63), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-147, -66.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-135, 165.37), taille = Vector2.new(32, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-139, 177.37), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-131, -62.63), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-139, 149.37), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-127, -38.63), taille = Vector2.new(16, 24), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-127, 97.37), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-119, 89.37), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-111, 81.37), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-107, 121.37), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-87, 73.37), taille = Vector2.new(48, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-99, 113.37), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-91, 105.37), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-87, 97.37), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-112.95, -48.76), taille = Vector2.new(19.5, 16), angle = -0.7690, genre = "Coeur", hauteur = { 31, 40 }, facades = {  }, avant = { centre = Vector2.new(-79, -62.63), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } } },
	{ centre = Vector2.new(-79, 85.37), taille = Vector2.new(16, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-51, 57.37), taille = Vector2.new(40, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-55, 65.37), taille = Vector2.new(32, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-47, -14.63), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-39, 49.37), taille = Vector2.new(32, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-43, 73.37), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-35, 81.37), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(-23, 41.37), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(21, -246.63), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(33, -238.63), taille = Vector2.new(32, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(37, -34.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(41, 201.37), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(61, 173.37), taille = Vector2.new(40, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(49, 185.37), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(61, 161.37), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(61, -218.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(61, 149.37), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(69, -210.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(85, -34.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(97, -62.63), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(93, -18.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(101, 5.37), taille = Vector2.new(24, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(105, 33.37), taille = Vector2.new(32, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(101, -178.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(105, -70.63), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(101, -10.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(109, 21.37), taille = Vector2.new(24, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(109, 41.37), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(109, -170.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(117, -162.63), taille = Vector2.new(8, 16), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(137, -102.63), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(137, 137.37), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(153, 105.37), taille = Vector2.new(32, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(149, 113.37), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(145, 129.37), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(157, 97.37), taille = Vector2.new(24, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(153, 121.37), taille = Vector2.new(16, 8), angle = 0, genre = "Coeur", hauteur = { 31, 40 }, facades = {  } },
	{ centre = Vector2.new(367.69, -149.8), taille = Vector2.new(53.51, 45.48), angle = 1.9577, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.93, 0, 0.38) } },
	{ centre = Vector2.new(371.93, 241.12), taille = Vector2.new(37.51, 31.89), angle = 0.9956, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.84, 0, -0.54) } },
	{ centre = Vector2.new(348.31, 339.07), taille = Vector2.new(39.84, 33.86), angle = 0.7988, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.72, 0, -0.7) } },
	{ centre = Vector2.new(128.97, -255.44), taille = Vector2.new(46.51, 39.54), angle = 2.6740, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.45, 0, 0.89) } },
	{ centre = Vector2.new(94.21, -333.97), taille = Vector2.new(55.04, 46.78), angle = 2.8666, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.27, 0, 0.96) } },
	{ centre = Vector2.new(244.19, -194.21), taille = Vector2.new(54.22, 46.09), angle = 2.2427, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.78, 0, 0.62) } },
	{ centre = Vector2.new(149.03, 205.22), taille = Vector2.new(45.3, 38.5), angle = 0.6281, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.59, 0, -0.81) } },
	{ centre = Vector2.new(42.82, 275.15), taille = Vector2.new(43.86, 37.28), angle = 0.1544, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.15, 0, -0.99) } },
	{ centre = Vector2.new(294.71, -380.67), taille = Vector2.new(46.68, 39.68), angle = 2.4828, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.61, 0, 0.79) } },
	{ centre = Vector2.new(272.58, 196.2), taille = Vector2.new(40.12, 34.1), angle = 0.9469, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.81, 0, -0.58) } },
	{ centre = Vector2.new(298.67, 260.69), taille = Vector2.new(36.73, 31.22), angle = 0.8532, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.75, 0, -0.66) } },
	{ centre = Vector2.new(-105.48, 284.64), taille = Vector2.new(37.59, 31.95), angle = -0.3549, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.35, 0, -0.94) } },
	{ centre = Vector2.new(-386.75, -234.57), taille = Vector2.new(50.61, 43.02), angle = -2.1160, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.86, 0, 0.52) } },
	{ centre = Vector2.new(-188.59, -362.45), taille = Vector2.new(52.3, 44.46), angle = -2.6618, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.46, 0, 0.89) } },
	{ centre = Vector2.new(3.85, -331.02), taille = Vector2.new(40.81, 34.69), angle = 3.1300, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.01, 0, 1) } },
	{ centre = Vector2.new(-271.66, -387.26), taille = Vector2.new(34.83, 29.61), angle = -2.5299, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.57, 0, 0.82) } },
	{ centre = Vector2.new(-214.53, -158.74), taille = Vector2.new(36.69, 31.19), angle = -2.2078, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.8, 0, 0.59) } },
	{ centre = Vector2.new(234.24, 169.63), taille = Vector2.new(49.97, 42.48), angle = 0.9440, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.81, 0, -0.59) } },
	{ centre = Vector2.new(322.93, 166.76), taille = Vector2.new(36.88, 31.35), angle = 1.0941, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.89, 0, -0.46) } },
	{ centre = Vector2.new(-274.36, -126.18), taille = Vector2.new(45.55, 38.72), angle = -2.0019, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.91, 0, 0.42) } },
	{ centre = Vector2.new(-196.28, -221.11), taille = Vector2.new(50.42, 42.86), angle = -2.4156, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.66, 0, 0.75) } },
	{ centre = Vector2.new(-282.24, -329.22), taille = Vector2.new(42.95, 36.51), angle = -2.4329, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.65, 0, 0.76) } },
	{ centre = Vector2.new(-312.45, 359.87), taille = Vector2.new(37.81, 32.14), angle = -0.7150, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.66, 0, -0.76) } },
	{ centre = Vector2.new(-344.56, 208.03), taille = Vector2.new(39.29, 33.39), angle = -1.0276, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.86, 0, -0.52) } },
	{ centre = Vector2.new(-67.77, -347.45), taille = Vector2.new(37.01, 31.46), angle = -2.9490, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.19, 0, 0.98) } },
	{ centre = Vector2.new(294.17, -226.35), taille = Vector2.new(53.95, 45.86), angle = 2.2266, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.79, 0, 0.61) } },
	{ centre = Vector2.new(232.39, -118.11), taille = Vector2.new(50.13, 42.61), angle = 2.0410, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.89, 0, 0.45) } },
	{ centre = Vector2.new(296.7, 364.36), taille = Vector2.new(41.05, 34.89), angle = 0.6834, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.63, 0, -0.78) } },
	{ centre = Vector2.new(253.41, 36.61), taille = Vector2.new(54.42, 46.26), angle = 1.4273, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.99, 0, -0.14) } },
	{ centre = Vector2.new(66.9, -283.98), taille = Vector2.new(48.61, 41.32), angle = 2.9102, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.23, 0, 0.97) } },
	{ centre = Vector2.new(387.2, 62.96), taille = Vector2.new(45.26, 38.47), angle = 1.4096, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.99, 0, -0.16) } },
	{ centre = Vector2.new(150.96, 258.92), taille = Vector2.new(42.9, 36.46), angle = 0.5279, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.5, 0, -0.86) } },
	{ centre = Vector2.new(-86.34, -257.2), taille = Vector2.new(42.77, 36.36), angle = -2.8177, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.32, 0, 0.95) } },
	{ centre = Vector2.new(176.3, -22.09), taille = Vector2.new(46.02, 39.12), angle = 1.6955, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.99, 0, 0.12) } },
	{ centre = Vector2.new(305.42, -35.8), taille = Vector2.new(40.24, 34.2), angle = 1.6875, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.99, 0, 0.12) } },
	{ centre = Vector2.new(-334.29, -265.85), taille = Vector2.new(38.45, 32.69), angle = -2.2426, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.78, 0, 0.62) } },
	{ centre = Vector2.new(326.65, -292.17), taille = Vector2.new(48.34, 41.09), angle = 2.3005, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.75, 0, 0.67) } },
	{ centre = Vector2.new(-328.5, 140.8), taille = Vector2.new(41.79, 35.52), angle = -1.1659, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.92, 0, -0.39) } },
	{ centre = Vector2.new(245.51, -297.55), taille = Vector2.new(52.53, 44.65), angle = 2.4517, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.64, 0, 0.77) } },
	{ centre = Vector2.new(224.19, 303.02), taille = Vector2.new(39.11, 33.24), angle = 0.6370, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.59, 0, -0.8) } },
	{ centre = Vector2.new(-270.28, -219.27), taille = Vector2.new(49.66, 42.21), angle = -2.2524, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.78, 0, 0.63) } },
	{ centre = Vector2.new(206.32, 106.89), taille = Vector2.new(40.9, 34.77), angle = 1.0928, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.89, 0, -0.46) } },
	{ centre = Vector2.new(-222.03, 239.07), taille = Vector2.new(43.63, 37.09), angle = -0.7485, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.68, 0, -0.73) } },
	{ centre = Vector2.new(-351.21, -342.46), taille = Vector2.new(48.25, 41.01), angle = -2.3436, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.72, 0, 0.7) } },
	{ centre = Vector2.new(-378.01, 94.18), taille = Vector2.new(40.8, 34.68), angle = -1.3266, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.97, 0, -0.24) } },
	{ centre = Vector2.new(185.13, 349.66), taille = Vector2.new(48.41, 41.15), angle = 0.4869, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.47, 0, -0.88) } },
	{ centre = Vector2.new(334.62, 227.88), taille = Vector2.new(36.37, 30.91), angle = 0.9729, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.83, 0, -0.56) } },
	{ centre = Vector2.new(86.7, 310.99), taille = Vector2.new(44.2, 37.57), angle = 0.2719, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.27, 0, -0.96) } },
	{ centre = Vector2.new(-173.93, -308.88), taille = Vector2.new(40.07, 34.06), angle = -2.6288, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.49, 0, 0.87) } },
	{ centre = Vector2.new(-256.35, 153.79), taille = Vector2.new(53.74, 45.68), angle = -1.0304, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.86, 0, -0.51) } },
	{ centre = Vector2.new(143, -192.77), taille = Vector2.new(37.29, 31.7), angle = 2.5033, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.6, 0, 0.8) } },
	{ centre = Vector2.new(-8.16, 345.66), taille = Vector2.new(54.2, 46.07), angle = -0.0236, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.02, 0, -1) } },
	{ centre = Vector2.new(167.73, -323.73), taille = Vector2.new(55.52, 47.19), angle = 2.6636, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.46, 0, 0.89) } },
	{ centre = Vector2.new(181.41, -225.49), taille = Vector2.new(36.71, 31.21), angle = 2.4641, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.63, 0, 0.78) } },
	{ centre = Vector2.new(-222.43, 320.05), taille = Vector2.new(37.64, 31.99), angle = -0.6074, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.57, 0, -0.82) } },
	{ centre = Vector2.new(-292.7, 64.06), taille = Vector2.new(36.44, 30.97), angle = -1.3553, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.98, 0, -0.21) } },
	{ centre = Vector2.new(-219.13, -106.17), taille = Vector2.new(36.7, 31.19), angle = -2.0220, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.9, 0, 0.44) } },
	{ centre = Vector2.new(-148.05, 317.5), taille = Vector2.new(35.93, 30.54), angle = -0.4363, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.42, 0, -0.91) } },
	{ centre = Vector2.new(-385.01, 329.73), taille = Vector2.new(49.28, 41.89), angle = -0.8626, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.76, 0, -0.65) } },
	{ centre = Vector2.new(20.04, 390.51), taille = Vector2.new(34.08, 28.97), angle = 0.0513, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.05, 0, -1) } },
	{ centre = Vector2.new(382.45, 165.4), taille = Vector2.new(47.08, 40.02), angle = 1.1626, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.92, 0, -0.4) } },
	{ centre = Vector2.new(305.14, -114.16), taille = Vector2.new(47.82, 40.65), angle = 1.9288, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.94, 0, 0.35) } },
	{ centre = Vector2.new(115.99, 366.01), taille = Vector2.new(55.83, 47.46), angle = 0.3069, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.3, 0, -0.95) } },
	{ centre = Vector2.new(-267.24, 264.17), taille = Vector2.new(48.93, 41.59), angle = -0.7912, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.71, 0, -0.7) } },
	{ centre = Vector2.new(267.2, 95.42), taille = Vector2.new(37.28, 31.69), angle = 1.2278, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.94, 0, -0.34) } },
	{ centre = Vector2.new(247.73, -27.89), taille = Vector2.new(51.64, 43.89), angle = 1.6829, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.99, 0, 0.11) } },
	{ centre = Vector2.new(-137.28, 374.26), taille = Vector2.new(35.47, 30.15), angle = -0.3516, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.34, 0, -0.94) } },
	{ centre = Vector2.new(-341.96, -65.25), taille = Vector2.new(37.75, 32.09), angle = -1.7593, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.98, 0, 0.19) } },
	{ centre = Vector2.new(387.58, -361.35), taille = Vector2.new(53.26, 45.27), angle = 2.3212, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.73, 0, 0.68) } },
	{ centre = Vector2.new(-343.41, -6.84), taille = Vector2.new(54.68, 46.48), angle = -1.5907, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(1, 0, 0.02) } },
	{ centre = Vector2.new(-339.75, -180.55), taille = Vector2.new(45.74, 38.88), angle = -2.0593, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.88, 0, 0.47) } },
	{ centre = Vector2.new(237.55, 242.58), taille = Vector2.new(36.13, 30.71), angle = 0.7749, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.7, 0, -0.71) } },
	{ centre = Vector2.new(-190.04, 180.73), taille = Vector2.new(40.81, 34.69), angle = -0.8105, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.72, 0, -0.69) } },
	{ centre = Vector2.new(-329.26, -123.18), taille = Vector2.new(35.69, 30.33), angle = -1.9288, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.94, 0, 0.35) } },
	{ centre = Vector2.new(383.03, -38.5), taille = Vector2.new(35.69, 30.34), angle = 1.6710, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.99, 0, 0.1) } },
	{ centre = Vector2.new(-349.14, 289.33), taille = Vector2.new(40.9, 34.77), angle = -0.8788, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.77, 0, -0.64) } },
	{ centre = Vector2.new(-390.1, -384.65), taille = Vector2.new(38.02, 32.32), angle = -2.3492, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.71, 0, 0.7) } },
	{ centre = Vector2.new(-108.81, -320.08), taille = Vector2.new(35.75, 30.39), angle = -2.8139, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.32, 0, 0.95) } },
	{ centre = Vector2.new(-290.25, -36.42), taille = Vector2.new(47.99, 40.79), angle = -1.6956, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.99, 0, 0.12) } },
	{ centre = Vector2.new(-61.8, 383.69), taille = Vector2.new(36.25, 30.81), angle = -0.1597, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.16, 0, -0.99) } },
	{ centre = Vector2.new(172.25, 153.27), taille = Vector2.new(37.64, 32), angle = 0.8436, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.75, 0, -0.66) } },
	{ centre = Vector2.new(308.52, 103.96), taille = Vector2.new(45.54, 38.71), angle = 1.2458, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.95, 0, -0.32) } },
	{ centre = Vector2.new(201.38, -378.77), taille = Vector2.new(43.25, 36.76), angle = 2.6529, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.47, 0, 0.88) } },
	{ centre = Vector2.new(120.89, -374.66), taille = Vector2.new(34.08, 28.97), angle = 2.8295, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.31, 0, 0.95) } },
	{ centre = Vector2.new(-375.65, 158.07), taille = Vector2.new(41.24, 35.05), angle = -1.1725, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(0.92, 0, -0.39) } },
	{ centre = Vector2.new(351.35, 121.41), taille = Vector2.new(40.81, 34.69), angle = 1.2381, genre = "Lointain", hauteur = { 110, 230 }, facades = { Vector3.new(-0.95, 0, -0.33) } },
}
PLAN.depart = {
	spawn = Vector3.new(-6.8, 0, 26.1),
	regard = Vector3.new(0, 0, 0),
	cible = Vector3.new(0, 14, 0),
	orbitRayon = 100,
	orbitHauteur = 75,
}
PLAN.trottoir = 7 -- trottoir de la Grand-Rue (chaque rue porte aussi le sien : rue.trottoir)
PLAN.gabarit = { rdc = 12, etage = 9.5, porte = Vector2.new(3, 7), auvent = 9, comptoir = 3, fenetre = Vector2.new(4, 5), allege = 3, marche = Vector2.new(0.6, 1), fourgon = Vector2.new(15, 7), lampadaire = 15 } -- studs (R6 = 5)
PLAN.limite = { min = Vector2.new(-255, -258.63), max = Vector2.new(172.11, 281) } -- ville jouable
PLAN.contour = { Vector2.new(-153.54, -62), Vector2.new(-203, -62), Vector2.new(-222.9, -58.04), Vector2.new(-239.77, -46.77), Vector2.new(-251.04, -29.9), Vector2.new(-255, -10), Vector2.new(-255, 54), Vector2.new(-251.04, 73.9), Vector2.new(-239.77, 90.77), Vector2.new(-222.9, 102.04), Vector2.new(-203, 106), Vector2.new(-139, 106), Vector2.new(-119.1, 102.04), Vector2.new(-102.23, 90.77), Vector2.new(-98.38, 85), Vector2.new(-89.9, 85), Vector2.new(-139.36, 134.34), Vector2.new(-150.37, 151.38), Vector2.new(-154.02, 171.33), Vector2.new(-149.76, 191.17), Vector2.new(-138.23, 207.87), Vector2.new(-77.92, 266.34), Vector2.new(-60.88, 277.35), Vector2.new(-40.92, 281), Vector2.new(-21.09, 276.74), Vector2.new(-4.39, 265.21), Vector2.new(40.16, 219.26), Vector2.new(62.92, 189.03), Vector2.new(84.13, 184.54), Vector2.new(102.58, 176.1), Vector2.new(151.22, 140.97), Vector2.new(165.03, 126.11), Vector2.new(172.11, 107.1), Vector2.new(171.37, 86.82), Vector2.new(162.93, 68.37), Vector2.new(143.02, 40.81), Vector2.new(122.77, 24.99), Vector2.new(121.84, 2.29), Vector2.new(112.34, -18.03), Vector2.new(89.45, -36.46), Vector2.new(138.49, -84.24), Vector2.new(149.49, -101.3), Vector2.new(153.12, -121.26), Vector2.new(148.83, -141.09), Vector2.new(137.29, -157.77), Vector2.new(48.18, -244), Vector2.new(31.13, -255), Vector2.new(11.17, -258.63), Vector2.new(-8.67, -254.35), Vector2.new(-25.35, -242.8), Vector2.new(-56.69, -210.41), Vector2.new(-73.68, -211.53), Vector2.new(-92.89, -205.02), Vector2.new(-155.26, -169.04), Vector2.new(-170.52, -155.66), Vector2.new(-179.5, -137.47), Vector2.new(-180.83, -117.22), Vector2.new(-174.32, -98.01) } -- contour de la ville jouable (au-delà : ville lointaine)
-- PLAN:FIN
-- Tronçon témoin : la place, le segment C→B et la Forge (et ce qui les borde).
function PLAN.dansTemoin(x: number, z: number): boolean
	if not TEMOIN then
		return true
	end
	if x * x + z * z < 80 * 80 then
		return true
	end
	local p, b = Vector2.new(x, z), Vector2.new(PLAN.lieux.Forge.centre.X, PLAN.lieux.Forge.centre.Z)
	local t = math.clamp(p:Dot(b) / b:Dot(b), 0, 1)
	return (p - b * t).Magnitude < 72
end
function PLAN.repere(e): CFrame
	local c = e.centre
	local pos = if typeof(c) == "Vector2" then Vector3.new(c.X, 0, c.Y) else c
	return CFrame.new(CENTRE_POS + pos) * CFrame.Angles(0, e.angle, 0)
end

-- Plan : tirage principal. Détails : tirage à part, pour que le plan reste le même
-- quand on ajoute ou change un détail.
local rng = Random.new(GRAINE)
local function r(a: number, b: number): number
	return rng:NextNumber(a, b)
end
local rngD = Random.new(GRAINE * 101)
local function dr(a: number, b: number): number
	return rngD:NextNumber(a, b)
end
local function dchance(p: number): boolean
	return rngD:NextNumber() < p
end
-- Tirages retirés du décor (anciennes dalles, marquages, flaques) : consommés quand même,
-- pour que le reste du décor reste identique. Le sol piéton a son propre tirage.
local function bruler(n: number)
	for _ = 1, n do
		rngD:NextNumber()
	end
end
local rngS = Random.new(GRAINE * 7)
local function sr(a: number, b: number): number
	return rngS:NextNumber(a, b)
end

local CollectionService = game:GetService("CollectionService")
local M = Enum.Material
local function hex(s: string): Color3
	return Color3.fromHex(s)
end
local C = {
	vide = hex("0B0618"),
	brume = hex("1A0F3A"),
	pierre = hex("2A2D3A"),
	pierreClaire = hex("343848"),
	roche = hex("221F2E"),
	metal = hex("3B4252"),
	metalUse = hex("565E70"),
	neon = hex("2E8BFF"),
	cyan = hex("5CE1FF"),
	faille = hex("8A3FFF"),
	failleIntense = hex("C04BFF"),
	holo = hex("DCEBFF"),
	alerte = hex("FF3B5C"),
	eteint = hex("3A3250"),
	orange = hex("FF8A3B"),
	rouille = hex("4A3A3A"),
}
local ETINCELLE = "rbxasset://textures/particles/sparkles_main.dds"

local O = CFrame.new(CENTRE_POS)
local function P(x: number, y: number, z: number): CFrame
	return O * CFrame.new(x, y, z)
end
local function V(x: number, y: number, z: number): Vector3
	return CENTRE_POS + Vector3.new(x, y, z)
end

-- Petites aides -----------------------------------------------------------------

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.Slate
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Décor sans collision : ne gêne ni le joueur ni les ennemis.
local function deco(p: BasePart, ombre: boolean?): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = ombre == true
	return p
end

local function neon(parent: Instance, size: Vector3, cf: CFrame, color: Color3): Part
	local p = part(parent, size, cf, color, M.Neon)
	deco(p)
	return p
end

-- Cylindre dont l'axe est le Y du cf.
local function cylindre(parent, hauteur: number, diametre: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, Vector3.new(hauteur, diametre, diametre), cf * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function modele(parent: Instance, nom: string): Model
	local m = Instance.new("Model")
	m.Name = nom
	m.Parent = parent
	return m
end

local function dossier(nom: string, parent: Instance?): Folder
	local f = Instance.new("Folder")
	f.Name = nom
	f.Parent = parent
	return f
end

local function lumiere(p: BasePart, couleur: Color3, portee: number, eclat: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = couleur
	l.Range = portee
	l.Brightness = eclat
	l.Shadows = false
	l.Parent = p
	return l
end

local function tag(i: Instance, nom: string, attributs: { [string]: any }?)
	CollectionService:AddTag(i, nom)
	if attributs then
		for k, v in attributs do
			i:SetAttribute(k, v)
		end
	end
	if i:IsA("Model") then
		i.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end
end

local function particules(p: BasePart, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = ETINCELLE
	e.LightEmission = 1
	e.LightInfluence = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = p
	return e
end

-- Anneau de sol (couronne) fait de N blocs : rIn → rOut, haut en yTop (relatif à cf).
local function couronne(parent, cf: CFrame, rIn: number, rOut: number, yTop: number, epaisseur: number, n: number, color: Color3, material: Enum.Material?)
	local largeur = 2 * rOut * math.tan(math.pi / n) + 0.2
	for i = 0, n - 1 do
		local a = i * 2 * math.pi / n
		part(parent, Vector3.new(largeur, epaisseur, rOut - rIn), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, yTop - epaisseur / 2, -(rIn + rOut) / 2), color, material)
	end
end

-- Cercle néon fin (le cercle est dans le plan XZ du cf). Arc de a0 à a1 (radians) si donnés.
local function cercleNeon(parent, cf: CFrame, rayon: number, epaisseur: number, n: number, color: Color3, a0: number?, a1: number?)
	local debut, fin = a0 or 0, a1 or 2 * math.pi
	local pasA = (fin - debut) / n
	local longueur = 2 * rayon * math.tan(pasA / 2) + 0.05
	for i = 0, n - 1 do
		local a = debut + (i + 0.5) * pasA
		neon(parent, Vector3.new(longueur, epaisseur, epaisseur), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -rayon), color)
	end
end

-- Garde-corps : poteaux de métal et barre néon, de a à b (positions relatives à C, sol en y).
local function gardeCorps(parent, a: Vector3, b: Vector3, couleur: Color3?)
	local d = b - a
	local L = d.Magnitude
	local cf = CFrame.lookAt(CENTRE_POS + a, CENTRE_POS + b) * CFrame.new(0, 0, -L / 2)
	-- la vraie barrière : bloc invisible de 3 de haut
	local barriere = part(parent, Vector3.new(0.6, 3, L), cf * CFrame.new(0, 1.5, 0), C.metal, M.Metal)
	barriere.Transparency = 1
	barriere.CastShadow = false
	local _ = couleur -- plus de barre néon (2026-12-09) : main courante en métal
	deco(part(parent, Vector3.new(0.3, 0.3, L), cf * CFrame.new(0, 3, 0), C.metalUse, M.Metal))
	deco(part(parent, Vector3.new(0.2, 0.2, L), cf * CFrame.new(0, 1.4, 0), C.metal, M.Metal))
	local n = math.max(1, math.floor(L / 6))
	for i = 0, n do
		local z = -L / 2 + i * L / n
		deco(part(parent, Vector3.new(0.5, 3, 0.5), cf * CFrame.new(0, 1.5, z), C.metal, M.Metal))
	end
end

-- Enseigne holographique : texte sur une Part invisible, face avant tournée vers `regard`.
local function enseigne(parent, texte: string, pos: Vector3, regard: Vector3, largeur: number, hauteur: number, couleur: Color3?): Part
	local cf = CFrame.lookAt(V(pos.X, pos.Y, pos.Z), V(regard.X, pos.Y, regard.Z))
	local p = part(parent, Vector3.new(largeur, hauteur, 0.2), cf, C.holo, M.SmoothPlastic)
	p.Name = "Enseigne"
	p.Transparency = 1
	deco(p)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.Michroma
	t.Text = texte
	t.TextScaled = true
	t.TextColor3 = couleur or C.cyan
	t.TextStrokeTransparency = 0.6
	t.TextStrokeColor3 = C.neon
	t.Parent = gui
	tag(p, "NexusGresille", { Frequence = 0.35 })
	return p
end

-- Écran holographique (glyphes qui défilent) : panneau bleuté très transparent qui grésille.
local function ecranHolo(parent, cf: CFrame, largeur: number, hauteur: number, texte: string?): Part
	local p = part(parent, Vector3.new(largeur, hauteur, 0.1), cf, C.holo, M.ForceField)
	p.Transparency = 0.35
	deco(p)
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0
	gui.Brightness = 1.5
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.Code
	t.Text = texte or "▮▯▮ ◇ ▯▮▯\n⟡ ▮▮▯ ⟡\n▯◇▮▯▮"
	t.TextScaled = true
	t.TextColor3 = C.cyan
	t.Parent = gui
	tag(p, "NexusGresille", { Frequence = 0.6 })
	return p
end

-- Fissure lumineuse en zigzag au sol, de `depart` (position relative à C) dans la direction `angle`.
local function fissure(parent, depart: Vector3, angle: number, longueur: number, largeur: number, couleur: Color3?): Model
	local m = modele(parent, "Fissure")
	local pos = depart
	local fait = 0
	local cap = angle
	while fait < longueur do
		local l = math.min(dr(2.5, 5), longueur - fait)
		cap = angle + dr(-0.6, 0.6)
		local suivant = pos + Vector3.new(math.sin(cap) * l, 0, -math.cos(cap) * l)
		local w = largeur * (1 - fait / longueur * 0.7)
		neon(m, Vector3.new(w, 0.12, l + w), CFrame.lookAt(V(pos.X, pos.Y, pos.Z), V(suivant.X, pos.Y, suivant.Z)) * CFrame.new(0, 0, -l / 2), couleur or C.faille)
		-- petites branches
		if dchance(0.25) then
			local b = cap + (dchance(0.5) and 1 or -1) * dr(0.6, 1.1)
			local lb = dr(1.5, 3)
			local fin = pos + Vector3.new(math.sin(b) * lb, 0, -math.cos(b) * lb)
			neon(m, Vector3.new(w * 0.5, 0.11, lb), CFrame.lookAt(V(pos.X, pos.Y, pos.Z), V(fin.X, pos.Y, fin.Z)) * CFrame.new(0, 0, -lb / 2), couleur or C.faille)
		end
		pos = suivant
		fait += l
	end
	tag(m, "NexusPulse", { Periode = dr(2.5, 4), Min = 0.45 })
	return m
end

-- Lampadaire : mât sombre, tête néon cyan, lumière douce sur le sol.
local function lampadaire(parent, pos: Vector3, h: number?)
	local haut = h or 9
	local m = modele(parent, "Lampadaire")
	deco(part(m, Vector3.new(0.6, haut, 0.6), P(pos.X, pos.Y + haut / 2, pos.Z), C.metal, M.Metal), true)
	deco(part(m, Vector3.new(1.4, 0.6, 1.4), P(pos.X, pos.Y + 0.3, pos.Z), C.metal, M.Metal))
	local tete = neon(m, Vector3.new(1, 1.6, 1), P(pos.X, pos.Y + haut + 0.4, pos.Z), C.cyan)
	lumiere(tete, C.neon, 20, 1.5)
	return m
end

local function caisse(parent, cf: CFrame, t: number)
	local p = part(parent, Vector3.new(t, t, t), cf, C.metal, M.DiamondPlate)
	return p
end


-- Ville basse : couleurs en plus de la palette (béton sale, rouille, fenêtres, bâches)
C.beton = hex("3A3D45")
C.betonSombre = hex("2C2E35")
C.trottoir = hex("BDB8AE")
C.asphalte = hex("1C1D23")
-- Sol piéton (2026-12-09, retour : « trop sombre, on voit pas que c'est le sol d'une ville ») :
-- dallage clair partout, place en anneaux de pierre, allées beige bordées vers chaque zone, bacs à plantes.
C.dallage = hex("A9A49B")
C.dallageClair = hex("C8C2B6")
C.allee = hex("CDB99A")
C.bordure = hex("E4DFD5")
C.herbe = hex("5E8A45")
C.feuillage = hex("6F9E4E")
C.tronc = hex("5A4433")
C.vitre = hex("12101A")
C.rose = hex("FF4FD8")
C.chaud = hex("E8A05A")
C.bois = hex("4A3A2E")
local BETONS = { hex("3A3F4A"), hex("2F3440"), hex("474B52"), hex("3E3A44"), hex("4A4038"), hex("35413F"), hex("50464A") }
local FENETRES = { C.chaud, C.chaud, C.chaud, C.cyan, C.rose, hex("9FE8C8") }
-- nuit façon Blade Runner : une teinte dominante de fenêtres par immeuble (blanc bleuté, rose, cyan, ambre, violet)
local FENETRES_NUIT = { hex("DCEBFF"), hex("DCEBFF"), C.rose, C.cyan, C.chaud, hex("B07CFF") }
local TOLES = { hex("3A2C2A"), hex("2E333B"), hex("2C3636"), hex("383024") }
local BACHES = { hex("6B3A4A"), hex("2F5A66"), hex("6A5A3A"), hex("4A3466"), hex("3A5A44"), hex("5A5F6A") }
local NEONS = { C.rose, C.cyan, C.neon, C.failleIntense, C.chaud }
local MOTS = { "NOUILLES", "PIÈCES", "SOUPE", "BATTERIES", "PUCES", "THÉ", "BROCHETTES", "ÉCHANGE", "RÉPARE", "DORTOIR", "CLINIQUE", "PRÊTS", "BAR", "JEUX", "HÔTEL", "CRÉDITS", "IMPLANTS", "EAU" }
local TAGS = { "LIBRES", "LA FAILLE MENT", "∆ RIFT ∆", "PAS DE RETOUR", "ZONE 9", "ON SURVIT", "BAS-NEXUS", "ILS NOUS OUBLIENT" }
local function au(liste)
	return liste[rngD:NextInteger(1, #liste)]
end

-- Le centre de la zone d'entraînement (le sol de la ville est percé autour de son arène).
local ENT = Vector3.new(-90, 0, 85)

-- Panneau lumineux : fond sombre et texte néon sur sa face avant (−Z du cf).
local function panneau(parent, texte: string, cf: CFrame, l: number, h: number, couleur: Color3, gresille: boolean?): Part
	local p = part(parent, Vector3.new(l, h, 0.25), cf, hex("120E18"), M.SmoothPlastic)
	deco(p)
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Brightness = 2.5
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.Michroma
	t.Text = texte
	t.TextScaled = true
	t.TextColor3 = couleur
	t.Parent = gui
	-- lisible des deux côtés
	local dos = gui:Clone()
	dos.Face = Enum.NormalId.Back
	dos.Parent = p
	if gresille then
		tag(p, "NexusGresille", { Frequence = dr(0.3, 1) })
	end
	return p
end

-- Enseigne verticale perpendiculaire à la façade, texte lettre par lettre sur les deux côtés.
local function enseigneVerticale(parent, texte: string, cf: CFrame, h: number, couleur: Color3)
	local p = part(parent, Vector3.new(0.5, h, 2.6), cf, hex("120E18"), M.SmoothPlastic)
	deco(p)
	local lettres = {}
	for _, c in utf8.codes(texte) do
		table.insert(lettres, utf8.char(c))
	end
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.LightInfluence = 0
		gui.Brightness = 2.5
		gui.Parent = p
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.Michroma
		t.Text = table.concat(lettres, "\n")
		t.TextScaled = true
		t.TextColor3 = couleur
		t.Parent = gui
	end
	if dchance(0.4) then
		tag(p, "NexusGresille", { Frequence = dr(0.3, 1.2) })
	end
end

-- Graffiti peint sur un mur (éclairé par la scène, il ne brille pas).
local function graffiti(parent, cf: CFrame, texte: string)
	local p = part(parent, Vector3.new(7, 2.6, 0.05), cf, C.holo, M.SmoothPlastic)
	p.Transparency = 1
	deco(p)
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 1
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.PermanentMarker
	t.Text = texte
	t.TextScaled = true
	t.TextColor3 = au({ C.rose, C.cyan, hex("E8E04A"), hex("E86A4A"), C.holo })
	t.Rotation = dr(-6, 6)
	t.Parent = gui
end

-- Brasero : fût rouillé avec un feu, seule lumière chaude de la rue.
local function brasero(parent, x: number, z: number)
	cylindre(parent, 3.84, 2.816, P(x, 1.92, z), hex("3A2A24"), M.Metal)
	local foyer = part(parent, Vector3.new(1.6, 0.4, 1.6), P(x, 3.94, z), C.orange, M.Neon)
	deco(foyer)
	local feu = Instance.new("Fire")
	feu.Size = 4
	feu.Heat = 7
	feu.Color = C.orange
	feu.SecondaryColor = hex("FF3B1A")
	feu.Parent = foyer
	lumiere(foyer, C.orange, 18, 2)
end

-- Caisse en bois, sac poubelle.
local function caisseBois(parent, cf: CFrame, t: number)
	return part(parent, Vector3.new(t, t * 0.8, t), cf, C.bois, M.WoodPlanks)
end
local function sac(parent, x: number, z: number)
	local p = part(parent, Vector3.new(dr(1.6, 2.4), dr(1.2, 1.8), dr(1.6, 2.4)), P(x, 0.6, z) * CFrame.Angles(0, dr(0, 3), 0), hex("17171C"), M.Plastic)
	p.Shape = Enum.PartType.Ball
	deco(p, true)
end

-- Abri de fortune contre un mur : bâche tendue, carton, matelas. cf au sol, dos au mur (+Z).
local function abri(parent, cf: CFrame)
	local m = modele(parent, "Abri")
	for s = -1, 1, 2 do
		part(m, Vector3.new(0.3, 3.4, 0.3), cf * CFrame.new(s * 3, 1.7, -2.6), C.metalUse, M.Metal)
	end
	deco(part(m, Vector3.new(7, 0.1, 6), cf * CFrame.new(0, 4.1, -0.4) * CFrame.Angles(math.rad(-14), 0, 0), au(BACHES), M.Fabric), true)
	deco(part(m, Vector3.new(3, 0.5, 5), cf * CFrame.new(-1.4, 0.25, 0), hex("5A5550"), M.Fabric))
	part(m, Vector3.new(2.2, 1.8, 1.8), cf * CFrame.new(2, 0.9, 1) * CFrame.Angles(0, dr(-0.3, 0.3), 0), hex("6A5A40"), M.Cardboard)
	part(m, Vector3.new(1.6, 1.2, 1.4), cf * CFrame.new(2.2, 2.4, 1) * CFrame.Angles(0, dr(-0.3, 0.3), 0), hex("6A5A40"), M.Cardboard)
	if dchance(0.5) then
		local l = neon(m, Vector3.new(0.4, 0.5, 0.4), cf * CFrame.new(0.6, 3.3, -1.5), C.chaud)
		lumiere(l, C.chaud, 9, 1)
	end
end

-- Épave de voiture volante, posée sur des parpaings.
local function epave(parent, cf: CFrame)
	local m = modele(parent, "Epave")
	local teinte = au({ hex("2E3440"), hex("3A2626"), hex("26302C"), hex("3A3426") })
	part(m, Vector3.new(5, 1.8, 11), cf * CFrame.new(0, 1.9, 0), teinte, M.Metal)
	part(m, Vector3.new(4.4, 1.6, 5), cf * CFrame.new(0, 3.6, 0.8), teinte, M.Metal)
	deco(part(m, Vector3.new(4.5, 1.1, 4.6), cf * CFrame.new(0, 3.6, 0.8), C.vitre, M.Glass))
	for s = -1, 1, 2 do
		part(m, Vector3.new(1.5, 1, 1.5), cf * CFrame.new(s * 1.6, 0.5, -3.5), hex("55555A"), M.Concrete)
		part(m, Vector3.new(1.5, 1, 1.5), cf * CFrame.new(s * 1.6, 0.5, 3.5), hex("55555A"), M.Concrete)
	end
end

-- Câble tendu entre deux points (positions monde), qui pend au milieu ; lanternes parfois.
local function cable(parent, a: Vector3, b: Vector3, fleche: number)
	local n = 6
	local function pt(t: number): Vector3
		return a:Lerp(b, t) - Vector3.new(0, fleche * 4 * t * (1 - t), 0)
	end
	for i = 0, n - 1 do
		local p0, p1 = pt(i / n), pt((i + 1) / n)
		deco(part(parent, Vector3.new(0.12, 0.12, (p1 - p0).Magnitude + 0.05), CFrame.lookAt((p0 + p1) / 2, p1), hex("0E0E12"), M.SmoothPlastic))
	end
	if dchance(0.3) then
		local couleur = au({ C.rose, C.chaud, C.cyan })
		for _, t in { 0.25, 0.5, 0.75 } do
			local l = neon(parent, Vector3.new(0.7, 0.9, 0.7), CFrame.new(pt(t) - Vector3.new(0, 0.6, 0)), couleur)
			l.Shape = Enum.PartType.Ball
		end
	end
end

-- Panneaux publicitaires lumineux (2026-12-09, ambiance Blade Runner) ---------------------------------
-- La lumière de la ville vient des pubs, des vitrines et des fenêtres, plus des traits de néon.
-- Marques inventées. Tirages séparés (rngP) : poser ou retirer des pubs ne déplace pas le reste du décor.
local rngP = Random.new(GRAINE * 13)
local function pr(a: number, b: number): number
	return rngP:NextNumber(a, b)
end
local function pau(liste)
	return liste[rngP:NextInteger(1, #liste)]
end
local PUBS = {
	{ titre = "KAIRO", slogan = "L'ÉNERGIE DE LA FAILLE", kana = "カイロ", c1 = "FF2FB4", c2 = "5A1AFF", texte = "FFFFFF", icone = "●", police = Enum.Font.GothamBlack },
	{ titre = "NEURO+", slogan = "VOIS PLUS LOIN", kana = "ニューロ", c1 = "00E5FF", c2 = "0B2A8A", texte = "FFFFFF", icone = "◉", police = Enum.Font.Michroma },
	{ titre = "SOMA", slogan = "DORS SANS RÊVES", kana = "ソーマ", c1 = "B07CFF", c2 = "1A0F5A", texte = "F2E8FF", icone = "☾", police = Enum.Font.Sarpanch },
	{ titre = "RAMEN 24/24", slogan = "BOUILLON VÉRITABLE", kana = "ラーメン", c1 = "FF7A2F", c2 = "B0102A", texte = "FFF4D6", icone = "◒", police = Enum.Font.GothamBlack },
	{ titre = "KUROGANE", slogan = "CRÉDITS EN 3 MINUTES", kana = "クロガネ", c1 = "FFC83A", c2 = "5A2A00", texte = "1A1000", icone = "¥", police = Enum.Font.Oswald },
	{ titre = "HOLO-AMI", slogan = "TU N'ES PLUS SEUL", kana = "ホロ", c1 = "FF6FD8", c2 = "2AD4FF", texte = "FFFFFF", icone = "♥", police = Enum.Font.Sarpanch },
	{ titre = "ORBITAL", slogan = "QUITTEZ LE NEXUS", kana = "オービタル", c1 = "5CE1FF", c2 = "3A1A8A", texte = "FFFFFF", icone = "◐", police = Enum.Font.Michroma },
	{ titre = "VOLT", slogan = "BATTERIES SANS FIN", kana = "ボルト", c1 = "B6FF3A", c2 = "0A4A2A", texte = "0A1A0A", icone = "ϟ", police = Enum.Font.GothamBlack },
	{ titre = "SYNTH·EAU", slogan = "PURE À 99 %", kana = "シンセ", c1 = "7FE8FF", c2 = "0A5A8A", texte = "FFFFFF", icone = "◆", police = Enum.Font.Oswald },
	{ titre = "ZEN-9", slogan = "LE CALME EN GÉLULE", kana = "ゼン", c1 = "FF3B5C", c2 = "3A0A2A", texte = "FFFFFF", icone = "✚", police = Enum.Font.Arcade },
	-- (2026-12-09) 10 marques de plus : « diversifier les panneaux publicitaires »
	{ titre = "MIRAI MOTORS", slogan = "ROULEZ AU-DESSUS DES TOITS", kana = "ミライ", c1 = "FF4F4F", c2 = "2A0A4A", texte = "FFFFFF", icone = "▲", police = Enum.Font.Michroma },
	{ titre = "AKANE TÉLÉCOM", slogan = "TOUJOURS CONNECTÉ", kana = "アカネ", c1 = "FF2F6F", c2 = "1A1A4A", texte = "FFFFFF", icone = "◎", police = Enum.Font.Oswald },
	{ titre = "SUSHI-GLOW", slogan = "FRAIS DEPUIS CE MATIN", kana = "スシ", c1 = "FF9A3F", c2 = "3A1A0A", texte = "FFF4D6", icone = "◈", police = Enum.Font.Sarpanch },
	{ titre = "NOVA RÊVE", slogan = "DES RÊVES SUR MESURE", kana = "ノヴァ", c1 = "9A7CFF", c2 = "0A1A4A", texte = "FFFFFF", icone = "✦", police = Enum.Font.Sarpanch },
	{ titre = "CHROME+", slogan = "UN BRAS NEUF EN 1 HEURE", kana = "クローム", c1 = "C8D8E8", c2 = "2A3A4A", texte = "0A1420", icone = "⬢", police = Enum.Font.GothamBlack },
	{ titre = "LUCKY 88", slogan = "LA CHANCE EST ICI", kana = "ラッキー", c1 = "FFD03A", c2 = "8A0A2A", texte = "FFFFFF", icone = "★", police = Enum.Font.Arcade },
	{ titre = "PURE AIR", slogan = "RESPIREZ ENFIN", kana = "エア", c1 = "7AFFD8", c2 = "0A3A3A", texte = "06201A", icone = "○", police = Enum.Font.Michroma },
	{ titre = "TAKO BAR", slogan = "OUVERT TOUTE LA NUIT", kana = "タコ", c1 = "FF5FA0", c2 = "2A0A3A", texte = "FFFFFF", icone = "♪", police = Enum.Font.GothamBlack },
	{ titre = "SÉCU-9", slogan = "VOTRE VIE PROTÉGÉE", kana = "セキュ", c1 = "5CE1FF", c2 = "0A0A1A", texte = "FFFFFF", icone = "■", police = Enum.Font.Oswald },
	{ titre = "KIBO CLINIQUE", slogan = "SOINS À CRÉDIT", kana = "キボ", c1 = "6AFF8A", c2 = "0A2A1A", texte = "06200E", icone = "✚", police = Enum.Font.Michroma },
}
-- les marques sortent dans un ordre mélangé, toutes avant qu'une revienne (moins de répétitions côte à côte)
local paquetPubs: { number } = {}
local function prochainePub()
	if #paquetPubs == 0 then
		for i = 1, #PUBS do
			table.insert(paquetPubs, rngP:NextInteger(1, #paquetPubs + 1), i)
		end
	end
	return PUBS[table.remove(paquetPubs)]
end
local MAX_LUMIERES_PUB = 40
local nbLumieresPub = 0

local function texte(parent: Instance, t: string, pos: UDim2, taille: UDim2, couleur: Color3, police: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = taille
	l.Font = police
	l.Text = t
	l.TextScaled = true
	l.TextColor3 = couleur
	l.Parent = parent
	return l
end

-- Contenu d'une pub. Même style d'inscriptions partout (polices de la marque, slogan en GothamBold, katakana),
-- mais 3 fonds et plusieurs mises en page tirés au hasard, pour que les pubs ne se ressemblent pas toutes :
--   fonds : dégradé ; deux tons (bandeau de couleur) ; écran sombre à grille fine et bord de couleur
--   à l'horizontale : pastille à gauche ; pastille à droite ; titre centré sur bandeau ; colonne de katakana
--   à la verticale : katakana en colonne ; titre en tête et grosse pastille
local function cadreCouleur(parent: Instance, pos: UDim2, taille: UDim2, couleur: Color3, transp: number?): Frame
	local b = Instance.new("Frame")
	b.Position = pos
	b.Size = taille
	b.BackgroundColor3 = couleur
	b.BackgroundTransparency = transp or 0
	b.BorderSizePixel = 0
	b.Parent = parent
	return b
end
local function contenuPub(gui: SurfaceGui, pub, vertical: boolean)
	local c1, c2 = hex(pub.c1), hex(pub.c2)
	local couleurTexte = hex(pub.texte)
	local couleurTitre = couleurTexte
	local fondStyle = rngP:NextInteger(1, 3)
	local fond = cadreCouleur(gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.new(1, 1, 1))
	if fondStyle == 1 then
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(c1, c2)
		g.Rotation = vertical and 90 or pr(-35, 35)
		g.Parent = fond
	elseif fondStyle == 2 then
		fond.BackgroundColor3 = c2
		if vertical then
			cadreCouleur(fond, UDim2.fromScale(0, 0.62), UDim2.fromScale(1, 0.38), c1, 0.15)
		else
			cadreCouleur(fond, UDim2.fromScale(0, 0), UDim2.fromScale(0.32, 1), c1, 0.15)
		end
		couleurTexte = Color3.new(1, 1, 1)
		couleurTitre = Color3.new(1, 1, 1)
	else
		fond.BackgroundColor3 = hex("0A0A14")
		for k = 1, 9 do
			cadreCouleur(fond, UDim2.fromScale(k / 10, 0), UDim2.new(0, 1, 1, 0), c1, 0.85)
			cadreCouleur(fond, UDim2.fromScale(0, k / 10), UDim2.new(1, 0, 0, 1), c1, 0.85)
		end
		couleurTexte = Color3.new(1, 1, 1)
		couleurTitre = c1
	end
	local bord = Instance.new("UIStroke")
	bord.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bord.Color = if fondStyle == 3 then c1 else Color3.new(1, 1, 1)
	bord.Thickness = if fondStyle == 3 then 6 else 4
	bord.Transparency = 0.3
	bord.Parent = fond
	for i = 1, 8 do
		cadreCouleur(fond, UDim2.fromScale(0, i / 9), UDim2.new(1, 0, 0.015, 0), Color3.new(0, 0, 0), 0.82)
	end
	local function pastille(pos: UDim2, taille: number)
		local rond = cadreCouleur(fond, pos, UDim2.fromScale(taille, taille), c2)
		rond.AnchorPoint = Vector2.new(0.5, 0.5)
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1
		ratio.DominantAxis = vertical and Enum.DominantAxis.Width or Enum.DominantAxis.Height
		ratio.Parent = rond
		local coin = Instance.new("UICorner")
		coin.CornerRadius = UDim.new(0.5, 0)
		coin.Parent = rond
		local anneau = Instance.new("UIStroke")
		anneau.Color = c1
		anneau.Thickness = 3
		anneau.Parent = rond
		texte(rond, pub.icone, UDim2.fromScale(0.15, 0.15), UDim2.fromScale(0.7, 0.7), c1, Enum.Font.GothamBlack)
	end
	local function colonneKana(pos: UDim2, taille: UDim2, couleur: Color3)
		local lettres = {}
		for _, c in utf8.codes(pub.kana) do
			table.insert(lettres, utf8.char(c))
		end
		texte(fond, table.concat(lettres, "\n"), pos, taille, couleur, Enum.Font.GothamBlack)
	end
	if vertical then
		if rngP:NextNumber() < 0.5 then
			colonneKana(UDim2.fromScale(0.1, 0.03), UDim2.fromScale(0.8, 0.55), couleurTexte)
			pastille(UDim2.fromScale(0.5, 0.7), 0.55)
			texte(fond, pub.titre, UDim2.fromScale(0.05, 0.82), UDim2.fromScale(0.9, 0.1), couleurTitre, pub.police)
			texte(fond, pub.slogan, UDim2.fromScale(0.05, 0.92), UDim2.fromScale(0.9, 0.05), couleurTexte, Enum.Font.GothamBold)
		else
			local bandeau = cadreCouleur(fond, UDim2.fromScale(0, 0.04), UDim2.fromScale(1, 0.16), c2, 0.1)
			texte(bandeau, pub.titre, UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.8), if fondStyle == 3 then c1 else Color3.new(1, 1, 1), pub.police)
			pastille(UDim2.fromScale(0.5, 0.42), 0.75)
			texte(fond, pub.kana, UDim2.fromScale(0.08, 0.66), UDim2.fromScale(0.84, 0.12), couleurTexte, Enum.Font.GothamBlack)
			texte(fond, pub.slogan, UDim2.fromScale(0.06, 0.82), UDim2.fromScale(0.88, 0.12), couleurTexte, Enum.Font.GothamBold)
		end
	else
		local mise = rngP:NextInteger(1, 4)
		if mise == 1 or mise == 2 then
			local gauche = mise == 1
			pastille(UDim2.fromScale(gauche and 0.17 or 0.83, 0.5), 0.7)
			local x = gauche and 0.34 or 0.04
			texte(fond, pub.titre, UDim2.fromScale(x, 0.1), UDim2.fromScale(0.62, 0.45), couleurTitre, pub.police)
			texte(fond, pub.slogan, UDim2.fromScale(x, 0.58), UDim2.fromScale(0.62, 0.17), couleurTexte, Enum.Font.GothamBold)
			texte(fond, pub.kana, UDim2.fromScale(x, 0.78), UDim2.fromScale(0.35, 0.14), couleurTexte, Enum.Font.GothamBold).TextTransparency = 0.3
		elseif mise == 3 then
			texte(fond, pub.kana, UDim2.fromScale(0.05, 0.05), UDim2.fromScale(0.3, 0.16), couleurTexte, Enum.Font.GothamBold).TextTransparency = 0.25
			texte(fond, pub.titre, UDim2.fromScale(0.06, 0.2), UDim2.fromScale(0.88, 0.48), couleurTitre, pub.police)
			local bandeau = cadreCouleur(fond, UDim2.fromScale(0, 0.72), UDim2.fromScale(1, 0.2), c1, 0.05)
			texte(bandeau, pub.icone .. "  " .. pub.slogan .. "  " .. pub.icone, UDim2.fromScale(0.04, 0.12), UDim2.fromScale(0.92, 0.76), c2, Enum.Font.GothamBold)
		else
			cadreCouleur(fond, UDim2.fromScale(0, 0), UDim2.fromScale(0.24, 1), c2, 0.05)
			colonneKana(UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.16, 0.88), c1)
			texte(fond, pub.titre, UDim2.fromScale(0.28, 0.12), UDim2.fromScale(0.68, 0.42), couleurTitre, pub.police)
			texte(fond, pub.slogan, UDim2.fromScale(0.28, 0.58), UDim2.fromScale(0.68, 0.16), couleurTexte, Enum.Font.GothamBold)
			pastille(UDim2.fromScale(0.86, 0.84), 0.2)
		end
	end
end

-- Écran d'une pub : Part sombre avec la pub en SurfaceGui (face avant = −Z du cf). `eclaire` : la pub éclaire la rue
-- de sa couleur (SurfaceLight), dans la limite de MAX_LUMIERES_PUB.
local function ecranPub(parent: Instance, cf: CFrame, l: number, h: number, eclaire: boolean): Part
	local info = prochainePub()
	local ecran = part(parent, Vector3.new(l, h, 0.2), cf, hex("0A0A10"), M.SmoothPlastic)
	ecran.Name = "Pub"
	deco(ecran)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = math.clamp(320 / math.max(l, h), 3, 40)
	gui.LightInfluence = 0
	gui.Brightness = pr(0.55, 0.8) -- retour du développeur : « un peu trop lumineux »
	gui.Parent = ecran
	contenuPub(gui, info, h > l * 1.3)
	if eclaire and nbLumieresPub < MAX_LUMIERES_PUB then
		nbLumieresPub += 1
		local lum = Instance.new("SurfaceLight")
		lum.Face = Enum.NormalId.Front
		lum.Color = hex(info.c1)
		lum.Range = math.clamp(math.max(l, h) * 1.3, 12, 30)
		lum.Brightness = 1.2
		lum.Angle = 80
		lum.Shadows = false
		lum.Parent = ecran
	end
	if rngP:NextNumber() < 0.1 then
		tag(ecran, "NexusGresille", { Frequence = pr(0.2, 0.5) })
	end
	return ecran
end

-- Pub complète : support modélisé dans Blender (tools/blender_pubs.py, ServerStorage.DecorModels.Nexus.Pubs) et
-- son écran posé dans l'ouverture du cadre. cf = centre de l'ouverture (façades, géant) ou pied (toit), face avant −Z.
-- `largeur` étire les supports de façade en largeur ; `echelle` agrandit tout (toit, géant).
local SUPPORTS_PUB = game:GetService("ServerStorage").DecorModels.Nexus.Pubs
local ECRANS_PUB = { -- taille de l'ouverture (largeur, hauteur) et recul du mur par rapport à l'écran
	Pub_Facade1 = { 8, 4.4, 1.05 },
	Pub_Facade2 = { 8, 10.2, 1.05 },
	Pub_Banniere = { 3.6, 15, 1.05 },
	Pub_Toit = { 16, 9, 0 },
	Pub_Geant = { 14, 24, 2.1 },
}
local Z_ECRAN_TOIT = 9
local function posePub(parent: Instance, nom: string, cf: CFrame, largeur: number?, echelle: number?, eclaire: boolean): Model
	local support = SUPPORTS_PUB[nom]:Clone()
	local e = ECRANS_PUB[nom]
	local sx = if largeur then largeur / e[1] else 1
	if sx ~= 1 then
		for _, p in support:GetChildren() do
			if p:IsA("BasePart") then
				local loc = support:GetPivot():ToObjectSpace(p.CFrame)
				p.Size = Vector3.new(p.Size.X * sx, p.Size.Y, p.Size.Z)
				p.CFrame = support:GetPivot() * (CFrame.new(loc.X * sx, loc.Y, loc.Z) * loc.Rotation)
			end
		end
	end
	if echelle and echelle ~= 1 then
		support:ScaleTo(echelle)
	end
	local k = echelle or 1
	support:PivotTo(cf)
	support.Parent = parent
	local centre = if nom == "Pub_Toit" then cf * CFrame.new(0, Z_ECRAN_TOIT * k, 0.05 * k) else cf * CFrame.new(0, 0, 0.05 * k)
	ecranPub(support, centre, e[1] * sx * k, e[2] * k, eclaire)
	return support
end

-- Chaque morceau est construit hors du DataModel puis rangé, pour ne pas bloquer Studio.
local ancien = workspace:FindFirstChild(NOM_MODELE)
local nexus = Instance.new("Model")
nexus.Name = NOM_MODELE
nexus:SetAttribute("Centre", CENTRE_POS)

local decor = dossier("Decor", nexus)
local MORCEAUX_TEMOIN = { Place = true, Rues = true, Forge = true, Ville = true }
local function morceau(nom: string, construire: (Folder) -> ())
	if TEMOIN and not MORCEAUX_TEMOIN[nom] then
		return
	end
	local f = dossier(nom)
	construire(f)
	f.Parent = decor
	task.wait()
end
-- 1. Les décors et leurs repères de jeu partagent la même transformation.
-- Les pivots source des ensembles Blender sont exprimés relativement à CENTRE_POS.
-- Référence de taille de la maquette. Les coordonnées du plan sont déjà en studs finaux.
local ECHELLE_KIT = 1.28
local placements = {
	Place = { PLAN.lieux.Fontaine, P(0,0,0), math.pi, 1 },
	Portes = { PLAN.lieux.Portes, P(0,0,-117), math.pi, .8 },
	-- échelle des lieux : modèles Blender agrandis pour tenir le gabarit R6 (PLAN.gabarit)
	Forge = { PLAN.lieux.Forge, P(-104,0,0), -math.pi/2, 1.5 },
	Boutique = { PLAN.lieux.Boutique, P(104,0,2), math.pi/2, 1.5 },
	Dechetterie = { PLAN.lieux.Casse, P(90,0,85), 0, 1.1 },
	Entrainement = { PLAN.lieux.Entrainement, P(ENT.X,0,ENT.Z), 0, 1 },
}
local function placer(nom: string, f: Instance)
	local spec = placements[nom]
	local lieu, origine, angle, k = spec[1], spec[2], spec[3], spec[4]
	local groupe = Instance.new("Model")
	for _, enfant in f:GetChildren() do
		enfant.Parent = groupe
	end
	groupe.WorldPivot = origine * CFrame.Angles(0,angle,0)
	if k ~= 1 then
		groupe:ScaleTo(k)
		for _, obj in groupe:GetDescendants() do
			for _, cle in {"Amplitude", "Course", "Longueur", "Vitesse"} do
				local n = obj:GetAttribute(cle)
				if typeof(n) == "number" and (cle ~= "Vitesse" or obj:HasTag("NexusTapis")) then
					obj:SetAttribute(cle,n*k)
				end
			end
		end
	end
	groupe:PivotTo(PLAN.repere(lieu))
	for _, enfant in groupe:GetChildren() do
		enfant.Parent = f
	end
	groupe:Destroy()
end

morceau("Place", function(f)
	cylindre(f, .3, 22, P(0,-.08,0), C.dallageClair, M.Pavement)
	do
		local fontaine = game:GetService("ServerStorage").DecorModels.Nexus.Fontaine:Clone()
		fontaine:PivotTo(P(0, 0, 0))
		for _, mp in fontaine:GetDescendants() do
			if mp:IsA("BasePart") then
				mp.Anchored = true
				mp.CanCollide = false
				mp.CanTouch = false
				mp.CanQuery = false
			end
		end
		fontaine.Parent = f
		lumiere(fontaine.Faille_Eclat, C.faille, 17, 1.25)
		-- deux vieux projecteurs posés sur la margelle (côté sud) éclairent la statue par en dessous, lumière chaude
		for sp = -1, 1, 2 do
			local a = math.rad(sp * 28)
			local pos = V(math.sin(a) * 9.5, 2.3, math.cos(a) * 9.5)
			local cf = CFrame.lookAt(pos, V(0, 13, 0))
			local proj = deco(part(f, Vector3.new(0.8, 0.6, 0.9), cf, C.metal, M.Metal))
			proj.Name = "Projecteur"
			local verre = neon(f, Vector3.new(0.6, 0.45, 0.05), cf * CFrame.new(0, 0, -0.46), hex("FFE2B0"))
			local spot = Instance.new("SpotLight")
			spot.Face = Enum.NormalId.Front
			spot.Color = hex("FFD9A8")
			spot.Angle = 45
			spot.Range = 26
			spot.Brightness = 2.2
			spot.Shadows = false
			spot.Parent = verre
		end
		local coll = modele(f, "CollisionFontaine")
		couronne(coll, P(0, 0, 0), 8.6, 10.4, 2, 2.2, 24, C.dallage, M.Concrete)
		cylindre(coll, 5.7, 7.2, P(0, 2.85, 0), C.dallage, M.Concrete)
		part(coll, Vector3.new(6.5, 14, 4.5), P(0, 12.7, 0), C.dallage, M.Concrete)
		for _, p in coll:GetChildren() do
			p.Transparency = 1
			p.CastShadow = false
		end
	end
end)

-- 2. Sol, Grand-Rue, Fêlure, impasses, place ronde et parvis (tour 10, gabarit R6 : PLAN.gabarit).
-- Chaque bande (chaussée, bordure, trottoir) suit la polyligne de sa rue avec des coins en onglet : un rectangle
-- par segment, plus un triangle droit (WedgePart) à chaque bout biseauté, sans recouvrement. Les rues s'arrêtent
-- au bord de la place ronde. Hauts des surfaces : chaussée −0,3 (bordure de trottoir), trottoirs et places 0.
local Y_CHAUSSEE, Y_TROTTOIR, Y_PLACE, Y_VENELLE = -0.3, 0, 0.02, 0.03
local SOL = {
	-- Shibuya (2026-12-18) : asphalte mouillé très sombre, trottoirs et bordures clairs
	chaussee = hex("444A5A"), bordure = hex("B9BEC8"), trottoir = hex("8A909C"), place = hex("8A909C"),
	parvis = hex("9A9FAA"), venelle = hex("4A4F5C"), base = hex("6E7480"),
}
-- triangle droit horizontal : R = angle droit, A et B les autres sommets ; haut de la dalle à y (repère Nexus)
local function triangleDroit(parent: Instance, R: Vector2, A: Vector2, B: Vector2, y: number, ep: number, couleur: Color3, mat: Enum.Material)
	local z, h = R - A, B - R
	if z.Magnitude < 0.05 or h.Magnitude < 0.05 then
		return
	end
	local Z, Y = Vector3.new(z.Unit.X, 0, z.Unit.Y), Vector3.new(h.Unit.X, 0, h.Unit.Y)
	local centre = R + (A - R) / 2 + (B - R) / 2
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.Size = Vector3.new(ep, h.Magnitude, z.Magnitude)
	w.CFrame = CFrame.fromMatrix(V(centre.X, y - ep / 2, centre.Y), Y:Cross(Z), Y, Z)
	w.Color = couleur
	w.Material = mat
	w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	w.Parent = parent
end
local function normale(a: Vector2, b: Vector2): Vector2
	local t = (b - a).Unit
	return Vector2.new(-t.Y, t.X)
end
-- point de la bordure décalée de d au sommet i (onglet aux sommets intérieurs)
local function decale(pts: { Vector2 }, i: number, d: number): Vector2
	local n = #pts
	if i == 1 then
		return pts[1] + normale(pts[1], pts[2]) * d
	elseif i == n then
		return pts[n] + normale(pts[n - 1], pts[n]) * d
	end
	local n1, n2 = normale(pts[i - 1], pts[i]), normale(pts[i], pts[i + 1])
	local m = (n1 + n2).Unit
	return pts[i] + m * (d / m:Dot(n1))
end
-- bande entre les décalages d1 < d2 le long de pts, haut à y
local PLACE_RONDE
for _, rue in PLAN.rues do
	if rue.genre == "place" and rue.rayon then
		PLACE_RONDE = rue
	end
end
local function bande(parent: Instance, pts: { Vector2 }, d1: number, d2: number, y: number, ep: number, couleur: Color3, mat: Enum.Material, nom: string)
	for i = 1, #pts - 1 do
		local a = pts[i]
		local t = (pts[i + 1] - a).Unit
		local nr = normale(a, pts[i + 1])
		local function pos(u, v)
			return a + t * u + nr * v
		end
		local s1, s2 = decale(pts, i, d1), decale(pts, i, d2)
		local e1, e2 = decale(pts, i + 1, d1), decale(pts, i + 1, d2)
		-- Au débouché, chaque rive rejoint le cercle de son propre rayon.
		if PLACE_RONDE then
			local c, R = PLACE_RONDE.points[1], PLACE_RONDE.rayon
			local r = R - PLAN.trottoir - 1
			local function coupe(p, d)
				local rayon = r
				if nom == "Trottoir" then rayon = if math.abs(d) == math.max(math.abs(d1),math.abs(d2)) then R else r+.6
				elseif nom == "Bordure" and math.abs(d) == math.max(math.abs(d1),math.abs(d2)) then rayon = r+.6 end
				local axial = if nom == "Trottoir" or nom == "Bordure" then math.sqrt(rayon^2-d^2) else r-3
				return c+(p-c).Unit*axial+nr*d
			end
			if i==1 and (a-c).Magnitude<R then s1,s2=coupe(a,d1),coupe(a,d2) end
			if i+1==#pts and (pts[i+1]-c).Magnitude<R then e1,e2=coupe(pts[i+1],d1),coupe(pts[i+1],d2) end
		end
		local ua1, ua2 = (s1 - a):Dot(t), (s2 - a):Dot(t)
		local ub1, ub2 = (e1 - a):Dot(t), (e2 - a):Dot(t)
		local ua, ub = math.max(ua1, ua2), math.min(ub1, ub2)
		if ub > ua then
			local c = pos((ua + ub) / 2, (d1 + d2) / 2)
			local cf = CFrame.lookAt(V(c.X, y - ep / 2, c.Y), V(c.X + t.X, y - ep / 2, c.Y + t.Y))
			local p = part(parent, Vector3.new(d2 - d1, ep, ub - ua), cf, couleur, mat)
			p.Name = nom
		end
		if math.abs(ua1 - ua2) > 0.05 then
			if ua1 < ua2 then
				triangleDroit(parent, pos(ua2, d1), s1, s2, y, ep, couleur, mat)
			else
				triangleDroit(parent, pos(ua1, d2), s2, s1, y, ep, couleur, mat)
			end
		end
		if math.abs(ub1 - ub2) > 0.05 then
			if ub1 > ub2 then
				triangleDroit(parent, pos(ub2, d1), e1, e2, y, ep, couleur, mat)
			else
				triangleDroit(parent, pos(ub1, d2), e2, e1, y, ep, couleur, mat)
			end
		end
	end
end
-- coupe une polyligne par un disque : renvoie les morceaux hors du disque (bouts enfoncés de `marge` dans le disque)
local function horsDisque(pts: { Vector2 }, centre: Vector2, rayon: number, marge: number): { { Vector2 } }
	local morceaux, courant = {}, {}
	local function dedans(p)
		return (p - centre).Magnitude < rayon
	end
	local function bord(a, b) -- point de [a, b] sur le cercle de rayon (rayon − marge)
		local r = rayon - marge
		local d = b - a
		local f = a - centre
		local A, B, Cc = d:Dot(d), 2 * f:Dot(d), f:Dot(f) - r * r
		local disc = math.sqrt(math.max(0, B * B - 4 * A * Cc))
		local t1, t2 = (-B - disc) / (2 * A), (-B + disc) / (2 * A)
		local t = if dedans(a) then t2 else t1
		return a + d * math.clamp(t, 0, 1)
	end
	for i, p in pts do
		if i > 1 then
			local a = pts[i - 1]
			if dedans(a) and not dedans(p) then
				table.insert(courant, bord(a, p))
			elseif not dedans(a) and dedans(p) then
				table.insert(courant, bord(a, p))
				if #courant >= 2 then
					table.insert(morceaux, courant)
				end
				courant = {}
			end
		end
		if not dedans(p) then
			table.insert(courant, p)
		end
	end
	if #courant >= 2 then
		table.insert(morceaux, courant)
	end
	return morceaux
end
-- distance d'un point à l'axe d'une rue
local function distanceRue(q: Vector2, rue): number
	local d = math.huge
	for j = 2, #rue.points do
		local a, b = rue.points[j - 1], rue.points[j]
		local ab = b - a
		local t = math.clamp((q - a):Dot(ab) / ab:Dot(ab), 0, 1)
		d = math.min(d, (q - a - ab * t).Magnitude)
	end
	return d
end

-- lampadaire du gabarit (15 de haut), bras et tête tournés vers la chaussée
local function reverbere(parent: Instance, pied: Vector2, versRue: Vector2, couleur: Color3?)
	local m = modele(parent, "Lampadaire")
	local haut = PLAN.gabarit.lampadaire + 0.4
	local base = V(pied.X, Y_TROTTOIR, pied.Y)
	local dir = Vector3.new(versRue.X, 0, versRue.Y).Unit
	local cf = CFrame.lookAt(base, base + dir)
	part(m, Vector3.new(0.7, haut - 0.6, 0.7), cf * CFrame.new(0, (haut - 0.6) / 2, 0), C.metal, M.Metal)
	deco(part(m, Vector3.new(1.4, 0.8, 1.4), cf * CFrame.new(0, 0.4, 0), C.metal, M.Metal))
	deco(part(m, Vector3.new(0.35, 0.35, 3.4), cf * CFrame.new(0, haut - 0.8, -1.5), C.metal, M.Metal), true)
	deco(part(m, Vector3.new(1.3, 0.5, 2.2), cf * CFrame.new(0, haut - 0.65, -3.2), C.metalUse, M.Metal), true)
	local c = couleur or hex("FFC890")
	local verre = neon(m, Vector3.new(1.0, 0.12, 1.8), cf * CFrame.new(0, haut - 0.95, -3.2), c)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Color = c
	spot.Angle = 120
	spot.Range = 30
	spot.Brightness = 2.4
	spot.Shadows = false
	spot.Parent = verre
	-- flaque de lumière au sol sous la tête (le sol mouillé la renvoie)
	local flaque = cylindre(m, 0.02, 9, cf * CFrame.new(0, Y_CHAUSSEE - Y_TROTTOIR + 0.04, -3.2), c, M.Neon)
	flaque.Transparency = 0.8
	flaque.Name = "Flaque"
	deco(flaque)
	return m
end

-- Passage piéton : on marche de A vers B ; barres blanches de `l` de long (perpendiculaires à la marche),
-- 1,1 de large tous les 2,2. Peint sur la surface de haut y.
local BLANC = hex("E9ECF2")
local function zebre(parent: Instance, A: Vector2, B: Vector2, l: number, y: number)
	local d = B - A
	local n = math.floor(d.Magnitude / 2.2)
	if n < 1 then
		return
	end
	local t = d.Unit
	local debut = A + t * ((d.Magnitude - (n - 1) * 2.2) / 2)
	for k = 0, n - 1 do
		local c = debut + t * (k * 2.2)
		local p = part(parent, Vector3.new(1.1, 0.04, l), CFrame.lookAt(V(c.X, y + 0.02, c.Y), V(c.X - t.Y, y + 0.02, c.Y + t.X)), BLANC, M.SmoothPlastic)
		p.Name = "Zebre"
		deco(p)
	end
end
-- flèche en chevron peinte, pointe vers `dir`
local function fleche(parent: Instance, c: Vector2, dir: Vector2, y: number)
	for _, s in { -1, 1 } do
		local a = math.atan2(dir.X, dir.Y) + s * math.rad(35)
		local cf = CFrame.new(V(c.X, y + 0.02, c.Y)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -1.9)
		deco(part(parent, Vector3.new(0.6, 0.04, 4.2), cf, BLANC, M.SmoothPlastic)).Name = "Fleche"
	end
end

morceau("Rues", function(f)
	local a, b = PLAN.limite.min, PLAN.limite.max
	local centre = (a + b) / 2
	part(f, Vector3.new(b.X - a.X + 40, 4, b.Y - a.Y + 40), P(centre.X, Y_CHAUSSEE - 0.05 - 2, centre.Y), SOL.base, M.Concrete).Name = "Sol"
	local ruesFaites = modele(f, "Chaussees")
	local marquage = modele(f, "Marquage")
	local lampes = modele(f, "Lampadaires")
	local function chausseeMouillee(p: BasePart)
		p.Material = M.SmoothPlastic
		p.Reflectance = 0.06 -- Roblox ne reflète que le ciel (noir) : le mouillé vient des traînées de lumière
	end
	local function triangle(a,b,d,y,ep,col,mat)
		if (a-d).Magnitude > (a-b).Magnitude then b,d=d,b end
		if (b-d).Magnitude > (a-b).Magnitude then a,d=d,a end
		local axe=(b-a).Unit
		local pied=a+axe*(d-a):Dot(axe)
		triangleDroit(f,pied,a,d,y,ep,col,mat)
		triangleDroit(f,pied,b,d,y,ep,col,mat)
	end
	local bouches = {} -- débouchés des rues sur la place : { point, direction vers la place, demi-largeur }
	for _, rue in PLAN.rues do
		if rue.genre == "place" then
			continue
		end
		local morceaux = { rue.points }
		if PLACE_RONDE then
			morceaux = horsDisque(rue.points, PLACE_RONDE.points[1], PLACE_RONDE.rayon, 1.5)
		end
		if rue.genre == "venelle" then
			-- l'impasse commence au bord de la chaussée de la rue qu'elle quitte (pas de bande sur la chaussée)
			local pts = table.clone(rue.points)
			local dir = (pts[2] - pts[1]).Unit
			for _ = 1, 80 do
				local proche = false
				for _, autre in PLAN.rues do
					if autre.genre == "rue" and distanceRue(pts[1], autre) < autre.largeur / 2 + 0.6 then
						proche = true
					end
				end
				if not proche then
					break
				end
				pts[1] += dir * 0.5
			end
			if TEMOIN and not PLAN.dansTemoin(pts[#pts].X, pts[#pts].Y) then
				continue
			end
			bande(ruesFaites, pts, -rue.largeur / 2, rue.largeur / 2, Y_VENELLE, 1, SOL.venelle, M.Pavement, rue.nom)
			-- fond de l'impasse éclairé (on voit tout de suite qu'elle se termine) : applique contre la façade du fond
			local fin, avant = pts[#pts], pts[#pts - 1]
			local pied = fin + (fin - avant).Unit * 5.2
			local applique = modele(lampes, "Applique")
			local cf = CFrame.lookAt(V(pied.X, 0, pied.Y), V(avant.X, 0, avant.Y))
			deco(part(applique, Vector3.new(0.3, 0.3, 1.4), cf * CFrame.new(0, 8.6, -0.7), C.metal, M.Metal), true)
			local verre = neon(applique, Vector3.new(0.9, 1.2, 0.9), cf * CFrame.new(0, 8, -1.4), C.chaud)
			lumiere(verre, C.chaud, 26, 2)
			continue
		end
		local l, t = rue.largeur / 2, rue.trottoir
		for _, pts in morceaux do
			local milieu = (pts[1] + pts[#pts]) / 2
			if TEMOIN and not (PLAN.dansTemoin(pts[1].X, pts[1].Y) or PLAN.dansTemoin(pts[#pts].X, pts[#pts].Y)) then
				continue
			end
			local avant = #ruesFaites:GetChildren()
			bande(ruesFaites, pts, -l, l, Y_CHAUSSEE, 1, SOL.chaussee, M.SmoothPlastic, rue.nom)
			for i, p in ruesFaites:GetChildren() do
				if i > avant and p:IsA("BasePart") then
					chausseeMouillee(p)
				end
			end
			for _, s in { -1, 1 } do
				local d0, d1 = s * l, s * (l + 0.6)
				bande(ruesFaites, pts, math.min(d0, d1), math.max(d0, d1), Y_TROTTOIR + 0.04, 1.34, SOL.bordure, M.Concrete, "Bordure")
				local t0, t1 = s * (l + 0.6), s * (l + t)
				bande(ruesFaites, pts, math.min(t0, t1), math.max(t0, t1), Y_TROTTOIR, 1.3, SOL.trottoir, M.Pavement, "Trottoir")
				-- lignes de rive
				local r0, r1 = s * (l - 0.9), s * (l - 0.6)
				bande(marquage, pts, math.min(r0, r1), math.max(r0, r1), Y_CHAUSSEE + 0.02, 0.04, BLANC, M.SmoothPlastic, "Rive")
				if l >= 8 then -- double ligne d'axe sur la Grand-Rue
					local c0, c1 = s * 0.35, s * 0.6
					bande(marquage, pts, math.min(c0, c1), math.max(c0, c1), Y_CHAUSSEE + 0.02, 0.04, BLANC, M.SmoothPlastic, "Axe")
				end
			end
			-- passages piétons : à chaque bout de morceau (débouché sur la place, bout de rue) et de part et d'autre
			-- de chaque coude ; tirets de voie et flèches entre les deux
			local function traverse(c: Vector2, dir: Vector2)
				local nr = Vector2.new(-dir.Y, dir.X)
				zebre(marquage, c - nr * (l - 1.2), c + nr * (l - 1.2), 7, Y_CHAUSSEE)
			end
			local n = #pts
			for j = 1, n do
				local p = pts[j]
				if j == 1 or j == n then
					local dir = if j == 1 then (pts[2] - pts[1]).Unit else (pts[n] - pts[n - 1]).Unit
					local surPlace = PLACE_RONDE and (p - PLACE_RONDE.points[1]).Magnitude < PLACE_RONDE.rayon + 4
					if surPlace then
						local versPlace = if j == 1 then -dir else dir
						table.insert(bouches, { point = p, dir = versPlace, demi = l, largeur = l+t })
						traverse(p - versPlace * 7.5, versPlace)
					end
				else
					local d1, d2 = (p - pts[j - 1]).Unit, (pts[j + 1] - p).Unit
					local recul = (l + t) / math.tan(math.acos(math.clamp(d1:Dot(d2), -1, 1)) / 2 + 0.0001) * 0 + l + t + 6
					traverse(p - d1 * recul, d1)
					traverse(p + d2 * recul, d2)
				end
			end
			for j = 2, n do
				local u, v = pts[j - 1], pts[j]
				local L = (v - u).Magnitude
				local dir = (v - u).Unit
				local nr = normale(u, v)
				local libre0 = if j == 2 then 14 else l + t + 18
				local libre1 = if j == n then 14 else l + t + 18
				if l >= 8 then
					-- tirets entre les voies (4 voies de 5,5 sur la Grand-Rue)
					local z = libre0
					while z + 4 < L - libre1 do
						for _, s in { -1, 1 } do
							local c = u + dir * (z + 2) + nr * s * (l / 2)
							deco(part(marquage, Vector3.new(0.3, 0.04, 4), CFrame.lookAt(V(c.X, Y_CHAUSSEE + 0.02, c.Y), V(c.X + dir.X, Y_CHAUSSEE + 0.02, c.Y + dir.Y)), BLANC, M.SmoothPlastic)).Name = "Tiret"
						end
						z += 9
					end
					-- flèches : une par sens, au milieu du segment
					if L > 40 then
						fleche(marquage, u + dir * (L / 2) + nr * (l / 4 * 3), dir, Y_CHAUSSEE)
						fleche(marquage, u + dir * (L / 2 + 6) - nr * (l / 4 * 3), -dir, Y_CHAUSSEE)
					end
				end
				-- lampadaires LED tous les 34 studs environ, en quinconce, sur le trottoir près de la bordure
				local cumul, cote = 12, if j % 2 == 0 then 1 else -1
				while cumul < L - 8 do
					local pied = u + dir * cumul + nr * cote * (l + 1.4)
					local libre = true
					for _, autre in PLAN.rues do
						if autre ~= rue and autre.genre ~= "place" and distanceRue(pied, autre) < autre.largeur / 2 + 3 then
							libre = false
						end
					end
					if libre and (not TEMOIN or PLAN.dansTemoin(pied.X, pied.Y)) then
						reverbere(lampes, pied, -nr * cote, hex("E4EEFF"))
					end
					cumul += 34
					cote = -cote
				end
			end
		end
	end
	-- La place : un carrefour façon Shibuya. Chaussée mouillée, îlot de la statue au centre, anneau de trottoir clair
	-- coupé aux débouchés des rues, passages piétons en diagonale d'un débouché à l'autre (autour de l'îlot).
	if PLACE_RONDE then
		local c = PLACE_RONDE.points[1]
		local R = PLACE_RONDE.rayon
		local rT = R - PLAN.trottoir - 1 -- bord intérieur du trottoir
		local rI = 13.5 -- îlot de la statue
		local carrefour = cylindre(f, 1, 2 * rT + 1, P(c.X, Y_CHAUSSEE - 0.5, c.Y), SOL.chaussee, M.SmoothPlastic)
		carrefour.Name = "Carrefour"
		chausseeMouillee(carrefour)
		cylindre(f, 1.3, 2 * rI, P(c.X, Y_TROTTOIR - 0.65, c.Y), SOL.trottoir, M.Pavement).Name = "Ilot"
		couronne(f, P(c.X, 0, c.Y), rI - 0.6, rI, Y_TROTTOIR + 0.04, 1.34, 40, SOL.bordure, M.Concrete)
		-- Arcs découpés exactement sur les trois bords de chaque rue.

		-- passages en diagonale entre débouchés voisins (la corde passe à côté de l'îlot), et devant chaque débouché
		-- débouchés triés par angle ; entre deux voisins, un passage droit, ou en deux segments par le milieu
		-- de l'arc quand la corde passerait sur l'îlot de la statue
		local function angle(bo)
			return math.atan2(-bo.dir.Y, -bo.dir.X)
		end
		table.sort(bouches, function(x, y)
			return angle(x) < angle(y)
		end)
		local rZ = rT - 5
		for i, b1 in bouches do
			local b2 = bouches[i % #bouches + 1]
			if b2 == b1 then
				break
			end
			local a1, a2 = angle(b1), angle(b2)
			if a2 <= a1 then
				a2 += 2 * math.pi
			end
			local p1 = c + Vector2.new(math.cos(a1), math.sin(a1)) * rZ
			local p2 = c + Vector2.new(math.cos(a2), math.sin(a2)) * rZ
			local function sommet(r, x1, x2, u)
				local debut, fin = a1+math.asin(x1/r), a2-math.asin(x2/r)
				local a = debut+(fin-debut)*u
				return c+Vector2.new(math.cos(a),math.sin(a))*r
			end
			local function dalle(a,b,d,e,y,ep,col,mat)
				triangle(a,b,d,y,ep,col,mat)
				triangle(b,d,e,y,ep,col,mat)
			end
			local n = math.ceil((a2-a1)*9)
			local p,q,r
			for j=0,n do
				local u=j/n
				local x=sommet(rT,b1.demi,b2.demi,u)
				local y=sommet(rT+.6,b1.demi+.6,b2.demi+.6,u)
				local z=sommet(R,b1.largeur,b2.largeur,u)
				if j>0 then
					dalle(p,q,x,y,Y_TROTTOIR+.04,1.34,SOL.bordure,M.Concrete)
					dalle(q,r,y,z,Y_TROTTOIR,1.3,SOL.trottoir,M.Pavement)
				end
				p,q,r=x,y,z
			end
			local am = (a1 + a2) / 2
			local h = rZ * math.cos((a2 - a1) / 2)
			-- décalage le long du cercle pour ne pas peindre sur la bouche elle-même
			local marge1 = (b1.demi + 3) / rZ
			local marge2 = (b2.demi + 3) / rZ
			p1 = c + Vector2.new(math.cos(a1 + marge1), math.sin(a1 + marge1)) * rZ
			p2 = c + Vector2.new(math.cos(a2 - marge2), math.sin(a2 - marge2)) * rZ
			if a2 - a1 < math.pi and h > rI + 5 then
				zebre(marquage, p1, p2, 7, Y_CHAUSSEE)
			else
				local mil = c + Vector2.new(math.cos(am), math.sin(am)) * (rI + 9)
				zebre(marquage, p1, mil, 7, Y_CHAUSSEE)
				zebre(marquage, mil, p2, 7, Y_CHAUSSEE)
			end
			-- lampadaire sur le trottoir de la place, au milieu de l'arc entre deux débouchés
			local q = c + Vector2.new(math.cos(am), math.sin(am)) * (R - 2.5)
			reverbere(lampes, q, (c - q).Unit, hex("E4EEFF"))
		end
	end
	-- parvis devant les lieux : dalles claires
	for _, rue in PLAN.rues do
		if rue.genre ~= "place" or rue.rayon then
			continue
		end
		local q = rue.points
		local mil = (q[1] + q[2] + q[3] + q[4]) / 4
		if TEMOIN and not PLAN.dansTemoin(mil.X, mil.Y) then
			continue
		end
		-- Soustraire les quadrilatères de voirie, onglets compris.
		-- Chaque coupe conserve le côté extérieur et transmet le reste
		-- au bord suivant. Les morceaux restent convexes.
		local morceaux = {q}
		local function retrancher(bords)
			local resultat = {}
			for _,poly in morceaux do
				local restant = poly
				local dehors = {}
				for i,a in bords do
					local b = bords[i%4+1]
					local n = normale(a,b)
					local interieur, exterieur = {}, {}
					for j,p in restant do
						local suivant = restant[j%#restant+1]
						local u,v = (p-a):Dot(n), (suivant-a):Dot(n)
						table.insert(if u>=0 then interieur else exterieur,p)
						if u*v<0 then
							local coupe = p:Lerp(suivant,u/(u-v))
							table.insert(interieur,coupe)
							table.insert(exterieur,coupe)
						end
					end
					if #exterieur>=3 then table.insert(dehors,exterieur) end
					restant = interieur
					if #restant<3 then break end
				end
				if #restant<3 then table.insert(resultat,poly)
				else for _,d in dehors do table.insert(resultat,d) end end
			end
			morceaux=resultat
		end
		for _,voie in PLAN.rues do
			if voie.genre~="rue" then continue end
			local pts, l = voie.points, voie.largeur/2+voie.trottoir
			for i=1,#pts-1 do
				retrancher({decale(pts,i,-l),decale(pts,i+1,-l),decale(pts,i+1,l),decale(pts,i,l)})
			end
		end
		for _,poly in morceaux do
			for i=3,#poly do
				triangle(poly[1],poly[i-1],poly[i],Y_TROTTOIR,1.3,SOL.parvis,M.Pavement)
			end
		end
	end
	-- Rappel lisible dans l'axe du départ, fixé au garde-corps nord-ouest.
	local signal = CFrame.lookAt(V(-28.98,0,-25.42),V(-6.8,0,26.1))
	deco(part(f,Vector3.new(.18,7,.18),signal*CFrame.new(0,3.5,0),BLANC,M.Metal))
	local rappel = panneau(f,"TETSU  FORGE",signal*CFrame.new(-4,6.7,0),8.2,1.8,hex("FFB453"),false)
	rappel.Name = "RappelTetsu"
	-- fourgon de livraison garé au fond de la cour, contre le mur de gauche (gabarit : 15 de long, 7 de haut)
	local fourgon = modele(f, "Fourgon")
	local chassis = PLAN.repere(PLAN.lieux.Forge) * CFrame.new(53, 0, -PLAN.lieux.Forge.emprise.Y / 2 + 3)
	part(fourgon, Vector3.new(6.6, 5.6, 10.4), chassis * CFrame.new(0, 1.4 + 2.8, 2.3), hex("D9DCE2"), M.SmoothPlastic)
	part(fourgon, Vector3.new(6.6, 4.2, 4.6), chassis * CFrame.new(0, 1.4 + 2.1, -5.2), hex("C8CCD4"), M.SmoothPlastic)
	part(fourgon, Vector3.new(6.3, 1.9, 0.2), chassis * CFrame.new(0, 4.6, -7.4) * CFrame.Angles(math.rad(-18), 0, 0), C.vitre, M.Glass)
	deco(part(fourgon, Vector3.new(6.7, 0.6, 9), chassis * CFrame.new(0, 4.2, 2.5), C.cyan, M.Neon)).Transparency = 0.3
	fourgon.PrimaryPart = part(fourgon, Vector3.new(6.7, 0.5, 15), chassis * CFrame.new(0, 1.6, 0), hex("2A2426"), M.Metal)
	for _, s in { -1, 1 } do
		for _, z in { -4.6, 4.4 } do
			local roue = part(fourgon, Vector3.new(1, 2.8, 2.8), chassis * CFrame.new(3.05 * s, 1.4, z), hex("201D20"), M.Rubber)
			roue.Shape = Enum.PartType.Cylinder
		end
	end
	fourgon.WorldPivot = chassis
	local taille = fourgon:GetExtentsSize()
	assert(math.abs(taille.Z - PLAN.gabarit.fourgon.X) < 0.6 and math.abs(taille.Y - PLAN.gabarit.fourgon.Y) < 0.3, "Fourgon hors gabarit")
	if not TEMOIN then
		-- accès au terminal : escalier du gabarit (marches de 0,6 × 1) devant la terrasse
		local portes = PLAN.repere(PLAN.lieux.Portes)
		local n = 10
		for i = 1, n do
			local h = i * PLAN.gabarit.marche.X
			part(f, Vector3.new(30, h, PLAN.gabarit.marche.Y), portes * CFrame.new(0, h / 2, -(PLAN.lieux.Portes.emprise.Y / 2 - (n - i + 0.5) * PLAN.gabarit.marche.Y)), C.metalUse, M.DiamondPlate)
		end
	end
end)

-- 3. Portes des Failles (terrasse nord) --------------------------------------------
local PORTAILS = {
	{ id = "TempleGele", x = -60, ouvert = false },
	{ id = "VilleEnvahie", x = -20, ouvert = true },
	{ id = "NeoShibuya", x = 20, ouvert = false },
	{ id = "CoeurDeLaFaille", x = 60, ouvert = false },
}
local Z_PORTAIL = -115
local Y_TERRASSE = 6
local Y_ESTRADE = Y_TERRASSE + 1.5
local Y_ANNEAU = Y_ESTRADE + 10.5 -- centre de l'anneau (diamètre 20)

morceau("Portes", function(f)
	-- terrasse (+6) en dalles de métal
	-- (l'Éclair : terrasse de 150 × 46 avant l'échelle 0,8 du lieu, pour tenir dans l'emprise de 124)
	part(f, Vector3.new(150, 10, 46), P(0, Y_TERRASSE - 5, -117), hex("8A919C"), M.DiamondPlate).Name = "Terrasse"
	-- garde-corps avant (sauf l'escalier, au milieu) et côtés
	gardeCorps(f, Vector3.new(-75, Y_TERRASSE, -94.5), Vector3.new(-20, Y_TERRASSE, -94.5), C.neon)
	gardeCorps(f, Vector3.new(20, Y_TERRASSE, -94.5), Vector3.new(75, Y_TERRASSE, -94.5), C.neon)
	gardeCorps(f, Vector3.new(-74.5, Y_TERRASSE, -94.5), Vector3.new(-74.5, Y_TERRASSE, -140), C.neon)
	gardeCorps(f, Vector3.new(74.5, Y_TERRASSE, -94.5), Vector3.new(74.5, Y_TERRASSE, -140), C.neon)
	-- mur du fond en ruine, percé d'arches (piliers de hauteurs cassées, linteaux, néon dans les arches)
	for i = -3, 3 do
		local x = i * 20
		local h = 26 + ((i * 7) % 5) * 3
		part(f, Vector3.new(6, h, 4), P(x, Y_TERRASSE + h / 2, -139), C.pierre, M.Slate)
		deco(part(f, Vector3.new(4, 3, 3), P(x + dr(-1, 1), Y_TERRASSE + h + 1, -139) * CFrame.Angles(dr(-0.4, 0.4), 0, dr(-0.5, 0.5)), C.pierreClaire, M.Slate))
	end
	for i = -3, 2 do
		local x = i * 20 + 10
		if i ~= -2 then -- un linteau tombé
			part(f, Vector3.new(14, 4, 4), P(x, Y_TERRASSE + 24, -139), C.pierre, M.Slate)
		else
			deco(part(f, Vector3.new(14, 4, 4), P(x, Y_TERRASSE + 2.5, -134) * CFrame.Angles(0.1, 0.25, 0.32), C.pierre, M.Slate), true)
		end
	end
	for _, info in PORTAILS do
		local p = modele(f, info.id)
		local allume = info.ouvert and C.neon or C.eteint
		-- estrade octogonale (22 de diamètre, 1,5 de haut)
		local cfE = P(info.x, Y_TERRASSE + 0.75, Z_PORTAIL - 3)
		for k = 0, 3 do
			part(p, Vector3.new(22 * math.tan(math.pi / 8) + 0.1, 1.5, 22), cfE * CFrame.Angles(0, k * math.pi / 4, 0), C.metal, M.DiamondPlate)
		end
		cercleNeon(p, cfE * CFrame.new(0, 0.77, 0) * CFrame.Angles(0, math.pi / 8, 0), 10.6, 0.2, 8, allume)
		-- pieds de l'anneau
		for s = -1, 1, 2 do
			part(p, Vector3.new(3, 4, 4), P(info.x + s * 8.5, Y_ESTRADE + 2, Z_PORTAIL) * CFrame.Angles(0, 0, s * 0.35), C.metal, M.Metal)
		end
		-- anneau de 24 segments
		local cfA = P(info.x, Y_ANNEAU, Z_PORTAIL) * CFrame.Angles(math.rad(90), 0, 0) -- plan XZ du cf = plan vertical XY
		for k = 0, 23 do
			local a = k * 2 * math.pi / 24
			part(p, Vector3.new(2.9, 2, 2.4), cfA * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -9), k % 2 == 0 and C.metal or C.metalUse, M.Metal)
			if k % 6 == 0 then
				part(p, Vector3.new(1.4, 2.6, 3.6), cfA * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -10.6), C.metal, M.Metal)
			end
		end
		cercleNeon(p, cfA * CFrame.new(0, 1.25, 0), 10, 0.35, 24, allume)
		cercleNeon(p, cfA * CFrame.new(0, -1.25, 0), 10, 0.35, 24, allume)
		-- anneau intérieur qui tourne en sens inverse
		local interieur = modele(p, "AnneauInterieur")
		cercleNeon(interieur, cfA, 8, 0.6, 24, info.ouvert and C.faille or C.eteint)
		for k = 0, 5 do
			neon(interieur, Vector3.new(0.5, 0.7, 1.6), cfA * CFrame.Angles(0, k * math.pi / 3, 0) * CFrame.new(0, 0, -7.4), info.ouvert and C.cyan or C.eteint)
		end
		interieur.WorldPivot = P(info.x, Y_ANNEAU, Z_PORTAIL)
		tag(interieur, "NexusTourne", { Vitesse = info.ouvert and -40 or -6, Axe = "Z" })
		-- surface
		local surface = cylindre(p, 0.4, 15.5, cfA, info.ouvert and C.faille or C.vide, info.ouvert and M.Neon or M.Glass)
		deco(surface)
		surface.Name = "Surface"
		if info.ouvert then
			surface.Transparency = 0.15
			lumiere(surface, C.faille, 30, 2.5)
			tag(surface, "NexusPulse", { Periode = 2.5, Min = 0.6 })
			-- tourbillon : particules aspirées vers le centre du disque
			local tourbillon = part(p, Vector3.new(15, 15, 0.2), P(info.x, Y_ANNEAU, Z_PORTAIL + 0.4), C.faille, M.SmoothPlastic)
			tourbillon.Transparency = 1
			deco(tourbillon)
			tourbillon.Name = "Tourbillon"
			particules(tourbillon, {
				Shape = Enum.ParticleEmitterShape.Disc,
				ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
				ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
				EmissionDirection = Enum.NormalId.Back,
				Color = ColorSequence.new(C.cyan, C.failleIntense),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.05) }),
				Transparency = NumberSequence.new(0.1, 0.9),
				Lifetime = NumberRange.new(0.8, 1.2),
				Rate = 60,
				Speed = NumberRange.new(5, 8),
				RotSpeed = NumberRange.new(-200, 200),
			})
			-- aperçu de la ville en feu : cendres orangées qui s'échappent vers la terrasse
			particules(tourbillon, {
				EmissionDirection = Enum.NormalId.Back,
				Color = ColorSequence.new(C.orange, hex("FF4A2A")),
				LightEmission = 0.6,
				Size = NumberSequence.new(0.25, 0.1),
				Transparency = NumberSequence.new(0.2, 1),
				Lifetime = NumberRange.new(2, 3.5),
				Rate = 10,
				Speed = NumberRange.new(2, 5),
				SpreadAngle = Vector2.new(30, 30),
				Acceleration = Vector3.new(0, 1.5, 0),
			})
			-- lueur orangée au cœur du tourbillon
			local coeur = neon(p, Vector3.new(0.3, 5, 5), P(info.x, Y_ANNEAU, Z_PORTAIL + 0.25) * CFrame.Angles(0, math.rad(90), 0), C.orange)
			coeur.Shape = Enum.PartType.Cylinder
			coeur.Transparency = 0.5
			tag(coeur, "NexusPulse", { Periode = 1.3, Min = 0.5 })
		else
			-- 3 barres d'énergie et sceau hexagonal ; fissures figées sur la surface noire
			for b = -1, 1 do
				neon(p, Vector3.new(17, 0.5, 0.5), P(info.x, Y_ANNEAU + b * 4, Z_PORTAIL + 0.6), C.faille)
			end
			for k = 1, 4 do
				local a = dr(0, 2 * math.pi)
				local l = dr(3, 6)
				neon(p, Vector3.new(0.2, l, 0.1), P(info.x + math.cos(a) * (2 + l / 2), Y_ANNEAU + math.sin(a) * (2 + l / 2), Z_PORTAIL + 0.25) * CFrame.Angles(0, 0, a - math.pi / 2), C.faille).Transparency = 0.3
			end
			local sceau = modele(p, "Sceau")
			cercleNeon(sceau, P(info.x, Y_ANNEAU, Z_PORTAIL + 0.9) * CFrame.Angles(math.rad(90), 0, 0), 3.5, 0.3, 6, C.failleIntense)
			cercleNeon(sceau, P(info.x, Y_ANNEAU, Z_PORTAIL + 0.9) * CFrame.Angles(math.rad(90), math.rad(30), 0), 2.2, 0.2, 6, C.failleIntense)
			sceau.WorldPivot = P(info.x, Y_ANNEAU, Z_PORTAIL + 0.9)
			tag(sceau, "NexusTourne", { Vitesse = 10, Axe = "Z" })
		end
		-- cercle du groupe au sol, devant l'anneau, et chevrons vers le portail
		cercleNeon(p, P(info.x, Y_TERRASSE + 0.12, -103), 8, 0.25, 32, info.ouvert and C.cyan or C.eteint)
		for k = 0, 2 do
			local z = -97 - k * 4
			for s = -1, 1, 2 do
				neon(p, Vector3.new(0.3, 0.1, 3), P(info.x + s * 1, Y_TERRASSE + 0.12, z) * CFrame.Angles(0, s * math.rad(45), 0), info.ouvert and C.cyan or C.eteint)
			end
		end
		-- poussière d'énergie autour du portail
		if info.ouvert then
			local poussiere = part(p, Vector3.new(22, 1, 8), P(info.x, Y_ESTRADE + 0.5, Z_PORTAIL), C.cyan, M.SmoothPlastic)
			poussiere.Transparency = 1
			deco(poussiere)
			particules(poussiere, {
				Color = ColorSequence.new(C.cyan),
				Size = NumberSequence.new(0.2, 0),
				Transparency = NumberSequence.new(0.3, 1),
				Lifetime = NumberRange.new(3, 5),
				Rate = 8,
				Speed = NumberRange.new(1, 2),
				EmissionDirection = Enum.NormalId.Top,
			})
		end
	end
	-- lampadaires sur la terrasse, entre les portails
	for _, x in { -72, -40, 0, 40, 72 } do
		lampadaire(f, Vector3.new(x, Y_TERRASSE, -98), 18)
	end
	enseigne(f, "PORTES DES FAILLES", Vector3.new(0, 44, -132), Vector3.new(0, 44, 0), 64, 8)
	-- tour du Terminal (l'Éclair) : le repère qu'on voit de toute la ville, au-dessus des toits, derrière les arches.
	-- Lumière par l'écran géant, les fenêtres et la balise (pas de traits de néon décoratifs).
	local tour = modele(f, "TourTerminal")
	local hT, zT = 118, -152
	part(tour, Vector3.new(20, hT, 18), P(0, Y_TERRASSE + hT / 2, zT), hex("23222E"), M.Concrete).Name = "Corps"
	part(tour, Vector3.new(24, 6, 22), P(0, Y_TERRASSE + hT + 3, zT), hex("2C2B38"), M.Metal)
	for k = 0, 9 do -- fenêtres éclairées, quelques-unes par niveau, sur la face sud
		for c = -1, 1 do
			if (k * 3 + c) % 4 ~= 0 then
				local fen = neon(tour, Vector3.new(3.4, 2.4, 0.1), P(c * 6, Y_TERRASSE + 14 + k * 7, zT + 9.05), if (k + c) % 3 == 0 then C.cyan else hex("DCEBFF"))
				fen.Transparency = 0.35
			end
		end
	end
	posePub(tour, "Pub_Geant", CFrame.lookAt(V(0, Y_TERRASSE + hT - 18, zT + 9.6), V(0, Y_TERRASSE + hT - 18, 0)), nil, 0.95, true)
	enseigneVerticale(tour, "ターミナル", CFrame.lookAt(V(-11.5, Y_TERRASSE + 62, zT + 6), V(-11.5, Y_TERRASSE + 62, 100)), 22, C.cyan)
	part(tour, Vector3.new(1.4, 28, 1.4), P(0, Y_TERRASSE + hT + 20, zT), C.metal, M.Metal)
	local balise = neon(tour, Vector3.new(3.2, 3.2, 3.2), P(0, Y_TERRASSE + hT + 35, zT), C.failleIntense)
	balise.Name = "Balise"
	lumiere(balise, C.faille, 60, 3)
	tag(balise, "NexusPulse", { Periode = 2.4, Min = 0.3 })
end)

-- 4. Forge (ouest) : la fonderie TETSU FORGE (docs/NEXUS.md § 5.3, tour 6) -----------------------------------
-- Bâtiment du lot Q (ServerStorage.DecorModels.Nexus.Forge.Usine, tools/blender_forge_usine.py) : façade à 6 studs
-- du repère Nexus.Jeu.Stations.Forge.Comptoir (section 9, qui ne bouge pas), qui tombe sous l'auvent du guichet.
-- Machines et enseignes du lot R posées sur les ancres du modèle (ou à leur place, repère Usine) ; un modèle
-- absent est sauté. Lumières, fumée et braises ici ; leurs mouvements côté client (Controllers/NexusDecor).
morceau("Forge", function(f)
	-- Quai de chargement côté est. Le passage central reste libre jusqu'au guichet.
	local emprise = PLAN.lieux.Forge.emprise
	local kForge = placements.Forge[4]
	part(f, Vector3.new(emprise.Y / kForge, 4, emprise.X / kForge), P(-104, -1.98, 0), hex("423E40"), M.Concrete).Name = "Sol"
	for _, z in {-18, 15} do
		lampadaire(f, Vector3.new(-76, 0, if z > 0 then 29 else -22), 10) -- hors de l'axe de la porte et du marteau-pilon
		for i = 0, 3 do
			deco(part(f, Vector3.new(4, .04, .52), P(-78, .06, z + i * 1.4) * CFrame.Angles(0, .52, 0), hex("CA9049"), M.Metal))
		end
	end
	caisse(f, P(-81, 1, -21), 2)
	caisse(f, P(-78.7, .8, -21.2) * CFrame.Angles(0, -.18, 0), 1.6)
	local FORGE = game:GetService("ServerStorage").DecorModels.Nexus:FindFirstChild("Forge")
	if not (FORGE and FORGE:FindFirstChild("Usine")) then
		return
	end
	-- pivot : au sol, au milieu de la façade (x = −86), −Z vers la place (est) ; +X du modèle = sud
	local pivot = CFrame.lookAt(V(-86, 0, 0), V(-85, 0, 0))
	local usine = FORGE.Usine:Clone()
	usine:PivotTo(pivot)
	usine.Parent = f
	local function L(x: number, y: number, z: number): CFrame
		return pivot * CFrame.new(x, y, z)
	end
	local ancres = usine.Ancres

	-- lumières (une Part invisible par lumière ; les Light sont animées par NexusDecor)
	local function lampe(nom: string, cf: CFrame, sorte: string, couleur: Color3, portee: number, eclat: number, angle: number?): Part
		local p = part(f, Vector3.new(1, 1, 0.2), cf, couleur, M.SmoothPlastic)
		p.Name = nom
		p.Transparency = 1
		deco(p)
		local l = Instance.new(sorte) :: any
		l.Color = couleur
		l.Range = portee
		l.Brightness = eclat
		l.Shadows = false
		if angle then
			l.Face = Enum.NormalId.Front
			l.Angle = angle
		end
		l.Parent = p
		return p
	end
	local feu = hex("FF7A2F")
	-- le four éclaire la niche et déborde sur la cour par la porte de quai (source principale du lieu)
	-- (portées courtes : les lumières traversent les murs, la cour ne doit pas virer toute entière à l'orange)
	tag(lampe("LueurFour", L(15.5, 3.5, 3.6), "PointLight", feu, 11, 6), "NexusFeu", { Min = 0.55, Vitesse = 5 })
	tag(lampe("LueurFond", L(11, 6, 4.5), "PointLight", hex("E8A05A"), 8, 3), "NexusFeu", { Min = 0.5, Vitesse = 3 })
	tag(lampe("LueurPorte", L(14.5, 6.5, 1.0) * CFrame.Angles(math.rad(-50), 0, 0), "SurfaceLight", feu, 14, 1, 55), "NexusFeu", { Min = 0.6, Vitesse = 4 })
	-- guichet : lampe froide sous l'auvent
	lampe("LumiereGuichet", L(0, 4.2, -4), "PointLight", hex("DCEBFF"), 10, 0.9)
	-- point froid vu de la place : écran cyan au-dessus du guichet (la porte de quai a son portail LED dans le modèle v5)
	local ecranPos = L(2.2, 6.8, -0.3).Position
	local ecran = ecranHolo(f, CFrame.lookAt(ecranPos, ecranPos + pivot.LookVector), 2.2, 1.4, "テツ\nFORGE 24H")
	ecran.Name = "EcranGuichet"
	-- fenêtres de l'annexe (faible)
	lampe("LumiereAnnexe", L(-15, 10, -2), "PointLight", hex("8FA6C8"), 14, 0.5)
	-- l'écran du toit (pièce Ecran, ouverture 7,5 x 3,3 tournée vers la place) passe une pub de la ville.
	-- Tirage à part (graine fixe) : la suite des pubs des autres sections ne change pas.
	local ecranToit = usine:FindFirstChild("Ecran") :: BasePart?
	if ecranToit then
		ecranToit.Transparency = 1
		local pub = part(f, Vector3.new(7.4, 3.2, 0.1), L(0.5, 18.7, 2.92), hex("0A0A10"), M.SmoothPlastic)
		pub.Name = "PubToit"
		deco(pub)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.Brightness = 0.7
		gui.Parent = pub
		local tirage = rngP
		rngP = Random.new(4242)
		contenuPub(gui, PUBS[15], false) -- CHROME+ « un bras neuf en 1 heure » : à côté d'une forge
		rngP = tirage
		tag(pub, "NexusGresille", { Frequence = 0.25 })
	end

	-- balises rouges des cheminées : la pièce Neon_Balise clignote, une lumière par cheminée
	local balise = usine:FindFirstChild("Neon_Balise") :: BasePart?
	if balise then
		for _, x in { 17, 9 } do
			local a = Instance.new("Attachment")
			a.Name = "Balise"
			a.WorldPosition = L(x, 36.3, 26.1).Position
			a.Parent = balise
			local l = Instance.new("PointLight")
			l.Color = C.alerte
			l.Range = 12
			l.Brightness = 3
			l.Shadows = false
			l.Parent = a
		end
		tag(balise, "NexusClignote", { Periode = 1.6, Allume = 0.2 })
	end

	-- fumée et braises des cheminées (aux ancres Ancre_Fumee1 et Ancre_Fumee2)
	for k, nom in { "Ancre_Fumee1", "Ancre_Fumee2" } do
		local ancre = ancres:FindFirstChild(nom) :: Attachment?
		if not ancre then
			continue
		end
		local bouche = part(f, Vector3.new(2.4, 0.2, 2.4), CFrame.new(ancre.WorldPosition), C.metal, M.SmoothPlastic)
		bouche.Name = "Fumee" .. k
		bouche.Transparency = 1
		deco(bouche)
		local fumee = particules(bouche, {
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			-- gris chaud qui se lit sur le ciel de nuit, le bas éclairé en orange par le feu de la cheminée
			LightEmission = 0.15,
			LightInfluence = 0.3,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, hex("C9784A")),
				ColorSequenceKeypoint.new(0.18, hex("8C7F78")),
				ColorSequenceKeypoint.new(1, hex("5E5652")),
			}),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.65), NumberSequenceKeypoint.new(1, 1) }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 11) }),
			Lifetime = NumberRange.new(7, 10),
			Rate = 3,
			Speed = NumberRange.new(3, 5),
			SpreadAngle = Vector2.new(12, 12),
			Acceleration = Vector3.new(0, 0.4, 0) + pivot.RightVector * 0.8, -- le vent pousse la fumée vers le sud
			RotSpeed = NumberRange.new(-15, 15),
			Rotation = NumberRange.new(0, 360),
			EmissionDirection = Enum.NormalId.Top,
		})
		fumee.Name = "Fumee"
		local braises = particules(bouche, {
			Color = ColorSequence.new(hex("FFB15A"), feu),
			Size = NumberSequence.new(0.25, 0),
			Lifetime = NumberRange.new(1.8, 3),
			Rate = 6,
			Speed = NumberRange.new(5, 9),
			SpreadAngle = Vector2.new(25, 25),
			Acceleration = Vector3.new(0, -2, 0) + pivot.RightVector * 1.2,
			EmissionDirection = Enum.NormalId.Top,
		})
		braises.Name = "Braises"
		-- lueur du feu au fond de la bouche
		tag(lampe("LueurCheminee" .. k, CFrame.new(ancre.WorldPosition + Vector3.new(0, 1, 0)), "PointLight", feu, 8, 1.2), "NexusFeu", { Min = 0.4, Vitesse = 3 })
	end

	-- reflet du feu de la bouche sur le haut des fûts (colliers, bagues à feux et échelle sont dans le modèle v5)
	for k, cx in { 17, 9 } do
		tag(lampe("RefletFut" .. k, L(cx, 34.6, 28 - 2.6), "PointLight", feu, 7, 1.6), "NexusFeu", { Min = 0.45, Vitesse = 3 })
	end

	-- machines et enseignes du lot R (asset 105009392275991), posées sans rotation dans le repère Usine.
	-- Les pivots du lot R sont au sol, au milieu, devant (−Z) ; les enseignes ont leur pivot en bas.
	local DEG = math.rad
	local PLACES: { [string]: CFrame } = {
		Four = CFrame.new(17.3, 0, 0.8),
		Enclume = CFrame.new(11.8, 0, 0.8),
		PontRoulant = CFrame.new(14.5, 6.4, 0.3), -- bas du creuset à 6,4 : il passe sous le volet (7,5)
		Reacteur = CFrame.new(-15, 0, -7),
		MarteauPilon = CFrame.new(23, 0, -7),
		Cuve = CFrame.new(-9, 0, -5.5),
		Ratelier = CFrame.new(-21, 0, -1.3),
		-- tourné vers la porte de quai, autour de l'axe vertical du socle (point local (0, 0, 2))
		BrasRobot = CFrame.new(7.5, 0, -6) * CFrame.new(0, 0, 2) * CFrame.Angles(0, DEG(-90), 0) * CFrame.new(0, 0, -2),
		Enseigne_Nom = CFrame.new(7, 11.2, -1.2),
		Enseigne_Kana = CFrame.new(-20.4, 9.0, -1.0),
	}
	local poses: { [string]: Model } = {}
	for nom, ou in PLACES do
		local src = FORGE:FindFirstChild(nom)
		if not (src and src:IsA("Model")) then
			continue
		end
		local m = src:Clone()
		m:PivotTo(pivot * ou)
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
			end
		end
		m.Parent = f
		poses[nom] = m
	end
	local function sous(m: Model?, nom: string): Model?
		local d = m and m:FindFirstChild(nom, true)
		return if d and d:IsA("Model") then d else nil
	end
	local function neonsFeu(m: Model?, mini: number, vitesse: number)
		if not m then
			return
		end
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Name:match("^Neon_Orange") then
				tag(p, "NexusFeu", { Min = mini, Vitesse = vitesse })
			end
		end
	end

	-- pont roulant : le chariot et le creuset font le même aller-retour, en phase
	local chariot, creuset = sous(poses.PontRoulant, "Chariot"), sous(poses.PontRoulant, "Creuset")
	if chariot then
		tag(chariot, "NexusVaVient", { Amplitude = 4.2, Periode = 14, Axe = "X", Phase = 0 })
	end
	if creuset and not (chariot and creuset:IsDescendantOf(chariot)) then
		tag(creuset, "NexusVaVient", { Amplitude = 4.2, Periode = 14, Axe = "X", Phase = 0 })
	end
	-- marteau-pilon : la tête frappe le lingot, gerbe d'étincelles à l'impact (émetteur dans la tête, au pivot)
	local tete = sous(poses.MarteauPilon, "Tete")
	if tete then
		tag(tete, "NexusFrappe", { Course = 2, Periode = 2.4, Axe = "Y", Gerbe = 30 })
		local porteur = tete:FindFirstChildWhichIsA("BasePart", true)
		if porteur then
			local a = Instance.new("Attachment")
			a.Name = "Impact"
			a.WorldCFrame = tete:GetPivot()
			a.Parent = porteur
			particules(porteur, {
				Color = ColorSequence.new(hex("FFD27A"), feu),
				Size = NumberSequence.new(0.3, 0),
				Lifetime = NumberRange.new(0.4, 0.9),
				Rate = 0,
				Speed = NumberRange.new(10, 18),
				SpreadAngle = Vector2.new(70, 70),
				Acceleration = Vector3.new(0, -40, 0),
			}).Name = "Etincelles"
			-- l'émetteur suit l'Attachment d'impact
			local em = porteur:FindFirstChild("Etincelles") :: ParticleEmitter
			em.Parent = a
		end
		tag(lampe("LueurLingot", pivot * PLACES.MarteauPilon * CFrame.new(0, 2.6, 2.5), "PointLight", feu, 8, 1.5), "NexusFeu", { Min = 0.5, Vitesse = 6 })
	end
	-- bras robot : chaîne à 3 articulations (chaque pièce suit la précédente), animée par NexusChaine
	if poses.BrasRobot then
		local reglages = { Bras_1 = { "X", 12, 0 }, Bras_2 = { "X", 18, 0.18 }, Pince = { "Y", 35, 0.35 } }
		local ok = true
		for n, r in reglages do
			local j = sous(poses.BrasRobot, n)
			if j then
				j:SetAttribute("Axe", r[1])
				j:SetAttribute("Angle", r[2])
				j:SetAttribute("Decalage", r[3])
			else
				ok = false
			end
		end
		if ok then
			tag(poses.BrasRobot, "NexusChaine", { Articulations = "Bras_1,Bras_2,Pince", Periode = 6 })
		end
	end
	-- réacteur : le cœur tourne, la faille violette respire
	local coeur = sous(poses.Reacteur, "Coeur")
	if coeur then
		tag(coeur, "NexusTourne", { Vitesse = 40, Axe = "Y" })
		tag(lampe("LueurReacteur", coeur:GetPivot(), "PointLight", C.faille, 12, 1.6), "NexusPulse", { Periode = 2.6, Min = 0.5 })
	end
	-- cuve de trempe : vapeur au-dessus de l'huile
	if poses.Cuve then
		local surface = part(f, Vector3.new(3.2, 0.1, 3.2), pivot * PLACES.Cuve * CFrame.new(0, 2.15, 2), C.metal, M.SmoothPlastic)
		surface.Name = "VapeurCuve"
		surface.Transparency = 1
		deco(surface)
		particules(surface, {
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			LightEmission = 0.1,
			LightInfluence = 0.5,
			Color = ColorSequence.new(hex("B8B0A8"), hex("6E6862")),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 4) }),
			Lifetime = NumberRange.new(2.5, 4),
			Rate = 4,
			Speed = NumberRange.new(1, 2),
			SpreadAngle = Vector2.new(20, 20),
			Acceleration = Vector3.new(0, 0.6, 0),
			EmissionDirection = Enum.NormalId.Top,
		})
	end
	-- métal en fusion : bouche et rigole du four, creuset, lingots
	neonsFeu(poses.Four, 0.55, 5)
	neonsFeu(poses.PontRoulant, 0.6, 4)
	neonsFeu(poses.Enclume, 0.6, 3)
	neonsFeu(poses.MarteauPilon, 0.6, 3)
	local nomEns = poses.Enseigne_Nom
	if nomEns then
		tag(nomEns:FindFirstChild("Lettre_7", true) or nomEns, "NexusGresille", { Frequence = 0.2 }) -- le O de FORGE
		lampe("LumiereEnseigne", ancres.Ancre_EnseigneNom.WorldCFrame * CFrame.new(0, 0, -1.5), "PointLight", feu, 20, 1)
	end
	if poses.Enseigne_Kana then
		lampe("LumiereKana", ancres.Ancre_EnseigneKana.WorldCFrame * CFrame.new(0, 0, -1.5), "PointLight", C.cyan, 14, 0.5)
	end
end)

-- Murs du kit : 3 versions de la texture par module (murs v5 du 2026-12-16 : béton photo CC0 avec relief et
-- brillance, tools/blender_temoin.py), rangées dans DecorModels.Nexus.Kit.Variantes.<Module>.Variante_<n>. La version
-- de chaque mur posé est tirée de sa position (même façade à chaque reconstruction) ; la teinte de l'immeuble est gardée.
local VARIANTES_MURS = game:GetService("ServerStorage").DecorModels.Nexus.Kit:FindFirstChild("Variantes")
-- Gabarit R6 (tour 10) : les immeubles sont construits dans les unités du kit (étage de 6), puis agrandis de K_KIT
-- (étage de 9,5 en jeu). Le rez-de-chaussée fait PLAN.gabarit.rdc en jeu : mur et rideau étirés en hauteur de 1,8
-- (porte ≈ 7, tôle du rideau à 9,3), bandeau de béton jusqu'à 12 ; étals en pièces (comptoir à 3, auvent à 9,2).
local K_KIT = PLAN.gabarit.etage / 6
local RDC_KIT = PLAN.gabarit.rdc / K_KIT
local Y_RDC, Z_RDC = 1.8 / K_KIT, 1.8 / K_KIT
-- ouverture de boutique dans Mur_Rdc (unités du kit avant étirement) : largeur × hauteur, centre en x, bas
local VITRINE, VITRINE_X, VITRINE_Y0 = Vector2.new(7.4, 4.2), 0.4, 0.2
local function yEtage(e: number): number -- bas de l'étage e (1 = premier étage), unités du kit
	return RDC_KIT + (e - 1) * 6
end
local function habillerMur(p: MeshPart)
	local dossier = VARIANTES_MURS and VARIANTES_MURS:FindFirstChild(p.Name)
	local actuelle = p:FindFirstChildOfClass("SurfaceAppearance")
	if not (dossier and actuelle) then
		return
	end
	local pos = p:GetPivot().Position
	local n = #dossier:GetChildren()
	local k = (math.floor(pos.X / 2) * 7 + math.floor(pos.Y / 2) * 3 + math.floor(pos.Z / 2) * 13) % n + 1
	local sa = (dossier:FindFirstChild("Variante_" .. k) or dossier:GetChildren()[1]):Clone()
	sa.Name = "SurfaceAppearance"
	sa.Color = actuelle.Color
	actuelle:Destroy()
	sa.Parent = p
end

-- Fouillis de façade (murs v5, 2026-12-16) : tuyau de descente, climatiseurs, grille, boîtier électrique, parabole
-- (pièces Blender de DecorModels.Nexus.Kit.Facade, tools/blender_temoin.py), enseignes verticales à katakana,
-- affiches déchirées, faisceaux de câbles (Beams, sans triangles). `o` = repère du module du rez-de-chaussée
-- (pivot en bas, au milieu, devant ; −Z vers la rue), `s` = largeur / 12. Tirage à part, graine = position de la
-- façade : le reste du décor ne bouge pas, et la même façade a toujours le même fouillis.
local FACADE_KIT = game:GetService("ServerStorage").DecorModels.Nexus.Kit:FindFirstChild("Facade")
local IMAGES_FACADE = {
	enseignes = { "rbxassetid://134330953792474", "rbxassetid://96772386571590", "rbxassetid://102103313175303" },
	affiches = { "rbxassetid://111210528040886", "rbxassetid://123215795661073", "rbxassetid://126219217886022" },
}
local function fouillisFacade(m: Instance, o: CFrame, s: number, etages: number, sousPub: (number) -> boolean)
	if not FACADE_KIT then
		return
	end
	local q = o.Position
	local r = Random.new(math.floor(q.X * 7.3) * 92821 + math.floor(q.Z * 3.1) * 68917 + math.floor(q.Y))
	local function piece(nom: string, cf: CFrame)
		local c = FACADE_KIT[nom]:Clone()
		c:PivotTo(cf)
		c.Parent = m
	end
	local haut = yEtage(etages + 1) + 1.9 -- haut de la corniche
	-- tuyau de descente sur toute la hauteur, entre deux fenêtres ou au bord du module
	if r:NextNumber() < 0.8 then
		local x = ({ 2, -2, 5.6, -5.6 })[r:NextInteger(1, 4)] * s
		piece("Tuyau", o * CFrame.new(x, RDC_KIT - 6, 0))
		for e = 0, etages do
			if not sousPub(e) then
				piece("Tuyau", o * CFrame.new(x, if e == 0 then 0 else yEtage(e), 0))
			end
		end
	end
	-- climatiseurs sous les fenêtres
	for e = 1, etages do
		if not sousPub(e) and r:NextNumber() < 0.3 then
			piece("Clim", o * CFrame.new(({ 4, 0, -4 })[r:NextInteger(1, 3)] * s, yEtage(e) + 0.6, 0))
		end
	end
	-- rez-de-chaussée, pan de mur large (x = 4,9) : grille d'aération en haut, boîtier ou affiche en bas
	if r:NextNumber() < 0.5 then
		piece("Grille", o * CFrame.new(4.9 * s, 4.5 * Y_RDC, 0))
	end
	if r:NextNumber() < 0.45 then
		piece("Boitier", o * CFrame.new(4.9 * s, 2.6, 0))
	elseif r:NextNumber() < 0.7 then
		local a = Instance.new("Part")
		a.Name = "Affiche"
		a.Anchored, a.CanCollide, a.CanQuery, a.CastShadow = true, false, false, false
		a.Transparency = 1
		a.Size = Vector3.new(1.6 * math.min(s, 1.2), 2.4, 0.05)
		a.CFrame = o * CFrame.new(4.9 * s, 2.2, -0.04) * CFrame.Angles(0, 0, math.rad(r:NextNumber(-4, 4)))
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Front
		d.Texture = IMAGES_FACADE.affiches[r:NextInteger(1, 3)]
		d.Color3 = Color3.new(0.55, 0.55, 0.6) -- affiche délavée, pas plus claire que le mur
		d.Parent = a
		a.Parent = m
	end
	-- enseigne verticale lumineuse entre deux fenêtres
	if etages >= 1 and r:NextNumber() < 0.35 then
		local e = r:NextInteger(1, etages)
		if not sousPub(e) then
			local x = ({ 2, -2 })[r:NextInteger(1, 2)] * s
			local b = Instance.new("Part")
			b.Name = "EnseigneVerticale"
			b.Anchored, b.CanCollide, b.CanQuery = true, false, false
			b.Material = Enum.Material.SmoothPlastic
			b.Color = Color3.fromRGB(14, 10, 22)
			b.Size = Vector3.new(1, 3, 0.32)
			b.CFrame = o * CFrame.new(x, yEtage(e) + 3.0, -0.17)
			local g = Instance.new("SurfaceGui")
			g.Face = Enum.NormalId.Front
			g.LightInfluence = 0
			g.Brightness = 1.6
			g.CanvasSize = Vector2.new(128, 384)
			local im = Instance.new("ImageLabel")
			im.Size = UDim2.fromScale(1, 1)
			im.BackgroundTransparency = 1
			im.Image = IMAGES_FACADE.enseignes[r:NextInteger(1, 3)]
			im.Parent = g
			g.Parent = b
			b.Parent = m
		end
	end
	-- parabole sur le toit
	if r:NextNumber() < 0.45 then
		piece("Parabole", o * CFrame.new(r:NextNumber(-4, 4) * s, haut - 0.2, 0.6) * CFrame.Angles(0, math.rad(r:NextNumber(-35, 35)), 0))
	end
	-- faisceaux de câbles d'un bord à l'autre, en haut d'un étage (Beams : aucun triangle)
	local nb = if etages >= 2 then r:NextInteger(0, 2) else 0
	if nb > 0 then
		local ancre = Instance.new("Part")
		ancre.Name = "Cables"
		ancre.Anchored, ancre.CanCollide, ancre.CanQuery, ancre.CanTouch = true, false, false, false
		ancre.Transparency = 1
		ancre.Size = Vector3.new(0.2, 0.2, 0.2)
		ancre.CFrame = o
		for _ = 1, nb do
			local e = r:NextInteger(1, etages)
			local y = yEtage(e) + 5.6
			local fleche = r:NextNumber(0.5, 1.1)
			for k = 0, r:NextInteger(1, 2) do
				local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
				local z = -0.3 - 0.1 * k
				-- axe des attaches vers le bas : les deux courbes de Bézier pendent
				a0.CFrame = CFrame.new(-6 * s, y - 0.12 * k, z) * CFrame.Angles(0, 0, -math.pi / 2)
				a1.CFrame = CFrame.new(6 * s, y - 0.12 * k, z) * CFrame.Angles(0, 0, -math.pi / 2)
				a0.Parent, a1.Parent = ancre, ancre
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = a0, a1
				b.CurveSize0 = (fleche + 0.2 * k) * 1.33
				b.CurveSize1 = -(fleche + 0.2 * k) * 1.33
				b.Width0, b.Width1 = 0.09, 0.09
				b.Segments = 12
				b.FaceCamera = true
				b.Color = ColorSequence.new(Color3.fromRGB(14, 14, 18))
				b.LightInfluence = 1
				b.Transparency = NumberSequence.new(0)
				b.Parent = ancre
			end
		end
		ancre.Parent = m
	end
end

-- 5. Boutique (est) : l'épicerie 24/7 RIFT-MART (docs/NEXUS.md § 5.4) ------------------------------------
-- Bâtiment modélisé dans Blender (tools/blender_epicerie.py), assemblé par tools/map/epicerie.luau dans
-- ServerStorage.DecorModels.Nexus.Boutique.Epicerie. Ne se visite pas : vitrine, caisse et entrée sont fermées par
-- les collisions. La caisse entoure le repère Nexus.Jeu.Stations.Boutique.Comptoir (section 9, qui ne bouge pas).
morceau("Boutique", function(f)
	bruler(15) -- tirages des anciens câbles de l'échoppe en conteneurs : le reste du décor ne bouge pas
	local emprise = PLAN.lieux.Boutique.emprise
	part(f, Vector3.new(emprise.Y, 4, emprise.X), P(104, -1.98, 2), hex("423E40"), M.Concrete).Name = "Sol"
	local BOUTIQUE = game:GetService("ServerStorage").DecorModels.Nexus:FindFirstChild("Boutique")
	if not (BOUTIQUE and BOUTIQUE:FindFirstChild("Epicerie")) then
		return
	end
	-- pivot : façade en x = 97,5 (le Comptoir est juste devant), −Z vers la place (ouest)
	local pivot = CFrame.lookAt(V(97.5, 0, 2), V(96.5, 0, 2))
	local epicerie = BOUTIQUE.Epicerie:Clone()
	epicerie:PivotTo(pivot)
	epicerie.Parent = f
	local function L(x: number, y: number, z: number): CFrame
		return pivot * CFrame.new(x, y, z)
	end

	-- collisions : bâtiment (angle −X arrondi, côté ouvert de la rue, rayon 5), étal, distributeurs
	local function collision(taille: Vector3, cf: CFrame): Part
		local c = part(f, taille, cf, C.metal, M.SmoothPlastic)
		c.Name = "Collision"
		c.Transparency = 1
		c.CastShadow = false
		return c
	end
	collision(Vector3.new(35, 13, 20), L(2.5, 6.5, 10))
	collision(Vector3.new(5, 13, 15), L(-17.5, 6.5, 12.5))
	collision(Vector3.new(13, 10, 10), L(-15, 6.5, 5) * CFrame.Angles(0, 0, math.rad(90))).Shape = Enum.PartType.Cylinder
	collision(Vector3.new(7.8, 2.6, 2.9), L(-10.5, 1.3, -1.45))
	collision(Vector3.new(5.3, 5.4, 1.4), L(17, 2.7, -0.7))

	-- lumières : blanc froid à l'intérieur, ambre à l'étal, rose sous l'enseigne
	local function lampe(nom: string, cf: CFrame, sorte: string, couleur: Color3, portee: number, eclat: number, angle: number?)
		local p = part(f, Vector3.new(6, 1, 0.2), cf, couleur, M.SmoothPlastic)
		p.Name = nom
		p.Transparency = 1
		deco(p)
		local l = Instance.new(sorte) :: any
		l.Color = couleur
		l.Range = portee
		l.Brightness = eclat
		l.Shadows = false
		if angle then
			l.Face = Enum.NormalId.Front
			l.Angle = angle
		end
		l.Parent = p
		return p
	end
	local froid = hex("DCEBFF")
	lampe("LumiereVitrine", L(-12.5, 3, -0.3), "SurfaceLight", froid, 18, 1.4, 85)
	lampe("LumiereInterieur", L(-13, 5, 4.5), "PointLight", froid, 11, 1.4)
	lampe("LumiereCaisse", L(0, 5.2, 0.4), "PointLight", froid, 8, 1.2)
	lampe("LumiereEntree", L(10, 4.6, 3.5), "PointLight", froid, 9, 1.2)
	lampe("LumiereEtal", L(-10.5, 4.6, -2.4), "PointLight", C.chaud, 7, 1.2)

	-- enseignes en tubes, posées sur les ancres du modèle
	local ancres = epicerie.Ancres
	local function poser(nom: string, echelle: number): Model
		local e = BOUTIQUE:FindFirstChild(({ EnseigneNom = "Enseigne_Nom", EnseigneKana = "Enseigne_Kana", Picto = "Picto_Ramen" })[nom]):Clone()
		if echelle ~= 1 then
			e:ScaleTo(echelle)
		end
		e:PivotTo(ancres["Ancre_" .. nom].WorldCFrame)
		for _, p in e:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				deco(p)
			end
		end
		e.Parent = f
		return e
	end
	local nomEns = poser("EnseigneNom", 1)
	nomEns.Support:Destroy() -- lettres posées à plat sur le bandeau : plus besoin des câbles
	tag(nomEns.Lettre_6, "NexusGresille", { Frequence = 0.45 }) -- le I de RIFT : le seul néon fatigué
	lampe("LumiereEnseigne", ancres.Ancre_EnseigneNom.WorldCFrame * CFrame.new(0, 1.2, -2), "PointLight", C.rose, 16, 1)
	-- katakana : le support d'origine s'accroche à −X ; ici le mur est à +X, d'où un caisson et deux équerres refaits
	local kana = poser("EnseigneKana", 1)
	kana.Support:Destroy()
	local cfKana = ancres.Ancre_EnseigneKana.WorldCFrame
	deco(part(kana, Vector3.new(2.5, 12.44, 0.5), cfKana * CFrame.new(0, 6.22, 0.38), hex("2A3040"), M.SmoothPlastic)).Name = "Caisson"
	for _, y in { 2.6, 9.9 } do
		deco(part(kana, Vector3.new(0.95, 0.16, 0.16), cfKana * CFrame.new(1.72, y, 0.38), hex("758396"), M.Metal)).Name = "Equerre"
	end
	lampe("LumiereKana", ancres.Ancre_EnseigneKana.WorldCFrame * CFrame.new(0, 6, -1.5), "PointLight", C.cyan, 12, 0.8)
	local picto = poser("Picto", 0.82)
	tag(picto.Neon_3, "NexusPulse", { Periode = 2.4, Min = 0.35 })

	-- onigiri du toit et ses anneaux, en sens inverse
	tag(epicerie.Onigiri, "NexusTourne", { Vitesse = 24 })
	tag(epicerie.Anneau, "NexusTourne", { Vitesse = -14 })
	lampe("LumiereOnigiri", L(-15, 18.4, 1.5), "PointLight", hex("9FC8FF"), 12, 1.2)

	-- écran du toit : pub à tirage fixe (la suite des pubs des autres sections ne change pas)
	epicerie.Ecran.Transparency = 1
	local pub = part(f, Vector3.new(7.2, 3.5, 0.1), L(12.4, 15.25, 6.88), hex("0A0A10"), M.SmoothPlastic)
	pub.Name = "PubToit"
	deco(pub)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Brightness = 0.7
	gui.Parent = pub
	local tirage = rngP
	rngP = Random.new(4243)
	contenuPub(gui, PUBS[4], false) -- RAMEN 24/24
	rngP = tirage
end)

-- 6. Déchetterie (sud-est) : la casse KUZU YARD (docs/NEXUS.md § 5.5, T2c.14) ----------------------------------
-- Modèles Blender (ServerStorage.DecorModels.Nexus.Dechetterie, tools/blender_dechetterie.py) posés autour du repère
-- COMPTOIR_DECHETTERIE (repère de pose seulement). Depuis le 2026-12-30 (T2c.29k), la cour se visite : allée libre
-- (x −7 à 7) dans l'axe de la Grand-Rue, broyage à gauche, grue et grand tas à droite, hall au fond (section 6 bis).
-- IMPLANTATION : { modèle, x, z, lacet (°), y } ; x et z comptés depuis ce repère en axes du monde, avant l'échelle
-- 1,1 ; le centre de la cour est en (24, 21). groupe : ensemble déplacé d'un bloc (GROUPES), pour garder les gestes de
-- la grue et l'alimentation du broyeur. Mouvements côté client (Controllers/NexusDecor).
local COMPTOIR_DECHETTERIE = CFrame.lookAt(V(66, 1.7, 64), V(0, 1.7, 0))
local IMPLANTATION: { any } = {
	{ "Grillage", -8.0, 11.32, 90, 0.0 },
	{ "Grillage", -8.0, 16.96, 90, 0.0 },
	{ "Grillage", -8.0, 22.61, 90, 0.0 },
	{ "Grillage", -8.0, 28.25, 90, 0.0 },
	{ "Grillage", -8.0, 33.89, 90, 0.0 },
	{ "Grillage", -8.0, 39.54, 90, 0.0 },
	{ "Grillage", -8.0, 45.18, 90, 0.0 },
	{ "Tole", -5.87, 48.0, 0.6, 0.0, teinte = "5A4A3E" },
	{ "Tole", -1.6, 48.0, -0.7, 0.0, teinte = "5A4A3E" },
	{ "Tole", 2.67, 48.0, 2.2, 0.0, teinte = "5A4A3E" },
	{ "Tole", 6.93, 48.0, 0.8, 0.0, teinte = "565E70" },
	{ "Tole", 11.2, 48.0, -2.4, 0.0, teinte = "7A4A2A" },
	{ "Tole", 15.47, 48.0, 1.4, 0.0, teinte = "6E4A36" },
	{ "Tole", 19.73, 48.0, 0.7, 0.0, teinte = "6E4A36" },
	{ "Tole", 24.0, 48.0, -1.9, 0.0, teinte = "7A4A2A" },
	{ "Tole", 28.27, 48.0, 1.8, 0.0, teinte = "7A4A2A" },
	{ "Tole", 32.53, 48.0, 0.2, 0.0, teinte = "565E70" },
	{ "Tole", 36.8, 48.0, -1.3, 0.0, teinte = "5A4A3E" },
	{ "Tole", 41.07, 48.0, -1.4, 0.0, teinte = "2F5552" },
	{ "Tole", 45.33, 48.0, -1.6, 0.0, teinte = "7A4A2A" },
	{ "Tole", 49.6, 48.0, -1.7, 0.0, teinte = "6A5A4C" },
	{ "Tole", 53.87, 48.0, -1.8, 0.0, teinte = "565E70" },
	{ "Tole", 56.0, 45.75, 89.7, 0.0, teinte = "6E4A36" },
	{ "Tole", 56.0, 41.25, 87.5, 0.0, teinte = "6A5A4C" },
	{ "Tole", 56.0, 36.75, 88.5, 0.0, teinte = "6E4A36" },
	{ "Tole", 56.0, 32.25, 92.3, 0.0, teinte = "6E4A36" },
	{ "Tole", 56.0, 27.75, 91.9, 0.0, teinte = "2F5552" },
	{ "Tole", 56.0, 23.25, 89.1, 0.0, teinte = "6E4A36" },
	{ "Tole", 56.0, 18.75, 90.2, 0.0, teinte = "5A4A3E" },
	{ "Tole", 56.0, 14.25, 90.6, 0.0, teinte = "6E4A36" },
	{ "Tole", 56.0, 9.75, 92.2, 0.0, teinte = "5A4A3E" },
	{ "Tole", 56.0, 5.25, 88.5, 0.0, teinte = "7A4A2A" },
	{ "Tole", 56.0, 0.75, 89.0, 0.0, teinte = "2F5552" },
	{ "Tole", 56.0, -3.75, 89.6, 0.0, teinte = "6E4A36" },
	{ "Grue", 44.39, 5.47, 119.4, 0.0, grue = { Angle = 30.7, Descente1 = 5.6, Descente2 = 11.0 }, groupe = "grue" },
	{ "Broyeur", 48.5, 31.5, 0, 0.0, groupe = "broyage" },
	{ "Tapis", 33.5, 38.8, 180, 0.0, groupe = "broyage" },
	{ "Projecteur", -6.0, 46.0, -45.0, 0.0 },
	{ "Projecteur", 54.0, 46.0, 41.4, 0.0 },
	{ "Projecteur", 54.0, -4.0, 122.7, 0.0 },
	{ "Grillage", -8.00, -3.00, 90, 0.0 },
	{ "Grillage", -8.00, 2.64, 90, 0.0 },
	{ "Grillage", 10.73, -5.73, 0, 0.0 },
	{ "Grillage", 5.09, -5.73, 0, 0.0 },
	{ "Grillage", -0.55, -5.73, 0, 0.0 },
	{ "Grillage", -5.45, -5.73, 0, 0.0 },
	{ "Grillage", 37.27, -5.73, 0, 0.0 },
	{ "Grillage", 42.91, -5.73, 0, 0.0 },
	{ "Grillage", 48.55, -5.73, 0, 0.0 },
	{ "Grillage", 53.45, -5.73, 0, 0.0 },
	{ "Enseigne_Kana", 11.82, -3.18, 0, 0.0 },
	{ "Conteneur", 46.27, -3.18, 2, 0.0, teinte = "2F5552" },
	{ "Conteneur", 47.18, -3.00, -3, 5.23, teinte = "7A4A2A" },
	{ "Carcasse_Voiture", 45.82, -2.18, 14, 10.36 },
	{ "Carcasse_Mecha", 11.64, 26.00, -70, 0.0 },
	{ "Balle", 12.64, 13.73, 90, 0.0 },
	{ "Balle", 12.64, 13.64, 86, 3.05 },
	{ "Balle", 12.64, 17.64, 93, 0.0 },
	{ "Fut", 33.45, 28.27, 10, 0.0 },
	{ "Fut", 35.45, 28.82, 70, 0.0 },
	{ "Fut", 14.36, 8.73, 200, 0.0 },
	{ "Pneu", 10.92, 3.27, 15, 0.0 },
	{ "Pneu", 11.10, 3.55, 60, 0.91 },
	{ "Pneu", 10.92, 3.36, 20, 1.82 },
	{ "Moteur", 35.45, 2.82, 160, 0.0 },
	{ "Palette", 9.91, 11.45, 10, 0.0 },
	{ "Ecran_Casse", 33.55, 4.09, -150, 0.0, tag = "NexusGresille" },
	{ "Brasero", 14.73, 28.82, 0, 0.0 },
	{ "Brasero", 33.64, -0.36, 0, 0.0 },
}
local GROUPES: { [string]: CFrame } = { -- déplacement autour du centre de la cour, avant l'échelle 1,1
	broyage = CFrame.new(-7.1, 0, -7.3) * CFrame.Angles(0, math.rad(-90), 0),
	grue = CFrame.new(17.6, 0, -6.8) * CFrame.Angles(0, math.rad(-112.4), 0),
}
-- volumes pleins de la cour : { largeur, hauteur } gardés de la boîte du modèle (les meshes n'ont pas de collision)
local SOLIDES: { [string]: { number } } = {
	Broyeur = { 0.9, 1 }, Tapis = { 0.9, 0.7 },
	Conteneur = { 1, 1 }, Carcasse_Mecha = { 0.8, 1 }, Balle = { 0.95, 1 }, Fut = { 0.9, 1 }, Pneu = { 0.8, 1 }, Moteur = { 0.8, 1 },
	Brasero = { 0.9, 1 }, Ecran_Casse = { 0.8, 1 },
}
-- Tirages de l'ancienne maquette en Parts (rngD), rejoués à l'identique pour que le reste du décor ne bouge pas.
local function brulerAncienneDechetterie()
	bruler(10 * 3 + 8 * 2)
	for _ = 1, 3 do
		for _ = 1, 14 do
			bruler(6)
			if dchance(0.3) then
				bruler(2)
			else
				bruler(4)
			end
		end
		bruler(2 * 9)
	end
	bruler(4 * 4)
end
local rngCasse = Random.new(GRAINE * 14)
morceau("Dechetterie", function(f)
	brulerAncienneDechetterie()
	local base = COMPTOIR_DECHETTERIE.Position - Vector3.new(0, COMPTOIR_DECHETTERIE.Position.Y - CENTRE_POS.Y, 0)
	local function W(x: number, z: number): CFrame
		return CFrame.new(base + Vector3.new(x, 0, z))
	end
	part(f, Vector3.new(64, 4, 54), W(24, 21) * CFrame.new(0, -1.98, 0), hex("423E40"), M.Concrete).Name = "Sol"
	-- collisions : clôtures ; la façade est ouverte au milieu (portique)
	for _, c in {
		{ Vector3.new(22, 9, 1), W(45.2, -5.9) },
		{ Vector3.new(22, 9, 1), W(2.8, -5.9) },
		{ Vector3.new(1, 9, 54), W(-8, 21) },
		{ Vector3.new(64, 9, 1), W(24, 48) },
		{ Vector3.new(1, 9, 54), W(56, 21) },
	} do
		local p = part(f, c[1], c[2] * CFrame.new(0, 4.5, 0), C.metal, M.SmoothPlastic)
		p.Name = "Collision"
		p.Transparency = 1
		p.CastShadow = false
		p.CanQuery = true
		p.CanTouch = false
	end
	local CASSE = game:GetService("ServerStorage").DecorModels.Nexus:FindFirstChild("Dechetterie")
	if not CASSE then
		return
	end

	-- lumières (une Part invisible par lumière, comme à la forge)
	local function lampe(parent: Instance, nom: string, cf: CFrame, sorte: string, couleur: Color3, portee: number, eclat: number, angle: number?): Part
		local p = part(parent, Vector3.new(0.4, 0.4, 0.2), cf, couleur, M.SmoothPlastic)
		p.Name = nom
		p.Transparency = 1
		deco(p)
		local l = Instance.new(sorte) :: any
		l.Color = couleur
		l.Range = portee
		l.Brightness = eclat
		l.Shadows = false
		if angle then
			l.Face = Enum.NormalId.Front
			l.Angle = angle
		end
		l.Parent = p
		return p
	end
	local function neons(m: Instance, nom: string): { BasePart }
		local t = {}
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name == nom then
				table.insert(t, d)
			end
		end
		return t
	end

	local poses: { [string]: { Model } } = {}
	for _, e in IMPLANTATION do
		local src = CASSE:FindFirstChild(e[1])
		if not src then
			continue
		end
		local tourne = CFrame.Angles(0, math.rad(e[4]), 0)
		local cf = W(e[2], e[3]) * CFrame.new(0, e[5], 0) * tourne
		if e.groupe then
			cf = W(24, 21) * GROUPES[e.groupe] * W(24, 21):ToObjectSpace(cf)
		end
		local m = src:Clone()
		m:PivotTo(cf)
		if e.teinte then
			for _, p in neons(m, "Tole") do
				p.Color = hex(e.teinte)
			end
		end
		if e.tag then
			tag(m, e.tag, { Frequence = 0.5 })
		end
		if e.grue then
			tag(m, "NexusGrue", { Angle = e.grue.Angle, Descente1 = e.grue.Descente1, Descente2 = e.grue.Descente2, Periode = 30 })
		end
		m.Parent = f
		local solide = SOLIDES[e[1]]
		if solide then
			local boite, taille = src:GetBoundingBox()
			boite = src:GetPivot():ToObjectSpace(boite)
			local h = taille.Y * solide[2]
			local bas = boite.Position.Y - taille.Y / 2
			local c = part(f, Vector3.new(taille.X * solide[1], h, taille.Z * solide[1]), cf * CFrame.new(boite.Position.X, bas + h / 2, boite.Position.Z) * boite.Rotation, C.metal, M.SmoothPlastic)
			c.Name = "Collision"
			c.Transparency = 1
			c.CastShadow = false
			c.CanTouch = false
		end
		poses[e[1]] = poses[e[1]] or {}
		table.insert(poses[e[1]], m)
	end
	local function un(nom: string): Model?
		return poses[nom] and poses[nom][1]
	end
	local function local_(m: Model, attribut: string): CFrame
		return m:GetPivot() * CFrame.new(m:GetAttribute(attribut) :: Vector3)
	end

	local rose, violet, ambre, feu, mercure = hex("FF4FD8"), C.faille, hex("E8A05A"), hex("FF7A2F"), hex("B4FF8C")

	-- enseigne ジャンク rose, à gauche du portique
	local kana = un("Enseigne_Kana")
	if kana then
		tag(kana:FindFirstChild("Lettre_3") or kana, "NexusGresille", { Frequence = 0.15 })
		lampe(f, "LumiereKana", kana:GetPivot() * CFrame.new(0, 12.5, -2), "PointLight", rose, 14, 1)
	end
	-- broyeur : rouleaux qui tournent l'un vers l'autre, lueur violette de la faille derrière eux (contre-jour)
	local broyeur = un("Broyeur")
	if broyeur then
		for k, n in { "Rouleau_1", "Rouleau_2" } do
			local r = broyeur:FindFirstChild(n)
			if r then
				tag(r, "NexusTourne", { Vitesse = if k == 1 then 80 else -80, Axe = "X" })
			end
		end
		for _, p in neons(broyeur, "Neon_Violet") do
			tag(p, "NexusPulse", { Periode = 1.4, Min = 0.55 })
		end
		for _, p in neons(broyeur, "Neon_Ambre") do
			tag(p, "NexusClignote", { Periode = 1.6, Allume = 0.4 })
		end
		local fente = local_(broyeur, "Fente")
		tag(lampe(f, "LueurBroyeur", fente, "PointLight", violet, 10, 3), "NexusPulse", { Periode = 1.4, Min = 0.55 })
		lampe(f, "LueurFente", broyeur:GetPivot() * CFrame.new(0, 5.8, -3), "PointLight", violet, 14, 1.2)
	end

	-- tapis : débris qui montent vers la trémie et repartent du bas
	local tapis = un("Tapis")
	if tapis then
		local a, b = local_(tapis, "Bas").Position, local_(tapis, "Haut").Position
		local axe = CFrame.lookAt(a, b)
		local L = (b - a).Magnitude
		for k = 0, 4 do
			local t = Vector3.new(rngCasse:NextNumber(1.0, 1.6), rngCasse:NextNumber(0.5, 0.9), rngCasse:NextNumber(1.0, 1.6))
			local couleurs = { C.metalUse, C.rouille, hex("2F5552"), hex("7A4A2A") }
			local debris = part(f, t, axe * CFrame.new(0, t.Y / 2 + 0.05, 0) * CFrame.Angles(0, rngCasse:NextNumber(-0.4, 0.4), 0), couleurs[rngCasse:NextInteger(1, 4)], M.CorrodedMetal)
			debris.Name = "Debris"
			deco(debris, true)
			tag(debris, "NexusTapis", { Vitesse = 2.2, Longueur = L, Phase = k / 5 })
		end
	end

	-- grue : cycle prise / pose (NexusGrue), câble en Beam de la poulie à l'aimant, projecteur sous la flèche,
	-- lampe de cabine, feux rouges qui clignotent
	local grue = un("Grue")
	if grue then
		local fleche = grue:FindFirstChild("Fleche") :: Model?
		local crochet = fleche and fleche:FindFirstChild("Crochet") :: Model?
		if fleche and crochet then
			local pf = fleche:FindFirstChildWhichIsA("BasePart") :: BasePart
			local pc = crochet:FindFirstChildWhichIsA("BasePart") :: BasePart
			local a0 = Instance.new("Attachment")
			a0.Name = "Poulie"
			a0.Parent = pf
			a0.WorldPosition = local_(grue, "Poulie").Position
			local a1 = Instance.new("Attachment")
			a1.Name = "Cable"
			a1.Parent = pc
			a1.WorldPosition = crochet:GetPivot().Position + Vector3.new(0, 0.1, 0)
			local cable = Instance.new("Beam")
			cable.Attachment0, cable.Attachment1 = a0, a1
			cable.Width0, cable.Width1 = 0.14, 0.14
			cable.Color = ColorSequence.new(hex("2A2C33"))
			cable.LightInfluence = 1
			cable.Segments = 1
			cable.FaceCamera = true
			cable.Parent = pf
			lampe(fleche, "ProjecteurGrue", CFrame.lookAt(local_(grue, "Projecteur").Position, local_(grue, "Projecteur").Position - Vector3.new(0, 1, 0)), "SpotLight", mercure, 26, 1.6, 55)
			lampe(fleche, "LampeCabine", grue:GetPivot() * CFrame.new(-2.4, 22.8, 1.3), "PointLight", ambre, 7, 0.8)
		end
		for _, p in neons(grue, "Neon_Rouge") do
			tag(p, "NexusClignote", { Periode = 1.8, Allume = 0.35 })
		end
	end

	-- lumières du lieu : projecteurs à vapeur de mercure (celui du sud-est en contre-jour sur les tas vus de
	-- l'avenue), braseros derrière les tas (contre-jour chaud, vacillant)
	for k, pj in poses.Projecteur or {} do
		local tete = pj:GetPivot() * CFrame.new(0, 15, -0.8)
		local cible = (pj:GetPivot() * CFrame.new(0, 0, -24)).Position
		local contreJour = k == 2
		if contreJour then
			cible = (W(45.3, 16.5) * CFrame.new(0, 4, 0)).Position -- le grand tas (section 6 bis)
		end
		lampe(f, "Projecteur" .. k, CFrame.lookAt(tete.Position, cible), "SpotLight", mercure, if contreJour then 60 else 46, if contreJour then 1.1 else 0.9, if contreJour then 55 else 70)
	end
	for k, br in poses.Brasero or {} do
		for _, p in neons(br, "Neon_Orange") do
			tag(p, "NexusFeu", { Min = 0.5, Vitesse = 5 })
		end
		local fe = br:FindFirstChild("Feu")
		if fe then
			tag(fe, "NexusFeu", { Min = 0.5, Vitesse = 6 })
		end
		tag(lampe(f, "LueurBrasero" .. k, br:GetPivot() * CFrame.new(0, 3.4, 0.8), "PointLight", feu, 24, 3.2), "NexusFeu", { Min = 0.55, Vitesse = 5 })
	end
end)

-- 7. Zone d'entraînement (sud-ouest) ---------------------------------------------------
morceau("Entrainement", function(f)
	local cf = P(ENT.X, 0, ENT.Z)
	cylindre(f, 1, 76, cf * CFrame.new(0,-.45,0), C.vide, M.Slate).Name = "Arene"
	cercleNeon(f, cf * CFrame.new(0, 0.1, 0), 27.8, 0.2, 40, C.cyan)
	-- barrière holographique basse, avec 4 ouvertures
	for q = 0, 3 do
		local a0 = q * math.pi / 2 + math.rad(55)
		local a1 = a0 + math.rad(70)
		local n = 8
		for i = 0, n - 1 do
			local a = a0 + (i + 0.5) * (a1 - a0) / n
			local l = 2 * 36.5 * math.tan((a1 - a0) / n / 2) + 0.05
			local p = part(f, Vector3.new(l, 2.4, 0.2), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.2, -36.5), C.cyan, M.ForceField)
			p.Transparency = 0.5
			p.CanTouch = false
			p.CastShadow = false
		end
	end
	-- Le panneau fait face aux joueurs entrant par le nord, sans bloquer leur caméra.
	ecranHolo(f, CFrame.lookAt(V(ENT.X, 7, ENT.Z + 36), V(ENT.X, 7, ENT.Z)), 12, 5, "DPS\n—")
	for _, x in {-5, 5} do
		part(f, Vector3.new(.8, 5, .8), P(ENT.X + x, 2.5, ENT.Z + 36.3), C.metal, M.Metal)
	end
	-- socles des mannequins (les emplacements sont dans Nexus.Jeu.Entrainement.Mannequins)
	for i = 1, 4 do
		cylindre(f, 0.3, 3, cf * CFrame.new(-12 + (i - 1) * 8, 0.15, -16), C.metal, M.Metal)
	end
	cercleNeon(f, cf * CFrame.new(0, 0.1, 0), 3, 0.2, 16, C.faille)
	-- lampadaires
	for _, a in { 20, 160, 200, 340 } do
		local r2 = math.rad(a)
		lampadaire(f, Vector3.new(ENT.X + math.sin(r2) * 34, 0, ENT.Z - math.cos(r2) * 34))
	end
	enseigne(f, "ENTRAÎNEMENT", Vector3.new(ENT.X, 12, ENT.Z - 30), Vector3.new(ENT.X, 12, ENT.Z - 60), 24, 4)
end)

-- 8. La ville basse : immeubles de bidonville tout autour, câbles, ville haute au loin -------
local KIT = game:GetService("ServerStorage"):WaitForChild("DecorModels"):WaitForChild("Nexus"):WaitForChild("Kit")
local VARIANTES_ETAGE = { "Details_Etage1", "Details_Etage2", "Details_Etage3", "Details_Etage4" }
local FACADES_NUIT = game:GetService("ServerStorage").DecorModels.Nexus.FacadesNuit:GetChildren()
-- Étal devant une boutique ouverte (unités du kit, repère du module de rez-de-chaussée) : le module d'échoppe du kit
-- ne tient pas à la fois le comptoir à 3 et l'auvent à 9 ; l'étal est donc fait de pièces au gabarit.
-- `prof` = place sur le trottoir (kit) ; comptoir seulement pour une échoppe ; flaque qui reprend la lumière.
local function etal(m: Instance, ot: CFrame, s: number, prof: number, echoppe: boolean, lumiereC: Color3)
	local yC, yA = PLAN.gabarit.comptoir / K_KIT, 9.2 / K_KIT
	local L = 10 * s
	local avant = -0.6 - prof
	local a0, a1 = Vector3.new(0, yA + 0.5, -0.6), Vector3.new(0, yA, avant)
	local bache = dchance(0.6)
	local couleurA = if bache then au(BACHES) else au(TOLES)
	local auvent = part(m, Vector3.new(L, 0.08, (a1 - a0).Magnitude), ot * CFrame.lookAt((a0 + a1) / 2, a1), couleurA, if bache then M.Fabric else M.CorrodedMetal)
	auvent.Name = "Auvent"
	deco(auvent, true)
	if bache then
		deco(part(m, Vector3.new(L, 0.35, 0.05), ot * CFrame.new(0, yA - 0.17, avant), couleurA, M.Fabric))
	end
	for _, sx in { -1, 1 } do
		part(m, Vector3.new(0.16, yA, 0.16), ot * CFrame.new(sx * (L / 2 - 0.3), yA / 2, avant + 0.2), C.metal, M.Metal).Name = "Poteau"
	end
	if echoppe then
		local comptoir = part(m, Vector3.new(L * 0.78, yC, 0.7), ot * CFrame.new(0, yC / 2, avant + 0.7), C.bois, M.WoodPlanks)
		comptoir.Name = "ComptoirEtal"
		for k = 1, 3 do
			local t = dr(0.35, 0.6)
			deco(part(m, Vector3.new(t * 1.4, t, t), ot * CFrame.new((k - 2) * L * 0.25 + dr(-0.3, 0.3), yC + t / 2, avant + 0.7), au(BACHES), M.SmoothPlastic))
		end
	end
	local lanterne = neon(m, Vector3.new(0.4, 0.55, 0.4), ot * CFrame.new(dr(-L / 3, L / 3), yA - 0.5, avant + 0.5), C.chaud)
	if dchance(0.5) then
		lumiere(lanterne, C.chaud, 14, 1.2)
	end
	-- flaque sur le trottoir : un disque presque transparent qui reprend la couleur de la vitrine
	if dchance(0.45) then
		local flaque = cylindre(m, 0.02, dr(1.6, 2.6), ot * CFrame.new(dr(-L / 3, L / 3), 0.015, avant - 0.3), lumiereC, M.Neon)
		flaque.Name = "Flaque"
		flaque.Transparency = 0.86
		deco(flaque)
	end
end

local function immeuble(f: Instance, ilot, detail: boolean, ancres: { Vector3 })
	local x,z = ilot.centre.X,ilot.centre.Y
	-- Construire dans le repère du kit, puis dilater autour du pied. La parcelle,
	-- le plafond de l'orbite et le nombre de studs entre les façades restent fixes.
	local kBatiment = if ilot.genre == "Coeur" then 1 else K_KIT
	local w,d = ilot.taille.X/kBatiment,ilot.taille.Y/kBatiment
	local h = dr(ilot.hauteur[1],ilot.hauteur[2])/kBatiment
	local repere = PLAN.repere(ilot)
	local m = modele(f,"Immeuble")
	local base = 0
	if detail then
		h = RDC_KIT + 6 * math.max(1, math.floor((h - RDC_KIT) / 6))
	end
	local couleur = au(BETONS)
	part(m, Vector3.new(w, h, d), repere * CFrame.new(0,base+h/2,0), couleur, dchance(0.35) and M.Plaster or M.Concrete)
	if ilot.genre == "Coeur" then
		-- Un local technique décentré casse les grandes surfaces vues depuis l'orbite.
		if math.min(w,d) >= 10 then
			local localToit = repere * CFrame.new(.16*w,h+1.25,-.14*d)
			deco(part(m, Vector3.new(math.min(8,w*.45),2.5,math.min(6,d*.42)), localToit, C.metalUse, M.DiamondPlate), true)
		end
		return
	end
	local teinteFenImm = au(FENETRES_NUIT) -- teinte dominante des fenêtres allumées de cet immeuble
	local faces = { { Vector3.new(0, 0, -1), w }, { Vector3.new(0, 0, 1), w }, { Vector3.new(-1, 0, 0), d }, { Vector3.new(1, 0, 0), d } }
	for _, fc in faces do
		local n, largeur = fc[1], fc[2]
		local origine = repere * CFrame.new(n.X*w/2,base,n.Z*d/2)
		local normale = repere:VectorToWorldSpace(n)
		local fcf = CFrame.lookAt(origine.Position,origine.Position+normale)
		local versRue = false
		for _, direction in ilot.facades do
			if normale:Dot(direction) > .98 and largeur*kBatiment >= 7 and h >= 6 then
				versRue = true
				break
			end
		end
		-- pignon vu depuis une rue ou la place (immeubles décalés) : façade détaillée aussi, pas un panneau de nuit
		if not versRue and detail and largeur * kBatiment >= 7 and h >= 6 then
			local centreFace = repere.Position - CENTRE_POS + (origine.Position - repere.Position) * kBatiment
			local q = Vector2.new(centreFace.X + normale.X * 10, centreFace.Z + normale.Z * 10)
			for _, rue in PLAN.rues do
				if rue.genre == "place" then
					if rue.rayon and (q - rue.points[1]).Magnitude < rue.rayon + 4 then
						versRue = true
					end
				elseif distanceRue(q, rue) < rue.largeur / 2 + rue.trottoir + 4 then
					versRue = true
				end
			end
		end
		local etages = math.floor((h - RDC_KIT + 0.5) / 6)
		if versRue then
			-- façade en travées du kit Blender (ServerStorage.DecorModels.Nexus.Kit), posées 1 stud devant le mur.
			-- Repère d'un module : pivot en bas, au milieu, devant ; −Z vers la rue ; x = −x de Blender.
			-- Unités du kit (×K_KIT en jeu) : rez-de-chaussée RDC_KIT (mur et rideau étirés en hauteur, échoppe un peu
			-- plus pour que son auvent passe 9, bandeau de béton au-dessus), étages de 6 (9,5 en jeu).
			-- nombre de travées : celui qui garde le module le plus près de sa largeur d'origine (12)
			local travees = math.max(1, math.floor(largeur / 12))
			if math.abs(largeur / (12 * (travees + 1)) - 1) < math.abs(largeur / (12 * travees) - 1) then
				travees += 1
			end
			local lt = largeur / travees
			local s = lt / 12
			local function module(nom: string, cf: CFrame, teinte: Color3?, sy: number?, sz: number?): MeshPart
				local p = KIT[nom]:Clone()
				local ky, kz = sy or 1, sz or 1
				local c = p.PivotOffset:Inverse().Position
				p.Size = Vector3.new(p.Size.X * s, p.Size.Y * ky, p.Size.Z * kz)
				p.PivotOffset = CFrame.new(-c.X * s, -c.Y * ky, -c.Z * kz)
				p:PivotTo(cf)
				if teinte then
					p.SurfaceAppearance.Color = teinte
				end
				habillerMur(p)
				p.Parent = m
				return p
			end
			local teinte = Color3.new(math.min(1, couleur.R * 1.6), math.min(1, couleur.G * 1.6), math.min(1, couleur.B * 1.6))
			local o = fcf * CFrame.new(0, 0, -1)
			local teinteFen = teinteFenImm
			-- pub de façade (support Blender Pub_Facade1/2 ou Pub_Banniere), décidée avant les étages : sur ses étages,
			-- ni détails ni fenêtres ni cabane ni balcon
			local pubNom, pubE0, pubE1
			if detail and etages >= 2 and rngP:NextNumber() < 0.14 then
				local choix = { "Pub_Facade1" }
				if etages >= 3 then
					table.insert(choix, "Pub_Facade2")
				end
				if etages >= 4 then
					table.insert(choix, "Pub_Banniere")
				end
				pubNom = pau(choix)
				local n = if pubNom == "Pub_Facade1" then 1 elseif pubNom == "Pub_Facade2" then 2 else 3
				pubE0 = rngP:NextInteger(2, etages - n + 1)
				pubE1 = pubE0 + n - 1
			end
			local function sousPub(e: number): boolean
				return pubE0 ~= nil and e >= pubE0 and e <= pubE1
			end
			local variantes, eteints = {}, {}
			for e = 1, etages do
				variantes[e] = au(VARIANTES_ETAGE)
				eteints[e] = dchance(0.15)
			end
			local yBandeau = 6 * Y_RDC
			for tv = 1, travees do
				local ot = o * CFrame.new((tv - (travees + 1) / 2) * lt, 0, 0)
				module("Mur_Rdc", ot, teinte, Y_RDC, Z_RDC)
				part(m, Vector3.new(12 * s, RDC_KIT - yBandeau, 1.5), ot * CFrame.new(0, (yBandeau + RDC_KIT) / 2, 0.15), couleur, M.Concrete).Name = "Bandeau"
				if not detail then
					module("Details_RdcRideau", ot, nil, Y_RDC, Z_RDC)
				else
					local echoppe = dchance(0.55)
					local boutique = echoppe or rngP:NextNumber() < 0.45
					-- place sur le trottoir devant la travée (unités du kit) : pas d'étal s'il n'y a pas la place
					local qf = repere.Position - CENTRE_POS + (ot.Position - repere.Position) * kBatiment
					local dispo = math.huge
					for _, rue in PLAN.rues do
						if rue.genre ~= "place" then
							dispo = math.min(dispo, distanceRue(Vector2.new(qf.X, qf.Z), rue) - rue.largeur / 2)
						end
					end
					local prof = math.min(2.8, dispo / K_KIT - 0.5)
					if prof < 1.6 then
						boutique = false
					end
					if not boutique then
						module("Details_RdcRideau", ot, nil, Y_RDC, Z_RDC)
					end
					if boutique then
						local couleurVitrine
						if echoppe then
							couleurVitrine = dchance(0.6) and C.chaud or C.cyan
						else
							couleurVitrine = pau({ C.chaud, C.chaud, C.cyan, C.rose, hex("DCEBFF") })
						end
						-- boutique ouverte : le mur du rez-de-chaussée sans rideau, intérieur éclairé, étal devant
						local vitrine = neon(m, Vector3.new(VITRINE.X * s, VITRINE.Y * Y_RDC, 0.05), ot * CFrame.new(VITRINE_X * s, VITRINE.Y * Y_RDC / 2 + VITRINE_Y0 * Y_RDC, 0.74 * Z_RDC), couleurVitrine)
						vitrine.Color = couleurVitrine:Lerp(hex("302A33"), .35)
						vitrine.Transparency = 0.6
						etal(m, ot, s, prof, echoppe, couleurVitrine)
						if rngP:NextNumber() < 0.7 then
							local lum = Instance.new("SurfaceLight")
							lum.Face = Enum.NormalId.Front
							lum.Color = couleurVitrine
							lum.Range = 18
							lum.Brightness = 2
							lum.Angle = 80
							lum.Shadows = false
							lum.Parent = vitrine
						end
					end
					panneau(m, au(MOTS), ot * CFrame.new(0.4 * s, (yBandeau + RDC_KIT) / 2, -0.75), 5.2 * s, 0.95, au(NEONS), dchance(0.3))
				end
				-- étages : mur teinté + une variante de détails ; la nuit, la plupart des fenêtres sont allumées,
				-- dans la teinte de l'immeuble (parfois une autre), et quelques étages restent tout éteints
				for e = 1, if detail then etages else 0 do
					local oe = ot * CFrame.new(0, yEtage(e), 0)
					module("Mur_Etage", oe, teinte)
					if not sousPub(e) then
						module(variantes[e], oe)
					end
					for _, bx in { -4, 0, 4 } do
						if not eteints[e] and dchance(0.65) then
							local c = if dchance(0.8) then teinteFen else au(FENETRES)
							local tr = dr(.26, .65)
							c = c:Lerp(hex("382F39"), tr * .64)
							if not sousPub(e) then
								neon(m, Vector3.new(math.min(2.4, 1.65 * s), 1.94, 0.05), oe * CFrame.new(-bx * s, 3.0, 0.66), c).Transparency = tr
							end
						end
					end
				end
				if detail then
					module("Mur_Corniche", ot * CFrame.new(0, yEtage(etages + 1), 0), teinte)
				end
			end
			if not detail then
				-- façade de rue secondaire : un panneau de fenêtres de nuit au-dessus du rez-de-chaussée (une pièce)
				if etages > 0 then
					local panneauFen = FACADES_NUIT[rngD:NextInteger(1, #FACADES_NUIT)]:Clone()
					local hf = etages * 6
					panneauFen.Size = Vector3.new(largeur * 0.9, hf, panneauFen.Size.Z)
					panneauFen.CFrame = fcf * CFrame.new(0, RDC_KIT + hf / 2 - 0.5, -0.06)
					panneauFen.Color = teinteFenImm:Lerp(hex("655655"), .44)
					panneauFen.Transparency = dr(.32, .68)
					panneauFen.Parent = m
				end
				continue
			end
			if dchance(.72) then fouillisFacade(m, o, s, etages, sousPub) end
			if dchance(0.25) then
				graffiti(m, o * CFrame.new(dchance(0.5) and 2 or -2, 2.6 * Y_RDC, -0.03), au(TAGS))
			end
			-- cabane de tôle accrochée (module), fenêtre parfois allumée
			if etages >= 2 and largeur >= 9 and dchance(0.45) then
				local e = rngD:NextInteger(1, etages - 1)
				local u = dr(-largeur / 2 + 3.3, largeur / 2 - 3.3)
				local cc = o * CFrame.new(u, yEtage(e) + 1.2, 0)
				local libre = not (sousPub(e) or sousPub(e + 1))
				if libre then
					local cab = KIT.Cabane:Clone()
					cab:PivotTo(cc)
					cab.Parent = m
				end
				if dchance(0.7) then
					local c = au(FENETRES)
					if libre then
						neon(m, Vector3.new(1.4, 1.0, 0.05), cc * CFrame.new(-1.0, 2.6, -3.36), c).Transparency = 0.2
					end
				end
			end
			-- balcon avec du linge qui sèche
			if etages >= 1 and dchance(0.4) then
				local e = rngD:NextInteger(1, etages)
				local lb = math.min(largeur - 2, 6)
				local bcf = fcf * CFrame.new(dr(-largeur / 2 + lb / 2 + 0.5, largeur / 2 - lb / 2 - 0.5), yEtage(e), -2)
				local balcon = modele(m, "Balcon")
				part(balcon, Vector3.new(lb, 0.3, 2), bcf, C.betonSombre, M.Concrete)
				deco(part(balcon, Vector3.new(lb, 1.2, 0.15), bcf * CFrame.new(0, 0.75, -0.95), C.metal, M.DiamondPlate))
				deco(part(balcon, Vector3.new(lb, 0.05, 0.05), bcf * CFrame.new(0, 2.6, -0.6), C.vide, M.SmoothPlastic))
				for k = 1, 3 do
					deco(part(balcon, Vector3.new(dr(0.8, 1.4), dr(1, 1.6), 0.08), bcf * CFrame.new(-lb / 2 + k * lb / 4, 2, -0.6), au(BACHES), M.Fabric))
				end
				if sousPub(e) then
					balcon:Destroy()
				end
			end
			-- tuyau qui descend le long du mur
			if dchance(0.5) then
				local u = (dchance(0.5) and 1 or -1) * (largeur / 2 - 0.5)
				deco(cylindre(m, h, 0.5, fcf * CFrame.new(u, h / 2, -1.35), C.metalUse, M.Metal), true)
			end
			-- enseigne verticale perpendiculaire à la façade
			if h > 16 and dchance(0.35) then
				local hv = dr(7, 11)
				local u = (dchance(0.5) and 1 or -1) * (largeur / 2 - 0.6)
				enseigneVerticale(m, au(MOTS), fcf * CFrame.new(u, dr(8, math.min(h - hv / 2 - 1, 18)) + hv / 2, -2.6), hv, au(NEONS))
			end
			-- points d'accroche des câbles qui traversent la rue
			-- (un câble qui partirait de derrière la pub part de devant)
			local ax, ay = dr(-largeur / 3, largeur / 3), dr(9, math.min(h - 2, 24))
			local az = if pubE0 and ay > yEtage(pubE0) - 1 and ay < yEtage(pubE1 + 1) + 1 then -2.8 else -1.3
			local point = (fcf * CFrame.new(ax, ay, az)).Position
			table.insert(ancres, repere.Position + (point - repere.Position)*kBatiment)
			if pubNom then
				local yc = (yEtage(pubE0) + yEtage(pubE1 + 1)) / 2
				local largeurEcran = if pubNom == "Pub_Banniere" then nil else math.min(largeur - 3.6, 10)
				posePub(m, pubNom, o * CFrame.new(0, yc, -ECRANS_PUB[pubNom][3]), largeurEcran, nil, true)
			end
		elseif ilot.genre ~= "Coeur" and etages > 0 and dchance(0.72) then
			-- façade de fond, la nuit : un panneau de fenêtres allumées (modèle Blender, une pièce par façade,
			-- ServerStorage.DecorModels.Nexus.FacadesNuit, 12 × 60, étiré à la façade) dans la teinte de l'immeuble
			local panneauFen = FACADES_NUIT[rngD:NextInteger(1, #FACADES_NUIT)]:Clone()
			local hf = etages * 6
			panneauFen.Size = Vector3.new(largeur * 0.9, hf, panneauFen.Size.Z)
			panneauFen.CFrame = fcf * CFrame.new(0, RDC_KIT + hf / 2 - 0.5, -0.06)
			panneauFen.Color = if dchance(0.8) then teinteFenImm else au(FENETRES_NUIT)
			panneauFen.Transparency = dr(.32,.68)
			panneauFen.Color = panneauFen.Color:Lerp(hex("655655"), .44)
			panneauFen.Parent = m
		end
	end
	-- toit : citerne, cabane, antenne ; feu rouge en haut des plus hautes
	local toit = base + h
	if detail then
		if dchance(0.45) then
			local cx, cz = dr(-w / 4, w / 4), dr(-d / 4, d / 4)
			local citerne = KIT.Citerne:Clone()
			citerne:PivotTo(repere * CFrame.new(cx, toit, cz) * CFrame.Angles(0, dr(0, 3), 0))
			citerne.Parent = m
		end
		if dchance(0.4) then
			local lc, pc = math.min(w - 2, dr(4, 7)), math.min(d - 2, dr(4, 6))
			local cf = repere * CFrame.new(dr(-1, 1), toit + 2, dr(-1, 1)) * CFrame.Angles(0, dr(-0.2, 0.2), 0)
			part(m, Vector3.new(lc, 4, pc), cf, au(TOLES), M.Metal)
			deco(part(m, Vector3.new(lc + 1, 0.25, pc + 1), cf * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0, math.rad(6)), C.metal, M.Metal))
		end
		if dchance(0.35) then
			local hauteur = dr(5, 10)
			local pied = repere * CFrame.new(dr(-w/3, w/3), toit + hauteur/2, dr(-d/3, d/3))
			deco(part(m, Vector3.new(.3, hauteur, .3), pied, C.metal, M.Metal))
		end
	end
	-- La pub reprend la normale de la rue. Les silhouettes sans façade regardent le centre.
	local dc = math.sqrt(x * x + z * z)
	-- (support Blender Pub_Toit : pylônes en treillis, passerelle, projecteurs ; reculé pour tenir sur le toit)
	if (detail and dc < 170 and rngP:NextNumber() < 0.12) or (not detail and dc < 300 and h > 30 and rngP:NextNumber() < 0.08) then
		local k = if detail then pr(0.75, 0.95) else pr(1.1, 1.5)
		local direction = (ilot.facades[1] or Vector3.new(-x, 0, -z)).Unit
		local recul = math.max(0, math.min(w, d) / 2 - 3.4 * k)
		local pied = V(x, toit, z) - direction * recul
		posePub(m, "Pub_Toit", CFrame.lookAt(pied, pied + direction), nil, k, dc < 200)
	end
	if h > 60 then
		local feu = neon(m, Vector3.new(0.8, 0.8, 0.8), P(x, toit + 0.6, z), C.alerte)
		tag(feu, "NexusPulse", { Periode = 2, Min = 0.1, Phase = dr(0, 1) })
	end
	m.WorldPivot = repere
	m:ScaleTo(kBatiment)
end

-- Kit Shibuya. Les corps restent porteurs des collisions. Les modules sont
-- décoratifs et les travées droites ne sont ajustées qu'en largeur.
local SHIBUYA = game.ServerStorage.DecorModels.Nexus.KitShibuya
local function poserModule(m, nom, cf, teinte, sx)
	local module = SHIBUYA[nom]:Clone()
	for _,p in module:GetChildren() do
		if p:IsA("BasePart") then
			if nom:sub(1,6)=="Angle_" then
				local q=p.Position
				p.Size=Vector3.new(p.Size.X*sx,p.Size.Y,p.Size.Z*sx)
				p.CFrame+=Vector3.new(q.X*(sx-1),0,q.Z*(sx-1))
			elseif sx then
				local q = p.Position
				p.Size = Vector3.new(p.Size.X*sx,p.Size.Y,p.Size.Z)
				p.CFrame += Vector3.new(q.X*(sx-1),0,0)
			end
			if p.Name=="Lumiere" or p.Name=="LED" then p.Color=teinte end
			-- Le noyau plein masque le fond lumineux à +3 du kit.
			if p.Name=="Lumiere" and nom:sub(1,4)=="RDC_" then
				p.CFrame += Vector3.new(0,0,(if nom=="RDC_Double_8" then .44 else .1)-p.Position.Z)
			elseif p.Name=="Verre" and nom:sub(1,6)=="Etage_" then
				p.Transparency=.32
			end
			p.Anchored=true
			deco(p)
		end
	end
	module:PivotTo(cf)
	-- Garder les maillages sans un Model supplémentaire par travée et étage.
	for _,piece in module:GetChildren() do piece.Parent=m end
	module:Destroy()
end
local PANNEAUX = { hex("E6E8EC"), hex("C9CDD5"), hex("AEB4BF"), hex("D8D2C8"), hex("8C93A0") }
local VERRE_NUIT = hex("34507E") -- verre bleu nuit, jamais noir (les façades ne sont jamais des masses noires)
local TEINTES_FEN = { hex("DCEBFF"), hex("DCEBFF"), hex("DCEBFF"), C.rose, C.cyan, hex("FFD9A8"), hex("B07CFF") }
local VITRINES = { hex("DCEBFF"), C.cyan, C.rose, hex("FFE3B0"), hex("9FD0FF") }
local function volumeShibuya(f: Instance, ilot)
	local m = modele(f, "Immeuble")
	local repere = PLAN.repere(ilot)
	local w, d = ilot.taille.X, ilot.taille.Y
	local proche = ilot.genre ~= "Lointain"
	local etages = math.max(1, math.floor((dr(ilot.hauteur[1], ilot.hauteur[2]) - PLAN.gabarit.rdc) / PLAN.gabarit.etage))
	local h = PLAN.gabarit.rdc + etages * PLAN.gabarit.etage
	local verre = dchance(0.35)
	local couleur = if verre then VERRE_NUIT else au(PANNEAUX)
	local mat = if verre then M.Glass else M.SmoothPlastic
	local r = math.clamp((math.min(w,d)-6)/2, 2, 6)
	if not proche then
		part(m, Vector3.new(w, h, d), repere * CFrame.new(0, h / 2, 0), couleur, mat).Name = "Corps"
		return
	end
	-- corps arrondi : deux boîtes en croix et un cylindre à chaque angle
	part(m, Vector3.new(w - 2 * r, h, d), repere * CFrame.new(0, h / 2, 0), couleur, mat).Name = "Corps"
	part(m, Vector3.new(w, h, d - 2 * r), repere * CFrame.new(0, h / 2, 0), couleur, mat)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local coin = part(m, Vector3.new(h, 2 * r, 2 * r), repere * CFrame.new(sx * (w / 2 - r), h / 2, sz * (d / 2 - r)) * CFrame.Angles(0, 0, math.pi / 2), couleur, mat)
			coin.Shape = Enum.PartType.Cylinder
			coin.Name = "Angle"
			local centreLocal = repere:PointToObjectSpace(CENTRE_POS)
			local premierPlan = ilot.centre.Magnitude<62 and (sx*centreLocal.X>=0 or sz*centreLocal.Z>=0)
			if ilot.genre~="Coeur" and (premierPlan or (r==6 and sx*centreLocal.X>=0 and sz*centreLocal.Z>=0)) then
				local angle = math.atan2(sx,sz)-math.pi*.25
				local pivot = repere*CFrame.new(sx*(w/2-r),0,sz*(d/2-r))*CFrame.Angles(0,angle+math.pi,0)
				local accent = au(TEINTES_FEN)
				poserModule(m,"Angle_R6_RDC",pivot,accent,(r+.5)/6)
				for e=1,etages do
					poserModule(m,if verre then "Angle_R6_Verre" else "Angle_R6_Bandeau",pivot*CFrame.new(0,12+(e-1)*9.5,0),accent,(r+.5)/6)
				end
				poserModule(m,"Angle_R6_Acrotere",pivot*CFrame.new(0,h,0),accent,(r+.5)/6)
			end
		end
	end
	-- couronnement : bandeau de toit plus sombre
	part(m, Vector3.new(w - 2 * r + 0.4, 1.2, d + 0.4), repere * CFrame.new(0, h + 0.6, 0), hex("3B4252"), M.Metal)
	local teinte = au(TEINTES_FEN)
	local faces = { { Vector3.new(0, 0, -1), w, d }, { Vector3.new(0, 0, 1), w, d }, { Vector3.new(-1, 0, 0), d, w }, { Vector3.new(1, 0, 0), d, w } }
	for _, fc in faces do
		local n, L, P2 = fc[1], fc[2], fc[3]
		local normale = repere:VectorToWorldSpace(n)
		local versRue = false
		for _, direction in ilot.facades do
			if normale:Dot(direction) > 0.98 then
				versRue = true
			end
		end
		-- une face tournée vers la place ou vers une rue proche (même hors de PLAN.ilots.facades) a sa vitrine
		local devant = repere:PointToWorldSpace(n * (P2 / 2 + 10)) - CENTRE_POS
		local q = Vector2.new(devant.X, devant.Z)
		for _, rue in PLAN.rues do
			if rue.rayon and (q - rue.points[1]).Magnitude < rue.rayon + 2 then
				versRue = true
			elseif rue.genre == "rue" and distanceRue(q, rue) < rue.largeur / 2 + rue.trottoir + 2 then
				versRue = true
			end
		end
		local libre = L - 2 * r
		if libre < 4 then
			continue
		end
		local face = repere * CFrame.lookAt(n * (P2 / 2), n * (P2 / 2 + 1))
		local equipe = versRue and (ilot.genre ~= "Coeur" or ilot.centre.Magnitude<62)
		local niveaux = if equipe then etages else 0
		-- Aux étages supérieurs et en fond de cour, conserver les bandeaux légers.
		for e = niveaux+1, etages do
			local y0 = PLAN.gabarit.rdc + (e - 1) * PLAN.gabarit.etage
			local allume = dchance(if versRue then 0.65 else 0.45)
			local fen = part(m, Vector3.new(libre, PLAN.gabarit.fenetre.Y, 0.1), face * CFrame.new(0, y0 + PLAN.gabarit.allege + PLAN.gabarit.fenetre.Y / 2, -0.06), if allume then teinte else VERRE_NUIT, if allume then M.Neon else M.Glass)
			fen.Name = "Fenetres"
			if allume then
				fen.Transparency = 0.45
			end
			deco(fen)
		end
		if not equipe then continue end
		local count = math.max(1,math.round(libre/8))
		local pas = libre/count
		local taille = if pas<7 then 6 else 8
		local couleurVitrine = au(VITRINES)
		local typeEtage = if verre then "Etage_Verre_" else "Etage_Bandeau_"
		for j=1,count do
			local pivot = face*CFrame.new((j-(count+1)/2)*pas,0,-.52)
			local porte = j==math.ceil(count/2)
			local rdc = if porte then (if taille==6 then "RDC_Porte_6" else "RDC_Double_8") else "RDC_Vitrine_"..taille
			poserModule(m,rdc,pivot,couleurVitrine,pas/taille)
			if porte and dchance(.3) then poserModule(m,"Marquise_"..taille,pivot,couleurVitrine,pas/taille) end
			for e=1,niveaux do
				poserModule(m,typeEtage..taille,pivot*CFrame.new(0,12+(e-1)*9.5,0),teinte,pas/taille)
			end
		end
		if niveaux>=2 and libre>=8 and dchance(.58) then
			local tailleEcran = if libre>=18 then 18 elseif libre>=12 then 12 else 8
			local support = face*CFrame.new(0,12,-1.15)
			poserModule(m,"Ecran_Cadre_"..tailleEcran.."x19",support,teinte)
			ecranPub(m,support*CFrame.new(0,9.5,-.05),tailleEcran-1.2,17.8,true)
		end
		local reflet = neon(m,Vector3.new(libre*.65,.02,3),face*CFrame.new(0,.025,-2),couleurVitrine)
		reflet.Name="Reflet"
		reflet.Transparency=.84
		if dchance(.45) then lumiere(reflet,couleurVitrine,14,.9) end
	end
end

morceau("Ville", function(f)
	local ancres = {}
	for i, ilot in PLAN.ilots do
		if TEMOIN and not PLAN.dansTemoin(ilot.centre.X, ilot.centre.Y) then
			continue
		end
		-- l'Éclair n'a que des rues principales : toute façade sur rue est détaillée
		-- Modules sur les rues, silhouettes légères au loin.
		if ilot.avant then
			-- Îlot déplacé après coup (plan_nexus.py, « Retouche ») : rejouer celui d'origine à blanc, puis poser le
			-- nouveau avec ses propres tirages. Les immeubles suivants gardent ainsi la même allure.
			local brouillon = dossier("Brouillon")
			volumeShibuya(brouillon, ilot.avant)
			brouillon:Destroy()
			local d, p, paquet, lumieres = rngD, rngP, paquetPubs, nbLumieresPub
			rngD, rngP, paquetPubs = Random.new(GRAINE * 1000 + i), Random.new(GRAINE * 2000 + i), {}
			volumeShibuya(f, ilot)
			rngD, rngP, paquetPubs, nbLumieresPub = d, p, paquet, lumieres
		else
			volumeShibuya(f, ilot)
		end
		if i%40 == 0 then task.wait() end
	end
	f:SetAttribute("Immeubles", #PLAN.ilots)
	local fils = dossier("Fils", f)
	local poses = 0
	for i, a in ancres do
		local cible, distance = nil, 48
		for j,b in ancres do
			local d = (b-a).Magnitude
			if j > i and d > 20 and d < distance then
				cible, distance = b,d
			end
		end
		if cible and math.min(a.Y,cible.Y) > CENTRE_POS.Y+10 then
			cable(fils,a,cible,dr(1.5,3))
			poses += 1
			if poses >= 52 then break end
		end
	end
	-- la ville haute, au loin : gratte-ciel criblés de fenêtres allumées (ambiance de nuit façon Blade Runner).
	-- Modèles Blender (tools/blender_tours.py, ServerStorage.DecorModels.Nexus.Tours.Tour1 à Tour5, pivot au pied) :
	-- Corps (sombre), FenetresA (la plupart des fenêtres), FenetresB (2e couleur, rares), Neon (arêtes, bandeaux).
	-- Deux rangées, le ciel du nord laissé libre pour la faille. Couleurs tirées par tour.
	local TOURS = game:GetService("ServerStorage").DecorModels.Nexus.Tours
	local FEN_A = { hex("DCEBFF"), hex("DCEBFF"), hex("BFD8FF"), hex("FFD9A8") }
	local FEN_B = { C.rose, C.rose, C.cyan, hex("B07CFF") }
	local ARETES = { C.cyan, C.rose, C.faille, C.neon }
	-- hauteur du premier gradin de chaque modèle (tools/blender_tours.py, TOURS) : les écrans restent dessus
	local GRADIN1_TOURS = { 150, 210, 110, 260, 90 }
	local n = 0
	for rang, info in { { 16, 360, 440 }, { 12, 520, 640 } } do
		for i = 1, info[1] do
			local a = (i + (rang == 2 and 0.5 or 0)) / info[1] * 2 * math.pi + r(-0.06, 0.06)
			local nord = math.abs(math.atan2(math.sin(a), math.cos(a))) < math.rad(22)
			if nord then
				continue
			end
			n += 1
			local dd = r(info[2], info[3])
			local x, z = math.sin(a) * dd, -math.cos(a) * dd
			local modeleTour = n % 5 + 1
			local tour = TOURS["Tour" .. modeleTour]:Clone()
			tour.Name = "TourHaute" .. n
			local echelle = r(0.8, 1.25) * (rang == 2 and 1.15 or 1)
			tour:ScaleTo(echelle)
			tour:PivotTo(CFrame.lookAt(V(x, -0.1, z), V(0, -0.1, 0)) * CFrame.Angles(0, math.rad(au({ 0, 90, 180, 270 }) + r(-8, 8)), 0))
			tour.Corps.Color = hex("14162A")
			tour.FenetresA.Color = au(FEN_A)
			tour.FenetresB.Color = au(FEN_B)
			au(ARETES) -- tirage gardé : le reste du décor ne bouge pas
			tour.Neon:Destroy() -- plus d'arêtes néon : la lumière vient des fenêtres et des écrans
			tour.Parent = f
			-- écran géant sur la face tournée vers la place, sur le premier gradin
			if rngP:NextNumber() < 0.5 then
				local piv = tour:GetPivot()
				local versC = ((CENTRE_POS - piv.Position) * Vector3.new(1, 0, 1)).Unit
				local face, meilleur = Vector3.zAxis, -2
				for _, nl in { Vector3.zAxis, -Vector3.zAxis, Vector3.xAxis, -Vector3.xAxis } do
					local d = piv:VectorToWorldSpace(nl):Dot(versC)
					if d > meilleur then
						face, meilleur = nl, d
					end
				end
				local largeurFace = if face.X ~= 0 then tour.Corps.Size.Z else tour.Corps.Size.X
				local demi = (if face.X ~= 0 then tour.Corps.Size.X else tour.Corps.Size.Z) / 2
				local h1 = GRADIN1_TOURS[modeleTour] * echelle
				-- support Blender Pub_Geant (cadre de 15,4 × 25,4 à l'échelle 1)
				local k = math.min(largeurFace * pr(0.45, 0.6) / 15.4, h1 * 0.75 / 25.4)
				local y = pr(12.7 * k + 8, h1 - 12.7 * k - 3)
				local pos = piv:PointToWorldSpace(face * (demi + 2.1 * k)) + Vector3.new(0, y, 0)
				local normale = piv:VectorToWorldSpace(face)
				posePub(tour, "Pub_Geant", CFrame.lookAt(pos, pos + normale), nil, k, false)
			end
		end
	end
	-- faille dans le ciel (nord) : déchirure violette qui pulse au-dessus des toits
	local failleCiel = modele(f, "FailleCiel")
	local x, y = -40, 0
	for k = 1, 9 do
		local nx, ny = x + r(15, 25), y + r(-14, 14)
		local a = Vector3.new(x, 200 + y, -520)
		local b = Vector3.new(nx, 200 + ny, -520)
		local l = (b - a).Magnitude
		local epaisseur = 6 - math.abs(k - 5) * 0.9
		neon(failleCiel, Vector3.new(l, epaisseur, 2), CFrame.lookAt(CENTRE_POS + (a + b) / 2, CENTRE_POS + b) * CFrame.Angles(0, math.rad(90), 0), C.failleIntense)
		local halo = neon(failleCiel, Vector3.new(l + 4, epaisseur * 3, 1), CFrame.lookAt(CENTRE_POS + (a + b) / 2 + Vector3.new(0, 0, -3), CENTRE_POS + b + Vector3.new(0, 0, -3)) * CFrame.Angles(0, math.rad(90), 0), C.faille)
		halo.Transparency = 0.7
		x, y = nx, ny
	end
	tag(failleCiel, "NexusPulse", { Periode = 6, Min = 0.6 })
end)

for nom in placements do
	if decor:FindFirstChild(nom) then
		placer(nom, decor[nom])
	end
end

-- 6 bis. Déchetterie : portique d'entrée, hall de rachat et Kuzu, le ferrailleur (T2c.29k) ------------------------
-- Modèles : ServerStorage.DecorModels.Nexus.DechetterieHall (tools/blender_dechetterie_hall.py, assemblés par
-- tools/map/dechetterie_hall.luau), déjà à l'échelle du jeu : posés après la mise à l'échelle des lieux.
-- Repère : centre de la cour, −Z vers la rue. Le portique est dans l'axe de la Grand-Rue, le hall au fond : on y entre.
local COUR_CASSE = PLAN.repere(PLAN.lieux.Casse)
local HALL_CASSE = COUR_CASSE * CFrame.new(0, 0.02, 11.5)
do
	local f = decor.Dechetterie
	local MODELES = game:GetService("ServerStorage").DecorModels.Nexus:FindFirstChild("DechetterieHall")
	local vert, blanc, ambre = hex("2BFF5E"), hex("DCEBFF"), hex("E8A05A")
	local function poser(nom: string, cf: CFrame): Model
		local m = MODELES[nom]:Clone()
		m:PivotTo(cf)
		m.Parent = f
		return m
	end
	-- murs pleins : opaques quand ils sont cachés dans l'épaisseur du décor, pour arrêter aussi la caméra
	local function mur(taille: Vector3, cf: CFrame, cache: boolean?): Part
		local p = part(f, taille, cf, hex("758293"), M.SmoothPlastic)
		p.Name = "Collision"
		p.Transparency = if cache then 0 else 1
		p.CastShadow = false
		p.CanTouch = false
		return p
	end
	local function lampe(cf: CFrame, sorte: string, couleur: Color3, portee: number, eclat: number, angle: number?): Part
		local p = part(f, Vector3.new(0.4, 0.4, 0.2), cf, couleur, M.SmoothPlastic)
		p.Name = "LampeHall"
		p.Transparency = 1
		deco(p)
		local l = Instance.new(sorte) :: any
		l.Color = couleur
		l.Range = portee
		l.Brightness = eclat
		l.Shadows = false
		if angle then
			l.Face = Enum.NormalId.Front
			l.Angle = angle
		end
		l.Parent = p
		return p
	end
	local BAS = CFrame.Angles(math.rad(-90), 0, 0)

	-- sol : la dalle rejoint le parvis ; allée claire jusqu'au hall, bordée de jaune et de balises vertes
	local function cour(x: number, y: number, z: number): CFrame
		return COUR_CASSE * CFrame.new(x, y, z)
	end
	part(f, Vector3.new(70.4, 4, 3), cour(0, -1.98, -31.1), hex("423E40"), M.Concrete).Name = "Seuil"
	deco(part(f, Vector3.new(13.4, 0.06, 43.6), cour(0, 0.03, -10.4), hex("5C616D"), M.Concrete)).Name = "Allee"
	for _, s in { -1, 1 } do
		deco(part(f, Vector3.new(0.3, 0.08, 41), cour(s * 6.6, 0.04, -9.2), hex("E6AD43"), M.SmoothPlastic)).Name = "Rive"
		for i = 1, 3 do -- les battants du portail occupent les premiers mètres
			local z = -22 + i * 9.5
			local borne = part(f, Vector3.new(0.7, 1.8, 0.7), cour(s * 7.5, 0.9, z), hex("2A3040"), M.Metal)
			borne.Name = "Balise"
			local tete = neon(f, Vector3.new(0.74, 0.3, 0.74), cour(s * 7.5, 1.6, z), vert)
			tete.Name = "BaliseLumiere"
			if i % 2 == 0 then
				lumiere(tete, vert, 9, 1)
			end
		end
		-- muret clair sous le grillage de la façade
		local muret = part(f, Vector3.new(23.9, 2.3, 0.7), cour(s * 23.2, 1.15, -30.1), hex("909BA9"), M.SmoothPlastic)
		muret.Name = "Muret"
		deco(part(f, Vector3.new(23.9, 0.2, 0.9), cour(s * 23.2, 2.4, -30.1), hex("758396"), M.Metal)).Name = "Couvertine"
		neon(f, Vector3.new(23.9, 0.1, 0.06), cour(s * 23.2, 2.1, -30.47), vert).Name = "Filet"
	end

	if MODELES then
		-- portique
		local ici = cour(0, 0.02, -29.7)
		local portique = poser("Portique", ici)
		tag(portique:FindFirstChild("Lettre_6"), "NexusGresille", { Frequence = 0.3 }) -- une lettre fatiguée
		for _, s in { -1, 1 } do
			mur(Vector3.new(3.6, 11, 3), ici * CFrame.new(s * 9.3, 5.5, 0))
			-- battant ouvert à 74° (OUVERT, tools/blender_dechetterie_hall.py)
			local sens = Vector3.new(-s * math.cos(math.rad(74)), 0, math.sin(math.rad(74)))
			local milieu = Vector3.new(s * 7.5, 5.1, 1.8) + sens * 3.65
			mur(Vector3.new(0.5, 10.2, 7.3), ici * CFrame.lookAt(milieu, milieu + sens))
		end
		for _, x in { -4.6, 4.6 } do
			lampe(ici * CFrame.new(x, 10.8, 0) * BAS, "SpotLight", blanc, 18, 2.2, 100)
		end
		lampe(ici * CFrame.new(0, 14, -4), "PointLight", vert, 20, 1.3)

		-- tas de ferraille : { modèle, x, z, demi-largeurs, hauteur } ; collisions en trois blocs, l'intérieur est plein
		for _, t in {
			{ "TasGrand", 23.4, -5, 9.4, 10.4, 8 },
			{ "TasMoyen", -26, -20.1, 7.6, 6.6, 5.6 },
			{ "TasPetit", 13.2, 3.8, 4.2, 3.8, 2.3 },
		} do
			local pied = cour(t[2], 0.02, t[3])
			poser(t[1], pied)
			for _, a in { 0, 45 } do
				mur(Vector3.new(t[4] * 1.5, t[6] * 0.4, t[5] * 1.5), pied * CFrame.new(0, t[6] * 0.2, 0) * CFrame.Angles(0, math.rad(a), 0))
			end
			mur(Vector3.new(t[4] * 0.95, t[6] * 0.8, t[5] * 0.95), pied * CFrame.new(0, t[6] * 0.4, 0))
		end

		-- hall
		local function H(x: number, y: number, z: number): CFrame
			return HALL_CASSE * CFrame.new(x, y, z)
		end
		local hall = poser("Hall", HALL_CASSE)
		for _, s in { -1, 1 } do
			mur(Vector3.new(0.3, 12.2, 10.4), H(s * 12.77, 6.2, 11.7), true)
			mur(Vector3.new(0.3, 5, 3), H(s * 12.77, 9.95, 4.95), true)
			mur(Vector3.new(0.3, 7.5, 3), H(s * 12.8, 3.75, 4.95)) -- vitre
			mur(Vector3.new(2, 12.2, 0.3), H(s * 8.6, 6.2, 0.22), true)
			mur(Vector3.new(0.9, 9.6, 1), H(s * 7.35, 4.8, 0.2))
			for k = 0, 2 do -- angle arrondi vitré
				local a = math.rad(15 + 30 * k)
				mur(Vector3.new(1.9, 12, 0.3), H(s * (9.6 + 3.2 * math.sin(a)), 6, 3.4 - 3.2 * math.cos(a)) * CFrame.Angles(0, -s * a, 0))
			end
			mur(Vector3.new(1.8, 8.2, 8.9), H(s * 11.7, 4.1, 11.45)) -- rayonnages
			mur(Vector3.new(3, 2.6, 3.2), H(s * 10.5, 1.3, 3.6)) -- vitrines d'exposition
			-- portillon entre le comptoir et les rayonnages (visuel : le bloc plus bas arrête le joueur)
			local portillon = deco(part(f, Vector3.new(5.6, 0.5, 0.25), H(s * 8.05, 2.5, 10.2), hex("E0B020"), M.SmoothPlastic), true)
			portillon.Name = "Portillon"
			deco(part(f, Vector3.new(5.6, 0.2, 0.2), H(s * 8.05, 1.3, 10.2), hex("2A3040"), M.Metal)).Name = "Portillon"
			-- tubes du plafond
			for _, z in { 5, 11.5 } do
				lampe(H(s * 6.5, 10.6, z), "PointLight", blanc, 13, 0.45)
			end
		end
		mur(Vector3.new(25.4, 12.2, 0.3), H(0, 6.2, 16.77), true)
		mur(Vector3.new(19.2, 3, 0.3), H(0, 11, 0.3), true)
		mur(Vector3.new(25.4, 0.2, 13.3), H(0, 12.45, 10.2), true)
		mur(Vector3.new(19.2, 0.2, 3.3), H(0, 12.45, 1.8), true)
		-- bloc invisible du sol au plafond, de l'avant du comptoir au mur du fond : l'esquive grimpe sur un comptoir
		-- et traverse une paroi fine. Il commence juste derrière la face avant, pour que l'invite voie le comptoir.
		mur(Vector3.new(25.2, 12.3, 7.6), H(0, 6.15, 12.8))
		lampe(H(0, 7.3, 7.45) * BAS, "SpotLight", hex("CFFFE0"), 14, 1, 110)
		lampe(H(0, 7.6, 10.8), "PointLight", hex("FFD9A8"), 11, 0.7)
		lampe(H(0, 13.4, -3), "PointLight", ambre, 16, 1.4)
		lampe(H(0, 9, -1.5) * CFrame.Angles(math.rad(-35), 0, 0), "SpotLight", hex("FFE3C0"), 34, 1.2, 95) -- devant la porte
		local rideauLettre = hall:FindFirstChild("Lettre_5")
		if rideauLettre then
			tag(rideauLettre, "NexusGresille", { Frequence = 0.2 })
		end

		-- grand écran au-dessus de Kuzu
		hall.Ecran.Transparency = 1
		local ecran = part(f, Vector3.new(8, 3.8, 0.1), H(0, 8.3, 16.26), hex("07130C"), M.SmoothPlastic)
		ecran.Name = "EcranHall"
		deco(ecran)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.LightInfluence = 0
		gui.Brightness = 0.9
		gui.Parent = ecran
		for _, t in {
			{ "ON RACHÈTE TOUT", 0.08, 0.36, vert },
			{ "FER DE FAILLE · CRISTAL · ESSENCE", 0.5, 0.15, blanc },
			{ "クズ  PESÉ, PAYÉ, BROYÉ  クズ", 0.73, 0.16, ambre },
		} do
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Position = UDim2.fromScale(0.05, t[2])
			l.Size = UDim2.fromScale(0.9, t[3])
			l.FontFace = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic)
			l.TextScaled = true
			l.TextColor3 = t[4]
			l.Text = t[1]
			l.Parent = gui
		end

		-- flèches de recyclage au-dessus du toit
		local logo = poser("Logo", H(0, 18.9, 8))
		tag(logo, "NexusTourne", { Vitesse = 30 })
		lampe(H(0, 18, 4), "PointLight", vert, 16, 1)

		-- Kuzu derrière son comptoir ; animé côté client (Controllers/VendeurController)
		local kuzu = poser("Kuzu", H(0, 0.05, 13))
		kuzu.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		CollectionService:AddTag(kuzu, "Vendeur")
	end
end
if not TEMOIN then
	local jeu = dossier("Jeu")

	local spawn = part(jeu, Vector3.new(6, 1, 6), CFrame.lookAt(CENTRE_POS + PLAN.depart.spawn + Vector3.yAxis*.5, CENTRE_POS + PLAN.depart.regard + Vector3.yAxis*.5), Color3.new(1, 1, 1), M.SmoothPlastic)
	spawn.Name = "PlayerSpawn"
	spawn.Transparency = 1
	deco(spawn)
	local cible = deco(part(jeu,Vector3.one,CFrame.new(CENTRE_POS+PLAN.depart.cible),C.cyan))
	cible.Name = "CibleCamera"
	cible.Transparency = 1
	cible:SetAttribute("OrbitHauteur",PLAN.depart.orbitHauteur)
	cible:SetAttribute("OrbitRayon",PLAN.depart.orbitRayon)

	local portails = dossier("Portails", jeu)
	for _, info in PORTAILS do
		local m = modele(portails, info.id)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local zone = part(m, Vector3.new(10, 16, 16), P(info.x, Y_TERRASSE + 5, -103) * CFrame.Angles(0, 0, math.rad(90)), C.cyan, M.SmoothPlastic)
		zone.Shape = Enum.PartType.Cylinder
		zone.Name = "Zone"
		zone.Transparency = 1
		zone.CanCollide = false
		zone.CanQuery = true
		zone.CanTouch = true
		zone.CastShadow = false
		local panneau = part(m, Vector3.new(12, 5, 0.5), P(info.x, Y_ANNEAU + 10 + 4 + 2.5, Z_PORTAIL), C.holo, M.SmoothPlastic)
		panneau.Name = "Panneau"
		panneau.Transparency = 1
		deco(panneau)
		m.PrimaryPart = zone
	end

	local stations = dossier("Stations", jeu)
	local function station(id: string, size: Vector3, cf: CFrame)
		local m = modele(stations, id)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local comptoir = part(m, size, cf, C.metal, M.Metal)
		comptoir.Name = "Comptoir"
		m.PrimaryPart = comptoir
	end
	-- établi devant la halle, face à la place (est)
	-- hauteur des comptoirs : PLAN.gabarit.comptoir une fois le lieu mis à l'échelle (section 1)
	local function hc(nom: string): number
		return PLAN.gabarit.comptoir / placements[nom][4]
	end
	station("Forge", Vector3.new(3, hc("Forge"), 10), P(-80, hc("Forge") / 2, 0))
	stations.Forge.Comptoir.Transparency = 1 -- habillé par la banque de l'usine v5
	-- comptoir sous l'auvent, face à la place (ouest)
	station("Boutique", Vector3.new(3, hc("Boutique"), 10), P(96, hc("Boutique") / 2, 2))
	stations.Boutique.Comptoir.Transparency = 1 -- habillé par la caisse de l'épicerie (section 5)
	-- cabine de la balance, face à l'allée (vers la place)
	station("Dechetterie", Vector3.new(10, hc("Dechetterie"), 3), COMPTOIR_DECHETTERIE - Vector3.new(0, 1.7 - hc("Dechetterie") / 2, 0)) -- guérite de la casse derrière (section 6)

	local ent = dossier("Entrainement", jeu)
	local mannequins = dossier("Mannequins", ent)
	local centreArene = V(ENT.X, 0.5, ENT.Z)
	local function emplacement(nom: string, pos: Vector3, regard: Vector3)
		local p = part(mannequins, Vector3.new(2, 1, 2), CFrame.lookAt(pos, Vector3.new(regard.X, pos.Y, regard.Z)), C.cyan, M.SmoothPlastic)
		p.Name = nom
		p.Transparency = 1
		deco(p)
	end
	for i = 1, 4 do
		local pos = centreArene + Vector3.new(-12 + (i - 1) * 8, 0, -16)
		emplacement("Mannequin" .. i, pos, pos + Vector3.new(0, 0, 1))
	end
	emplacement("Sparring", centreArene, centreArene + Vector3.new(0, 0, -1))
	local zoneEnt = part(ent, Vector3.new(14, 56, 56), CFrame.new(V(ENT.X, 5, ENT.Z)) * CFrame.Angles(0, 0, math.rad(90)), C.cyan, M.SmoothPlastic)
	zoneEnt.Shape = Enum.PartType.Cylinder
	zoneEnt.Name = "Zone"
	zoneEnt.Transparency = 1
	zoneEnt.CanCollide = false
	zoneEnt.CanQuery = true
	zoneEnt.CanTouch = true
	zoneEnt.CastShadow = false

	placer("Portes",portails)
	for _, station in stations:GetChildren() do
		placer(station.Name,station)
	end
	-- déchetterie : le comptoir est dans le hall, devant Kuzu (section 6 bis)
	stations.Dechetterie.Comptoir.Size = Vector3.new(10.5, 3, 2.35)
	stations.Dechetterie.Comptoir.CFrame = HALL_CASSE * CFrame.new(0, 1.5, 10.12)
	stations.Dechetterie.Comptoir.Transparency = 1
	placer("Entrainement",ent)
	jeu.Parent = nexus
end

-- 10. Ambiance (appliquée côté client par Controllers/NexusDecor) ---------------------------
-- Attributs = propriétés de Lighting ; enfants = effets copiés dans Lighting (Clouds : Terrain).
-- Une propriété absente reprend sa valeur par défaut (NexusDecor, DEFAUTS).
-- 2026-12-18 (T2c.28-29, style Shibuya, référence Riftborn-references/visuels/shibuya/ref3.jpg) : nuit bleue
-- après la pluie. Ciel bleu nuit, brume bleu-violet légère (le lointain reste lisible), sol mouillé qui reflète
-- (EnvironmentSpecularScale), Bloom plus fort sur les écrans, étalonnage bleu avec une touche de magenta.
-- (Avant : crépuscule rose de 17 h 43 de la maquette Bas-Fonds, T2c.23.)
do
	local ambiance = Instance.new("Configuration")
	ambiance.Name = "Ambiance"
	-- Roblox noircit tout skybox la nuit : l'horloge est à midi, le soleil est masqué et vient de
	-- la même direction que la lune de 0 h 12. La nuit est faite par les couleurs et la luminosité.
	ambiance:SetAttribute("ClockTime", 12.2)
	ambiance:SetAttribute("Brightness", 0.5)
	ambiance:SetAttribute("ExposureCompensation", 0.5)
	ambiance:SetAttribute("Ambient", Color3.fromRGB(62, 62, 76))
	ambiance:SetAttribute("OutdoorAmbient", Color3.fromRGB(96, 98, 120))
	ambiance:SetAttribute("ColorShift_Top", Color3.fromRGB(30, 34, 50))
	ambiance:SetAttribute("ColorShift_Bottom", Color3.fromRGB(60, 20, 70))
	ambiance:SetAttribute("EnvironmentDiffuseScale", 0.4)
	ambiance:SetAttribute("EnvironmentSpecularScale", 1)
	ambiance:SetAttribute("FogColor", Color3.fromRGB(26, 30, 72))
	ambiance:SetAttribute("FogStart", 90)
	ambiance:SetAttribute("FogEnd", 700)
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.8
	bloom.Size = 30
	bloom.Threshold = 0.92
	bloom.Parent = ambiance
	local cc = Instance.new("ColorCorrectionEffect")
	cc.TintColor = Color3.fromRGB(236, 240, 255)
	cc.Contrast = 0.12
	cc.Saturation = 0.15
	cc.Parent = ambiance
	local ciel = Instance.new("Sky")
	ciel.StarCount = 0
	ciel.CelestialBodiesShown = false
	-- Nuages bas éclairés par la ville, enroulés autour de la faille au nord (tools/ciel_nexus.py)
	ciel.SkyboxFt = "rbxassetid://94164667725093"
	ciel.SkyboxBk = "rbxassetid://84303005522320"
	ciel.SkyboxLf = "rbxassetid://120734934656927"
	ciel.SkyboxRt = "rbxassetid://120842423894624"
	ciel.SkyboxUp = "rbxassetid://104048480028751"
	ciel.SkyboxDn = "rbxassetid://85234916312909"
	ciel.Parent = ambiance
	ambiance.Parent = nexus
end

-- DEBUT REFUGE
do
	local rgb = Color3.fromRGB
	local nuit = nexus.Ambiance
	nuit:SetAttribute("ExposureCompensation", 0.08)
	nuit:SetAttribute("Ambient", rgb(43, 53, 71))
	nuit:SetAttribute("OutdoorAmbient", rgb(68, 84, 111))
	nuit:SetAttribute("ColorShift_Bottom", rgb(17, 34, 41))
	nuit:SetAttribute("FogColor", rgb(25, 41, 69))
	nuit:SetAttribute("FogStart", 54)
	nuit:SetAttribute("FogEnd", 360)
	local bloom = nuit:FindFirstChildOfClass("BloomEffect")
	bloom.Intensity = 0.43
	bloom.Size = 24
	local cc = nuit:FindFirstChildOfClass("ColorCorrectionEffect")
	cc.Saturation = 0.06
	cc.Contrast = 0.11

	-- Un circuit commun par étage, y compris les angles arrondis.
	-- Le décalage spatial ne consomme aucun tirage du générateur.
	local froid, ambre, eteint = rgb(78, 174, 202), rgb(218, 144, 82), rgb(18, 30, 45)
	local total, coupes, nombre, noirs = 0, 0, 0, 0
	for _, p in nexus:GetDescendants() do
		if p:IsA("Light") then
			p.Brightness = math.min(p.Brightness * 0.78, 1.15)
		end
	end
	for _, m in nexus.Decor.Ville:GetChildren() do
		if m.Name ~= "Immeuble" then
			continue
		end
		local centre = m.Corps.Position
		local circuit = math.floor(centre.X * 1.37 + centre.Z * 2.71)
		nombre += 1
		local panne = (nombre - 1) % 5 == 0 or (nombre - 1) % 5 == 2
		if panne then
			noirs += 1
		end
		m:SetAttribute("Panne", panne)
		local vitrine = not panne
		local teinte = if circuit % 2 == 0 then ambre else froid
		for _, p in m:GetDescendants() do
			if p:IsA("Light") and panne then
				p.Enabled = false
			end
			if p:IsA("SurfaceGui") and panne then
				p.Enabled = false
			end
			if not p:IsA("BasePart") then
				continue
			end
			if p.Material ~= M.Neon and math.min(p.Color.R, p.Color.G, p.Color.B) > 0.62 then
				p.Color = p.Color:Lerp(rgb(65, 84, 108), 0.52)
			end
			if panne and p.Name == "Pub" then
				p.Material = M.SmoothPlastic
				p.Color = eteint
			end
			local etage = 1 + math.floor((p.Position.Y - CENTRE_POS.Y - PLAN.gabarit.rdc) / 9.5)
			local actif = if etage <= 0 then vitrine else not panne and (etage + circuit) % 4 == 0
			local couleur = if etage <= 0 then teinte elseif etage <= 3 then ambre else froid
			if p.Name == "Verre" and not actif then
				p.Color = eteint
				p.Transparency = 0.1
				p.Material = M.SmoothPlastic
			elseif
				p.Name == "Lumiere"
				or p.Name == "Fenetres"
				or p.Name == "LED"
				or (p.Material == M.Neon and p.Name ~= "Pub" and p.Name ~= "Reflet")
			then
				p.Material = if actif then Enum.Material.Neon else Enum.Material.SmoothPlastic
				p.Color = if actif then couleur else eteint
				if p.Name == "Fenetres" then
					p.Transparency = if actif then 0.42 else 0
				end
				if etage > 0 and p.Name ~= "LED" then
					total += 1
					if not actif then
						coupes += 1
					end
				end
			elseif p.Name == "Reflet" then
				p.Color = teinte
				p.Transparency = if vitrine then 0.86 else 1
				local lampe = p:FindFirstChildOfClass("PointLight")
				if lampe then
					lampe.Enabled = vitrine
					lampe.Color = teinte
				end
			elseif p.Name == "Pub" then
				local gui = p:FindFirstChildOfClass("SurfaceGui")
				if not gui then
					continue
				end
				gui.Brightness = if vitrine then 0.52 else 0.07
				gui.LightInfluence = 0.35
				local lampe = p:FindFirstChildOfClass("SurfaceLight")
				if lampe then
					lampe.Enabled = vitrine
					lampe.Brightness = 0.32
					lampe.Color = froid
				end
				for _, label in gui:GetDescendants() do
					if circuit % 3 == 0 and label:IsA("TextLabel") then
						label.Text = label.Text:gsub("([A-Z])[A-Z]([A-Z])", "%1 %2", 1)
					end
				end
			end
		end
	end
	nexus.Decor.Ville:SetAttribute("BatimentsEteints", noirs)
	nexus.Decor.Ville:SetAttribute("BatimentsTotal", nombre)
	nexus.Decor.Ville:SetAttribute("BandeauxEteints", coupes)
	nexus.Decor.Ville:SetAttribute("BandeauxTotal", total)
end
-- FIN REFUGE

-- À exécuter après la construction du modèle nexus, dans le repère du plan Éclair.
do
	local ancien = nexus:FindFirstChild("Habitants")
	local scenes = Instance.new("Folder")
	scenes.Name = "Habitants"
	local V, P, A = Vector3.new, CFrame.new, CFrame.Angles
	local M = Enum.Material
	local fer, toile, ocre, bois, creme, feu = "283539", "26615D", "BC572E", "935537", "FFE5B3", "FFB756"
	local function scene(nom, cf)
		local m = Instance.new("Model")
		m.Name = nom
		m.Parent = scenes
		return function(n, x, y, z, w, h, d, c, mat, rot, forme)
			local p = Instance.new("Part")
			p.Name = n
			p.Size = V(w, h, d)
			p.CFrame = P(-2000, 100, 0) * cf * P(x, y, z) * (rot or CFrame.identity)
			p.Color = Color3.fromHex(c)
			p.Material = mat or M.Metal
			p.Anchored = true
			p.CanTouch = false
			p.CanCollide = false
			p.CanQuery = false
			p.CastShadow = false
			if forme then
				p.Shape = forme
			end
			p.Parent = m
			return p
		end
	end
	local function halo(p, r, b)
		local l = Instance.new("PointLight")
		l.Color = Color3.fromHex(feu)
		l.Range = r
		l.Brightness = b
		l.Parent = p
	end
	local function inscrit(p, texte, c)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.CanvasSize = Vector2.new(600, 600 * p.Size.Y / p.Size.X)
		g.LightInfluence = 0.35
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(0.94, 0.88)
		t.Position = UDim2.fromScale(0.03, 0.06)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = Color3.fromHex(c)
		t.Text = texte
		t.Parent = g
		g.Parent = p
	end
	-- Les visages sont des silhouettes en deux tons sur des tirages papier.
	local function portrait(b, x, y, z, i)
		local c = if i % 3 == 0 then "775C46" else "414D55"
		b("Tirage", x, y, z, 0.85, 1.12, 0.06, creme, M.SmoothPlastic)
		b("Visage", x, y + 0.16, z - 0.05, 0.36, 0.45, 0.06, c, M.SmoothPlastic, nil, Enum.PartType.Ball)
		b("Buste", x, y - 0.21, z - 0.05, 0.63, 0.3, 0.06, c, M.SmoothPlastic)
		b("Ruban", x, y + 0.53, z - 0.05, 0.38, 0.15, 0.06, "CAAD80", M.Fabric, A(0, 0, 0.17))
	end
	for j, a in { 0, 0.63, 1.65, 2.45, 3.55, 4.35, 5.55 } do
		local b = scene("Veille", A(0, a, 0) * P(0, 0.01, -11.24))
		portrait(b, 0, 0.65, 0.44, j)
		for i = -3, 3 do
			local h = 0.27 + ((i + j) % 4) * 0.11
			local x, z = i * 0.4, -0.17 * (i % 2)
			b(
				"Cire",
				x,
				h / 2,
				z,
				h,
				0.28,
				0.28,
				if i % 3 == 0 then ocre else creme,
				M.SmoothPlastic,
				A(0, 0, math.pi / 2),
				Enum.PartType.Cylinder
			)
			local f = b("Flamme", x, h + 0.11, z, 0.13, 0.26, 0.13, feu, M.Neon, nil, Enum.PartType.Ball)
			if i == 0 then
				halo(f, 5, 1.1)
			end
		end
		for i = 1, 3 do
			local x = 1.42 + i * 0.18
			b("Tige", x, 0.53, 0.27, 0.07, 1, 0.07, "587349", M.Grass, A(0, 0, (2 - i) * 0.3))
			b(
				"Fleurs",
				x + 0.3 * (i - 2),
				1,
				0.27,
				0.43,
				0.38,
				0.4,
				if i == 2 then creme else "EA5647",
				M.Fabric,
				nil,
				Enum.PartType.Ball
			)
		end
	end
	local function versCentre(x, z)
		return CFrame.lookAt(V(x, 0, z), Vector3.zero)
	end
	do
		local b = scene("Recherche", versCentre(-18, 30))
		for _, x in { -4, 4 } do
			b("Pied", x, 3.7, 0, 0.25, 7.4, 0.4, fer)
		end
		b("Tableau", 0, 4.25, 0, 9, 5, 0.24, bois, M.WoodPlanks)
		inscrit(b("Appel", 0, 6.65, -0.2, 9, 1.2, 0.15, ocre), "LES AVEZ-VOUS VUS ?", creme)
		for i = -3, 3 do
			for k = 0, 2 do
				if (i + k) % 5 ~= 0 then
					portrait(b, 1.17 * i, 2.52 + 1.4 * k + 0.07 * (i % 2), -0.17, i + k)
				end
			end
		end
		halo(b("Lampe", 0, 7.31, -0.85, 4, 0.13, 0.23, feu, M.Neon), 10, 1.4)
		b("Capot", 0, 7.5, -0.5, 9.3, 0.25, 1.5, fer)
	end
	do
		local b = scene("Ravitaillement", versCentre(33, -10))
		for _, s in { -1, 1 } do
			b("Montant", s * 6, 4, 1, 0.24, 8, 0.24, fer)
			b("Traverse", s * 6, 7.66, 0, 0.19, 0.2, 5, fer, M.Metal, A(-0.14, 0, 0))
			b("Fil", s * 4, 7, 0, 0.06, 1.3, 0.06, fer)
			b("AbatJour", s * 4, 6.35, 0, 1.42, 0.26, 1.42, ocre)
			halo(b("Ampoule", s * 4, 6, 0, 0.58, 0.58, 0.58, feu, M.Neon, nil, Enum.PartType.Ball), 13, 2.1)
		end
		b("Bache", 0, 7.85, 0, 13, 0.15, 5.8, toile, M.Fabric, A(-0.14, 0, 0))
		inscrit(
			b("Fronton", 0, 6.78, -2.8, 13, 1.45, 0.14, toile, M.Fabric),
			"✚   DISTRIBUTION DE VIVRES   ✚",
			creme
		)
		b("Reserve", 0, 3.8, 1.8, 12, 7.6, 0.15, "324445", M.Fabric)
		b("Comptoir", 0, 1.4, -0.76, 11.9, 2.8, 2.45, bois, M.WoodPlanks)
		b("Table", 0, 2.85, -0.76, 12.4, 0.18, 2.66, "CB995C", M.Wood)
		inscrit(b("Ticket", 0, 1.55, -2.03, 5.8, 1.3, 0.12, creme), "1 COLIS PAR FOYER", fer)
		for i = -2, 2 do
			local x = i * 2.35
			if i < 0 then
				b("Cagette", x, 3.21, -0.8, 2.24, 0.55, 2.1, "AB7447", M.Wood)
				for k = 0, 8 do
					b(
						"Fruit",
						x + (k % 3 - 1) * 0.66,
						3.54,
						-1.43 + math.floor(k / 3) * 0.65,
						0.66,
						0.65,
						0.66,
						if i == -2 then "EB8731" else "A8B955",
						M.SmoothPlastic,
						nil,
						Enum.PartType.Ball
					)
				end
			else
				for k = 0, i do
					b("Colis", x, 3.41 + k * 0.96, -0.73, 2, 0.95, 1.83, "BD9259", M.SmoothPlastic)
					b("Sangle", x, 3.41 + k * 0.96, -0.73, 0.26, 0.96, 1.86, creme, M.Fabric)
				end
			end
		end
	end
	-- Au fond de deux impasses, les couchages restent hors des axes de circulation.
	for i, ab in { { V(16, 0.03, -60), V(-22, 0.03, -38) }, { V(-66, 0.03, -34), V(-60, 0.03, 6) } } do
		local b = scene("Dortoir", CFrame.lookAt(ab[1], ab[2]) * P(0, 0, -3))
		for _, s in { -1, 1 } do
			b("Tube", s * 4, 4, 2, 0.17, 8, 0.17, fer)
			b("Etai", s * 4, 3, -3, 0.17, 6, 0.17, fer)
		end
		b("Tole", 0, 7, -0.5, 8.7, 0.18, 6.8, if i == 1 then ocre else toile, M.CorrodedMetal, A(-0.38, 0, 0))
		b("Fond", 0, 4, 2, 8, 8, 0.15, toile, M.Fabric)
		b("Lit", -2, 0.35, -0.73, 3.4, 0.7, 5.4, bois, M.Wood)
		b("Couette", -2, 0.91, -1.4, 3.5, 0.48, 4.2, ocre, M.Fabric)
		b("Oreiller", -2, 1, 1.25, 2.7, 0.6, 1.12, creme, M.Fabric)
		b("Citerne", 2.55, 2, 0, 4, 2.8, 2.8, "568A91", M.Metal, A(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		for _, y in { 0.45, 3.55 } do
			b("Cercle", 2.55, y, 0, 0.2, 2.89, 2.89, fer, M.Metal, A(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		end
		b("Groupe", 2.6, 0.84, -2.8, 2.9, 1.68, 1.9, "DA943B")
		for k = 1, 5 do
			b("Grille", 2.6, k * 0.21, -3.77, 2, 0.1, 0.07, fer)
		end
		b("Corde", 0, 5.8, -3, 8, 0.06, 0.06, fer)
		for k = 1, 3 do
			b("Linge", k * 1.63 - 5, 4.74, -3, 1.36, 2.16, 0.09, ({ creme, "628E9B", "BE5841" })[k], M.Fabric)
		end
		halo(b("Baladeuse", 2, 5.7, -3, 0.39, 0.78, 0.39, feu, M.Neon), 13, 1.7)
		b("Brasero", -2, 0.9, -6, 1.8, 2, 2, fer, M.CorrodedMetal, A(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		halo(
			b("Braises", -2, 1.81, -6, 0.12, 1.85, 1.85, "FF6A16", M.Neon, A(0, 0, math.pi / 2), Enum.PartType.Cylinder),
			10,
			2
		)
	end
	if ancien then
		ancien:Destroy()
	end
	scenes.Parent = nexus
end

-- Exécuter après le placement de l’Éclair et sa passe de lumière.
do
	local spawn = assert(nexus:FindFirstChild("PlayerSpawn", true))
	local origine = spawn.Position - Vector3.new(-6.8, 0.5, 26.1)
	local repere = CFrame.new(origine + Vector3.new(37.1, 0, -143.4)) * CFrame.Angles(0, 2.3726, 0)
	local ancien = nexus:FindFirstChild("Enceinte")
	if ancien then
		ancien:Destroy()
	end
	local groupe = Instance.new("Model")
	groupe.Name = "Enceinte"
	groupe.Parent = nexus
	local beton, acier, ambre, froid = "485262", "1D2934", "FFAE4B", "BDCFE0"
	local function bloc(n, x, y, z, w, h, d, c, lum, angle)
		local p = Instance.new("Part")
		p.Name = n
		p.Size = Vector3.new(w, h, d)
		p.CFrame = repere * CFrame.new(x, y, z) * CFrame.Angles(0, 0, angle or 0)
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = if lum
			then Enum.Material.Neon
			elseif c == beton then Enum.Material.Concrete
			else Enum.Material.Metal
		p.Color = Color3.fromHex(c)
		p.Parent = groupe
		return p
	end
	local terrasse = nexus:FindFirstChild("Terrasse", true)
	local sol = if terrasse then terrasse.Position.Y + terrasse.Size.Y / 2 - origine.Y else 4.8
	for _, s in { -1, 1 } do
		local x = s * 49
		bloc("Rempart", s * 48, 17, 37, 96, 34, 6, beton)
		bloc("Coursive", s * 48, 34, 36, 96, 1.5, 10, acier)
		for i = 1, 7 do
			bloc("Contrefort", s * i * 12, 18, 33, 2, 36, 3, acier)
		end
		bloc("Mirador", x, 26, 29, 9, 52, 10, beton)
		bloc("Console", x, 50, 28, 16, 2, 15, acier)
		bloc("Vigie", x, 54, 28, 13, 6, 12, acier)
		bloc("Vitrage", x, 54, 21.9, 12, 3, 0.2, "AC7344", true)
		for i = -1, 1 do
			bloc("Montant", x + i * 3, 54, 21.6, 0.32, 3.2, 0.35, acier)
		end
		bloc("Visiere", x, 57.5, 27, 17, 1, 16, beton)
		bloc("Antenne", x + s * 5, 63, 29, 0.35, 11, 0.35, acier)
		bloc("Feu", x + s * 5, 68.6, 29, 0.7, 0.9, 0.7, ambre, true)
		for _, dx in { -5, 5 } do
			bloc("Optique", x + dx, 50, 20, 3, 1.6, 1, acier)
			local phare = bloc("Projecteur", x + dx, 50, 19.4, 2.6, 1.2, 0.2, froid, true)
			phare.CFrame *= CFrame.Angles(-0.88, 0, 0)
			local spot = Instance.new("SpotLight")
			spot.Range = 60
			spot.Angle = 35
			spot.Brightness = 2
			spot.Color = phare.Color
			spot.Parent = phare
		end
		for i = 0, 2 do
			local bx = s * (23 + i * 10)
			bloc("Barrage", bx, sol + 1.6, -17, 9, 3.2, 1.6, beton)
			bloc("Bande", bx, sol + 2, -17.85, 9, 1.4, 0.15, acier)
			for j = -2, 2 do
				bloc("Chevron", bx + j * 1.6, sol + 2, -17.96, 0.72, 1.45, 0.1, "DB9234", false, s * 0.45)
			end
		end
		-- Dalles ouvertes sur le vide au-dessus des noyaux des tours sinistrées.
		local h = if s == 1 then 108 else 84
		bloc("Ruine", x, h / 2, 80, 31, h, 30, acier)
		for i = 0, 4 do
			bloc("Dalle", x + s * i * 2, h + i * 7, 80, 32 - i * 4, 1, 30 - i, beton, false, i == 4 and 0.12 or 0)
			bloc("Pilier", x + s * 12, h + i * 7 + 3, 72, 1.6, 7, 2, beton)
			bloc("Noyau", x + s * 7, h + i * 7 + 3, 86, 8, 7, 8, acier)
		end
	end
	-- Réquisition de la publicité la plus visible depuis la place.
	local cible, score = nil, 0
	for _, p in nexus:GetDescendants() do
		if p.Name == "Pub" and p:IsA("BasePart") and p:FindFirstChildOfClass("SurfaceGui") then
			local v = origine + Vector3.new(0, 5, 0) - p.Position
			local note = p.CFrame.LookVector:Dot(v.Unit) * math.min(p.Size.X, p.Size.Y) / v.Magnitude
			if note > score and p.Size.X >= 8 then
				cible, score = p, note
			end
		end
	end
	if cible then
		local gui = cible:FindFirstChildOfClass("SurfaceGui")
		local old = gui:FindFirstChild("Avis")
		if old then
			old:Destroy()
		end
		local panneau = Instance.new("Frame")
		panneau.Name = "Avis"
		panneau.Position = UDim2.fromScale(0, 0.07)
		panneau.Size = UDim2.fromScale(1, 0.86)
		panneau.BackgroundColor3 = Color3.fromHex("10212A")
		panneau.BorderSizePixel = 0
		panneau.ZIndex = 80
		panneau.Parent = gui
		local function ligne(y, h, t, c, fond)
			local l = Instance.new("TextLabel")
			l.Size = UDim2.fromScale(1, h)
			l.Position = UDim2.fromScale(0, y)
			l.Font = Enum.Font.GothamBlack
			l.TextScaled = true
			l.Text = t
			l.TextColor3 = Color3.fromHex(c)
			l.BackgroundTransparency = if fond then 0 else 1
			l.BackgroundColor3 = Color3.fromHex(ambre)
			l.BorderSizePixel = 0
			l.ZIndex = 81
			l.Parent = panneau
		end
		ligne(0, 0.13, "///   ALERTE   ///", acier, true)
		ligne(0.18, 0.13, "SECTEUR", froid)
		ligne(0.31, 0.38, "07", ambre)
		ligne(0.7, 0.12, "CONTACT PERDU", froid)
		ligne(0.87, 0.13, "RETOUR INTERDIT", acier, true)
	end
end

-- Usure du refuge : repère de la vitrine à deux studs de la façade.
do
	local jardin = Instance.new("Folder")
	jardin.Name = "Patine"
	local V, F, A = Vector3.new, CFrame.new, CFrame.Angles
	local M = Enum.Material
	local feuilles = { "34664A", "538C41", "82A849", "ACC65B", "41784B" }
	-- Les parements clairs du kit partagent une teinte par îlot.
	for _, m in nexus.Decor.Ville:GetChildren() do
		if m.Name ~= "Immeuble" then
			continue
		end
		local teint = math.floor(m.Corps.Position.Z * 2) % 3
		for _, p in m:GetChildren() do
			if p.Name == "Corps" and p:IsA("MeshPart") and p.Color.R > 0.52 then
				p.Material = M.Concrete
				p.Color = Color3.fromRGB(142 + teint * 11, 151 + teint * 9, 150 + teint * 8)
			end
		end
	end
	local nb = 0
	for _, r in nexus.Decor.Ville:GetDescendants() do
		if r.Name ~= "Reflet" or not r:IsA("BasePart") then
			continue
		end
		local largeur = r.Size.X / 0.65
		local pos = r.Position - V(-2000, 100, 0)
		local distance = pos.Magnitude
		local rng = Random.new(math.floor(20000 + pos.X * 83 + pos.Z * 191))
		local function rand(a, b)
			return rng:NextNumber(a, b)
		end
		local proche = distance < 57
		if not proche and rand(0, 1) > 0.43 then
			continue
		end
		local n = math.max(1, math.round(largeur / 8))
		local pas = largeur / n
		local signe = if rand(0, 1) > 0.5 then 1 else -1
		local axe = (largeur - pas) * 0.5 * signe
		local base = r.CFrame * F(axe, 0, 1.35)
		local function piece(nom, cf, x, y, z, c, mat, forme)
			local p = Instance.new(forme or "Part")
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Name = nom
			p.Size = V(x, y, z)
			p.CFrame = base * cf
			p.Material = mat or M.SmoothPlastic
			p.Color = Color3.fromHex(c)
			p.Parent = jardin
			return p
		end
		local function trait(nom, x, y, u, v, z, w, c)
			return piece(
				nom,
				F((x + u) / 2, (y + v) / 2, z) * A(0, 0, math.atan2(v - y, u - x)),
				math.sqrt((x - u) ^ 2 + (y - v) ^ 2) + 0.025,
				w,
				0.035,
				c
			)
		end
		local ferme = r.Transparency > 0.95
			or (pos.X > 38 and pos.X < 43 and pos.Z < 20)
			or (distance > 48 and rand(0, 1) < 0.38)
		local y = if ferme or (proche and n > 1) then 4.65 else 16.9
		local ecran = false
		for _, p in r.Parent:GetChildren() do
			if p.Name == "Pub" and math.abs(r.CFrame:PointToObjectSpace(p.Position).Z) < 2 then
				ecran = true
			end
		end
		if ecran then
			y = 4.65
		end
		local w = math.min(pas * 0.84, 6)
		local z = if n == 1 and y < 10 then -0.28 else 0
		local brise = ferme or y > 10
		if brise then
			if y < 10 then
				piece("Encadrement", F(0, 4.52, z + 0.1), pas * 0.96, 8.35, 0.15, "23313A", M.Metal)
				for k = -1, 1, 2 do
					piece("Montant", F(k * pas * 0.43, 4.55, z - 0.035), 0.32, 8.28, 0.3, "43515D", M.Metal)
				end
			end
			piece("Baie", F(0, y, z + 0.04), w, 6.8, 0.07, "101F29")
			for k = -1, 1, 2 do
				piece(
					"Eclat",
					F(k * w * 0.31, y + k * 2.03, z - 0.02) * A(0, math.pi / 2, 0) * A(k == 1 and 0 or math.pi, 0, 0),
					0.045,
					2.7,
					w * 0.37,
					"56788A",
					M.Glass,
					"WedgePart"
				)
			end
		end
		if not brise or y > 10 then
			local x0 = if brise then w * rand(-0.16, 0.16) else -0.19 * w
			local rotation = rand(0, 6)
			for k = 1, 6 do
				local a = rotation + k * 1.047 + rand(-0.28, 0.28)
				local x = x0 + math.cos(a) * 0.74
				local h = y + math.sin(a) * 0.88
				local u = x0 + math.cos(a + 0.32) * w * rand(0.12, if brise then 0.34 else 0.18)
				local v = y + math.sin(a + 0.32) * rand(1.45, 3.05)
				local c = if brise then "94B5C1" else "283644"
				trait("Fissure", x0, y, x, h, z - 0.065, 0.055, c)
				trait("Fissure", x, h, u, v, z - 0.065, 0.038, c)
				if k % 2 == 0 then
					trait("Fissure", x, h, x + math.cos(a - 0.68) * 0.8, h + math.sin(a - 0.68), z - 0.07, 0.035, c)
				end
			end
		end
		if brise and y < 10 then
			if proche then
				local lampe = piece("Balise", F(0, 8.5, -0.64), 2.3, 0.16, 1.2, "FFD394", M.Neon)
				local l = Instance.new("PointLight")
				l.Color = Color3.fromRGB(255, 195, 137)
				l.Brightness = 1.6
				l.Range = 11
				local a = Instance.new("Attachment")
				a.Position = V(0, -0.3, -1.8)
				a.Parent = lampe
				l.Parent = a
			end
			for k = -1, 1 do
				local cf = F(0, 3.8 + k * 1.35, z - 0.23 - k * 0.035) * A(0, 0, rand(-0.26, 0.26))
				piece("Condamnation", cf, pas * 0.98, 0.82, 0.16, if k == 0 then "745041" else "966D49", M.Wood)
				if proche then
					for s = -1, 1, 2 do
						piece("Boulon", cf * F(s * pas * 0.39, 0, -0.11), 0.13, 0.13, 0.09, "31383F", M.Metal)
					end
				end
			end
		end
		local bord = signe * (pas / 2 - 0.28)
		if proche or (ferme and distance < 108) then
			-- Linteau écaillé, fers apparents et ruissellement sous le joint.
			local ox = math.clamp(bord * 0.5, -1.3, 1.3)
			local beton = if ferme then "797F77" else "949E9B"
			piece("Linteau", F(0, 10.43, -0.35), pas - 0.07, 2.88, 0.4, beton, M.Concrete)
			local art = Random.new(math.floor(1500 + pos.X * 31 + pos.Z * 11))
			local function defaut(a, b)
				return art:NextNumber(a, b)
			end
			local x = ox
			for j = 1, 5 do
				local h = 11.88 - (j - 1) * 0.55
				local u = x + defaut(-0.59, 0.49)
				trait("Lezarde", x, h, u, h - 0.56, -0.573, 0.085 - j * 0.01, "323534")
				if j == 3 then
					trait("Lezarde", x, h, x - signe * 0.72, h - 0.35, -0.574, 0.04, "353938")
				end
				x = u
			end
			for j = 1, 3 do
				local h = defaut(0.32, 2.44)
				piece(
					"Infiltration",
					F(-ox + (j - 2) * 0.29, 11.86 - h / 2, -0.558),
					defaut(0.17, 0.41),
					h,
					0.026,
					"413C2A",
					M.CorrodedMetal
				).Transparency =
					defaut(0.44, 0.77)
			end
			if ferme and (proche or pos.Z > 0) then
				for j = -1, 1 do
					piece(
						"Ecaillure",
						F(ox + j * 0.63, 10.04, -0.605) * A(0, 0, defaut(-0.4, 0.4)),
						0.99,
						defaut(0.62, 1.24),
						0.05,
						"414442",
						M.Rock
					)
				end
				for j = 0, 1 do
					piece("Fer", F(ox, 9.91 + j * 0.29, -0.65), 2.38, 0.074, 0.08, "9E6143", M.CorrodedMetal)
				end
			end
		end
		if proche or rand(0, 1) < 0.29 then
			local function feuille(x, h, d, s)
				local p = piece(
					"Lierre",
					F(x, h, d) * A(rand(-0.6, 0.6), rand(-0.44, 0.44), rand(-1.25, 1.25)),
					0.16,
					s,
					s,
					feuilles[rng:NextInteger(1, #feuilles)],
					M.Grass
				)
				p.Shape = Enum.PartType.Cylinder
				p.CFrame *= A(0, math.pi / 2 + 0.68, 0)
			end
			local haut = if ecran then 9.3 elseif proche then 21.65 else 12.35
			if proche then
				local h = if ecran then 31.2 else 21.65
				piece("Corniche", F(0, h, -0.5), pas + 0.4, 0.38, 1.35, "33454A", M.Metal)
				for i = 1, 13 do
					feuille(rand(-pas / 2, pas / 2), h + rand(-0.45, 0.65), rand(-1.3, -0.74), rand(1.05, 2.28))
				end
				for j = 1, 3 do
					local x = pas * (j - 2) * 0.33
					local len = if j == 2 then rng:NextInteger(8, 11) else rng:NextInteger(4, 8)
					if not ecran then
						local courbe = math.sin(pos.Z * 2 + j * 4) * 1.28
						local function racine(t)
							return x + math.sin(t * math.pi) * courbe + t * (j - 2) * 0.75
						end
						for k = 0, 2 do
							trait(
								"Racine",
								racine(k / 3),
								h - k * len / 3,
								racine((k + 1) / 3),
								h - (k + 1) * len / 3,
								-1.19,
								0.115,
								"493F2B"
							)
						end
						for i = 0, len do
							feuille(racine(i / len) + (-1) ^ i * rand(0.09, 0.24), h - i, -1.22, 1.82 - i / len * 0.93)
						end
					end
				end
			end
			for j = 0, 1 do
				local len = if j == 0 then rng:NextInteger(7, 11) else rng:NextInteger(3, 7)
				local x = bord - signe * j * 0.89
				local d = -1.05 - j * 0.05
				local pente = math.sin(pos.X + j) * 0.17
				trait("Tige", x, haut, x + len * pente, haut - len * 0.66, d, 0.09, "345639")
				for i = 0, len do
					local s = (1 - i / (len + 2)) * 1.12 + 0.32
					feuille(x + pente * i + (-1) ^ i * 0.22, haut - i * 0.66, d - 0.11, s)
				end
			end
			for j = 1, 6 do
				feuille(bord + rand(-0.8, 0.8), rand(0.08, 0.27), rand(-1.6, -0.6), rand(0.42, 1))
			end
		end
		nb += 1
	end
	jardin:SetAttribute("Facades", nb)
	local ancien = nexus:FindFirstChild("Patine")
	if ancien then
		ancien:Destroy()
	end
	jardin.Parent = nexus
end

-- Réparations de fortune et eau prise dans les ornières du refuge.
do
	local f = Instance.new("Folder")
	f.Name = "Ornieres"
	local rng = Random.new(2918)
	local F, A = CFrame.new, CFrame.Angles
	local function trace(cf, nom, w, d, c, m)
		local p = part(f, Vector3.new(w, 0.02, d), cf, hex(c), m or M.Asphalt)
		p.Name = nom
		deco(p)
		return p
	end
	for _, p in nexus:GetDescendants() do
		if p.Name == "Zebre" and p:IsA("Part") and math.abs(p.Position.Y - P(0, Y_CHAUSSEE, 0).Position.Y) < 0.06 then
			p.Color = BLANC:Lerp(hex("666977"), rng:NextNumber(0.12, 0.65))
			if rng:NextNumber() < 0.3 then
				local z = rng:NextNumber(-2.6, 2.6)
				for i = 0, 1 do
					trace(
						p.CFrame * F(i * 0.49 - 0.25, 0.025 + i * 0.004, z + i * 0.23) * A(0, 0.18, 0),
						"Eclat",
						0.62,
						rng:NextNumber(0.3, 1.15),
						"444A5A",
						M.SmoothPlastic
					)
				end
			end
		end
	end
	for _, rue in PLAN.rues do
		if rue.genre ~= "rue" then
			continue
		end
		for i = 2, #rue.points do
			local a, b = rue.points[i - 1], rue.points[i]
			local delta = b - a
			local dir = delta.Unit
			local function axe(t)
				local c = a + dir * t
				return CFrame.lookAt(V(c.X, Y_CHAUSSEE, c.Y), V(c.X + dir.X, Y_CHAUSSEE, c.Y + dir.Y))
			end
			local cote = if i % 2 == 0 then 1 else -1
			local x = cote * rue.largeur * 0.21
			local centre = delta.Magnitude * 0.5
			if a.Magnitude == 0 then
				centre = delta.Magnitude - 14
			elseif b.Magnitude == 0 then
				centre = 14
			end
			local base = axe(centre)
			local patch = base * F(-x, 0.044, 0) * A(0, rng:NextNumber(-0.15, 0.15), 0)
			trace(patch, "Reprise", 4.4, 6.8, "151621")
			trace(patch * F(0, 0.006, 0), "Bitume", 4, 6.4, "303240")
			trace(patch * F(1, 0.011, 3), "Raccord", 1.75, 2.1, "292A34")
			local trou = base * F(x, 0, -2)
			for j, c in { "62616A", "13151E", "122035" } do
				local p = deco(
					part(
						f,
						Vector3.new(0.02, 3.8 - j * 0.5, 5.3 - j * 0.6),
						trou * F(0.08 * j, 0.042 + j * 0.007, 0) * A(0, 0.11 * j, math.pi / 2),
						hex(c),
						if j == 3 then M.Glass else M.Asphalt
					)
				)
				p.Name = "Orniere"
				p.Shape = Enum.PartType.Cylinder
				if j == 3 then
					p.Reflectance = 0.28
				end
			end
			for j = 1, 5 do
				local ref = trace(
					trou * F(rng:NextNumber(-0.36, 0.36), 0.073, -1.15 + j * 0.36),
					"Reflet",
					rng:NextNumber(0.32, 1.26),
					rng:NextNumber(0.05, 0.19),
					if cote > 0 then "39DFFF" else "FF4197",
					M.Neon
				)
				ref.Transparency = rng:NextNumber(0.39, 0.77)
			end
			for k = 1, 2 do
				local joint = base * F(x, 0.058, 0) * A(0, if k == 1 then 0.34 * cote else 1.65 * cote, 0)
				for j = 1, 6 do
					local len = rng:NextNumber(0.7, 1.45)
					local angle = joint * A(0, rng:NextNumber(-0.69, 0.69), 0)
					trace(angle * F(0, 0, len / 2), "Fissure", 0.23 - j * 0.027, len + 0.07, "0B0B12")
					joint = joint
						* F(
							(angle.LookVector:Dot(joint.RightVector)) * -len,
							0,
							angle.LookVector:Dot(joint.LookVector) * len
						)
				end
			end
		end
	end
	local old = nexus:FindFirstChild(f.Name)
	if old then
		old:Destroy()
	end
	f.Parent = nexus
end

-- Collages sur la traverse centrale des boutiques condamnées.
do
	local patine = nexus.Patine
	local noms = { "MIO", "REN", "YUNA", "AKI" }
	local pubs = { "NEON//24", "KIRA FM", "TOKYO X", "SONIC 9" }
	local total = 0
	for _, baie in patine:GetChildren() do
		if baie.Name ~= "Baie" or baie.Position.Y > 110 or (baie.Position - CENTRE_POS).Magnitude > 95 then
			continue
		end
		total += 1
		local i = (total - 1) % 4 + 1
		local rose = i % 2 == 0
		local encre = if rose then "FF337F" else "37E9ED"
		local p = Instance.new("Part")
		p.Name = "Placards"
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(baie.Size.X, 4, 0.02)
		p.CFrame = baie.CFrame * CFrame.new(0, -0.75, -0.43)
		p.Parent = patine
		local gui = Instance.new("SurfaceGui")
		gui.CanvasSize = Vector2.new(600, 400)
		gui.MaxDistance = 56
		gui.LightInfluence = 0.42
		gui.Parent = p
		local function papier(parent, x, y, w, h, angle, c)
			local f = Instance.new("Frame")
			f.Position = UDim2.fromOffset(x, y)
			f.Size = UDim2.fromOffset(w, h)
			f.Rotation = angle
			f.BackgroundColor3 = hex(c)
			f.BorderSizePixel = 0
			f.Parent = parent
			return f
		end
		local function titre(parent, s, x, y, w, h, c, font)
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Position = UDim2.fromOffset(x, y)
			t.Size = UDim2.fromOffset(w, h)
			t.Text = s
			t.TextScaled = true
			t.TextColor3 = hex(c)
			t.Font = font or Enum.Font.GothamBlack
			t.Parent = parent
			return t
		end
		local x = if rose then 284 else 54
		local vieux = papier(gui, x - 20, 72, 232, 245, 9, "BB9C74")
		titre(vieux, "///  2077", 0, 180, 215, 48, "542535")
		local pub = papier(gui, x, 42, 225, 182, -6, encre)
		titre(pub, pubs[i], 6, 5, 210, 56, "10142A")
		titre(pub, "ネオン", 0, 56, 222, 102, "19183C")
		-- Lambeaux irréguliers sur le millésime de la couche précédente.
		for j, h in { 35, 17, 8, 46, 26 } do
			papier(pub, (j - 1) * 44, 170, 44, h + 12, 0, encre)
			papier(pub, (j - 1) * 44, 178 + h, 44, 6, 0, "E4D9BD")
		end
		local avis = papier(gui, if rose then 176 else 234, 145, 145, 185, 7, "E3D8BD")
		titre(avis, "DISPARU", 3, 2, 139, 35, "A62234")
		local portrait = titre(avis, "?", 28, 39, 89, 98, "ECE1CD")
		portrait.BackgroundTransparency = 0

		portrait.BackgroundColor3 = hex("34333D")
		titre(avis, noms[i], 3, 141, 139, 40, "322C30")
		titre(
			gui,
			if rose then "NO SIGNAL" else "VIVRE!",
			if rose then 5 else 360,
			110,
			225,
			120,
			if rose then "40FFF6" else "FF438D",
			Enum.Font.PermanentMarker
		).Rotation =
			-14
	end
	patine:SetAttribute("Collages", total)
end

-- Les caissons en drapeau se lisent dans les deux sens de la rue.
do
	local f = Instance.new("Folder")
	f.Name = "Incendies"
	local V, F, A = Vector3.new, CFrame.new, CFrame.Angles
	local couleurs = { "29E8FF", "FF408C", "FF473D" }
	-- Tracés de police_neon.py déjà importés par blender_enseignes.py.
	-- La colonne リフトマート fournit リフト, マート et フリマ (marché aux puces).
	local kana = game:GetService("ServerStorage").DecorModels.Nexus.Boutique.Enseigne_Kana
	local colonnes = { { 1, 2, 3 }, { 4, 5, 6 }, { 2, 1, 4 } }
	local lettres = {}
	local hauteur = 0
	for i = 1, 6 do
		local p = kana:FindFirstChild("Lettre_" .. i, true)
		assert(p and p:IsA("MeshPart"), "Tube kana absent : " .. i)
		lettres[i] = p
		hauteur = math.max(hauteur, p.Size.Y)
	end
	local function poserNeon(cf, k, c, panne)
		local echelle = 2.88 / hauteur
		for _, angle in { 0, math.pi } do
			local face = cf * A(0, angle, 0)
			for rang, index in colonnes[k] do
				local source = lettres[index]
				local p = source:Clone()
				p:ClearAllChildren()
				p.Anchored = true
				deco(p)
				p.Size = source.Size * echelle
				local rotation = kana:GetPivot():ToObjectSpace(source.CFrame).Rotation
				p.CFrame = face * F(0, (2 - rang) * 3.38, -0.31 - p.Size.Z / 2) * rotation
				local eteint = panne and rang == 2
				p.Material = if eteint then M.Metal else M.Neon
				p.Color = if eteint then hex("372F44") else hex(c)
				p.Transparency = 0
				p.Parent = f
			end
		end
	end
	local function bloc(nom, cf, x, y, z, c, mat)
		local p = deco(part(f, V(x, y, z), cf, hex(c), mat or M.Metal))
		p.Name = nom
		return p
	end
	local nb, feux = 0, 0
	for _, r in nexus.Decor.Ville:GetDescendants() do
		if r.Name ~= "Reflet" or not r:IsA("BasePart") then
			continue
		end
		local w = r.Size.X / 0.65
		local d = (r.Position - CENTRE_POS).Magnitude
		if d > 100 or w < 6 then
			continue
		end
		local pub
		for _, p in r.Parent:GetChildren() do
			if
				p.Name == "Pub"
				and p:IsA("BasePart")
				and (r.CFrame:PointToObjectSpace(p.Position) - V(0, 21.5, 0.8)).Magnitude < 1
			then
				pub = p
				break
			end
		end
		if pub then
			-- Rangées de pixels mortes et décalage des canaux sur la dalle.
			local gui = pub:FindFirstChildOfClass("SurfaceGui")
			if gui then
				for i, c in { "080916", "28EEFF", "FF1877", "080916" } do
					local bande = cadreCouleur(
						gui,
						UDim2.fromScale(if i == 3 then 0.35 else 0, ({ 0.24, 0.30, 0.31, 0.76 })[i]),
						UDim2.fromScale(({ 1, 0.52, 0.65, 1 })[i], ({ 0.055, 0.009, 0.012, 0.02 })[i]),
						hex(c),
						0.13
					)
					bande.ZIndex = 20
				end
			end
		end
		if d > 62 and not pub then
			continue
		end
		nb += 1
		local k = (nb - 1) % 3 + 1
		local x = (w / 2 - 0.45) * (if nb % 2 == 0 then 1 else -1)
		local o = r.CFrame * F(x, 0, 1.35)
		local c = couleurs[k]
		for _, h in { 11, 19 } do
			bloc("Console", o * F(0, h, -0.75), 0.36, 0.34, 2.4, "353542")
		end
		local cf = o * F(0, 15, -3.45) * A(0, math.pi / 2, 0)
		bloc("Caisson", cf, 3.8, 10.8, 0.55, "141326")
		bloc("Tube", cf * F(-1.84, 0.85, 0), 0.13, 8.9, 0.61, c, M.Neon)
		bloc("Tube", cf * F(1.84, -1, 0), 0.13, 8.6, 0.61, c, M.Neon)
		poserNeon(cf, k, c, nb % 2 == 1)
		local a = o * F(0, 21, 0.2)
		for i = 1, 4 do
			local u = i / 4
			local bcf = o * F(0, 21 - u - 4 * u * (1 - u), 0.2 - 3.65 * u)
			local delta = bcf.Position - a.Position
			bloc(
				"Cable",
				CFrame.lookAt(a.Position + delta / 2, bcf.Position),
				0.08,
				0.08,
				delta.Magnitude + 0.03,
				"131218"
			)
			a = bcf
		end
		if pub or feux >= 5 or r.Parent.Corps.Size.Y < 21 then
			continue
		end
		feux += 1
		local rng = Random.new(572 + feux)
		local base = r.CFrame * F(0, 16.6, 0.91)
		local l = math.min(w - 0.35, 13)
		-- Traînées irrégulières entre le linteau et la corniche.
		for i = 1, 9 do
			local h = rng:NextNumber(1.1, math.min(8, r.Parent.Corps.Size.Y - 18))
			local p = bloc(
				"Suie",
				base * F((i - 5) * l / 9, 1.65 + h / 2, -0.01 * i) * A(0, 0, 0.065),
				l / 8,
				h,
				0.06,
				if i % 3 == 0 then "241E20" else "14121A",
				M.Concrete
			)
			p.Transparency = 0.19
		end
		bloc("BaieBrulee", base * F(0, 0, -0.16), l, 5.6, 0.16, "080810", M.SmoothPlastic)
		bloc("SeuilCalcine", base * F(0, -2.83, -0.27), l, 0.36, 0.83, "342A28", M.Concrete)
		for i = -2, 2 do
			local h = rng:NextNumber(0.6, 3)
			bloc(
				"MontantTordu",
				base * F(i * l / 5, 2.8 - h / 2, -0.33) * A(0.16, 0, rng:NextNumber(-0.32, 0.32)),
				0.16,
				h,
				0.19,
				"514544"
			)
			local e = bloc(
				"Eclat",
				base * F(i * l / 5, -2.18, -0.34) * A(0, math.pi / 2, 0),
				0.07,
				rng:NextNumber(0.55, 1.6),
				l / 6,
				"3A5869",
				M.Glass
			)
			e.Shape = Enum.PartType.Wedge
		end
	end
	f:SetAttribute("BaiesBrulees", feux)
	f:SetAttribute("Caissons", nb)
	f.Parent = nexus
end

-- TETSU : l'usine v5 porte déjà les couleurs de la ville ; ici, le sol de la cour et deux lampes.
do
	local forge = nexus.Decor:FindFirstChild("Forge")
	if forge then
		for _, p in forge:GetChildren() do
			if p.Name == "Sol" and p:IsA("BasePart") then
				p.Material = Enum.Material.Asphalt
				p.Color = hex("262F39")
			elseif p.Name == "LumiereAnnexe" or p.Name == "LumiereGuichet" then
				local l = p:FindFirstChildOfClass("PointLight")
				if l then
					l.Range = if p.Name == "LumiereAnnexe" then 9 else 13
					l.Brightness = if p.Name == "LumiereAnnexe" then 0.35 else 1.2
				end
			end
		end
	end
end

-- 11. Matériaux de la maquette. Garder les cartes des façades et les
-- matériaux Roblox des sols, sans substitution globale par MaterialService.
local texturesEtage = {
	Details_Etage2 = "rbxassetid://136150635009225",
	Details_Etage4 = "rbxassetid://71215346827976",
}
local facadesVerifiees = 0
for _, p in nexus:GetDescendants() do
	if p:IsA("BasePart") then
		if p.Name == "Fenetres" and p:IsDescendantOf(decor.Ville) then
			-- bandeau de fenêtres d'une façade simplifiée : bas à rdc + allège + k étages, hauteur 5
			local bas = p.Position.Y - p.Size.Y / 2 - CENTRE_POS.Y - PLAN.gabarit.rdc - PLAN.gabarit.allege
			local k = bas / PLAN.gabarit.etage
			assert(math.abs(k - math.round(k)) < .01 and math.abs(p.Size.Y - PLAN.gabarit.fenetre.Y) < .01, "Fenêtres hors gabarit")
			facadesVerifiees += 1
		end
		if p.CanCollide then p.CanQuery = true end
		if p:IsA("MeshPart") and texturesEtage[p.Name] then
			p.TextureID = texturesEtage[p.Name]
		end
	end
end
assert(facadesVerifiees > 0, "Aucune façade de rue à vérifier")
if ancien then ancien:Destroy() end
nexus.Parent = workspace

-- 12. Matières de la ville (T2c.29m) : textures photo CC0 posées en MaterialVariant, une ville qui a vécu sans être
-- sale. Dernière étape : elle reconnaît les surfaces à leur couleur d'origine et lance des rayons sur le Nexus posé.
-- Pour l'appliquer seule à un Nexus déjà construit : lancer ce bloc avec nexus, decor, CENTRE_POS, TEMOIN, hex et M définis.
-- MATIERES:DEBUT
do
	assert(not nexus:GetAttribute("Matieres"), "Matières déjà posées")
	local MaterialService = game:GetService("MaterialService")
	-- base, studs par carreau, couleur, normale, rugosité. « R » = tournée de 90° pour les angles (cylindres couchés).
	local MATIERES = {
		Route = { M.Asphalt, 24, 109975058139325, 111630393249247, 136835019329302 },
		Dalles = { M.Pavement, 12.8, 97938784554334, 136654877035069, 83941705719276 },
		Crepi = { M.Plaster, 14, 129181722996168, 139974310550282 },
		Carreaux = { M.CeramicTiles, 11, 100047371029610, 139211014060986, 94001229603269 },
		CarreauxR = { M.CeramicTiles, 11, 78933024512124, 111017504339094 },
		Brique = { M.Brick, 12, 130795494827562, 85031749481171 },
		BriqueR = { M.Brick, 12, 91904059671492, 89882385896484 },
		Beton = { M.Concrete, 18, 81384529003505, 79747317232813 },
		BetonR = { M.Concrete, 18, 112671009374688, 71810219301687 },
		Enduit = { M.Plaster, 15, 78911101963062, 137981283473607 },
		EnduitR = { M.Plaster, 15, 72546620892448, 77098299778550 },
	}
	for nom, d in MATIERES do
		local v = MaterialService:FindFirstChild("Ville_" .. nom) or Instance.new("MaterialVariant")
		v.Name = "Ville_" .. nom
		v.BaseMaterial = d[1]
		v.StudsPerTile = d[2]
		v.ColorMap = "rbxassetid://" .. d[3]
		v.NormalMap = "rbxassetid://" .. d[4]
		v.RoughnessMap = if d[5] then "rbxassetid://" .. d[5] else ""
		v.Parent = MaterialService
	end
	local function poser(p: BasePart, nom: string, couleur: Color3)
		p.Material = MATIERES[nom][1]
		p.MaterialVariant = "Ville_" .. nom
		p.Color = couleur
		p.Reflectance = 0
	end
	local function decorSeul(p: BasePart)
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	end
	local BLANC_PUR = Color3.new(1, 1, 1)
	local function plan(p: Vector3): Vector2
		return Vector2.new(p.X - CENTRE_POS.X, p.Z - CENTRE_POS.Z)
	end

	-- Sol : route, dalles sur les bandes droites, crépi (sans sens visible) sur les triangles.
	local virages = {} -- triangles de trottoir autour de la place : ils reçoivent des joints courbes
	for _, p in decor.Rues:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		local origine = p.Color:ToHex()
		if origine == "444a5a" then
			poser(p, "Route", BLANC_PUR)
		elseif p.Material == M.Pavement then
			if p:IsA("WedgePart") or p.Name == "Ilot" then
				if p:IsA("WedgePart") and origine == "8a909c" and plan(p.Position).Magnitude < 46 then
					table.insert(virages, p)
				end
				poser(p, "Crepi", hex("B4B2AE"))
			else
				poser(p, "Dalles", BLANC_PUR)
			end
		elseif p.Name == "Sol" then
			poser(p, "Crepi", hex("8E8E92"))
		elseif origine == "b9bec8" then
			poser(p, "Crepi", hex("D2D3D4"))
		elseif p:FindFirstAncestor("Marquage") and p.Material == M.SmoothPlastic then
			poser(p, "Beton", BLANC_PUR)
		end
	end
	-- les flaques plates cachaient la texture de la route
	for _, p in nexus:GetDescendants() do
		if p.Name == "Flaque" and p:IsA("BasePart") then
			p.Transparency = 1
		end
	end

	-- Joints des virages : rangs concentriques décalés d'une demi-dalle, coupés au bord des triangles.
	local joints = Instance.new("Folder")
	joints.Name = "JointsTrottoir"
	local surVirage = RaycastParams.new()
	surVirage.FilterType = Enum.RaycastFilterType.Include
	surVirage.FilterDescendantsInstances = virages
	local function cercle(rayon: number, a: number): Vector3
		return CENTRE_POS + Vector3.new(math.cos(a) * rayon, 0, math.sin(a) * rayon)
	end
	local function joint(a: Vector3, b: Vector3)
		local N = 16
		local debut
		local function trace(i, j)
			if j - i < 2 then
				return
			end
			local p0, p1 = a:Lerp(b, i / N), a:Lerp(b, j / N)
			local p = Instance.new("Part")
			decorSeul(p)
			p.Name = "Joint"
			p.Material = M.Concrete
			p.Color = hex("4E4D4C")
			p.Size = Vector3.new(0.07, 0.02, (p1 - p0).Magnitude)
			p.CFrame = CFrame.lookAt((p0 + p1) / 2, p1)
			p.Parent = joints
		end
		for i = 0, N do
			local o = a:Lerp(b, math.clamp(i / N, 0.01, 0.99)) + Vector3.new(0, 3, 0)
			local dessus = workspace:Raycast(o, Vector3.new(0, -5, 0), surVirage) ~= nil
			if dessus and not debut then
				debut = i
			elseif not dessus and debut then
				trace(debut, i - 1)
				debut = nil
			end
		end
		if debut then
			trace(debut, N)
		end
	end
	local R0, R1, DIVISIONS = 31.3, 37.95, 104
	local rang, pas = (R1 - R0) / 3, 2 * math.pi / DIVISIONS
	for k = -1, 5 do
		local r0, r1 = R0 + k * rang, R0 + (k + 1) * rang
		for i = 0, DIVISIONS - 1 do
			local a = (i + (k % 2) / 2) * pas
			joint(cercle(r0, a), cercle(r1, a))
			joint(cercle(r1, i * pas), cercle(r1, (i + 1) * pas))
		end
	end
	joints.Parent = decor.Rues

	-- Immeubles : un tiers garde sa couleur, un quart est foncé, le reste en change ; deux voisins ne se répètent pas.
	local immeubles, centres = {}, {}
	for _, m in decor.Ville:GetChildren() do
		if m.Name == "Immeuble" then
			for _, p in m:GetChildren() do
				if p.Name == "Corps" and p:IsA("Part") then -- le mur porteur, pas une pièce du kit du même nom
					centres[m] = p.Position
					table.insert(immeubles, m)
					break
				end
			end
		end
	end
	table.sort(immeubles, function(a, b)
		local p, q = centres[a], centres[b]
		return p.X * 1000 + p.Z < q.X * 1000 + q.Z
	end)
	local MURS = { "Carreaux", "Beton", "Crepi" }
	local FONCES = { "66759A", "8C817A", "7A6C86" }
	local CHANGES = {
		{ "Crepi", "DDB48A" }, { "Carreaux", "EFE3C8" }, { "Brique", "C98A70" }, { "Crepi", "8A5A80" },
		{ "Carreaux", "3F8088" }, { "Crepi", "959C6C" }, { "Crepi", "D9A79C" }, { "Brique", "7F98B5" },
		{ "Crepi", "CDB377" }, { "Carreaux", "B86F69" }, { "Enduit", "D8B48C" }, { "Enduit", "A8BCA8" },
	}
	-- Immeubles des vues validées par le développeur (essai E) : { x, z (repère Nexus), famille, numéro }. Le reste est tiré.
	local IMPOSES = {
		{ -56.9, -45.8, 3, 10 }, { -48.9, -31.9, 1, 1 }, { 3.2, -70.5, 3, 7 }, { 17.7, -76.0, 2, 1 },
		{ 21.4, -47.0, 1, 3 }, { 51.4, -49.4, 1, 1 }, { 37.0, -34.6, 3, 4 }, { 64.9, -16.1, 3, 3 },
		{ 67.8, -58.9, 3, 11 }, { 50.6, 9.6, 2, 2 }, { 72.3, 30.7, 3, 9 }, { -9.7, 59.1, 1, 3 },
		{ 6.3, 67.6, 2, 2 }, { 84.9, 55.7, 1, 1 }, { 34.2, 142.9, 2, 3 }, { 61.0, 149.4, 3, 5 },
		{ -84.2, -10.2, 3, 5 }, { -47.0, -14.6, 1, 2 }, { -98.9, -29.6, 2, 2 }, { -85.2, 50.8, 1, 3 },
		{ -42.0, 28.7, 3, 6 }, { -23.0, 41.4, 2, 3 }, { -60.6, 35.2, 2, 3 }, { 121.6, 67.2, 2, 2 },
		{ -32.4, -124.5, 1, 1 },
	}
	local tirage = Random.new(11)
	local faits, compte = {}, { 0, 0, 0 }
	local imposes = {}
	for _, v in IMPOSES do
		for _, m in immeubles do
			if (plan(centres[m]) - Vector2.new(v[1], v[2])).Magnitude < 1 then
				imposes[m] = { v[3], v[4] }
				table.insert(faits, { centres[m], v[3], v[4] }) -- d'abord eux : leurs voisins les évitent
			end
		end
	end
	assert(TEMOIN or #faits == #IMPOSES, "Immeuble imposé introuvable")
	for _, m in immeubles do
		local c = centres[m]
		local voisins = {}
		for _, f in faits do
			local d = (f[1] - c).Magnitude
			if d < 55 then
				table.insert(voisins, { d, f[2], f[3] })
			end
		end
		table.sort(voisins, function(a, b)
			return a[1] < b[1]
		end)
		local choix, meilleur = imposes[m], nil
		for _ = 1, if choix then 0 else 12 do
			local x = tirage:NextNumber()
			local famille = if x < 0.36 then 1 elseif x < 0.62 then 2 else 3 -- gardé, foncé, changé
			local i = if famille == 3 then tirage:NextInteger(1, #CHANGES) else tirage:NextInteger(1, 3)
			local note = tirage:NextNumber() * 0.1
			for j, v in voisins do
				if j > 5 then
					break
				end
				if v[2] == famille then
					note -= if famille == 3 then 0.35 else 0.7
					if v[3] == i then
						note -= if famille == 3 then 3 else 0.5
					end
				end
			end
			if not meilleur or note > meilleur then
				choix, meilleur = { famille, i }, note
			end
		end
		local famille, i = choix[1], choix[2]
		if not imposes[m] then
			table.insert(faits, { c, famille, i })
		end
		compte[famille] += 1
		local matiere = if famille == 3 then CHANGES[i][1] else MURS[i]
		local function teinte(p: BasePart): Color3
			if famille == 3 then
				return hex(CHANGES[i][2])
			elseif famille == 2 then
				return hex(FONCES[i])
			end
			return p.Color:Lerp(BLANC_PUR, 0.12)
		end
		for _, p in m:GetChildren() do
			if p:IsA("MeshPart") then
				if p.Name == "Corps" then
					if p.Position.Y < CENTRE_POS.Y + 12 then
						poser(p, "Beton", hex(if famille == 2 then "7C7A7C" else "B8B6B2")) -- socle
					else
						poser(p, matiere, teinte(p))
					end
				end
			elseif p:IsA("BasePart") and (p.Name == "Corps" or p.Name == "Angle" or p.Name == "Part") and (p.Material == M.SmoothPlastic or p.Material == M.Glass) then
				poser(p, if p.Name == "Angle" and matiere ~= "Crepi" then matiere .. "R" else matiere, teinte(p))
			end
		end
	end
	for _, m in decor.Ville:GetChildren() do
		if m.Name:sub(1, 9) == "TourHaute" and m:FindFirstChild("Corps") then
			poser(m.Corps, "Beton", hex("20223C"))
		end
	end

	-- Murs nus au bord des rues : quelques tuyaux de descente, climatiseurs et affiches.
	local FACADE = game:GetService("ServerStorage").DecorModels.Nexus.Kit.Facade
	local AFFICHES = { 111210528040886, 123215795661073, 126219217886022 }
	local facades = Instance.new("Folder")
	facades.Name = "FacadesVecues"
	local corps = {}
	for _, m in immeubles do
		for _, p in m:GetChildren() do
			if p:IsA("Part") and (p.Name == "Corps" or p.Name == "Part") and p.Size.Y > 15 then
				table.insert(corps, p)
			end
		end
	end
	local surMur = RaycastParams.new()
	surMur.FilterType = Enum.RaycastFilterType.Include
	surMur.FilterDescendantsInstances = corps
	local tirageFacade = Random.new(7)
	local vus = {}
	local function equiper(nom: string, cf: CFrame, echelle: number)
		local piece = FACADE[nom]:Clone()
		piece:ScaleTo(echelle)
		piece:PivotTo(cf)
		for _, p in piece:GetDescendants() do
			if p:IsA("BasePart") then
				decorSeul(p)
			end
		end
		piece.Parent = facades
	end
	local function mur(origine: Vector3, direction: Vector3)
		local touche = workspace:Raycast(origine, direction * 45, surMur)
		if not touche or math.abs(touche.Normal.Y) > 0.1 then
			return
		end
		local q = touche.Position
		for _, v in vus do
			if (v - q).Magnitude < 8 then
				return
			end
		end
		table.insert(vus, q)
		for _, p in touche.Instance.Parent:GetChildren() do
			if p:IsA("MeshPart") and (plan(p.Position) - plan(q)).Magnitude < 4.5 then
				return -- façade déjà habillée par le kit
			end
		end
		local haut = touche.Instance.Position.Y + touche.Instance.Size.Y / 2 - CENTRE_POS.Y
		local pied = Vector3.new(q.X, CENTRE_POS.Y, q.Z)
		local base = CFrame.lookAt(pied, pied + touche.Normal) * CFrame.new(0, 0, -0.02)
		if tirageFacade:NextNumber() < 0.35 then
			for y = 0, haut - 6, 9 do
				equiper("Tuyau", base * CFrame.new(0, y, 0), 1.5)
			end
		end
		for e = 1, math.floor((haut - 12) / 9.5 + 0.01) do
			if tirageFacade:NextNumber() < 0.35 then
				equiper("Clim", base * CFrame.new(2.6, 12 + (e - 1) * 9.5 + 1.7, 0), 1.9)
			end
		end
		if tirageFacade:NextNumber() < 0.4 then
			for k = 1, tirageFacade:NextInteger(1, 2) do
				local p = Instance.new("Part")
				decorSeul(p)
				p.Name = "Affiche"
				p.Transparency = 1
				p.Size = Vector3.new(2.3, 3.4, 0.05)
				p.CFrame = base * CFrame.new(-1 + k * 2.5, 4.7, -0.03)
				local d = Instance.new("Decal")
				d.Face = Enum.NormalId.Front
				d.Texture = "rbxassetid://" .. AFFICHES[tirageFacade:NextInteger(1, 3)]
				d.Color3 = Color3.new(0.8, 0.8, 0.82)
				d.Parent = p
				p.Parent = facades
			end
		end
	end
	for _, p in decor.Rues.Chaussees:GetChildren() do
		if p.Name == "Trottoir" and p:IsA("Part") then
			local enX = p.Size.X > p.Size.Z
			local L = math.max(p.Size.X, p.Size.Z)
			local direction = if enX then p.CFrame.LookVector else p.CFrame.RightVector
			for t = -L / 2, L / 2, 5 do
				local o = p.CFrame * (if enX then Vector3.new(t, 6, 0) else Vector3.new(0, 6, t))
				mur(o, direction)
				mur(o, -direction)
			end
		end
	end
	for i = 0, 71 do
		local a = i / 72 * 2 * math.pi
		mur(cercle(26, a) + Vector3.new(0, 5, 0), Vector3.new(math.cos(a), 0, math.sin(a)))
	end
	facades.Parent = decor.Ville

	-- Lieux (forge, déchetterie, épicerie) : grain léger sur les murs clairs, sans les coulures des immeubles. Leur couleur
	-- à l'écran ne change pas : COMPENSE est la teinte moyenne du crépi, mesurée en Play, que la couleur rattrape.
	local COMPENSE = Color3.new(0.82, 0.8, 0.763)
	for _, lieu in { "Forge", "Dechetterie", "Boutique" } do
		for _, p in decor[lieu]:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 and p.Material == M.SmoothPlastic then
				local c = p.Color
				local origine = c:ToHex()
				if origine == "909ba9" or origine == "758293" then
					poser(p, "Crepi", Color3.new(c.R / COMPENSE.R, c.G / COMPENSE.G, c.B / COMPENSE.B))
				end
			end
		end
	end

	nexus:SetAttribute("Matieres", ("%d gardés, %d foncés, %d changés, %d joints, %d pièces de façade"):format(compte[1], compte[2], compte[3], #joints:GetChildren(), #facades:GetChildren()))
end
-- MATIERES:FIN

local n = 0
for _, d in nexus:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return "Nexus construit : " .. n .. " pièces"
