# RIFTBORN · Transmission Nexus

16 décembre 2026 · `map/nexus-layout-v2` depuis `738e1c5` (main propre).

## Reprise Claude Code · 17 décembre 2026

Maquette visuelle validée par l’utilisateur. La référence actuelle est l’étude 04 en fin de document.
Les consignes d’attente de validation des études précédentes sont historiques.
Depuis maquette/, extraire NexusBasFonds.zip dans un dossier vide pour ouvrir la version validée.
Les chemins des scripts de maquette et des captures sont relatifs à maquette/.
Les documents de conception et les scripts de production restent à la racine du dépôt.
Le fichier contient Workspace.BasFonds, ServerStorage.NexusBlockout et ServerStorage.DecorModels.Nexus.
Le générateur tools/map/bas_fonds.luau reconstruit la maquette dans cette copie locale.
Ne pas le lancer dans la place publiée. Le plan NEXUS_PLAN.png précède le changement
d’échelle et les ajouts de rue. Pour les dimensions finales, mesurer Workspace.BasFonds.

Conserver les rues étroites, les façades décalées, les ajouts en tôle, la densité des
immeubles en profondeur et le crépuscule. Comparer aux quatre captures *Soir.jpg.
L’intégration au jeu reste à faire. Voir les dépendances gameplay ci-dessous et vérifier
les réglages de lumière appliqués en jeu. La validation visuelle ne vaut pas accord de publication.

## Audit historique

Objectif en cours : proposer un urbanisme piéton et attendre la validation du blockout.
Les documents TASKS, ROADMAP, NEXUS, DECISIONS et PARALLELE restent les références historiques.
Pas de CLAUDE.md ni AGENTS.md trouvé. Conventions locales dans .claude/skills.
Rojo 7.7.1 synchronise uniquement src (serveur, client et Shared). Les générateurs
de tools/map sont lancés en Edit. Ne pas lancer nexus.luau pour tester la maquette.
VilleEnvahie reconstruit sa zone de Terrain et ambiance.luau touche Lighting.

État local initial vérifié par status, diffs, log et inspection des neuf worktrees.
Préserver le fichier non suivi tools/blender_dechetterie_blocs.py dans Riftborn-dechetterie.
Branches hors historique de main : feat/epee-reference, map/forge-integration (v4,
29e7c37), map/murs-retouche (v6, 54910da), map/nexus, map/nexus-ville et map/sol-pieton.
Références distantes locales uniquement. Un commit divergent peut déjà avoir un équivalent.
T2c.20 partiellement présent sur main malgré le suivi. Conserver v5 et arbitrer la forge
avant intégration. Aucun changement dans les autres worktrees.

## Dépendances à vérifier après validation

- Conserver Nexus.Jeu.PlayerSpawn et le dégagement de retour de HubService.
  TitleController déduit le cristal à 32 studs du spawn et orbite à rayon 90, hauteur 50.
  Prévoir une cible explicite et vérifier les occultations.
- Préserver Jeu.Portails.<id>.Zone et Panneau persistants, détection cylindrique
  par HubService, rattachement client PortalController et départ VilleEnvahie via WaveService.
- Jeu.Stations.<id>.Comptoir persistant, StationController à 10 studs sans ligne de vue.
  Tester les déclenchements derrière les murs. TrainingService attend Entrainement.Zone,
  Mannequins, quatre emplacements et Sparring.
- Conserver Nexus.Ambiance, les tags et attributs de NexusDecor et les pivots Blender.
  Dans immeuble remplacer la grille au pas de 17 et la direction versCentre par des
  normales de rue pour posePub et fouillisFacade. Conserver habillerMur, SurfaceAppearance,
  graine 11, plafond des lumières publicitaires et silhouettes simplifiées.
- Avant tout test dans la place partagée respecter le verrou tools/studio.ps1.
  Vérifier en Play R6, collisions, retours, invites, streaming, animations, triangles et FPS.

## Plan et blockout livrés · arrêt pour validation

16 décembre 2026. Même branche. [Plan coté](NEXUS_PLAN.png) et captures Studio
[survol](Aerienne.png), [départ](Depart.png), [avenue](Boulevard.png),
[venelle](Venelle.png), [usine](Fonderie.png), [marché](Marche.png).
Vieux centre décalé à l'est du boulevard, marché traversant, gare au nord, quais à
l'ouest et cours ouvrières au sud. La signalétique de couleur sert uniquement à la lecture
des volumes. La zone 600 × 600 est locale, X est, Z sud. Origine du jeu à conserver
plus tard (-2000, 100, 0). Les façades sont marquées par un trait blanc et un attribut.

Fichiers nouveaux en plus de ce document et des images :

- NexusBloc.project.json pour amorcer une place vide via Rojo. La maquette déjà
  sauvegardée est NexusBloc.rbxlx (locale, ignorée par Git). Sur une autre machine,
  lancer `rojo build NexusBloc.project.json -o NexusBloc.rbxlx` uniquement si absente.
- tools/map/plan_nexus.py contient les données. Python 3.13 et Pillow sous Windows.
  `python tools/map/plan_nexus.py` vérifie les emprises principales et cinq polylignes
  avec marge de deux studs, puis réécrit le plan PNG et la section PLAN du Luau.
- tools/map/nexus_blockout.luau autonome à exécuter dans la barre de commande en Edit
  dans cette place locale. ACTION reconstruire ou supprimer. Le script refuse une place
  publiée, Nexus ou un homonyme sans attribut. Aucun branchement gameplay.

Tests par StudioMCP local ciblé sur le fichier sans publication. Construction,
suppression et reconstruction vérifiées, 567 volumes. Témoin R6 4 × 5 × 1 retiré
après les captures. En Play sur la première passe, avatar R15 à 16 studs/s, spawn
vers (30, 3.25, 22), MoveTo vers (119, 1, 17) réussi en 5,56 s. Après ce test,
resserrement de la venelle et suppression de la rue parallèle au sud, captures refaites.
Trajets sur plan en studs et secondes de marche hors pente, sans chronométrage Play
supplémentaire : boutique 90 / 5,6, VilleEnvahie 184 / 11,5, forge 200 / 12,5,
entraînement 231 / 14,5, déchetterie 262 / 16,4. Course théorique à 24.

Prochaine action : attendre la validation visuelle. Revoir si nécessaire la régularité
des îlots périphériques, la vue frontale au départ et les débouchés au bord de carte.
Les chemins secondaires, escaliers et dégagements caméra restent à tester avec le
personnage du jeu. Pas de phase 4, fusion ou publication sans accord.

## Étude 03 · NexusDense.rbxlx
La place locale NexusBloc et les captures Studio ci-dessus conservent la version 02.
NEXUS_PLAN.png et nexus_blockout.luau suivent désormais la version 03.
Aperçu calculé du boulevard dans NexusDense.png. Quartier de 468 studs de côté,
trois rangs périphériques, réseau intérieur à 72 % en X et Z. Hauteurs conservées.
Trajets en studs dans le même ordre de vitesse croissante de distance
(boutique, gare, forge, cour, déchetterie) = 64, 132, 144, 167, 188.
Depuis la racine, python tools/map/plan_nexus.py puis python tools/map/export_dense.py
réécrit NexusDense.rbxlx depuis les données uniquement. Sauvegarder séparément les
retouches manuelles. Chargement Studio vérifié (926 volumes), Play à tester.

## Étude 04 · 17 décembre · NexusBasFonds.rbxlx
Copie locale habillée, sauvegardée dans Studio. Le modèle BasFonds est dans Workspace.
Pour reconstruire dans cette copie, lancer tools/map/bas_fonds.luau en Edit.
Dépend de ServerStorage.NexusBlockout et ServerStorage.DecorModels.Nexus.
Les modèles transférés pour la prévisualisation reprennent géométrie, pivots et textures,
sans reproduire toutes les propriétés des interfaces et collisions du jeu.
Crépuscule validé à 17 h 43 après passage à l’échelle 1,28. Captures RueSoir.jpg, ForgeSoir.jpg, MarcheSoir.jpg et HautSoir.jpg.
Échelle vérifiée en Play. Tracé principal encore rectiligne.
