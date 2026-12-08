# RIFTBORN : Références (vidéos d'exemple)

Les vidéos sont dans `Documents\Roblox\Riftborn-references\` (hors git). On peut les copier au plus près (poses, placements, rythme, effets) : c'est le choix du développeur (2026-12-07). Plus le résultat est proche de la référence, mieux c'est. On ne reprend pas le nom, les personnages ni l'interface d'un jeu existant.

Les trois références sont des animations **R6** (personnage en 6 blocs), comme le joueur et les ennemis de Riftborn (joueur passé en R6 avec T2b.9).

## Épée : `combat/epee.mp4` (15 s, animation de combo, rig R6)

- **Coups rapides et enchaînés** : environ 0,25 à 0,4 s par coup, sans temps mort entre eux.
- **Tout le corps bouge**, pas seulement le bras : le personnage pivote sur lui-même entre les coups (on le voit tour à tour de face, de dos et de profil), fléchit les jambes et se baisse beaucoup.
- **Directions variées** : coup horizontal, puis coup en diagonale vers le bas, puis coup par-dessus la tête. Jamais deux fois le même geste de suite.
- **Rythme de chaque coup** : petite préparation, coup très rapide (1 à 2 images à 12 i/s), puis un court arrêt de ~0,1 à 0,15 s sur la pose finale avant le coup suivant.
- **Traînée sombre (violette)** derrière la lame pendant les coups rapides.

Écart avec le jeu actuel : le combo utilise les animations de base de Roblox (`Slash`, `Lunge`), qui ne bougent que le bras.

## Effets d'épée : `combat/vfx-epee-tiktok.mp4` (14,6 s, vitrine d'effets, rig R6)

- **Grand croissant blanc** à chaque coup : épais, très lumineux, plus grand que le personnage, dans le plan du coup ; il apparaît d'un coup et s'efface en s'amincissant.
- **Anneaux de vent** fins et transparents autour du coup.
- **Au sol** : poussière ou fumée et ondes pendant les coups.
- La fin de la vidéo (boule verte, explosion) est un sort, pas l'épée : non repris.

## Course : `mouvement/course.mp4` (15 s, animation de course, rig R6)

- **Corps très penché vers l'avant** (~30 à 40°), tête en avant.
- **Bras pliés qui pompent fort** et genoux montés haut, avec de grandes foulées.
- **Cycle rapide** : environ 0,5 s pour deux pas.
- **Effet 2D de vent ou de poussière** en tourbillon autour des jambes, par moments (démarrage ou accélération).

## Roulade : `mouvement/roulade.mp4` (10 s, esquives dans plusieurs directions, rig R6)

- Passage vu de profil vers 3,8 s, relevé à 30 i/s : petit appel (~3 images), **plongeon** où le corps bascule à l'horizontale, bras tendus devant dans l'axe du corps, jambes tendues derrière, en l'air ~3 images ; puis mains et tête au sol, les jambes passent par-dessus ; demi-tour rapide en boule (~4 images) ; sortie assise, accroupi, relevé.
- Traînées blanches derrière le personnage pendant le plongeon et la boule (non reprises pour l'instant).

## Marche : `mouvement/marche.mp4` (4,5 s, animation de marche vue de face, rig R6)

- **Marche calme et souple** : environ 1 s pour deux pas.
- Les bras se balancent peu, le corps se dandine légèrement d'un côté à l'autre, et les jambes se croisent un peu.
