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

local CENTRE_POS = Vector3.new(-2000, 100, 0)
local GRAINE = 11

-- 0. PLAN (tour 8, lot P) ------------------------------------------------------------------
-- Le plan du Nexus reconstruit de zéro (docs/NEXUS.md § 4, dessin : tools/map/plan_nexus.py).
-- Coordonnées relatives au centre C, déjà à l'échelle finale (×1,28 compris), X est, Z sud, sol en y = 0.
-- Les autres sections ne font que lire PLAN.
--   rues   : { nom, points = { Vector2 (x, z) }, largeur, genre = "rue" | "venelle" | "escalier" | "place" }
--            (une place : points = son contour, ou 1 point + rayon)
--   ilots  : { centre = Vector2, taille = Vector2 (X, Z locaux), angle, genre, hauteur = { min, max }, facades = { Vector3 } }
--   lieux  : { centre = Vector3, angle, emprise = Vector2 (X, Z locaux) }
--   depart : { spawn, regard, cible = Vector3, orbitRayon, orbitHauteur }
-- Repère d'un îlot ou d'un lieu : CFrame.new(C + centre) * CFrame.Angles(0, angle, 0) (voir PLAN.repere) :
-- son −Z est la façade principale (angle 0 = façade au nord, π/2 = à l'ouest, −π/2 = à l'est, π = au sud).
-- Personne ne construit dans l'emprise d'un lieu ni sur une rue (largeur de chaussée plus trottoirs).
local PLAN = {}
-- PLAN:DEBUT (données générées par tools/map/plan_nexus.py : modifier le script, pas ce bloc)
PLAN.rues = {
	{ nom = "Grand-Rue", genre = "rue", largeur = 12, points = { Vector2.new(-6, -116), Vector2.new(2, -70), Vector2.new(10, -27) } },
	{ nom = "Grand-Rue", genre = "rue", largeur = 12, points = { Vector2.new(19, 54), Vector2.new(12, 80), Vector2.new(-2, 106) } },
	{ nom = "Rue de la Forge", genre = "rue", largeur = 10, points = { Vector2.new(-2, -4), Vector2.new(-36, -12), Vector2.new(-66, -4), Vector2.new(-96, -10), Vector2.new(-110, -10) } },
	{ nom = "Rue du Marché", genre = "rue", largeur = 10, points = { Vector2.new(48, -4), Vector2.new(74, 6), Vector2.new(100, 2), Vector2.new(108, 6) } },
	{ nom = "Rue de la Casse", genre = "rue", largeur = 10, points = { Vector2.new(-16, 112), Vector2.new(-50, 103), Vector2.new(-78, 108), Vector2.new(-78, 112) } },
	{ nom = "Rue des Docks", genre = "rue", largeur = 10, points = { Vector2.new(20, 112), Vector2.new(48, 105), Vector2.new(70, 111), Vector2.new(72, 112) } },
	{ nom = "Venelle des Bains", genre = "venelle", largeur = 5, points = { Vector2.new(-50, -10), Vector2.new(-55, -50), Vector2.new(-47, -90), Vector2.new(-40, -116) } },
	{ nom = "Passage du Marché", genre = "venelle", largeur = 5, points = { Vector2.new(80, 4), Vector2.new(72, -38), Vector2.new(52, -82), Vector2.new(30, -114) } },
	{ nom = "Venelle des Cours", genre = "venelle", largeur = 5, points = { Vector2.new(-92, -9), Vector2.new(-99, 30), Vector2.new(-90, 70), Vector2.new(-70, 104) } },
	{ nom = "Impasse du Linge", genre = "venelle", largeur = 5, points = { Vector2.new(14, 68), Vector2.new(44, 62), Vector2.new(52, 74) } },
	{ nom = "Impasse des Lanternes", genre = "venelle", largeur = 5, points = { Vector2.new(90, 4), Vector2.new(94, 40), Vector2.new(84, 62) } },
	{ nom = "Impasse du Bouilleur", genre = "venelle", largeur = 5, points = { Vector2.new(-28, -10), Vector2.new(-32, 30), Vector2.new(-48, 50) } },
	{ nom = "Rue des Antennes", genre = "rue", largeur = 9, points = { Vector2.new(66, -66), Vector2.new(104, -56), Vector2.new(132, -74), Vector2.new(150, -70) } },
	{ nom = "Impasse des Cuves", genre = "venelle", largeur = 5, points = { Vector2.new(-54, -64), Vector2.new(-96, -72), Vector2.new(-130, -64) } },
	{ nom = "Rue des Fondeurs", genre = "rue", largeur = 9, points = { Vector2.new(-98, 44), Vector2.new(-136, 58), Vector2.new(-170, 52) } },
	{ nom = "Rue de la Digue", genre = "rue", largeur = 9, points = { Vector2.new(52, 104), Vector2.new(100, 90), Vector2.new(150, 98) } },
	{ nom = "Impasse du Phare", genre = "venelle", largeur = 5, points = { Vector2.new(-30, -118), Vector2.new(-70, -126), Vector2.new(-96, -116) } },
	{ nom = "Place de la Fontaine", genre = "place", largeur = 0, points = { Vector2.new(-4, -26), Vector2.new(40, -32), Vector2.new(52, -8), Vector2.new(44, 20), Vector2.new(32, 30), Vector2.new(30, 56), Vector2.new(8, 56), Vector2.new(6, 22), Vector2.new(-8, 4) } },
	{ nom = "Parvis des Portes", genre = "place", largeur = 0, points = { Vector2.new(-52, -132), Vector2.new(44, -132), Vector2.new(34, -110), Vector2.new(-4, -104), Vector2.new(-46, -112) } },
	{ nom = "Cour de la Forge", genre = "place", largeur = 0, points = { Vector2.new(-129, -40), Vector2.new(-108, -36), Vector2.new(-104, 16), Vector2.new(-129, 20) } },
	{ nom = "Seuil du Konbini", genre = "place", largeur = 0, points = { Vector2.new(104, -18), Vector2.new(120.6, -21), Vector2.new(120.6, 33), Vector2.new(106, 30) } },
	{ nom = "Place Basse", genre = "place", largeur = 0, points = { Vector2.new(-20, 100), Vector2.new(18, 96), Vector2.new(26, 118), Vector2.new(4, 127), Vector2.new(-22, 120) } },
	{ nom = "Seuil de la Casse", genre = "place", largeur = 0, points = { Vector2.new(-92, 110), Vector2.new(-64, 110), Vector2.new(-64, 119.6), Vector2.new(-92, 119.6) } },
	{ nom = "Seuil de la Cour", genre = "place", largeur = 0, points = { Vector2.new(56, 108), Vector2.new(88, 108), Vector2.new(88, 119.6), Vector2.new(56, 119.6) } },
}
PLAN.lieux = {
	Fontaine = { centre = Vector3.new(22, 0, -4), angle = math.pi, emprise = Vector2.new(22, 22) },
	Portes = { centre = Vector3.new(-6, 0, -157), angle = math.pi, emprise = Vector2.new(150, 50) },
	Forge = { centre = Vector3.new(-158, 0, -10), angle = -math.pi / 2, emprise = Vector2.new(60, 58) },
	Boutique = { centre = Vector3.new(139, 0, 6), angle = math.pi / 2, emprise = Vector2.new(52, 36) },
	Casse = { centre = Vector3.new(-78, 0, 149), angle = 0, emprise = Vector2.new(68, 58) },
	Entrainement = { centre = Vector3.new(72, 0, 152), angle = 0, emprise = Vector2.new(64, 64) },
}
-- genre "Coeur" = cœur d'îlot sans façade (blocs bas vus d'en haut) ; "Lointain" = hors de la ville jouable
PLAN.ilots = {
	{ centre = Vector2.new(-22.67, -95.06), taille = Vector2.new(15.54, 22.23), angle = -1.3986, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.99, 0, -0.17) } },
	{ centre = Vector2.new(-21.7, -82), taille = Vector2.new(10.54, 24.8), angle = -1.3986, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.99, 0, -0.17) } },
	{ centre = Vector2.new(-17.97, -68.67), taille = Vector2.new(17, 20.41), angle = -1.3986, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.99, 0, -0.17) } },
	{ centre = Vector2.new(18.31, -96.46), taille = Vector2.new(18.82, 20.2), angle = 1.7430, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.99, 0, 0.17), Vector3.new(-0.17, 0, -0.99) } },
	{ centre = Vector2.new(20.18, -78.61), taille = Vector2.new(17.01, 19.37), angle = 1.7430, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.99, 0, 0.17) } },
	{ centre = Vector2.new(25.61, -64.33), taille = Vector2.new(12.99, 23.58), angle = 1.7430, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.99, 0, 0.17) } },
	{ centre = Vector2.new(-15.29, -49.1), taille = Vector2.new(18.77, 19.04), angle = -1.3869, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.98, 0, -0.18) } },
	{ centre = Vector2.new(-15.1, -33.54), taille = Vector2.new(11.9, 25.96), angle = -1.3869, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.98, 0, -0.18) } },
	{ centre = Vector2.new(28.6, -49.36), taille = Vector2.new(14.31, 22.14), angle = 1.7547, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-0.98, 0, 0.18) } },
	{ centre = Vector2.new(28.97, -37.91), taille = Vector2.new(8.34, 23.49), angle = 1.7547, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-0.98, 0, 0.18) } },
	{ centre = Vector2.new(-0.92, 61.52), taille = Vector2.new(12.87, 16.75), angle = -1.8338, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.97, 0, 0.26) } },
	{ centre = Vector2.new(33.27, 81.74), taille = Vector2.new(18.15, 20.98), angle = 1.3078, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.97, 0, -0.26) } },
	{ centre = Vector2.new(-12.24, 74.59), taille = Vector2.new(13.46, 25.21), angle = -2.0647, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.88, 0, 0.47) } },
	{ centre = Vector2.new(-14.88, 87.19), taille = Vector2.new(11.23, 19.51), angle = -2.0647, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.88, 0, 0.47) } },
	{ centre = Vector2.new(-13.36, -20.75), taille = Vector2.new(13.79, 10), angle = 2.9105, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-0.23, 0, 0.97), Vector3.new(0.97, 0, 0.23) } },
	{ centre = Vector2.new(-37.42, -27.64), taille = Vector2.new(16.2, 14), angle = 2.9105, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.23, 0, 0.97) } },
	{ centre = Vector2.new(-17.54, 11.79), taille = Vector2.new(11.03, 22.05), angle = -0.2311, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.23, 0, -0.97) } },
	{ centre = Vector2.new(-63.07, -21.92), taille = Vector2.new(11.21, 17.33), angle = -2.8810, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.26, 0, 0.97), Vector3.new(0.97, 0, -0.26) } },
	{ centre = Vector2.new(-42.42, 3.06), taille = Vector2.new(16.17, 10), angle = 0.2606, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.26, 0, -0.97), Vector3.new(0.97, 0, -0.26) } },
	{ centre = Vector2.new(-54.26, 13.27), taille = Vector2.new(10.96, 23.62), angle = 0.2606, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.26, 0, -0.97) } },
	{ centre = Vector2.new(-66.33, 13.14), taille = Vector2.new(11.32, 17.15), angle = 0.2606, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.26, 0, -0.97) } },
	{ centre = Vector2.new(-76.7, -20.93), taille = Vector2.new(11.63, 10), angle = 2.9442, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.2, 0, 0.98) } },
	{ centre = Vector2.new(-88.23, -27.75), taille = Vector2.new(13.65, 22.05), angle = 2.9442, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.2, 0, 0.98) } },
	{ centre = Vector2.new(-84.03, 14.14), taille = Vector2.new(16.25, 23.65), angle = -0.1974, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.2, 0, -0.98), Vector3.new(-0.98, 0, -0.2) } },
	{ centre = Vector2.new(52.13, 17.85), taille = Vector2.new(11.39, 20.43), angle = -0.3672, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.36, 0, -0.93), Vector3.new(-0.93, 0, -0.36) } },
	{ centre = Vector2.new(64.14, 23.53), taille = Vector2.new(14.1, 22.4), angle = -0.3672, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.36, 0, -0.93) } },
	{ centre = Vector2.new(60.28, -19.01), taille = Vector2.new(12.15, 21.03), angle = 2.7744, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-0.36, 0, 0.93) } },
	{ centre = Vector2.new(82.27, 27.48), taille = Vector2.new(9.82, 24.38), angle = 0.1526, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-0.15, 0, -0.99), Vector3.new(0.99, 0, -0.15) } },
	{ centre = Vector2.new(86.63, -16.32), taille = Vector2.new(11.75, 19.68), angle = -2.9889, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.15, 0, 0.99), Vector3.new(-0.99, 0, 0.15) } },
	{ centre = Vector2.new(-26.81, 94.97), taille = Vector2.new(13.62, 10), angle = 2.8828, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.26, 0, 0.97) } },
	{ centre = Vector2.new(-40.32, 82.87), taille = Vector2.new(17.68, 24.87), angle = 2.8828, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(-0.26, 0, 0.97) } },
	{ centre = Vector2.new(-32.69, 127.18), taille = Vector2.new(12.51, 20.5), angle = -0.2588, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.26, 0, -0.97) } },
	{ centre = Vector2.new(-60.88, 83.98), taille = Vector2.new(14.73, 25.47), angle = -2.9649, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.18, 0, 0.98) } },
	{ centre = Vector2.new(-91.54, 95.28), taille = Vector2.new(17.6, 14), angle = -2.9649, genre = "Industrie", hauteur = { 14, 26 }, facades = {  } },
	{ centre = Vector2.new(29.28, 132.22), taille = Vector2.new(12.2, 23.13), angle = 0.2450, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.24, 0, -0.97), Vector3.new(0.97, 0, -0.24) } },
	{ centre = Vector2.new(25.38, 97.36), taille = Vector2.new(9.54, 10), angle = -2.8966, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.24, 0, 0.97), Vector3.new(-0.97, 0, 0.24) } },
	{ centre = Vector2.new(52.94, 88.82), taille = Vector2.new(15.08, 10), angle = -2.8966, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.24, 0, 0.97) } },
	{ centre = Vector2.new(-41.17, -46.56), taille = Vector2.new(18.36, 16.6), angle = 1.6952, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.99, 0, 0.12) } },
	{ centre = Vector2.new(-66.62, -39.73), taille = Vector2.new(15.12, 14), angle = -1.4464, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.99, 0, -0.12) } },
	{ centre = Vector2.new(-68.38, -52.63), taille = Vector2.new(10.93, 19.11), angle = -1.4464, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.99, 0, -0.12) } },
	{ centre = Vector2.new(-40.8, -65.92), taille = Vector2.new(16.8, 10), angle = 1.3734, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.98, 0, -0.2) } },
	{ centre = Vector2.new(-40.1, -81.67), taille = Vector2.new(10.35, 10), angle = 1.3734, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.98, 0, -0.2) } },
	{ centre = Vector2.new(-65.37, -76.95), taille = Vector2.new(12.78, 20.9), angle = -1.7682, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.98, 0, 0.2), Vector3.new(-0.2, 0, 0.98) } },
	{ centre = Vector2.new(-61.05, -91.65), taille = Vector2.new(17.76, 21.4), angle = -1.7682, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.98, 0, 0.2) } },
	{ centre = Vector2.new(-58.83, -108.29), taille = Vector2.new(13.18, 25.55), angle = -1.8338, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.97, 0, 0.26) } },
	{ centre = Vector2.new(87.76, -34.36), taille = Vector2.new(12.46, 19.6), angle = 1.7590, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-0.98, 0, 0.19) } },
	{ centre = Vector2.new(83.84, -43.99), taille = Vector2.new(7.94, 18.7), angle = 1.7590, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.98, 0, 0.19) } },
	{ centre = Vector2.new(55.98, -35.49), taille = Vector2.new(10.58, 22.41), angle = -1.3826, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.98, 0, -0.19) } },
	{ centre = Vector2.new(67.36, -82.05), taille = Vector2.new(12.05, 18.01), angle = 1.9974, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.91, 0, 0.41) } },
	{ centre = Vector2.new(59.68, -93.43), taille = Vector2.new(15.03, 16.64), angle = 1.9974, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.91, 0, 0.41) } },
	{ centre = Vector2.new(55.5, -49.17), taille = Vector2.new(13.99, 14), angle = -1.1442, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.91, 0, -0.41) } },
	{ centre = Vector2.new(47.74, -60.44), taille = Vector2.new(12.95, 14), angle = -1.1442, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.91, 0, -0.41) } },
	{ centre = Vector2.new(45.44, -71.29), taille = Vector2.new(8.71, 14), angle = -1.1442, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.91, 0, -0.41) } },
	{ centre = Vector2.new(41.82, -80.23), taille = Vector2.new(10.57, 10), angle = -1.1442, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.91, 0, -0.41) } },
	{ centre = Vector2.new(53.03, -107.29), taille = Vector2.new(12.51, 21.94), angle = 2.1731, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.82, 0, 0.57) } },
	{ centre = Vector2.new(-106.91, 26.54), taille = Vector2.new(15.22, 10), angle = -1.7484, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.98, 0, 0.18), Vector3.new(0.18, 0, -0.98) } },
	{ centre = Vector2.new(-104.71, 62.92), taille = Vector2.new(13.72, 14), angle = -1.3495, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.98, 0, -0.22), Vector3.new(-0.22, 0, -0.98) } },
	{ centre = Vector2.new(-101.45, 77.92), taille = Vector2.new(16.99, 19.02), angle = -1.3495, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.98, 0, -0.22) } },
	{ centre = Vector2.new(-80.84, 47.94), taille = Vector2.new(10.99, 17.57), angle = 1.7921, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.98, 0, 0.22) } },
	{ centre = Vector2.new(-77.43, 59.8), taille = Vector2.new(13.64, 19.01), angle = 1.7921, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.98, 0, 0.22) } },
	{ centre = Vector2.new(-77.87, 74.05), taille = Vector2.new(11.28, 10), angle = 2.1025, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(-0.86, 0, 0.51) } },
	{ centre = Vector2.new(38.71, 53.68), taille = Vector2.new(14.08, 10), angle = -2.9442, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.2, 0, 0.98), Vector3.new(-0.98, 0, 0.2) } },
	{ centre = Vector2.new(53.51, 44.64), taille = Vector2.new(18.49, 18.71), angle = -2.9442, genre = "Commerce", hauteur = { 16, 30 }, facades = {  } },
	{ centre = Vector2.new(56.13, 65.06), taille = Vector2.new(18.55, 10), angle = 2.1588, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.83, 0, 0.55) } },
	{ centre = Vector2.new(104.29, 38.46), taille = Vector2.new(11.65, 14), angle = 1.6815, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-0.99, 0, 0.11) } },
	{ centre = Vector2.new(75.33, 44.04), taille = Vector2.new(10.8, 20.65), angle = -1.9974, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.91, 0, 0.41) } },
	{ centre = Vector2.new(73.78, 55.48), taille = Vector2.new(11.33, 14), angle = -1.9974, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.91, 0, 0.41) } },
	{ centre = Vector2.new(70.51, 65.58), taille = Vector2.new(9.77, 10), angle = -1.9974, genre = "Habitat", hauteur = { 22, 44 }, facades = {  } },
	{ centre = Vector2.new(101.07, 54), taille = Vector2.new(11.64, 17.66), angle = 1.1442, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-0.91, 0, -0.41) } },
	{ centre = Vector2.new(99.95, 67.04), taille = Vector2.new(13.03, 21.62), angle = 1.1442, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.91, 0, -0.41) } },
	{ centre = Vector2.new(-40.68, 16.27), taille = Vector2.new(10.81, 10), angle = -1.6705, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(1, 0, 0.1) } },
	{ centre = Vector2.new(-20.54, 31.15), taille = Vector2.new(16.4, 16.23), angle = 1.4711, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-1, 0, -0.1) } },
	{ centre = Vector2.new(-43.76, 29.97), taille = Vector2.new(14.64, 10), angle = -2.2455, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.78, 0, 0.62) } },
	{ centre = Vector2.new(-56.55, 35.67), taille = Vector2.new(10.24, 22.86), angle = -2.2455, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.78, 0, 0.62) } },
	{ centre = Vector2.new(-62.84, 43.01), taille = Vector2.new(9.08, 25.12), angle = -2.2455, genre = "Habitat", hauteur = { 22, 44 }, facades = {  } },
	{ centre = Vector2.new(-30.05, 48.68), taille = Vector2.new(14.74, 17.99), angle = 0.8961, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.78, 0, -0.62) } },
	{ centre = Vector2.new(-37.67, 59.81), taille = Vector2.new(12.17, 19.98), angle = 0.8961, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.78, 0, -0.62) } },
	{ centre = Vector2.new(105.69, -41.08), taille = Vector2.new(13.45, 10), angle = -0.2573, genre = "Habitat", hauteur = { 22, 44 }, facades = {  } },
	{ centre = Vector2.new(84.75, -79.7), taille = Vector2.new(13.29, 18.05), angle = 2.8843, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.25, 0, 0.97) } },
	{ centre = Vector2.new(97.84, -76.15), taille = Vector2.new(12.84, 16.23), angle = 2.8843, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.25, 0, 0.97) } },
	{ centre = Vector2.new(122.21, -45.1), taille = Vector2.new(14.85, 21.63), angle = 0.5713, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.54, 0, -0.84) } },
	{ centre = Vector2.new(132.99, -52.38), taille = Vector2.new(10.15, 19.44), angle = 0.5713, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.54, 0, -0.84) } },
	{ centre = Vector2.new(113.65, -76.94), taille = Vector2.new(10.88, 10), angle = -2.5703, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.54, 0, 0.84) } },
	{ centre = Vector2.new(122, -88.93), taille = Vector2.new(15.13, 19.53), angle = -2.5703, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.54, 0, 0.84) } },
	{ centre = Vector2.new(146.75, -58.02), taille = Vector2.new(15.73, 10), angle = -0.2187, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.22, 0, -0.98) } },
	{ centre = Vector2.new(142.08, -91.94), taille = Vector2.new(11.9, 22.99), angle = 2.9229, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.22, 0, 0.98) } },
	{ centre = Vector2.new(156.32, -88.7), taille = Vector2.new(17.3, 24.46), angle = 2.9229, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.22, 0, 0.98) } },
	{ centre = Vector2.new(-83.76, -84.61), taille = Vector2.new(18.18, 17.76), angle = 2.9534, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.19, 0, 0.98) } },
	{ centre = Vector2.new(-97.76, -87.48), taille = Vector2.new(10.39, 22.95), angle = 2.9534, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(-0.19, 0, 0.98) } },
	{ centre = Vector2.new(-87.89, -53.61), taille = Vector2.new(14.7, 24.69), angle = -0.1882, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.19, 0, -0.98) } },
	{ centre = Vector2.new(-114.33, -82.39), taille = Vector2.new(14.92, 21.82), angle = -2.9105, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.23, 0, 0.97) } },
	{ centre = Vector2.new(-126.86, -79.91), taille = Vector2.new(10.62, 22.74), angle = -2.9105, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.23, 0, 0.97) } },
	{ centre = Vector2.new(-141.7, -79.6), taille = Vector2.new(18.42, 24.12), angle = -2.9105, genre = "Industrie", hauteur = { 14, 26 }, facades = {  } },
	{ centre = Vector2.new(-105.17, -61.21), taille = Vector2.new(18.79, 10), angle = 0.2311, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(-0.23, 0, -0.97) } },
	{ centre = Vector2.new(-121.42, -52.54), taille = Vector2.new(16.83, 19.44), angle = 0.2311, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(-0.23, 0, -0.97) } },
	{ centre = Vector2.new(-138.56, -51.3), taille = Vector2.new(17.12, 14), angle = 0.2311, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.23, 0, 0.97) } },
	{ centre = Vector2.new(-119.71, 31.99), taille = Vector2.new(12.43, 22.74), angle = -2.7886, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.35, 0, 0.94), Vector3.new(-0.35, 0, -0.94) } },
	{ centre = Vector2.new(-130.79, 37.64), taille = Vector2.new(12.27, 19.81), angle = -2.7886, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.35, 0, 0.94) } },
	{ centre = Vector2.new(-121.04, 65.7), taille = Vector2.new(18.25, 10), angle = 0.3530, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(-0.35, 0, -0.94) } },
	{ centre = Vector2.new(-133.69, 75.96), taille = Vector2.new(12.58, 20.5), angle = 0.3530, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(-0.35, 0, -0.94) } },
	{ centre = Vector2.new(-147.9, 41.28), taille = Vector2.new(17.26, 14), angle = 2.9669, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(-0.17, 0, 0.98) } },
	{ centre = Vector2.new(-162.96, 37.81), taille = Vector2.new(12.61, 14), angle = 2.9669, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(-0.17, 0, 0.98) } },
	{ centre = Vector2.new(-174.81, 35.72), taille = Vector2.new(11.44, 14), angle = 2.9669, genre = "Industrie", hauteur = { 14, 26 }, facades = {  } },
	{ centre = Vector2.new(-154, 74.27), taille = Vector2.new(17.79, 21.91), angle = -0.1747, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.17, 0, -0.98) } },
	{ centre = Vector2.new(-172.31, 72.19), taille = Vector2.new(18.99, 22.56), angle = -0.1747, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0.17, 0, -0.98) } },
	{ centre = Vector2.new(93.72, 106.83), taille = Vector2.new(10.52, 14), angle = 0.2838, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.28, 0, -0.96), Vector3.new(-0.96, 0, 0.28) } },
	{ centre = Vector2.new(68.55, 81.91), taille = Vector2.new(16.14, 16.74), angle = -2.8578, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.28, 0, 0.96) } },
	{ centre = Vector2.new(82.72, 78.37), taille = Vector2.new(12.07, 14), angle = -2.8578, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.28, 0, 0.96) } },
	{ centre = Vector2.new(95.53, 78.39), taille = Vector2.new(7.51, 10), angle = -2.8578, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.28, 0, 0.96) } },
	{ centre = Vector2.new(105.9, 103.5), taille = Vector2.new(11.92, 10), angle = -0.1587, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.16, 0, -0.99) } },
	{ centre = Vector2.new(118.27, 109.34), taille = Vector2.new(14.35, 17.62), angle = -0.1587, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.16, 0, -0.99) } },
	{ centre = Vector2.new(133.92, 113.89), taille = Vector2.new(18.01, 21.66), angle = -0.1587, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.16, 0, -0.99) } },
	{ centre = Vector2.new(148.75, 115.94), taille = Vector2.new(11.92, 17.83), angle = -0.1587, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.16, 0, -0.99) } },
	{ centre = Vector2.new(117.97, 78.29), taille = Vector2.new(15.79, 14), angle = 2.9829, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.16, 0, 0.99) } },
	{ centre = Vector2.new(135.6, 76.75), taille = Vector2.new(18.54, 17.81), angle = 2.9829, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.16, 0, 0.99) } },
	{ centre = Vector2.new(153.03, 78.75), taille = Vector2.new(16.52, 24.17), angle = 2.9829, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.16, 0, 0.99) } },
	{ centre = Vector2.new(-93.94, -134.08), taille = Vector2.new(18.88, 22.27), angle = -2.7744, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0.36, 0, 0.93), Vector3.new(0.93, 0, -0.36) } },
	{ centre = Vector2.new(-110.55, -125.29), taille = Vector2.new(17.43, 17.78), angle = -2.7744, genre = "Industrie", hauteur = { 14, 26 }, facades = {  } },
	{ centre = Vector2.new(-81.81, -110.74), taille = Vector2.new(16.99, 10), angle = 0.3672, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.36, 0, -0.93) } },
	{ centre = Vector2.new(-99.06, -105.82), taille = Vector2.new(18.75, 10), angle = 0.3672, genre = "Industrie", hauteur = { 14, 26 }, facades = {  } },
	{ centre = Vector2.new(40.09, 30.68), taille = Vector2.new(11.69, 10), angle = 0.6947, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-0.64, 0, -0.77) } },
	{ centre = Vector2.new(-1.93, 45.48), taille = Vector2.new(14.17, 14), angle = -1.5120, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(1, 0, -0.06) } },
	{ centre = Vector2.new(-2.66, 33.15), taille = Vector2.new(10.53, 14), angle = -1.5120, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(1, 0, -0.06) } },
	{ centre = Vector2.new(-4.42, 20.49), taille = Vector2.new(11.18, 10), angle = -0.9098, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.79, 0, -0.61) } },
	{ centre = Vector2.new(44.56, -119.45), taille = Vector2.new(18.39, 10), angle = 1.1442, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.91, 0, -0.41), Vector3.new(0.41, 0, -0.91) } },
	{ centre = Vector2.new(-104.61, -45.64), taille = Vector2.new(9.8, 14), angle = 2.9534, genre = "Industrie", hauteur = { 14, 26 }, facades = {  } },
	{ centre = Vector2.new(-101.03, -30.12), taille = Vector2.new(8.79, 10), angle = 1.6476, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(-1, 0, 0.08) } },
	{ centre = Vector2.new(106.73, -24.28), taille = Vector2.new(15.6, 10), angle = -2.9628, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.18, 0, 0.98) } },
	{ centre = Vector2.new(118.28, -28), taille = Vector2.new(7.47, 10), angle = -2.9628, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.18, 0, 0.98) } },
	{ centre = Vector2.new(129.96, -28.48), taille = Vector2.new(15.69, 10), angle = -2.9628, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0.18, 0, 0.98) } },
	{ centre = Vector2.new(134.17, 44.06), taille = Vector2.new(18.13, 22.55), angle = math.pi / 2, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(98.48, -13.46), taille = Vector2.new(7.48, 10), angle = -1.5292, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(1, 0, -0.04) } },
	{ centre = Vector2.new(14.67, 128.79), taille = Vector2.new(13.15, 10), angle = 0.3883, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-0.38, 0, -0.93) } },
	{ centre = Vector2.new(7.2, 141.24), taille = Vector2.new(10.11, 24.19), angle = 0.3883, genre = "Habitat", hauteur = { 22, 44 }, facades = {  } },
	{ centre = Vector2.new(-10.55, 137.61), taille = Vector2.new(14.57, 21.85), angle = -0.2630, genre = "Habitat", hauteur = { 22, 44 }, facades = {  } },
	{ centre = Vector2.new(-107.7, 111.1), taille = Vector2.new(13.01, 25.19), angle = -math.pi / 2, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(67.69, -123.6), taille = Vector2.new(13.03, 14), angle = 0, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-93.24, -157.14), taille = Vector2.new(16.68, 20.08), angle = -math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-90.88, -173.95), taille = Vector2.new(15.94, 16.95), angle = -math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-93.98, -188.03), taille = Vector2.new(11.22, 21.55), angle = -math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = {  } },
	{ centre = Vector2.new(-76.58, -189.2), taille = Vector2.new(11.24, 10), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-62.74, -190), taille = Vector2.new(15.44, 10), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-49.3, -190), taille = Vector2.new(11.44, 10), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-34.71, -190.4), taille = Vector2.new(17.74, 14), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-17.3, -190.4), taille = Vector2.new(17.08, 14), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-2.09, -189.2), taille = Vector2.new(12.35, 10), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(12.95, -190.8), taille = Vector2.new(17.73, 10), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(28.99, -190.4), taille = Vector2.new(13.35, 14), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(42.7, -190), taille = Vector2.new(14.06, 10), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(57.12, -190.4), taille = Vector2.new(14.79, 14), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(73.78, -190), taille = Vector2.new(17.51, 10), angle = math.pi, genre = "Habitat", hauteur = { 22, 44 }, facades = {  } },
	{ centre = Vector2.new(85.62, -174.89), taille = Vector2.new(16.63, 25.65), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(81.37, -159.29), taille = Vector2.new(14.57, 21.93), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(82.07, -145.62), taille = Vector2.new(11.77, 20.13), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(83.53, -135.4), taille = Vector2.new(8.67, 21.46), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(-145.76, 26.4), taille = Vector2.new(11.92, 10), angle = 0, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-186.58, 28.8), taille = Vector2.new(12.72, 10), angle = 0, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-194.2, 17.27), taille = Vector2.new(11.87, 10), angle = -math.pi / 2, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-194.2, 4.76), taille = Vector2.new(12.14, 10), angle = -math.pi / 2, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-195.8, -8.58), taille = Vector2.new(14.54, 10), angle = -math.pi / 2, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-195, -22.3), taille = Vector2.new(12.91, 10), angle = -math.pi / 2, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-195.8, -37.93), taille = Vector2.new(18.34, 10), angle = -math.pi / 2, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-184.57, -50.29), taille = Vector2.new(11.26, 16.17), angle = math.pi, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-173.68, -53.89), taille = Vector2.new(10.52, 23.38), angle = math.pi, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(-161.83, -51.02), taille = Vector2.new(13.18, 17.63), angle = math.pi, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(148.21, -33.95), taille = Vector2.new(16.83, 20.31), angle = math.pi, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0, 0, 1) } },
	{ centre = Vector2.new(163.53, -30.61), taille = Vector2.new(13.81, 16.82), angle = math.pi, genre = "Commerce", hauteur = { 16, 30 }, facades = {  } },
	{ centre = Vector2.new(168.47, -13.31), taille = Vector2.new(15.78, 16.95), angle = math.pi / 2, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(167.17, 1.19), taille = Vector2.new(13.22, 17.53), angle = math.pi / 2, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(169.78, 14.4), taille = Vector2.new(13.2, 22.76), angle = math.pi / 2, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(169.71, 27.14), taille = Vector2.new(12.28, 19.43), angle = math.pi / 2, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(168.22, 42.65), taille = Vector2.new(18.73, 18.03), angle = math.pi / 2, genre = "Commerce", hauteur = { 16, 30 }, facades = {  } },
	{ centre = Vector2.new(152.43, 43.83), taille = Vector2.new(11.54, 17.66), angle = 0, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(118.16, 42.18), taille = Vector2.new(8.01, 17.55), angle = 0, genre = "Commerce", hauteur = { 16, 30 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-33.2, 146.65), taille = Vector2.new(15.7, 14), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(-28.12, 162.7), taille = Vector2.new(16.4, 25.77), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(-32.87, 176.78), taille = Vector2.new(11.75, 19.47), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(-30.22, 189.61), taille = Vector2.new(13.92, 24.76), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = {  } },
	{ centre = Vector2.new(-49, 187.2), taille = Vector2.new(12.4, 14), angle = 0, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-63.28, 188.8), taille = Vector2.new(16.15, 14), angle = 0, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-77.1, 186.4), taille = Vector2.new(11.5, 14), angle = 0, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-89.04, 188), taille = Vector2.new(11.38, 14), angle = 0, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-102.85, 186.4), taille = Vector2.new(15.24, 14), angle = 0, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(-119.87, 188), taille = Vector2.new(18.81, 14), angle = 0, genre = "Industrie", hauteur = { 14, 26 }, facades = {  } },
	{ centre = Vector2.new(-125.9, 174.03), taille = Vector2.new(10.35, 23.41), angle = -math.pi / 2, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-124.13, 161.19), taille = Vector2.new(15.33, 19.86), angle = -math.pi / 2, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-124.4, 144.48), taille = Vector2.new(18.09, 18.8), angle = -math.pi / 2, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-122.55, 126.6), taille = Vector2.new(17.67, 16.7), angle = -math.pi / 2, genre = "Industrie", hauteur = { 14, 26 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(112.4, 127.1), taille = Vector2.new(16.59, 14), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(114.9, 141.57), taille = Vector2.new(12.35, 19), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(118.46, 154.72), taille = Vector2.new(13.95, 22.92), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(114.56, 168.62), taille = Vector2.new(13.86, 18.31), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(118.44, 182.92), taille = Vector2.new(14.73, 24.48), angle = math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(-1, 0, 0) } },
	{ centre = Vector2.new(98.74, 190.4), taille = Vector2.new(12.91, 10), angle = 0, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(84.25, 192), taille = Vector2.new(16.07, 10), angle = 0, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(67.53, 190.4), taille = Vector2.new(16.36, 10), angle = 0, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(52.88, 190.4), taille = Vector2.new(11.93, 10), angle = 0, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(38.23, 191.2), taille = Vector2.new(17.37, 10), angle = 0, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(0, 0, -1) } },
	{ centre = Vector2.new(25.68, 177.03), taille = Vector2.new(16.34, 24.24), angle = -math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(26.45, 160.44), taille = Vector2.new(15.84, 24.29), angle = -math.pi / 2, genre = "Habitat", hauteur = { 22, 44 }, facades = { Vector3.new(1, 0, 0) } },
	{ centre = Vector2.new(-181, -177), taille = Vector2.new(42, 42), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-181, -135), taille = Vector2.new(42, 42), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-181, -93), taille = Vector2.new(42, 42), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-181, -69), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-193, -63), taille = Vector2.new(18, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-196, -57), taille = Vector2.new(12, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-199, 45), taille = Vector2.new(6, 42), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-193, 87), taille = Vector2.new(18, 42), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-181, 129), taille = Vector2.new(42, 42), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-181, 171), taille = Vector2.new(42, 42), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-181, 195), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-190, 51), taille = Vector2.new(12, 30), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-181, 51), taille = Vector2.new(6, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-178, 96), taille = Vector2.new(12, 24), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-151, 99), taille = Vector2.new(42, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-151, -63), taille = Vector2.new(30, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-160, 27), taille = Vector2.new(12, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-139, -177), taille = Vector2.new(42, 42), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-139, -144), taille = Vector2.new(42, 24), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-142, -114), taille = Vector2.new(36, 36), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-154, -93), taille = Vector2.new(12, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-157, -78), taille = Vector2.new(6, 24), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-142, 111), taille = Vector2.new(36, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-148, 135), taille = Vector2.new(24, 42), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-148, 162), taille = Vector2.new(24, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-151, 183), taille = Vector2.new(18, 30), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-151, -51), taille = Vector2.new(6, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-136, 189), taille = Vector2.new(12, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-118, 96), taille = Vector2.new(24, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-121, -108), taille = Vector2.new(6, 24), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-118, 81), taille = Vector2.new(12, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-112, -177), taille = Vector2.new(12, 42), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-112, -147), taille = Vector2.new(12, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-112, -111), taille = Vector2.new(12, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-115, -102), taille = Vector2.new(6, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-103, -174), taille = Vector2.new(6, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-85, 33), taille = Vector2.new(18, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-82, -99), taille = Vector2.new(12, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-58, 60), taille = Vector2.new(12, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-49, 66), taille = Vector2.new(6, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-31, -60), taille = Vector2.new(6, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-16, 57), taille = Vector2.new(12, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-7, 177), taille = Vector2.new(30, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-13, 48), taille = Vector2.new(6, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-4, 189), taille = Vector2.new(24, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(-4, 162), taille = Vector2.new(12, 24), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(8, 162), taille = Vector2.new(12, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(17, 192), taille = Vector2.new(18, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(35, -90), taille = Vector2.new(6, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(35, 42), taille = Vector2.new(6, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(89, -105), taille = Vector2.new(42, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(95, -117), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(92, -93), taille = Vector2.new(36, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(101, -123), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(107, -192), taille = Vector2.new(42, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(113, -147), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(119, -159), taille = Vector2.new(42, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(119, -135), taille = Vector2.new(42, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(104, -87), taille = Vector2.new(12, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(101, 24), taille = Vector2.new(6, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(125, -177), taille = Vector2.new(42, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(131, -111), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(122, -105), taille = Vector2.new(24, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(131, 57), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(131, 195), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(137, -117), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(137, 63), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(143, -123), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(143, 129), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(149, -192), taille = Vector2.new(42, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(149, 138), taille = Vector2.new(42, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(149, 168), taille = Vector2.new(42, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(155, -147), taille = Vector2.new(42, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(155, 153), taille = Vector2.new(42, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(155, 183), taille = Vector2.new(42, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(161, -159), taille = Vector2.new(42, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(161, -135), taille = Vector2.new(42, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(164, -177), taille = Vector2.new(36, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(167, -108), taille = Vector2.new(30, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(167, 57), taille = Vector2.new(30, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(167, 195), taille = Vector2.new(30, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(170, -117), taille = Vector2.new(24, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(170, -57), taille = Vector2.new(24, 30), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(170, 63), taille = Vector2.new(24, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(170, 111), taille = Vector2.new(24, 30), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(173, -123), taille = Vector2.new(18, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(173, -78), taille = Vector2.new(18, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(173, 81), taille = Vector2.new(18, 30), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(173, 129), taille = Vector2.new(18, 6), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(176, -192), taille = Vector2.new(12, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(176, -93), taille = Vector2.new(12, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(176, 138), taille = Vector2.new(12, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(176, 168), taille = Vector2.new(12, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(179, -33), taille = Vector2.new(6, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(179, 0), taille = Vector2.new(6, 12), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(179, 153), taille = Vector2.new(6, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(179, 183), taille = Vector2.new(6, 18), angle = 0, genre = "Coeur", hauteur = { 18, 36 }, facades = {  } },
	{ centre = Vector2.new(204.61, 233.18), taille = Vector2.new(29.95, 25.46), angle = 0.7202, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.66, 0, -0.75) } },
	{ centre = Vector2.new(89.38, 286.64), taille = Vector2.new(34.92, 29.68), angle = 0.3023, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.3, 0, -0.95) } },
	{ centre = Vector2.new(226.98, -139.83), taille = Vector2.new(42.44, 36.07), angle = 2.1229, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.85, 0, 0.52) } },
	{ centre = Vector2.new(-273.58, 155.66), taille = Vector2.new(28.89, 24.55), angle = -1.0535, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.87, 0, -0.49) } },
	{ centre = Vector2.new(-175.36, 287.23), taille = Vector2.new(40.52, 34.44), angle = -0.5481, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.52, 0, -0.85) } },
	{ centre = Vector2.new(-294.83, 35.42), taille = Vector2.new(34.18, 29.05), angle = -1.4512, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.99, 0, -0.12) } },
	{ centre = Vector2.new(-138.46, -233.63), taille = Vector2.new(27.25, 23.16), angle = -2.6066, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.51, 0, 0.86) } },
	{ centre = Vector2.new(-273.96, -127), taille = Vector2.new(34.75, 29.54), angle = -2.0049, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.91, 0, 0.42) } },
	{ centre = Vector2.new(121.05, -259.91), taille = Vector2.new(31.28, 26.59), angle = 2.7057, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.42, 0, 0.91) } },
	{ centre = Vector2.new(-235.22, -222.87), taille = Vector2.new(27.09, 23.03), angle = -2.3292, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.73, 0, 0.69) } },
	{ centre = Vector2.new(9.1, -285), taille = Vector2.new(32.97, 28.03), angle = 3.1097, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.03, 0, 1) } },
	{ centre = Vector2.new(-16.35, 267.62), taille = Vector2.new(42.66, 36.26), angle = -0.0610, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.06, 0, -1) } },
	{ centre = Vector2.new(240.83, 212.39), taille = Vector2.new(33.21, 28.23), angle = 0.8481, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.75, 0, -0.66) } },
	{ centre = Vector2.new(-296.36, -12.93), taille = Vector2.new(38.48, 32.71), angle = -1.6144, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(1, 0, 0.04) } },
	{ centre = Vector2.new(236, -89.95), taille = Vector2.new(42.8, 36.38), angle = 1.9350, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.93, 0, 0.36) } },
	{ centre = Vector2.new(-273.38, -282.31), taille = Vector2.new(43.96, 37.37), angle = -2.3723, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.7, 0, 0.72) } },
	{ centre = Vector2.new(167.31, 216.92), taille = Vector2.new(31.47, 26.75), angle = 0.6570, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.61, 0, -0.79) } },
	{ centre = Vector2.new(-293.06, 263.7), taille = Vector2.new(37, 31.45), angle = -0.8381, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.74, 0, -0.67) } },
	{ centre = Vector2.new(218.73, 20.49), taille = Vector2.new(35.7, 30.35), angle = 1.4774, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-1, 0, -0.09) } },
	{ centre = Vector2.new(262.76, -158.58), taille = Vector2.new(31.38, 26.67), angle = 2.1138, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.86, 0, 0.52) } },
	{ centre = Vector2.new(252.64, 282.13), taille = Vector2.new(28.02, 23.81), angle = 0.7303, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.67, 0, -0.74) } },
	{ centre = Vector2.new(-285.06, -228.46), taille = Vector2.new(30.61, 26.02), angle = -2.2464, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.78, 0, 0.63) } },
	{ centre = Vector2.new(-253.72, -24.19), taille = Vector2.new(29.65, 25.2), angle = -1.6658, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(1, 0, 0.09) } },
	{ centre = Vector2.new(286.56, -181.84), taille = Vector2.new(31.81, 27.04), angle = 2.1362, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.84, 0, 0.54) } },
	{ centre = Vector2.new(257.85, -270.22), taille = Vector2.new(42.02, 35.72), angle = 2.3796, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.69, 0, 0.72) } },
	{ centre = Vector2.new(289.76, 36.24), taille = Vector2.new(38.04, 32.34), angle = 1.4464, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.99, 0, -0.12) } },
	{ centre = Vector2.new(287.67, 187.91), taille = Vector2.new(26.79, 22.77), angle = 0.9922, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.84, 0, -0.55) } },
	{ centre = Vector2.new(-298.84, 98.99), taille = Vector2.new(41.96, 35.66), angle = -1.2509, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.95, 0, -0.31) } },
	{ centre = Vector2.new(-258.82, 37.42), taille = Vector2.new(42.48, 36.1), angle = -1.4272, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.99, 0, -0.14) } },
	{ centre = Vector2.new(-35.73, 224), taille = Vector2.new(32.47, 27.6), angle = -0.1582, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.16, 0, -0.99) } },
	{ centre = Vector2.new(289.08, 235.47), taille = Vector2.new(26.05, 22.14), angle = 0.8872, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.78, 0, -0.63) } },
	{ centre = Vector2.new(-248.53, 233.59), taille = Vector2.new(31.96, 27.17), angle = -0.8164, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.73, 0, -0.68) } },
	{ centre = Vector2.new(119.77, -221.84), taille = Vector2.new(36.89, 31.36), angle = 2.6465, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.48, 0, 0.88) } },
	{ centre = Vector2.new(-227.14, 272.9), taille = Vector2.new(38.48, 32.71), angle = -0.6941, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.64, 0, -0.77) } },
	{ centre = Vector2.new(239.77, 86.98), taille = Vector2.new(40.81, 34.69), angle = 1.2228, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.94, 0, -0.34) } },
	{ centre = Vector2.new(-131.44, 291.6), taille = Vector2.new(28.2, 23.97), angle = -0.4235, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.41, 0, -0.91) } },
	{ centre = Vector2.new(210.67, -283.84), taille = Vector2.new(29.57, 25.13), angle = 2.5031, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.6, 0, 0.8) } },
	{ centre = Vector2.new(-238.96, 117.44), taille = Vector2.new(29.91, 25.43), angle = -1.1140, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.9, 0, -0.44) } },
	{ centre = Vector2.new(126.5, 259.17), taille = Vector2.new(36.1, 30.69), angle = 0.4541, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.44, 0, -0.9) } },
	{ centre = Vector2.new(238.37, -25.23), taille = Vector2.new(38.64, 32.85), angle = 1.6762, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.99, 0, 0.11) } },
	{ centre = Vector2.new(58.92, -282.19), taille = Vector2.new(40.31, 34.27), angle = 2.9358, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.2, 0, 0.98) } },
	{ centre = Vector2.new(-205.65, 225.09), taille = Vector2.new(40.81, 34.69), angle = -0.7403, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.67, 0, -0.74) } },
	{ centre = Vector2.new(-53.23, -290.97), taille = Vector2.new(35.68, 30.33), angle = -2.9607, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.18, 0, 0.98) } },
	{ centre = Vector2.new(-242.98, -176.15), taille = Vector2.new(39.21, 33.33), angle = -2.1981, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.81, 0, 0.59) } },
	{ centre = Vector2.new(229.05, 128.03), taille = Vector2.new(26.14, 22.22), angle = 1.0611, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.87, 0, -0.49) } },
	{ centre = Vector2.new(299.94, 143.05), taille = Vector2.new(26.59, 22.6), angle = 1.1258, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.9, 0, -0.43) } },
	{ centre = Vector2.new(204, -204), taille = Vector2.new(34.69, 29.49), angle = 2.3562, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.71, 0, 0.71) } },
	{ centre = Vector2.new(-121.46, 243.02), taille = Vector2.new(38.05, 32.34), angle = -0.4635, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.45, 0, -0.89) } },
	{ centre = Vector2.new(-34.4, -245.52), taille = Vector2.new(38.01, 32.31), angle = -3.0024, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.14, 0, 0.99) } },
	{ centre = Vector2.new(47.12, -235.85), taille = Vector2.new(38.18, 32.45), angle = 2.9444, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.2, 0, 0.98) } },
	{ centre = Vector2.new(-252.56, -80.34), taille = Vector2.new(42.76, 36.34), angle = -1.8788, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.95, 0, 0.3) } },
	{ centre = Vector2.new(58.11, 238.42), taille = Vector2.new(35.3, 30.01), angle = 0.2391, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.24, 0, -0.97) } },
	{ centre = Vector2.new(281.53, 87.83), taille = Vector2.new(34.9, 29.66), angle = 1.2684, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.95, 0, -0.3) } },
	{ centre = Vector2.new(-89.55, 275.22), taille = Vector2.new(29.29, 24.89), angle = -0.3146, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.31, 0, -0.95) } },
	{ centre = Vector2.new(297.94, -23.63), taille = Vector2.new(41.08, 34.92), angle = 1.6499, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-1, 0, 0.08) } },
	{ centre = Vector2.new(249.91, -216.91), taille = Vector2.new(35.34, 30.04), angle = 2.2856, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.76, 0, 0.66) } },
	{ centre = Vector2.new(15.13, 225.56), taille = Vector2.new(33.23, 28.24), angle = 0.0670, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(-0.07, 0, -1) } },
	{ centre = Vector2.new(-209.04, -279.92), taille = Vector2.new(42, 35.7), angle = -2.5002, genre = "Lointain", hauteur = { 50, 110 }, facades = { Vector3.new(0.6, 0, 0.8) } },
}
PLAN.depart = {
	spawn = Vector3.new(18, 0, 44),
	regard = Vector3.new(22, 0, -4),
	cible = Vector3.new(22, 8, -4),
	orbitRayon = 84,
	orbitHauteur = 56,
}
PLAN.trottoir = 2.5 -- de chaque côté des rues de genre "rue" (en plus de la chaussée)
PLAN.limite = { min = Vector2.new(-202, -198), max = Vector2.new(182, 198) } -- ville jouable
-- PLAN:FIN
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
local ancien = workspace:FindFirstChild("Nexus")
local nexus = Instance.new("Model")
nexus.Name = "Nexus"
nexus:SetAttribute("Centre", CENTRE_POS)

local decor = dossier("Decor", nexus)
local function morceau(nom: string, construire: (Folder) -> ())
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
	Forge = { PLAN.lieux.Forge, P(-104,0,0), -math.pi/2, 1 },
	Boutique = { PLAN.lieux.Boutique, P(104,0,2), math.pi/2, 1 },
	Dechetterie = { PLAN.lieux.Casse, P(90,0,85), 0, 1 },
	Entrainement = { PLAN.lieux.Entrainement, P(ENT.X,0,ENT.Z), 0, .83 },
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

-- 2. Sol continu sous les raccords, sans marche dans les venelles.
morceau("Rues", function(f)
	local a,b = PLAN.limite.min, PLAN.limite.max
	local centre = (a+b)/2
	part(f, Vector3.new(b.X-a.X+4,4,b.Y-a.Y+4),P(centre.X,-2,centre.Y),hex("423E40"), M.Concrete).Name = "Sol"
	-- Les venelles entre deux pignons se terminent contre un soubassement visible.
	-- Le retour dépasse d'un stud dans les angles, à l'extérieur des îlots.
	for _, signe in {-1, 1} do
		local x = centre.X + signe * ((b.X-a.X)/2 + 1)
		local z = centre.Y + signe * ((b.Y-a.Y)/2 + 1)
		part(f, Vector3.new(2, 14, b.Y-a.Y+4), P(x, 7, centre.Y), hex("39383F"), M.Concrete)
		part(f, Vector3.new(b.X-a.X, 14, 2), P(centre.X, 7, z), hex("39383F"), M.Concrete)
	end
	for index, rue in PLAN.rues do
		if rue.genre == "place" then continue end
		local bord = if rue.genre == "rue" then PLAN.trottoir else 0
		for i=2,#rue.points do
			local u,v = rue.points[i-1],rue.points[i]
			local milieu = (u+v)/2
			local longueur = (v-u).Magnitude
			local cf = CFrame.lookAt(V(milieu.X,0,milieu.Y), V(v.X,0,v.Y))
			local largeur = rue.largeur
			local route = part(f,Vector3.new(largeur,.12,longueur+.5),cf*CFrame.new(0,-.025+index*.0005+i*.00006,0),hex("313036"),M.Asphalt)
			route.Name = rue.nom
			if bord == 0 then continue end
			for _,s in {-1,1} do
				local trottoir = cf*CFrame.new(s*(largeur+bord)/2,.05+index*.0005+i*.00006,0)
				part(f,Vector3.new(bord,.28,longueur),trottoir,hex("524D4B"),M.Concrete)
			end
			if longueur > 23 then
				local s = if (index+i)%2 == 0 then 1 else -1
				local cote = (largeur + bord)/2
				local pos = cf:PointToWorldSpace(Vector3.new(cote*s,.2,0))-CENTRE_POS
				if i%2 == 0 then
					lampadaire(f,pos,9)
				else
					sac(f,pos.X,pos.Z)
					caisseBois(f,cf*CFrame.new(cote*s,1,2),2)
				end
			end
		end
	end
	-- Fourgon abandonné sur la cour au nord de l'accès à la forge.
	local fourgon = modele(f, "Fourgon")
	local chassis = P(-114, 0, -28) * CFrame.Angles(0, .13, 0)
	part(fourgon, Vector3.new(6.2, 3.2, 9), chassis*CFrame.new(0, 3.6, -2.5), hex("51433E"), M.Metal)
	part(fourgon, Vector3.new(6.2, 2.2, 14), chassis*CFrame.new(0, 2, 0), hex("493332"), M.Metal)
	part(fourgon, Vector3.new(5.9, 2.1, 4), chassis*CFrame.new(0, 4, 3.8), C.vitre, M.Glass)
	part(fourgon, Vector3.new(6.2, .24, 4.5), chassis*CFrame.new(0, 5.12, 3.8), C.metalUse, M.Metal)
	for _, s in {-1, 1} do
		for _, z in {-4.6, 4.6} do
			local roue = part(fourgon, Vector3.new(1, 2.4, 2.4), chassis*CFrame.new(2.85*s, 1.2, z), hex("201D20"), M.Rubber)
			roue.Shape = Enum.PartType.Cylinder
		end
	end
	fourgon.WorldPivot = chassis
	fourgon:ScaleTo(ECHELLE_KIT)
	assert(fourgon:GetExtentsSize().Y >= 6.5, "Fourgon trop bas pour le gabarit R6")
	brasero(f, -114, -16)
	brasero(f, 111, 21)
	brasero(f, 12, 117)
	for _, cf in {P(-124, 0, -35), P(110, 0, 26), P(14, 0, 113), P(-33, 0, -119)} do
		caisseBois(f, cf*CFrame.new(0, 1, 0), 2.5)
		caisseBois(f, cf*CFrame.new(0, 2.72, 0)*CFrame.Angles(0, .24, 0), 1.8)
		caisseBois(f, cf*CFrame.new(2.4, .72, .6), 1.8)
	end
	-- Éclairage de proximité. Pas de collision dans le corridor de retour au spawn.
	local eclairage = modele(f, "EclairagePlace")
	for i, pos in {
		Vector3.new(10,0,45), Vector3.new(29,0,27), Vector3.new(7,0,12),
		Vector3.new(36,0,6), Vector3.new(11,0,-18), Vector3.new(-114,0,-18),
		Vector3.new(112,0,15), Vector3.new(-86,0,114),
	} do
		local pied = CFrame.new(CENTRE_POS + pos)
		local couleur = if i%3 == 1 then hex("72D5E3") else hex("FFB376")
		deco(part(eclairage, Vector3.new(.45,8,.45), pied*CFrame.new(0,4,0), C.metalUse, M.Metal))
		deco(part(eclairage, Vector3.new(1.8,.25,1.8), pied*CFrame.new(0,8.2,0), C.metal, M.Metal))
		local ampoule = neon(eclairage, Vector3.new(.8,.95,.8), pied*CFrame.new(0,7.6,0), couleur)
		lumiere(ampoule, couleur, 23, 2.1)
	end
	-- Accès sur toute la largeur utile entre les garde-corps du terminal.
	local portes = PLAN.repere(PLAN.lieux.Portes)
	for i=1,12 do
		local h = i*.4
		part(f,Vector3.new(24,h,1.25),portes*CFrame.new(0,h/2,-(18.4+(12.5-i)*1.25)),C.metalUse,M.DiamondPlate)
	end
end)

-- 3. Portes des Failles (terrasse nord) --------------------------------------------
local PORTAILS = {
	{ id = "TempleGele", x = -66, ouvert = false },
	{ id = "VilleEnvahie", x = -22, ouvert = true },
	{ id = "NeoShibuya", x = 22, ouvert = false },
	{ id = "CoeurDeLaFaille", x = 66, ouvert = false },
}
local Z_PORTAIL = -115
local Y_TERRASSE = 6
local Y_ESTRADE = Y_TERRASSE + 1.5
local Y_ANNEAU = Y_ESTRADE + 10.5 -- centre de l'anneau (diamètre 20)

morceau("Portes", function(f)
	-- terrasse (+6) en dalles de métal
	part(f, Vector3.new(184, 10, 46), P(0, Y_TERRASSE - 5, -117), hex("8A919C"), M.DiamondPlate).Name = "Terrasse"
	-- garde-corps avant (sauf l'escalier) et côtés
	gardeCorps(f, Vector3.new(-92, Y_TERRASSE, -94.5), Vector3.new(-15, Y_TERRASSE, -94.5), C.neon)
	gardeCorps(f, Vector3.new(15, Y_TERRASSE, -94.5), Vector3.new(92, Y_TERRASSE, -94.5), C.neon)
	gardeCorps(f, Vector3.new(-91.5, Y_TERRASSE, -94.5), Vector3.new(-91.5, Y_TERRASSE, -140), C.neon)
	gardeCorps(f, Vector3.new(91.5, Y_TERRASSE, -94.5), Vector3.new(91.5, Y_TERRASSE, -140), C.neon)
	-- mur du fond en ruine, percé d'arches (piliers de hauteurs cassées, linteaux, néon dans les arches)
	for i = -4, 4 do
		local x = i * 20
		local h = 26 + ((i * 7) % 5) * 3
		part(f, Vector3.new(6, h, 4), P(x, Y_TERRASSE + h / 2, -139), C.pierre, M.Slate)
		deco(part(f, Vector3.new(4, 3, 3), P(x + dr(-1, 1), Y_TERRASSE + h + 1, -139) * CFrame.Angles(dr(-0.4, 0.4), 0, dr(-0.5, 0.5)), C.pierreClaire, M.Slate))
	end
	for i = -4, 3 do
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
	for _, x in { -88, -44, 0, 44, 88 } do
		lampadaire(f, Vector3.new(x, Y_TERRASSE, -98), 8)
	end
	enseigne(f, "PORTES DES FAILLES", Vector3.new(0, 44, -132), Vector3.new(0, 44, 0), 64, 8)
end)

-- 4. Forge (ouest) : la fonderie TETSU FORGE (docs/NEXUS.md § 5.3, tour 6) -----------------------------------
-- Bâtiment du lot Q (ServerStorage.DecorModels.Nexus.Forge.Usine, tools/blender_forge_usine.py) : façade à 6 studs
-- du repère Nexus.Jeu.Stations.Forge.Comptoir (section 9, qui ne bouge pas), qui tombe sous l'auvent du guichet.
-- Machines et enseignes du lot R posées sur les ancres du modèle (ou à leur place, repère Usine) ; un modèle
-- absent est sauté. Lumières, fumée et braises ici ; leurs mouvements côté client (Controllers/NexusDecor).
morceau("Forge", function(f)
	-- Quai de chargement côté est. Le passage central reste libre jusqu'au guichet.
	local emprise = PLAN.lieux.Forge.emprise
	part(f, Vector3.new(emprise.Y, 4, emprise.X), P(-104, -1.98, 0), hex("423E40"), M.Concrete).Name = "Sol"
	for _, z in {-18, 15} do
		lampadaire(f, Vector3.new(-76, 0, z), 8)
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
	-- points froids vus de la place : lampe de quai cyan au-dessus de la porte, écran cyan à côté du guichet
	local lampeQuai = neon(f, Vector3.new(3, 0.3, 0.3), L(14.5, 11.35, -0.9), C.cyan)
	lampeQuai.Name = "LampeQuai"
	lumiere(lampeQuai, C.cyan, 10, 1.2)
	for _, x in { 13.2, 15.8 } do
		deco(part(f, Vector3.new(0.2, 0.2, 0.7), L(x, 11.35, -0.45), C.metal, M.Metal)).Name = "EquerreQuai"
	end
	local ecranPos = L(2.2, 6.8, -0.3).Position
	local ecran = ecranHolo(f, CFrame.lookAt(ecranPos, ecranPos + pivot.LookVector), 2.2, 1.4, "テツ\nFORGE 24H")
	ecran.Name = "EcranGuichet"
	-- fenêtres de l'annexe (faible)
	lampe("LumiereAnnexe", L(-15, 10, -2), "PointLight", hex("8FA6C8"), 14, 0.5)
	-- usine v4 : l'écran du toit (pièce Ecran, ouverture 7,5 x 3,3 tournée vers la place) passe une pub de la ville.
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

	-- reflet du feu de la bouche sur le haut des fûts (colliers, bagues à feux et échelle sont dans le modèle v4)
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
		lampe("LumiereKana", ancres.Ancre_EnseigneKana.WorldCFrame * CFrame.new(0, 0, -1.5), "PointLight", C.cyan, 14, 0.9)
	end
end)

-- Murs du kit : 3 versions de la texture par module (murs v5 du 2026-12-16 : béton photo CC0 avec relief et
-- brillance, tools/blender_temoin.py), rangées dans DecorModels.Nexus.Kit.Variantes.<Module>.Variante_<n>. La version
-- de chaque mur posé est tirée de sa position (même façade à chaque reconstruction) ; la teinte de l'immeuble est gardée.
local VARIANTES_MURS = game:GetService("ServerStorage").DecorModels.Nexus.Kit:FindFirstChild("Variantes")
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
	local haut = 6 * (etages + 1) + 1.9 -- haut de la corniche
	-- tuyau de descente sur toute la hauteur, entre deux fenêtres ou au bord du module
	if r:NextNumber() < 0.8 then
		local x = ({ 2, -2, 5.6, -5.6 })[r:NextInteger(1, 4)] * s
		for e = 0, etages do
			if not sousPub(e) then
				piece("Tuyau", o * CFrame.new(x, e * 6, 0))
			end
		end
	end
	-- climatiseurs sous les fenêtres
	for e = 1, etages do
		if not sousPub(e) and r:NextNumber() < 0.3 then
			piece("Clim", o * CFrame.new(({ 4, 0, -4 })[r:NextInteger(1, 3)] * s, e * 6 + 0.6, 0))
		end
	end
	-- rez-de-chaussée, pan de mur large (x = 4,9) : grille d'aération en haut, boîtier ou affiche en bas
	if r:NextNumber() < 0.5 then
		piece("Grille", o * CFrame.new(4.9 * s, 4.5, 0))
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
			b.CFrame = o * CFrame.new(x, e * 6 + 3.0, -0.17)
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
			local y = e * 6 + 5.6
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

-- 5. Boutique (est) : le konbini 24/7 RIFT-MART (docs/NEXUS.md § 5.4, tour 5) ----------------------------
-- Bâtiment modélisé dans Blender (tools/blender_konbini.py, ServerStorage.DecorModels.Nexus.Boutique.Konbini) :
-- rez-de-chaussée vitré éclairé de l'intérieur (décor plaqué à 4 studs derrière le verre : le bâtiment ne se visite
-- pas), guichet de nuit autour du repère Nexus.Jeu.Stations.Boutique.Comptoir (section 9, qui ne bouge pas),
-- bandeau lumineux, toit empilé (conteneur, tour vitrée). Les étages 1 et 2 sont des modules du kit d'immeubles.
-- Enseignes du lot N posées sur les ancres du modèle ; abords du lot P posés à la main. Un modèle absent est sauté.
morceau("Boutique", function(f)
	bruler(15) -- tirages des anciens câbles de l'échoppe en conteneurs : le reste du décor ne bouge pas
	local emprise = PLAN.lieux.Boutique.emprise
	part(f, Vector3.new(emprise.Y, 4, emprise.X), P(104, -1.98, 2), hex("423E40"), M.Concrete).Name = "Sol"
	-- Bordure lumineuse interrompue devant le comptoir de nuit.
	for _, z in {-12, 16} do
		deco(part(f, Vector3.new(1.2, .22, 16), P(87, .1, z), C.metalUse, M.DiamondPlate))
		neon(f, Vector3.new(.1, .06, 14), P(87, .24, z), C.rose)
	end
	local rngK = Random.new(GRAINE * 17)
	local BOUTIQUE = game:GetService("ServerStorage").DecorModels.Nexus:FindFirstChild("Boutique")
	if not (BOUTIQUE and BOUTIQUE:FindFirstChild("Konbini")) then
		return
	end
	-- pivot : façade du rez-de-chaussée en x = 97,5 (le Comptoir est juste devant), −Z vers la place (ouest)
	local pivot = CFrame.lookAt(V(97.5, 0, 2), V(96.5, 0, 2))
	local konbini = BOUTIQUE.Konbini:Clone()
	konbini:PivotTo(pivot)
	konbini.Parent = f
	local function L(x: number, y: number, z: number): CFrame
		return pivot * CFrame.new(x, y, z)
	end

	-- étages 1 et 2 : modules du kit (mur teinté, détails, fenêtres de nuit) et corniche, comme les façades de la section 8
	local KIT_B = game:GetService("ServerStorage").DecorModels.Nexus.Kit
	local teinte = hex("5D6576")
	local etages = { { "Details_Etage3", "Details_Etage1", "Details_Etage2" }, { "Details_Etage1", "Details_Etage4", "Details_Etage3" } }
	local fenetres = { hex("DCEBFF"), hex("DCEBFF"), C.chaud, hex("DCEBFF"), C.cyan }
	for e, variantes in etages do
		for k, x in { -12, 0, 12 } do
			local oe = L(x, 9 + (e - 1) * 6, 0)
			local mur = KIT_B.Mur_Etage:Clone()
			mur:PivotTo(oe)
			mur.SurfaceAppearance.Color = teinte
			habillerMur(mur)
			mur.Parent = konbini
			local det = KIT_B[variantes[k]]:Clone()
			det:PivotTo(oe)
			det.Parent = konbini
			for _, bx in { -4, 0, 4 } do
				if rngK:NextNumber() < 0.7 then
					local c = fenetres[rngK:NextInteger(1, #fenetres)]
					neon(konbini, Vector3.new(2.2, 2.6, 0.05), oe * CFrame.new(-bx, 3.0, 0.66), c).Transparency = rngK:NextNumber(0.05, 0.35)
				end
			end
		end
	end
	for _, x in { -12, 0, 12 } do
		local cor = KIT_B.Mur_Corniche:Clone()
		cor:PivotTo(L(x, 21, 0))
		cor.SurfaceAppearance.Color = teinte
		habillerMur(cor)
		cor.Parent = konbini
	end
	for _, p in konbini:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
		end
	end
	konbini.Konbini_Beton.MaterialVariant = ""

	-- collisions : un seul bloc invisible (vitrines, portes et murs fermés ; on n'entre pas)
	local bloc = part(f, Vector3.new(36, 23, 18.4), L(0, 11.5, 8.8), C.metal, M.SmoothPlastic)
	bloc.Name = "Collision"
	bloc.Transparency = 1
	bloc.CastShadow = false

	-- lumières : la vitrine blanc froid est la source de lumière de la rue, le bandeau ambre éclaire le trottoir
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
	for _, x in { -11.5, 11.5 } do
		lampe("LumiereVitrine", L(x, 3, -0.2), "SurfaceLight", froid, 22, 2.2, 85)
		lampe("LumiereInterieur", L(x, 4.5, 2.2), "PointLight", froid, 9, 1.5)
	end
	lampe("LumiereGuichet", L(0, 5.5, -1.5), "PointLight", froid, 10, 1.2)
	lampe("LumiereBandeau", L(0, 7.6, -1.6) * CFrame.Angles(math.rad(-35), 0, 0), "SurfaceLight", C.chaud, 18, 1.4, 80)

	-- enseignes du lot N, posées sur les ancres du modèle
	local ancres = konbini.Ancres
	local function poser(nom: string, ancre: string): Model?
		local modeleN = BOUTIQUE:FindFirstChild(nom)
		if not modeleN then
			return nil
		end
		local e = modeleN:Clone()
		e:PivotTo(ancres[ancre].WorldCFrame)
		e.Parent = f
		return e
	end
	local nomEns = poser("Enseigne_Nom", "Ancre_EnseigneNom")
	if nomEns then
		tag(nomEns:FindFirstChild("Lettre_6") or nomEns, "NexusGresille", { Frequence = 0.25 }) -- le I de RIFT
		lampe("LumiereEnseigne", ancres.Ancre_EnseigneNom.WorldCFrame * CFrame.new(0, 1.5, -1.5), "PointLight", C.rose, 22, 1.2)
	end
	local kana = poser("Enseigne_Kana", "Ancre_EnseigneKana")
	if kana then
		tag(kana:FindFirstChild("Lettre_4") or kana, "NexusGresille", { Frequence = 0.15 }) -- ト
		lampe("LumiereKana", ancres.Ancre_EnseigneKana.WorldCFrame * CFrame.new(0, 6, -1.5), "PointLight", C.cyan, 14, 1)
	end
	local picto = poser("Picto_Ramen", "Ancre_Picto")
	if picto and picto:FindFirstChild("Neon_3") then
		tag(picto.Neon_3, "NexusPulse", { Periode = 2.4, Min = 0.35 })
	end

	-- flaques qui reflètent les enseignes : eau sombre et brillante, reflets colorés allongés vers la place
	local reflets = { C.chaud, C.rose, C.chaud, C.cyan, hex("DCEBFF"), C.rose }
	for k = 1, 6 do
		local x, z = rngK:NextNumber(-15, 15), rngK:NextNumber(-12, -4.5)
		if math.abs(x) < 6.5 and z > -6 then
			z -= 3 -- pas sous le guichet
		end
		local w, d = rngK:NextNumber(2.5, 5), rngK:NextNumber(2, 4)
		local eau = part(f, Vector3.new(w, 0.04, d), L(x, 0.02, z) * CFrame.Angles(0, rngK:NextNumber(-0.4, 0.4), 0), hex("15161C"), M.Glass)
		eau.Name = "Flaque"
		eau.Reflectance = 0.45
		eau.Transparency = 0.15
		deco(eau)
		local reflet = neon(f, Vector3.new(w * 0.35, 0.02, d * 0.8), L(x + rngK:NextNumber(-0.6, 0.6), 0.05, z), reflets[k])
		reflet.Transparency = 0.82
	end

	-- abords du lot P (DecorModels.Nexus.Boutique.Abords), posés à la main devant et autour du konbini
	local ABORDS = BOUTIQUE:FindFirstChild("Abords")
	if ABORDS then
		local function abord(nom: string, cf: CFrame)
			local src = ABORDS:FindFirstChild(nom)
			if src then
				local o = src:Clone()
				o:PivotTo(cf)
				o.Parent = f
				return o
			end
			return nil
		end
		local function Ly(x: number, y: number, z: number, lacet: number): CFrame
			return L(x, y, z) * CFrame.Angles(0, math.rad(lacet), 0)
		end
		-- distributeur à l'angle gauche, poubelle et sacs juste après (côté ruelle)
		abord("Distributeur", Ly(-20.4, 0, -0.4, 0))
		abord("Poubelle", Ly(-24.6, 0, -0.2, 8))
		abord("Sacs", Ly(-24.2, 0, -4.2, -20))
		-- livraison du soir devant la vitrine droite, au pied de l'enseigne verticale
		abord("Caisses", Ly(15.6, 0, -2.6, -6))
		abord("Cartons", Ly(20.8, 0, -1.4, 14))
		-- clients du guichet de nuit : deux tabourets, le chevalet tourné vers la place
		abord("Tabouret", Ly(-2.4, 0, -4.4, 12))
		abord("Tabouret", Ly(2.2, 0, -4.6, -25))
		abord("Chevalet", Ly(-7.2, 0, -5.8, -18))
		-- lanternes sous le bandeau, de part et d'autre du guichet ; elles se balancent un peu
		for k, x in { -5.2, 5.2 } do
			local lt = abord("Lanterne", L(x, 6.5, -1.9))
			if lt then
				tag(lt, "NexusBalance", { Angle = 4, Periode = 5, Axe = "X", Phase = k * 0.37 })
			end
		end
		-- guirlandes d'ampoules entre le bandeau et l'enseigne (modèle de 12 studs, accroche droite au pivot)
		for _, x in { -6, 18 } do
			local gl = abord("Guirlande", L(x, 10.7, -3))
			if gl and x > 0 then
				tag(gl:FindFirstChild("Guirlande_Neon_1") or gl, "NexusPulse", { Periode = 3.2, Min = 0.6 })
			end
		end
		local distrib = f:FindFirstChild("Distributeur")
		if distrib then
			tag(distrib:FindFirstChild("Distributeur_Neon_1") or distrib, "NexusGresille", { Frequence = 0.08 })
		end
	end
end)

-- 6. Déchetterie (sud-est) : la casse KUZU YARD (docs/NEXUS.md § 5.5, T2c.14) ----------------------------------
-- Modèles Blender (ServerStorage.DecorModels.Nexus.Dechetterie, tools/blender_dechetterie.py) posés autour du repère
-- Nexus.Jeu.Stations.Dechetterie.Comptoir (section 9, qui ne bouge pas). IMPLANTATION est générée par
-- implantation_luau() du script Blender (même table que ses rendus de nuit) : { modèle, x, z, lacet (°), y },
-- x et z comptés depuis le Comptoir en axes du monde, ou dans le repère du Comptoir (comptoir = true). Pour
-- déplacer la casse, il suffit de déplacer COMPTOIR_DECHETTERIE. Mouvements côté client (Controllers/NexusDecor).
local COMPTOIR_DECHETTERIE = CFrame.lookAt(V(66, 1.7, 64), V(0, 1.7, 0))
local IMPLANTATION: { any } = {
	{ "Guerite", 0, 1.5, 0, 0.0, comptoir = true },
	{ "Enseigne_Nom", 0, 2.2, 0, 0.0, comptoir = true },
	{ "Enseigne_Kana", -11.0, 3.2, 0, 0.0, comptoir = true },
	{ "Grillage", -8.4, 1.8, 0, 0.0, comptoir = true },
	{ "Grillage", 8.4, 1.8, 0, 0.0, comptoir = true },
	{ "Portail", 11.4, -6.0, 0, 0.0 },
	{ "Barriere", 11.4, -8.6, 0, 0.0 },
	{ "Grillage", 17.56, -6.0, 0, 0.0 },
	{ "Grillage", 23.47, -6.0, 0, 0.0 },
	{ "Grillage", 29.39, -6.0, 0, 0.0 },
	{ "Grillage", 35.3, -6.0, 0, 0.0 },
	{ "Grillage", 41.21, -6.0, 0, 0.0 },
	{ "Grillage", 47.13, -6.0, 0, 0.0 },
	{ "Grillage", 53.04, -6.0, 0, 0.0 },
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
	{ "Grue", 44.39, 5.47, 119.4, 0.0, grue = { Angle = 30.7, Descente1 = 5.6, Descente2 = 11.0 } },
	{ "Broyeur", 48.5, 31.5, 0, 0.0 },
	{ "Tapis", 33.5, 38.8, 180, 0.0 },
	{ "Tas_Grand", 20.93, 6.23, 20, 0.0 },
	{ "Tas_Moyen", 8.5, 38.36, 140, 0.0 },
	{ "Tas_Petit", 39.96, 24.17, 250, 0.0 },
	{ "Tas_Petit", 0.54, 18.0, 60, 0.0 },
	{ "Carcasse_Voiture", 22.49, 17.56, 35, 8.6 },
	{ "Carcasse_Mecha", 52.0, 20.0, 65, 0.0 },
	{ "Balle", -5.4, 14.0, 87.2, 0.0 },
	{ "Balle", -5.4, 14.2, 88.0, 3.0 },
	{ "Balle", -5.4, 17.2, 93.8, 0.0 },
	{ "Balle", -5.4, 17.4, 91.0, 3.0 },
	{ "Balle", -5.4, 20.4, 91.2, 0.0 },
	{ "Balle", -5.4, 23.6, 92.5, 0.0 },
	{ "Balle", -5.4, 23.8, 84.8, 3.0 },
	{ "Balle", -5.4, 26.8, 88.3, 0.0 },
	{ "Balle", -5.4, 27.0, 87.7, 3.0 },
	{ "Balle", -5.4, 30.0, 92.4, 0.0 },
	{ "Conteneur", 6.0, 44.6, 182, 0.0, teinte = "2F5552" },
	{ "Conteneur", 19.0, 44.6, 179, 0.0, teinte = "7A4A2A" },
	{ "Conteneur", 12.0, 44.8, 184, 5.2, teinte = "6E4A36" },
	{ "Fut", 30.0, 27.0, 10, 0.0 },
	{ "Fut", 14.0, 24.0, 70, 0.0 },
	{ "Fut", 32.0, 1.0, 200, 0.0 },
	{ "Fut", 8.0, 12.0, 300, 0.0 },
	{ "Fut", 40.0, 44.0, 30, 0.0 },
	{ "Fut", 41.0, 45.6, 80, 0.0 },
	{ "Pneu", 20.0, 30.0, 15, 0.0 },
	{ "Pneu", 20.4, 30.3, 70, 0.9 },
	{ "Pneu", 38.0, 16.0, 40, 0.0 },
	{ "Plaque", 16.0, 6.0, 30, 0.0 },
	{ "Plaque", 33.0, 30.0, 110, 0.0 },
	{ "Tuyau", 4.0, 40.0, 75, 0.0 },
	{ "Moteur", 28.0, -1.0, 160, 0.0 },
	{ "Palette", 2.0, 30.0, 10, 0.0 },
	{ "Palette", 2.2, 30.1, 25, 0.38 },
	{ "Neon_Casse", 28.69, 19.56, 220, 6.4, tag = "NexusGresille" },
	{ "Neon_Casse", 13.0, 30.5, 120, 2.6, tag = "NexusGresille" },
	{ "Ecran_Casse", 41.0, -2.0, 200, 0.0, tag = "NexusGresille" },
	{ "Projecteur", -6.0, 46.0, -45.0, 0.0 },
	{ "Projecteur", 54.0, 46.0, 41.4, 0.0 },
	{ "Projecteur", 54.0, -4.0, 122.7, 0.0 },
	{ "Brasero", 36.0, 28.0, 0, 0.0 },
	{ "Brasero", 26.0, 41.0, 0, 0.0 },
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
	local rc = CFrame.new(base) * COMPTOIR_DECHETTERIE.Rotation -- repère du Comptoir, au sol
	local function W(x: number, z: number): CFrame
		return CFrame.new(base + Vector3.new(x, 0, z))
	end
	part(f, Vector3.new(64, 4, 54), W(24, 21) * CFrame.new(0, -1.98, 0), hex("423E40"), M.Concrete).Name = "Sol"
	-- Le guichet est au pan coupé nord-ouest, décalé par rapport à la rue.
	-- Guider les arrivants vers la gauche sans traverser la clôture.
	for i = 0, 3 do
		for _, s in {-1, 1} do
			deco(part(f, Vector3.new(2.2, .04, .36), W(5 + i * 5, -8) * CFrame.new(0, .06, s * .72)
				* CFrame.Angles(0, -s * .72, 0), hex("E6AD43"), M.Metal))
		end
	end
	-- collisions : la cour est fermée (clôtures, pan coupé derrière le Comptoir)
	for _, c in {
		{ Vector3.new(48, 9, 1), W(32, -6) },
		{ Vector3.new(1, 9, 40), W(-8, 28) },
		{ Vector3.new(64, 9, 1), W(24, 48) },
		{ Vector3.new(1, 9, 54), W(56, 21) },
		{ Vector3.new(22, 9, 1), rc * CFrame.new(0, 0, 2.2) },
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
		local cf = if e.comptoir then rc * CFrame.new(e[2], e[5], e[3]) * tourne else W(e[2], e[3]) * CFrame.new(0, e[5], 0) * tourne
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
		poses[e[1]] = poses[e[1]] or {}
		table.insert(poses[e[1]], m)
	end
	local function un(nom: string): Model?
		return poses[nom] and poses[nom][1]
	end
	local function local_(m: Model, attribut: string): CFrame
		return m:GetPivot() * CFrame.new(m:GetAttribute(attribut) :: Vector3)
	end

	local cyan, vert, rose, violet, ambre, feu, mercure = C.cyan, hex("2BFF5E"), hex("FF4FD8"), C.faille, hex("E8A05A"), hex("FF7A2F"), hex("B4FF8C")

	-- guérite : balance holographique qui flotte, gyrophare qui tourne, lumière cyan de la fenêtre de pesée
	local guerite = un("Guerite")
	if guerite then
		local g = guerite:GetPivot()
		local balance = guerite:FindFirstChild("Balance") :: Model?
		if balance then
			ecranHolo(balance, balance:GetPivot() * CFrame.new(0, 1.7, 0) * CFrame.Angles(0, math.pi, 0), 2.0, 0.8, "0.0 kg")
			tag(balance, "NexusFlotte", { Amplitude = 0.15, Periode = 2.5 })
		end
		local gyro = guerite:FindFirstChild("Gyrophare") :: Model?
		if gyro then
			lampe(gyro, "Faisceau", gyro:GetPivot() * CFrame.new(0, 0.25, 0), "SpotLight", ambre, 16, 2, 35)
			tag(gyro, "NexusTourne", { Vitesse = 220, Axe = "Y" })
		end
		lampe(f, "LumiereGuerite", local_(guerite, "Ecran") * CFrame.new(0, 0, -1), "PointLight", cyan, 13, 1.4)
		-- devant la guérite (côté rue) : flaque d'huile qui reflète le cyan, 2 plots rayés, une palette
		local flaque = part(f, Vector3.new(0.04, 7.5, 4.2), rc * CFrame.new(-2.6, 0.03, -5.2) * CFrame.Angles(0, 0.35, math.rad(90)), hex("101218"), M.Glass)
		flaque.Shape = Enum.PartType.Cylinder
		flaque.Name = "FlaqueHuile"
		flaque.Reflectance = 0.35
		deco(flaque)
		for k, x in { 4.3, 5.6 } do
			local plot = cylindre(f, 1.1, 0.55, rc * CFrame.new(x, 0.55, -3.6 - k * 0.5), hex("E0B020"), M.SmoothPlastic)
			plot.Name = "Plot"
			deco(plot, true)
			local bande = cylindre(f, 0.22, 0.6, rc * CFrame.new(x, 0.7, -3.6 - k * 0.5), hex("1C1D23"), M.SmoothPlastic)
			bande.Name = "PlotBande"
			deco(bande)
		end
		local pal = CASSE:FindFirstChild("Palette")
		if pal then
			local m = pal:Clone()
			m:PivotTo(rc * CFrame.new(-7.2, 0, -3.4) * CFrame.Angles(0, math.rad(-20), 0))
			m.Parent = f
		end
		lampe(f, "LumiereAuvent", g * CFrame.new(0, 7.6, -1.2), "PointLight", cyan, 9, 0.8)
	end

	-- enseignes : KUZU YARD vert acide (une lettre grésille), ジャンク rose
	local nomEns = un("Enseigne_Nom")
	if nomEns then
		-- le vert acide des rendus Blender (9BFF3A) jaunit sous le Bloom de Roblox : vert plus pur ici
		for _, p in nomEns:GetDescendants() do
			if p:IsA("BasePart") and p.Material == Enum.Material.Neon then
				p.Color = vert
			end
		end
		tag(nomEns:FindFirstChild("Lettre_2") or nomEns, "NexusGresille", { Frequence = 0.25 })
		lampe(f, "LumiereEnseigne", nomEns:GetPivot() * CFrame.new(0, 12.8, -2.5), "PointLight", vert, 22, 1.3)
	end
	local kana = un("Enseigne_Kana")
	if kana then
		tag(kana:FindFirstChild("Lettre_3") or kana, "NexusGresille", { Frequence = 0.15 })
		lampe(f, "LumiereKana", kana:GetPivot() * CFrame.new(0, 12.5, -2), "PointLight", rose, 14, 1)
	end
	local portail = un("Barriere")
	if portail then
		for _, p in portail:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide = true
			end
		end
		for _, p in neons(portail, "Neon_Rouge") do
			tag(p, "NexusClignote", { Periode = 1.2, Allume = 0.5 })
		end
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
	local grandTas = un("Tas_Grand")
	for k, pj in poses.Projecteur or {} do
		local tete = pj:GetPivot() * CFrame.new(0, 15, -0.8)
		local cible = (pj:GetPivot() * CFrame.new(0, 0, -24)).Position
		local contreJour = k == 2 and grandTas ~= nil
		if contreJour then
			cible = ((grandTas :: Model):GetPivot() * CFrame.new(0, 4, 11)).Position -- le dos du grand tas
		end
		lampe(f, "Projecteur" .. k, CFrame.lookAt(tete.Position, cible), "SpotLight", mercure, if contreJour then 60 else 46, if contreJour then 3.5 else 1.6, if contreJour then 55 else 70)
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
local function immeuble(f: Instance, ilot, detail: boolean, ancres: { Vector3 })
	local x,z = ilot.centre.X,ilot.centre.Y
	-- Construire dans le repère du kit, puis dilater autour du pied. La parcelle,
	-- le plafond de l'orbite et le nombre de studs entre les façades restent fixes.
	local kBatiment = if ilot.genre == "Coeur" then 1 else ECHELLE_KIT
	local w,d = ilot.taille.X/kBatiment,ilot.taille.Y/kBatiment
	local h = dr(ilot.hauteur[1],ilot.hauteur[2])/kBatiment
	local repere = PLAN.repere(ilot)
	local m = modele(f,"Immeuble")
	local base = 0
	if detail then
		h = 7.9 + 6 * math.max(1,math.floor((h-7.9)/6))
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
		local etages = math.floor((h - 5) / 6)
		if versRue then
			-- façade en modules du kit Blender (ServerStorage.DecorModels.Nexus.Kit), posés 1 stud devant le mur.
			-- Repère d'un module : pivot en bas, au milieu, devant ; −Z vers la rue ; x = −x de Blender.
			local s = largeur / 12
			local function module(nom: string, cf: CFrame, teinte: Color3?): MeshPart
				local p = KIT[nom]:Clone()
				p.Size = Vector3.new(p.Size.X * s, p.Size.Y, p.Size.Z)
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
			-- rez-de-chaussée : échoppe éclairée ou rideau de fer, enseigne sur le caisson
			-- (2026-12-09) les commerces du marché sont passés dans les immeubles : plus de boutiques ouvertes
			-- (vitrine éclairée qui jette sa lumière sur le trottoir), moins de rideaux de fer.
			-- Les nouvelles boutiques tirent dans rngP : le reste du décor ne bouge pas.
			-- Les rues secondaires conservent le même gabarit au niveau du joueur.
			if not detail then
				module("Mur_Rdc", o, teinte)
				module("Details_RdcRideau", o)
				continue
			end
			local echoppe = dchance(0.55)
			local boutique = echoppe or rngP:NextNumber() < 0.45
			module("Mur_Rdc", o, teinte)
			module(boutique and "Details_RdcEchoppe" or "Details_RdcRideau", o)
			if boutique then
				local couleurVitrine
				if echoppe then
					couleurVitrine = dchance(0.6) and C.chaud or C.cyan
				else
					couleurVitrine = pau({ C.chaud, C.chaud, C.cyan, C.rose, hex("DCEBFF") })
				end
				local vitrine = neon(m, Vector3.new(7.4 * s, 3.2, 0.05), o * CFrame.new(0.4 * s, 2.3, 0.74), couleurVitrine)
				vitrine.Color = couleurVitrine:Lerp(hex("302A33"), .35)
				vitrine.Transparency = 0.66
				if rngP:NextNumber() < 0.5 then
					local lum = Instance.new("SurfaceLight")
					lum.Face = Enum.NormalId.Front
					lum.Color = couleurVitrine
					lum.Range = 14
					lum.Brightness = 1.6
					lum.Angle = 80
					lum.Shadows = false
					lum.Parent = vitrine
				end
			end
			panneau(m, au(MOTS), o * CFrame.new(0.4 * s, boutique and 5.45 or 5.4, -0.55), 5.2 * s, 0.95, au(NEONS), dchance(0.3))
			-- étages : mur teinté + une variante de détails ; la nuit, la plupart des fenêtres sont allumées,
			-- dans la teinte de l'immeuble (parfois une autre), et quelques étages restent tout éteints
			local teinteFen = teinteFenImm
			-- pub de façade (support Blender Pub_Facade1/2 ou Pub_Banniere), décidée avant les étages : sur ses étages,
			-- ni détails ni fenêtres ni cabane ni balcon (les tirages sont gardés pour que le reste ne bouge pas)
			local pubNom, pubE0, pubE1
			if etages >= 2 and rngP:NextNumber() < 0.14 then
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
			for e = 1, etages do
				local oe = o * CFrame.new(0, e * 6, 0)
				module("Mur_Etage", oe, teinte)
				local variante = au(VARIANTES_ETAGE)
				if not sousPub(e) then
					module(variante, oe)
				end
				local eteint = dchance(0.15)
				for _, bx in { -4, 0, 4 } do
					if not eteint and dchance(0.65) then
						local c = if dchance(0.8) then teinteFen else au(FENETRES)
						-- Les vitres voisines varient en intensité, même avec la même teinte.
						local tr = dr(.26,.65)
						c = c:Lerp(hex("382F39"), tr * .64)
						if not sousPub(e) then
							neon(m, Vector3.new(math.min(2.4,1.65*s), 1.94, 0.05), oe * CFrame.new(-bx * s, 3.0, 0.66), c).Transparency = tr
						end
					end
				end
			end
			module("Mur_Corniche", o * CFrame.new(0, 6 + etages * 6, 0), teinte)
			if dchance(.72) then fouillisFacade(m, o, s, etages, sousPub) end
			if dchance(0.25) then
				graffiti(m, o * CFrame.new(dchance(0.5) and 2 or -2, 6.9, -0.03), au(TAGS))
			end
			-- cabane de tôle accrochée (module), fenêtre parfois allumée
			if etages >= 2 and largeur >= 9 and dchance(0.45) then
				local e = rngD:NextInteger(1, etages - 1)
				local u = dr(-largeur / 2 + 3.3, largeur / 2 - 3.3)
				local cc = o * CFrame.new(u, e * 6 + 1.2, 0)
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
				local bcf = fcf * CFrame.new(dr(-largeur / 2 + lb / 2 + 0.5, largeur / 2 - lb / 2 - 0.5), e * 6, -2)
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
			local az = if pubE0 and ay > pubE0 * 6 - 1 and ay < (pubE1 + 1) * 6 + 1 then -2.8 else -1.3
			local point = (fcf * CFrame.new(ax, ay, az)).Position
			table.insert(ancres, repere.Position + (point - repere.Position)*kBatiment)
			if pubNom then
				local yc = (pubE0 + pubE1 + 1) * 3
				local largeurEcran = if pubNom == "Pub_Banniere" then nil else math.min(largeur - 3.6, 10)
				posePub(m, pubNom, o * CFrame.new(0, yc, -ECRANS_PUB[pubNom][3]), largeurEcran, nil, true)
			end
		elseif ilot.genre ~= "Coeur" and etages > 0 and dchance(0.72) then
			-- façade de fond, la nuit : un panneau de fenêtres allumées (modèle Blender, une pièce par façade,
			-- ServerStorage.DecorModels.Nexus.FacadesNuit, 12 × 60, étiré à la façade) dans la teinte de l'immeuble
			local panneauFen = FACADES_NUIT[rngD:NextInteger(1, #FACADES_NUIT)]:Clone()
			local hf = etages * 6
			panneauFen.Size = Vector3.new(largeur * 0.9, hf, panneauFen.Size.Z)
			panneauFen.CFrame = fcf * CFrame.new(0, 6 + hf / 2 - 0.5, -0.06)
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

morceau("Ville", function(f)
	local ancres = {}
	for i, ilot in PLAN.ilots do
		-- Privilégier les façades vues depuis le parcours central et les commerces.
		local proche = #ilot.facades > 0 and ilot.genre ~= "Lointain"
			and (ilot.centre.Magnitude < 118 or ilot.genre == "Commerce" or i%5 == 0)
		immeuble(f, ilot, proche, ancres)
		if i%40 == 0 then task.wait() end
	end
	f:SetAttribute("Immeubles", #PLAN.ilots)
	local fils = dossier("Fils", f)
	local poses = 0
	for i, a in ancres do
		local cible, distance = nil, 32
		for j,b in ancres do
			local d = (b-a).Magnitude
			if j > i and d > 11 and d < distance then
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
	placer(nom, decor[nom])
end
do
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
	station("Forge", Vector3.new(3, 3.4, 10), P(-80, 1.7, 0))
	-- comptoir sous l'auvent, face à la place (ouest)
	station("Boutique", Vector3.new(3, 3.4, 10), P(96, 1.7, 2))
	stations.Boutique.Comptoir.Transparency = 1 -- habillé par le guichet du konbini (section 5)
	-- cabine de la balance, face à l'allée (vers la place)
	station("Dechetterie", Vector3.new(10, 3.4, 3), COMPTOIR_DECHETTERIE) -- guérite de la casse derrière (section 6)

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
	placer("Entrainement",ent)
	jeu.Parent = nexus
end

-- 10. Ambiance (appliquée côté client par Controllers/NexusDecor) ---------------------------
-- Attributs = propriétés de Lighting ; enfants = effets copiés dans Lighting (Clouds : Terrain).
-- Une propriété absente reprend sa valeur par défaut (NexusDecor, DEFAUTS).
-- 2026-12-17 (T2c.23) : crépuscule de 17 h 43 de la maquette Bas-Fonds validée (maquette/README.md,
-- captures maquette/docs/*Soir.jpg) : ciel bleu-sarcelle du skybox par défaut, brume rose-orangée
-- épaisse qui noie la ville au loin, soleil couchant orangé, rues sombres où les néons restent lisibles.
-- Pas d'Atmosphere : avec elle, FogStart/FogEnd ne comptent plus, et sa brume (teintée par le ciel)
-- ne rend ni les façades saumon du lointain ni le ciel bleu au-dessus (5 réglages essayés). Le brouillard
-- classique de la maquette les rend tels quels. Pas de nuages (ceux du skybox suffisent), pas de correction
-- de couleur. (Avant : nuit façon Blade Runner, ClockTime 0,5, brume bleue, Bloom 1,1.)
do
	local ambiance = Instance.new("Configuration")
	ambiance.Name = "Ambiance"
	ambiance:SetAttribute("ClockTime", 17.72)
	ambiance:SetAttribute("GeographicLatitude", 41.7333)
	ambiance:SetAttribute("Brightness", 2.3)
	ambiance:SetAttribute("ExposureCompensation", -0.32)
	ambiance:SetAttribute("Ambient", Color3.fromRGB(53, 45, 65))
	ambiance:SetAttribute("OutdoorAmbient", Color3.fromRGB(86, 83, 115))
	ambiance:SetAttribute("ColorShift_Top", Color3.fromRGB(255, 136, 68))
	ambiance:SetAttribute("ColorShift_Bottom", Color3.new(0, 0, 0))
	ambiance:SetAttribute("EnvironmentDiffuseScale", 0)
	ambiance:SetAttribute("EnvironmentSpecularScale", 0)
	ambiance:SetAttribute("FogColor", Color3.fromRGB(172, 113, 107))
	ambiance:SetAttribute("FogStart", 55)
	ambiance:SetAttribute("FogEnd", 530)
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.33
	bloom.Size = 26
	bloom.Threshold = 1
	bloom.Parent = ambiance
	-- ciel par défaut de Roblox (soleil couchant, nuages peints), comme dans la maquette
	local ciel = Instance.new("Sky")
	ciel.Parent = ambiance
	ambiance.Parent = nexus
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
		if p.Name == "Mur_Rdc" and p:IsDescendantOf(decor.Ville) then
			assert(math.abs(p.Size.Y - 7.68) < .02, "Échelle des façades différente de la maquette")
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

local n = 0
for _, d in nexus:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return "Nexus construit : " .. n .. " pièces"
