# Épée : reproduction de combat/epee.mp4 (travail en cours, branche feat/epee-reference)

Format des poses : celui de `SwordAnimations` (repère du parent, degrés, YXZ).

## Pose de départ (garde), comparée à l'image 0 de la vidéo : bonne correspondance
Torso = p(0, -0.15, 0, -8, -25, 0), Head = r(0, 15, 0),
Right Arm = r(-10, 20, 8), Left Arm = r(8, 45, -5),
Right Leg = r(20, -30, 3), Left Leg = r(-8, 45, -3)
(caméra de comparaison : à 35° vers l'avant-gauche du personnage, ~10 studs, hauteur du torse)

## Découpage de la boucle (2,93 s, 89 images à 30 i/s)
- Coup 1 = images 5-21 : pivot, épée levée verticale (8-11), sommet (13), coup (14), accroupi épée basse (15-21).
- Coup 2 = images 22-37 : armé (25-26), bras tendu (29), fin bras tendu épée basse sur le côté (30-37).
- Coup 3 = images 38-56 : épée levée puis armée derrière (40-46), face (47), coup accroupi (49-56). L'animation porte le pivot : couper le tour sur soi-même du CombatController.

## Fait
Les 12 poses clés (A : 10, 13, 14, 17 ; B : 25, 29, 31, 35 ; C : 40, 44, 47, 49) sont dans `SwordAnimations`.
Caméra de comparaison : h = 35° (devant-gauche) ; gauche de l'image = h -55, droite = h 125.
Pour une nouvelle pose : orienter chaque pièce par la direction de son bas et de son avant
(et, pour le bras droit, chercher la rotation qui met la lame dans la direction voulue),
puis convertir dans le format de `SwordAnimations`.
