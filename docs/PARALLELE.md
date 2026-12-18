# RIFTBORN : Travail en parallèle


> T2c.29a — NEXUS traite la lumière dans tools/map/nexus.luau. HABITANTS et ENCEINTE préparent chacun leur fragment tools/map/refuge_habitants.luau et tools/map/refuge_enceinte.luau. Le coordinateur les intègre directement au générateur, vérifie Studio et tient les documents à jour.

> T2c.29b — Intégration du vieillissement dans tools/map/nexus.luau sur map/refuge.

> T2c.29c — Suite de Patine dans tools/map/nexus.luau sur map/refuge.

## Tour 10 : le Nexus « l'Éclair » (2026-12-18, en même temps que le tour 9)

Le développeur a choisi un nouveau plan, plus simple, pour qu'on ne se perde plus au Nexus : **l'Éclair** (tâches T2c.27 à T2c.29). Le plan Bas-Fonds du tour 8 est abandonné ; ses lieux et ses bâtiments Blender sont gardés et déplacés. Un seul agent (lot **N**, branche `map/nexus-eclair`, worktree `../Riftborn-eclair`) : il est le seul à toucher `tools/map/`, `docs/NEXUS.md` et la carte dans la place.

**Revu le 2026-12-18 (style Shibuya)** : un second agent, lot **K** (terminal IMMEUBLES, branche `map/kit-shibuya`, worktree `../Riftborn-kit-shibuya`), fait T2c.30 : le kit d'immeubles dans Blender, son import dans `ServerStorage.DecorModels.Nexus.KitShibuya` et sa sous-partie de `docs/NEXUS.md` § 8. Il ne touche pas à `tools/map/nexus.luau`. Le lot N fait T2c.28 (chemins, avec des volumes provisoires) puis pose le kit dès qu'il est livré, puis T2c.29. **Contrat du kit** : pivot en bas, au milieu, devant, −Z vers la rue ; tailles, ancres et types de pièces dans `Riftborn-modeles/nexus/kit-shibuya/modules.json` ; cotes du gabarit de T2c.28. K envoie « Kit livré » au lot N et au cerveau. Les lots S et X (tour 9) ne touchent qu'au code de `src/`, donc pas de conflit de fichiers ; le verrou Studio est partagé entre les trois.

---

## Tour 9 : M3 Progression (2026-12-18)

Le Nexus est reconstruit en même temps par le lot N (tour 10) : ne pas toucher `tools/map/`, `maquette/` ni `docs/NEXUS.md`. La passe locale v65 du 17/12 est rangée sur la branche `archive/nexus-v65-passe-locale`.

| Lot | Branche | Tâches | Fichiers du lot (les seuls qu'il modifie) | Studio |
|---|---|---|---|---|
| **S : Sauvegarde et HUD** | `feat/sauvegarde` | T3.1 → T3.2 → T3.3 | `DataService`, `HudController`, `EnemyAI`, `Main` serveur (ligne de DataService) | Moyen |
| **X : XP et stats** | `feat/progression` | T3.4 → T3.5 → T3.6 | `Data/Progression`, `Data/Enemies`, `Types` (bloc `EnemyConfig`), `ProgressionService`, `EnemyService`, `CombatService` (calcul des dégâts du joueur), `CharacterService`, `MovementController`, `MovementService`, `StatsController`, `Main` serveur et client (leurs lignes) | Moyen |

Prérequis déjà dans `main` : `Types.PlayerData` / `StatId` et les Remotes `PlayerDataChanged`, `AllocateStat`, `ResetStats`.

**Contrat `DataService` (S l'écrit, X ne fait que l'appeler)** :
```lua
DataService.get(player): PlayerData?            -- nil tant que les données ne sont pas chargées
DataService.update(player, fn: (PlayerData) -> ())  -- modifie, marque à sauvegarder, envoie PlayerDataChanged
DataService.Loaded: RBXScriptSignal              -- (player, data) une fois les données chargées
```
X code d'abord contre ce contrat (S est le plus court et arrive avant) ; si S n'est pas encore dans `main`, X écrit un faux `DataService` local pour ses tests, **sans le commiter**. `Main` serveur : `DataService.init()` juste après `Remotes.init()`, puis `ProgressionService.init()` après `CharacterService.init()` ; conflit éventuel d'une ligne à régler au rebase.

**Contrat `Zone`** : `EnemyAI` (S) ne cible que les joueurs dont l'attribut `Zone == "Mission"` ; les récompenses (X) vont aux joueurs dont `Zone == "Mission"` au moment de la mort de l'ennemi.

**Messages** : le développeur ne veut être dérangé que pour un vrai choix de jeu ; décide seul le reste selon `docs/GDD.md` et les chiffres de `TASKS.md`. Fin de lot : « Lot S fini » / « Lot X fini » au cerveau. Pas de publication de la place sans l'accord du développeur.

---
## Tour 8 : reconstruction du Nexus de zéro (2026-12-17)

Demande du développeur : ne pas importer la maquette, recréer le Nexus de zéro avec ce qu'elle nous apprend, et corriger ses défauts. Les lots U (T2c.22, code de jeu) et V (T2c.23, crépuscule) du tour 7 restent valables et passent dans `main`. Le lot T est remplacé par les 3 lots ci-dessous. DA : skill `da-riftborn`. Lecture : `maquette/README.md`, `maquette/docs/HANDOFF.md`, les 4 `*Soir.jpg`, `maquette/tools/map/*.luau` (pour comprendre, pas pour copier).

| Lot | Branche | Tâches | Fichiers du lot (les seuls qu'il modifie) | Studio |
|---|---|---|---|---|
| **P : Plan, rues, contrat** | `map/nexus-plan` | T2c.24 | `nexus.luau` **sections 0, 2, 9**, `tools/map/plan_nexus.py`, `docs/NEXUS.md` § 4 | Beaucoup |
| **I : Immeubles** | `map/nexus-immeubles` | T2c.25 | `nexus.luau` **sections 8, 11** | Moyen |
| **L : Lieux** | `map/nexus-lieux` | T2c.26 | `nexus.luau` **sections 1, 3 à 7** | Moyen |

La section 10 (Ambiance, crépuscule) vient du lot V : personne n'y touche. Les fonctions d'aide existantes en tête de `nexus.luau` ne sont pas modifiées ; une nouvelle aide va dans la section de son lot.

**Contrat `PLAN` (section 0, écrite par P ; I et L ne font que la lire).** Coordonnées relatives au centre `C = (-2000, 100, 0)`, déjà à l'échelle finale (×1,28 compris), X est, Z sud, sol à y = 0.
```lua
PLAN.rues    = { { nom = "Grand-Rue", points = { Vector2, ... }, largeur = 9, genre = "rue" | "venelle" | "escalier" | "place" }, ... }
PLAN.ilots   = { { centre = Vector2, taille = Vector2, angle = rad, genre = "Habitat" | "Commerce" | "Industrie" | "Lointain",
                   hauteur = { min, max }, facades = { Vector3 normale, ... } }, ... }  -- un îlot irrégulier = plusieurs rectangles
PLAN.lieux   = { Fontaine | Portes | Forge | Boutique | Casse | Entrainement = { centre = Vector3, angle = rad, emprise = Vector2 } }
PLAN.depart  = { spawn = Vector3, regard = Vector3, cible = Vector3, orbitRayon = n, orbitHauteur = n }
```
`angle` = sens de la façade principale (0 = vers −Z). Chaque lieu tient dans son `emprise` ; I ne construit rien dans une emprise de lieu ni sur une rue. P livre d'abord un `PLAN` provisoire (mêmes noms, positions approximatives) dès le début, pour que I et L codent contre lui.

**Défauts de la maquette à corriger** (relevés par le lot T et le cerveau) :
- Plan : damier rectiligne et îlots périphériques trop réguliers ; rues qui débouchent sur le vide au bord ; toit plein de la gare au-dessus des portails (portails et faille cachés de loin) ; raccourci qui traverse la casse ; cour d'entraînement 1,3 au-dessus du sol ; terrasses de la gare et des portes superposées ; spawn non vérifié ; îlot de l'usine resté en bloc.
- Rendu : fenêtres en aplats blancs ou bandes de couleur unie ; toits en dalles brunes ; brume si dense que la vue d'en haut est un aplat rose (réglé par V) ; aucune MaterialVariant ; fenêtres assombries à 61 % (trop éteintes la nuit) ; grand vide sombre devant la forge et le konbini.
- Code : lieux d'une ancienne version (forge sans PubToit ni RefletFut, déchetterie en blocs au lieu de KUZU YARD) ; dépendances propres à la maquette (`NexusBlockout`, `PreviewPivot`) ; variable globale mutée dans `immeuble()` ; seuils codés en dur dans `versRue` ; `ScaleTo` qui ne met pas à l'échelle les attributs d'animation en studs ; poteaux « Mannequin » et SpawnLocation collidables du blockout ; collisions sans CanQuery (les rayons du lot U les traversent) ; statue sans collision.
- Performance : le Nexus actuel tourne à 38-40 i/s, avec 11 993 instances, 209 k triangles et 1 121 draw calls ; la maquette avait 19 074 instances. Budget : 12 000 instances au plus, et pas moins d'i/s qu'aujourd'hui.

**Ordre** : P commence par le plan (section 0 + `plan_nexus.py` → PNG). Il envoie le PNG au cerveau, qui valide ou corrige, puis il pousse la section 0 seule dans `main` et prévient I et L (« PLAN dans main »). I et L codent d'abord contre le `PLAN` provisoire, puis font `git rebase origin/main` et génèrent. Chacun ramène son lot dans `main` quand il est testé ; le dernier fait la passe finale (génération complète, captures aux 4 cadrages, i/s) et prévient le cerveau. Pas de publication de la place sans l'accord du développeur.

**Messages** : le développeur est absent : décide seul selon la DA et la maquette ; pour un vrai blocage, écris au cerveau (`Maquette nexus-layout-v2`). Fin de lot : « Lot X fini » au cerveau avec le chemin des captures (`Riftborn-references/visuels/basfonds/<lot>/`).

---

## Tour 7 : intégration du Nexus Bas-Fonds (maquette validée, 2026-12-17)

Source : `maquette/` (README, `docs/HANDOFF.md`, captures `*Soir.jpg`, `tools/map/bas_fonds.luau`, `nexus_blockout.luau`). Pour lire la maquette : extraire `maquette/NexusBasFonds.zip` dans un dossier vide **hors du dépôt** (ex. `C:\Users\alice\Documents\Roblox\Riftborn-maquette\<lot>\`) et l'ouvrir dans un second Studio ; ne jamais la publier ni lancer ses scripts dans la place du jeu. DA : skill `da-riftborn`.

| Lot | Branche | Tâches | Fichiers du lot (les seuls qu'il modifie) | Studio |
|---|---|---|---|---|
| **T : Plan Bas-Fonds** | `map/nexus-basfonds` | T2c.21 | `tools/map/nexus.luau` (**toutes les sections sauf la 10**), place : `Workspace.Nexus` | Beaucoup (génération, Play) |
| **U : Contrat de jeu** | `feat/nexus-contrat` | T2c.22 | `Controllers/TitleController`, `StationController`, `PortalController`, `Services/HubService`, `TrainingService` | Moyen (Play) |
| **V : Crépuscule** | `map/nexus-crepuscule` | T2c.23 | `tools/map/nexus.luau` (**section 10 seulement**), `Controllers/NexusDecor`, `tools/map/ambiance.luau` | Moyen (Play, captures) |

**Contrats :**
- Noms inchangés : `Workspace.Nexus.Jeu.PlayerSpawn`, `Jeu.Portails.<id>.Zone` et `.Panneau` (Persistent), `Jeu.Stations.<id>.Comptoir` (Persistent), `Jeu.Entrainement.Zone`, `.Mannequins.Mannequin1..4` et `.Sparring`, `Nexus.Ambiance`, tags `NexusDecor`.
- **Nouveau repère (T → U)** : `Workspace.Nexus.Jeu.CibleCamera`, Part invisible, ancrée, sans collision ni requête, posée sur le point que l'écran titre regarde (la fontaine de la faille), attributs `OrbitRayon` et `OrbitHauteur` (nombres, en studs) choisis par T pour que l'orbite reste au-dessus des toits. U lit ce repère ; s'il manque, U garde l'ancien calcul (32 studs devant le spawn, rayon 90, hauteur 50).
- **Spawn (T → U)** : `PlayerSpawn` posé dans une rue dégagée d'au moins 12 × 12 studs, tourné vers la place ; T envoie sa position finale à U par SendMessage.
- **Section 10 (V seul)** : T ne touche pas à la section 10 et V ne touche à rien d'autre dans `nexus.luau`. Le premier qui ramène sa branche dans `main` passe ; l'autre fait `git rebase origin/main` (les sections ne se recouvrent pas).
- Pas de publication de la place : la validation visuelle ne vaut pas accord de publication. Le cerveau demande l'accord au développeur à la fin.

**Ordre** : les 3 tout de suite. U et V testent d'abord sur le Nexus actuel, puis refont leur test final sur le nouveau Nexus quand T est dans `main` (T prévient U et V par SendMessage : « Lot T dans main »). Verrou Studio : chacun le prend pour ses tests et le rend aussitôt.

**Messages** : le développeur est absent : ne t'arrête pas pour l'attendre, décide seul selon la DA et la maquette ; pour un vrai blocage, écris au cerveau (`Maquette nexus-layout-v2`). Quand ton lot est fini (testé, commité, ramené dans `main`), envoie « Lot X fini » au cerveau par SendMessage, avec le chemin de tes captures.

---

## Tour 6 : la forge, fonderie TETSU FORGE (lancé lot par lot, quand chaque agent du tour 5 a fini)

Design : `docs/NEXUS.md` § 5.3. DA : skill `da-riftborn`. Même mode autonome, mêmes règles de validation que le tour 5 (rendus dans `Riftborn-references/visuels/forge/rendus/<lot>/`, chemin envoyé au cerveau, on continue sans attendre).

| Lot | Session | Branche | Tâches | Fichiers du lot | Studio |
|---|---|---|---|---|---|
| **Q : Bâtiment de l'usine** | riftborn-15 (après N) | `map/forge-usine` | T2c.18 | `tools/blender_forge_usine.py`, place : `DecorModels.Nexus.Forge.Usine` | Court (import) |
| **R : Machines et enseignes** | riftborn-f9 (après P) | `map/forge-machines` | T2c.19 | `tools/blender_forge_machines.py`, `tools/blender_enseignes.py`, `tools/police_neon.py`, place : `DecorModels.Nexus.Forge.<Machine>` et `Enseigne_*` | Court (import) |
| **S : Intégration et animations** | riftborn-1c (après O) | `map/forge-integration` | T2c.20 | `tools/map/nexus.luau` (**section 4 seulement**), `Controllers/NexusDecor`, place : `Workspace.Nexus` | Beaucoup |

**Contrats :**
- Tout dans `ServerStorage.DecorModels.Nexus.Forge` (Folder). Pivots : convention du kit (bas, milieu, devant, −Z vers la rue, donc vers la place à l'est).
- **Ancres (Q → R, S)** : Attachments dans `Usine` nommés comme dans T2c.18. Q les annonce à R et S par SendMessage dès qu'elles sont fixées (positions et place libre autour), avant même l'import.
- **Parties mobiles (R → S)** : chaque machine qui bouge a ses parties séparées et nommées (`PontRoulant.Chariot`, `PontRoulant.Creuset`, `MarteauPilon.Tete`, `BrasRobot.Bras_1`, `Bras_2`, `Pince`) ; R envoie à S, avec la livraison, l'axe et l'amplitude de chaque mouvement.
- `Workspace.Nexus.Jeu.Stations.Forge.Comptoir` ne bouge pas.
- Néons : MeshParts à part en `Neon`. Orange `#FF7A2F` (métal en fusion, enseigne), ambre `#E8A05A`, cyan `#5CE1FF` (écrans, kana), violet `#8A3FFF` (réacteur seulement), rouge `#FF3B5C` (balise des cheminées seulement).
- Animations : côté client dans `NexusDecor`, rien au-delà de 250 studs, aucune dans le serveur.

**Messages** (envoyés par le cerveau quand l'agent a fini son lot du tour 5).

---

## Tour 5 : la boutique, konbini 24/7 RIFT-MART

Design : `docs/NEXUS.md` § 5.4. DA : skill `da-riftborn`. Image de référence du développeur : `C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\boutique\ref-rue-karaoke.jpg`. On en reprend l'ambiance et le principe (double trait de tube, enseigne suspendue, katakana verticaux, pictogramme), **jamais le lettrage ni les noms** (c'est un jeu existant).

| Lot | Branche | Tâches | Fichiers du lot (les seuls qu'il modifie) | Studio |
|---|---|---|---|---|
| **N : Police NÉON et enseignes** | `map/police-neon` | T2c.15 | `tools/police_neon.py`, `tools/blender_enseignes.py` (nouveaux), place : `DecorModels.Nexus.Boutique.Enseigne_Nom`, `Enseigne_Kana`, `Picto_Ramen` | Court (import) |
| **O : Bâtiment du konbini** | `map/konbini` | T2c.16 | `tools/blender_konbini.py` (nouveau), `tools/map/nexus.luau` (**section 5 seulement**), `Controllers/NexusDecor` (si besoin), place : `Workspace.Nexus`, `DecorModels.Nexus.Boutique.Konbini` | Beaucoup (pose, captures) |
| **P : Abords** | `map/konbini-abords` | T2c.17 | `tools/blender_konbini_abords.py` (nouveau), place : `DecorModels.Nexus.Boutique.Abords` | Court (import) |

**Contrats :**
- **Rangement** : tout va dans `ServerStorage.DecorModels.Nexus.Boutique` (Folder, créé par le premier qui en a besoin). Chaque lot ne touche qu'à ses propres modèles dedans.
- **Pivots** (convention du kit) : pivot en bas, au milieu, devant ; −Z vers la rue ; 1 unité Blender = 1 stud.
- **Ancres (O → N, P)** : le modèle `Konbini` contient des Attachments nommés `Ancre_EnseigneNom` (au-dessus de l'entrée), `Ancre_EnseigneKana` (angle de l'immeuble), `Ancre_Picto` (à côté de l'entrée). O pose `Enseigne_Nom`, `Enseigne_Kana` et `Picto_Ramen` en faisant coïncider leur pivot avec ces ancres, et les abords de P à la main dans la section 5 de `nexus.luau`. Tant qu'un modèle n'est pas livré, `nexus.luau` le saute sans erreur.
- **Tailles (N)** : `Enseigne_Nom` environ 26 × 4,5 studs, `Enseigne_Kana` environ 2,5 × 12 studs (6 caractères empilés), `Picto_Ramen` environ 4 × 4 studs. O laisse cette place libre.
- **Néons** : chaque tube lumineux est une MeshPart à part en `Neon` (pour le Bloom), nommée `Lettre_<n>` (enseignes) ou `Neon_<n>`. Les supports, électrodes, cadres et câbles sont des MeshParts en métal sombre. Rose `#FF4FD8`, cyan `#5CE1FF`, ambre `#E8A05A`. O met le tag `NexusGresille` sur une ou deux lettres.
- **Repère** : `Workspace.Nexus.Jeu.Stations.Boutique.Comptoir` ne bouge pas (O construit le guichet de nuit autour).
- **Légèreté** : compter les triangles avant l'export ; viser moins de 3 000 par enseigne, moins de 6 000 pour le bâtiment, moins de 800 par objet des abords.
- **Validation (mode autonome, le développeur est absent)** : on ne s'arrête jamais pour attendre le développeur. Chaque agent juge lui-même ses rendus contre la DA et les références (plusieurs angles), les range dans `Riftborn-references/visuels/boutique/rendus/<lot>/`, envoie le chemin au cerveau (`riftborn-34`) par SendMessage et **continue** sans attendre. Le cerveau regarde et renvoie des corrections si besoin ; elles passent avant la suite. Le développeur regardera tout à la fin.
- **Références** : `ref-rue-karaoke.jpg` et `ref-boutique-1..3.jpg` (même dossier), décrites dans `docs/NEXUS.md` § 5.4.

**Ordre** : les 3 tout de suite. N et P livrent leurs modèles dans la place, puis préviennent O par SendMessage (`Lot N : modèles livrés`) ; O les pose à la fin. O fait la passe finale (captures en Play).

**Messages** (communs aux 3 : le développeur est absent : ne t'arrête pas pour l'attendre, décide seul selon la DA, et pour un vrai blocage écris au cerveau ; quand ton lot est fini (testé, commité, ramené dans main), envoie « Lot X fini » au cerveau `riftborn-34` par SendMessage) :
- **N** : `Charge les skills riftborn-dev et da-riftborn. Tu es l'agent du lot N de docs/PARALLELE.md (tour 5) : crée ton worktree et ta branche map/police-neon, puis fais T2c.15. Regarde d'abord les 4 images de référence, puis dessine la police NÉON (double trait de tube) dans tools/police_neon.py, sur le modèle de tools/police_faille.py. Rends la planche (24/7 RIFT-MART, l'alphabet, リフトマート), juge-la, envoie son chemin au cerveau et continue. Ensuite, fais les tubes 3D des deux enseignes et du pictogramme ramen (dessin au trait), envoie les rendus au cerveau, importe-les et préviens l'agent O (session riftborn-1c) par SendMessage. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **O** : `Charge les skills riftborn-dev et da-riftborn. Tu es l'agent du lot O de docs/PARALLELE.md (tour 5) : crée ton worktree et ta branche map/konbini, puis fais T2c.16. Regarde d'abord les 4 images de référence et la boutique actuelle en Studio. Modélise le konbini dans Blender (bâtiment empilé, bandeau lumineux, réutilise le kit d'immeubles), envoie les rendus au cerveau et continue : remplace les conteneurs dans la section 5 de tools/map/nexus.luau, avec les ancres du contrat. Quand N et P ont livré (ils te préviennent), pose leurs modèles, fais des captures en Play, envoie-les au cerveau et ramène ta branche dans main. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **P** : `Charge les skills riftborn-dev et da-riftborn. Tu es l'agent du lot P de docs/PARALLELE.md (tour 5) : crée ton worktree et ta branche map/konbini-abords, puis fais T2c.17. Regarde d'abord les 4 images de référence. Modélise les abords du konbini dans Blender (y compris guirlandes d'ampoules et tabourets), envoie les rendus au cerveau et continue : importe-les dans DecorModels.Nexus.Boutique.Abords et préviens l'agent O (session riftborn-1c) par SendMessage. Ne modifie que les fichiers de ton lot et respecte les contrats.`

---

## Tour 4 : le Nexus (hub)

Prérequis déjà fait sur `main` : le module `Controllers/NexusDecor` (vide) existe et `Main` client le lance déjà. Le lot K n'a donc pas à toucher `Main`.

| Lot | Branche | Tâches | Fichiers du lot (les seuls qu'il modifie) | Studio |
|---|---|---|---|---|
| **K : Map du Nexus** | `map/nexus` | T2c.1 → T2c.2, puis passes Blender T2c.9 → T2c.14 | `tools/map/nexus.luau` (nouveau), `Controllers/NexusDecor`, place : `Workspace.Nexus` et `ServerStorage.DecorModels.Nexus`, Blender | Beaucoup (construction, captures) |
| **L : Missions et entraînement** | `feat/portails-mission` | T2c.3 → T2c.4 → T2c.5 (T2.11 déjà faite) | `WaveService`, `HubService`, `TrainingService` (nouveau), `Data/Missions` (nouveau), `Main` serveur, `Remotes`, `EnemyAI` (cible seulement), `CombatService` (cibles seulement) | Tests moyens |
| **M : Interface** | `ui/nexus-bleu` | T2c.6 → T2c.7 → T2c.8 | `Controllers/UiStyle`, `TitleController`, `PortalController`, `StationController` (nouveaux), `HudController`, `Main` client | Tests courts + captures |

Le tour 3 n'a jamais été lancé : I (ville) et J (interface) sont repris ici, avec le Nexus. La roulade (H, T2b.12) est reportée à un prochain tour.

**Contrats :**
- **Repères (K → L, M)** : K crée et sauvegarde dans la place, **en premier**, le plan en blocs simples avec ces noms exacts. Ensuite, il peut tout détailler, mais sans les renommer ni les déplacer sans prévenir.
  - `Workspace.Nexus.Jeu.PlayerSpawn` : Part ancrée, invisible, sans collision, tournée vers la place.
  - `Workspace.Nexus.Jeu.Portails.<id>` : un Model par mission (`VilleEnvahie`, `NeoShibuya`, `TempleGele`, `CoeurDeLaFaille`), qui contient `Zone` (Part cylindre d'environ 16 studs de diamètre, invisible, sans collision, `CanQuery` vrai : le cercle du groupe) et `Panneau` (Part où M pose son affichage).
  - `Workspace.Nexus.Jeu.Stations.<id>` : `Boutique`, `Forge`, `Dechetterie`, chacun avec une Part `Comptoir` (où M pose l'invite).
  - `Workspace.Nexus.Jeu.Entrainement.Mannequins` : Folder de Parts (emplacements des mannequins, face vers l'allée) ; `Workspace.Nexus.Jeu.Entrainement.Zone` : Part qui couvre la zone.
  - `Workspace.Nexus.Ambiance` : même format que `VilleEnvahie.Ambiance`.
- **Zone du joueur (L → K, M)** : L met l'attribut `Zone` sur le joueur (`Player`) : `"Nexus"` ou `"Mission"`. K s'en sert pour l'éclairage, M pour cacher ou montrer le HUD des vagues. Sans attribut = `"Nexus"`.
- **Éclairage (K)** : appliqué **côté client** par `NexusDecor`, plus jamais par le serveur (des joueurs peuvent être au Nexus pendant que d'autres sont en mission). L n'applique aucun éclairage.
- **État des portails (L → M)** : L écrit ces attributs sur chaque Model de portail : `Nom` (texte affiché), `Etat` (`"Libre"`, `"Decompte"`, `"EnMission"` ou `"Scelle"`), `Decompte` (secondes restantes), `Joueurs` (nombre dans le cercle). M les lit seulement. Avant que L soit dans `main`, M les pose à la main pour tester.
- **WaveState** : les attributs de `ReplicatedStorage` gardent leurs valeurs. `Attente` = aucune mission en cours.
- **Touche** : les invites des stands utilisent F (E est réservée au pouvoir).

**Ordre** : les 3 tout de suite. K pose d'abord le plan et les repères, sauvegarde la place, puis rend Studio aussitôt : L et M en ont besoin pour leurs tests. T2.11 (vagues dans la ville) et le lot M (interface) sont déjà dans `main`. Quand L est dans `main`, M refait un test complet des panneaux de portail avec un vrai départ.

**Messages :**
- **K** : `Charge le skill riftborn-dev. Tu es l'agent du lot K de docs/PARALLELE.md (tour 4) : crée ton worktree et ta branche map/nexus, puis fais T2c.1 et T2c.2 d'une traite : la maquette. Pose d'abord le plan en blocs simples avec tous les repères du contrat, sauvegarde la place et rends Studio, puis détaille. Ensuite, enchaîne les passes Blender T2c.9 à T2c.14 (docs/NEXUS.md § 8), une à la fois : montre-moi les rendus Blender et attends ma validation avant d'intégrer et de passer à la suivante. Suis le design de docs/NEXUS.md (plan, zones, palette, éclairage, tags d'animation). Montre-moi des captures de chaque zone avant de finir. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **L** : `Charge le skill riftborn-dev. Tu es l'agent du lot L de docs/PARALLELE.md (tour 4) : crée ton worktree et ta branche feat/portails-mission, puis fais T2c.3, T2c.4 et T2c.5 d'une traite (lis docs/NEXUS.md pour le plan et la zone d'entraînement ; T2.11 est déjà faite, EnemyAI suit maintenant un chemin calculé). Si Workspace.Nexus n'existe pas encore dans la place, attends que le lot K l'ait posé. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **M** : `Charge le skill riftborn-dev. Tu es l'agent du lot M de docs/PARALLELE.md (tour 4) : crée ton worktree et ta branche ui/nexus-bleu, puis fais T2c.6, T2c.7 et T2c.8 d'une traite. Suis la section Interface de docs/NEXUS.md (bleu-violet, HUD aussi simple qu'aujourd'hui). Montre-moi des captures de l'écran titre, du HUD, d'un panneau de portail et d'une fenêtre de stand avant de finir. Ne modifie que les fichiers de ton lot et respecte les contrats.`

---

## Tour 3 : la ville, le bouton « Démarrer » et le style d'interface (jamais lancé, remplacé par le tour 4)

Prérequis déjà fait sur `main` : le Remote `StartGame` est dans `Remotes` (aucun lot ne touche à ce fichier).

| Lot | Branche | Tâches | Fichiers du lot (les seuls qu'il modifie) | Studio |
|---|---|---|---|---|
| **H : Roulade** | `feat/roulade` | T2b.12 | `MovementController` (esquive seulement), `Data/Animations` (section `Roll`), nouveaux modules de son choix | Tests moyens + publication d'animation |
| **I : Partie dans la ville** | `feat/ville-demarrer` | T2.11 → T2.12 | `WaveService`, `Main` serveur, place : `VilleEnvahie` (lecture seulement, sauf repères manquants dans `VilleEnvahie.Jeu`) | Tests moyens |
| **J : Interface** | `ui/style-menu` | T2.13 | `Controllers/UiStyle` (nouveau), `Controllers/MenuController` (nouveau), `HudController`, `Main` client | Tests courts + captures |

**Contrats :**
- **État de la partie (I → J)** : l'attribut `WaveState` de `ReplicatedStorage` garde ses valeurs (`Attente`, `Pause`, `Combat`, `Defaite`…). Le menu s'affiche en `Attente`. Si I ajoute un état, il l'ajoute sans renommer les autres.
- **Démarrer (J → I)** : le client fait `StartGame:FireServer()` sans argument. Le serveur décide seul (ignore la demande hors `Attente`).
- **Caméra (J)** : la caméra du menu vise le centre de la place, lu dans `VilleEnvahie.Jeu.PlayerSpawn`. Elle redevient `Custom` quand le menu disparaît.
- J peut tester son menu avant que I soit dans `main` : sans I, la partie démarre encore seule, donc le menu disparaît aussitôt. Pour le tester, J force l'affichage (ex. variable de test), puis refait un test complet après I.

**Ordre** : les 3 tout de suite. I est court : quand il a fini et qu'il est dans `main`, J fait son test complet (clic → vague 1 → défaite → retour au menu).

**Messages :**
- **H** : `Charge le skill riftborn-dev. Tu es l'agent du lot H de docs/PARALLELE.md (tour 3) : crée ton worktree et ta branche feat/roulade, puis fais T2b.12. Lis docs/REFERENCES.md. Ne modifie que les fichiers de ton lot.`
- **I** : `Charge le skill riftborn-dev. Tu es l'agent du lot I de docs/PARALLELE.md (tour 3) : crée ton worktree et ta branche feat/ville-demarrer, puis fais T2.11 et T2.12 d'une traite. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **J** : `Charge le skill riftborn-dev. Tu es l'agent du lot J de docs/PARALLELE.md (tour 3) : crée ton worktree et ta branche ui/style-menu, puis fais T2.13. Montre-moi des captures du menu et du HUD avant de finir. Ne modifie que les fichiers de ton lot et respecte les contrats.`

---

## Tour 2 : animations R6 (M2b) (F et G faits, H reporté au tour 3)

**Avant de lancer les agents :** T2b.9 (passage en R6) doit être fait et vérifié.

| Lot | Branche | Tâche | Fichiers du lot (les seuls qu'il modifie) | Quand |
|---|---|---|---|---|
| **F : Déplacement** | `feat/marche-course` | T2b.10 (marche + course + sprint) | `MovementController` (course seulement), `Data/Animations` (section `Locomotion`), nouveaux modules de son choix | Tout de suite |
| **G : Combat** | `feat/anim-combat` | T2b.11 (3 coups + traînée) | `CombatController`, `Data/Animations` (section `Combat`), nouveaux modules de son choix | Tout de suite |
| **H : Roulade** | `feat/roulade` | T2b.12 | `MovementController` (esquive seulement), `Data/Animations` (section `Roll`) | **Après** que F est ramené dans `main` |

Marche et course forment un seul lot : ce sont deux animations du même système (`Animate`), avec la même touche de course.

**Contrats :**
- Chaque lot n'écrit que dans **sa section** de `Data/Animations`. Une valeur `""` signifie que l'animation n'est pas encore publiée, et le code garde l'animation de Roblox.
- Le code qui charge et joue une animation (construction de la `KeyframeSequence`, publication) : F et G le font **chacun dans leur propre module** (ex. `Controllers/LocomotionAnimations`, `Controllers/SwordAnimations`). On fusionnera plus tard si c'est utile.
- La publication d'une animation peut demander une action de l'utilisateur (« Save to Roblox »). Dans ce cas, regrouper les demandes, pour ne pas le déranger 3 fois.

**Messages :**
- **F** : `Charge le skill riftborn-dev. Tu es l'agent du lot F de docs/PARALLELE.md (tour 2) : crée ton worktree et ta branche feat/marche-course, puis fais T2b.10. Lis docs/REFERENCES.md et regarde les vidéos de mouvement. Ne modifie que les fichiers de ton lot.`
- **G** : `Charge le skill riftborn-dev. Tu es l'agent du lot G de docs/PARALLELE.md (tour 2) : crée ton worktree et ta branche feat/anim-combat, puis fais T2b.11. Lis docs/REFERENCES.md et regarde la vidéo d'épée. Ne modifie que les fichiers de ton lot.`
- **H** (après F) : `Charge le skill riftborn-dev. Tu es l'agent du lot H de docs/PARALLELE.md (tour 2) : crée ton worktree et ta branche feat/roulade, puis fais T2b.12. Lis docs/REFERENCES.md. Ne modifie que les fichiers de ton lot.`

---

## Tour 1 : M2 + M2b (terminé)

Chaque lot = **1 agent = 1 branche**. Les lots ne modifient pas les mêmes fichiers, donc ils peuvent tourner en même temps.
Les règles (worktree, ports Rojo, retour dans `main`) sont dans le skill `riftborn-dev`, section « Travail en parallèle ».

M2 n'est pas fini, mais M2b peut avancer en même temps : il touche d'autres fichiers.

## Les lots

| Lot | Branche | Tâches | Fichiers du lot (les seuls qu'il modifie) | Studio |
|---|---|---|---|---|
| **A : Ennemis et boss** | `feat/ennemis-boss` | T2.5 → T2.6 → T2.7 | `Data/Enemies`, `Types` (bloc `EnemyConfig`), `EnemyService`, `EnemyAI`, `Enemies/Bosses/*`, place : `ServerStorage.EnemyModels` | Beaucoup de tests + modèles Toolbox |
| **B : Partie** | `feat/defaite-debug` | T2.8 → T2.9 | `WaveService` | Tests courts |
| **C : Mouvement** | `feat/mouvement` | T2b.5 → T2b.6 | `MovementController` (nouveau), `MovementService` (nouveau), `Remotes`, `Main` serveur et client, `CombatService` (fonction `damageHumanoid` seulement) | Tests moyens |
| **D : Frappe** | `feat/frappe` | T2b.1 → T2b.2 → T2b.3 → T2b.4 | `CombatService` (tout sauf `damageHumanoid`), `CombatController`, `Data/Weapons`, `Types` (bloc `WeaponConfig`) | Beaucoup de tests + animations |
| **E : Impacts** | `feat/impacts` | T2b.7 | `EffectsController` | Tests courts |

Les nouveaux scripts sont ajoutés à `docs/ARCHITECTURE.md` par le lot qui les crée.

## Contrats entre lots

Ce sur quoi les lots se mettent d'accord à l'avance, pour ne pas s'attendre :

- **Invincibilité (C → tous)** : pendant l'esquive, le personnage a l'attribut `Invincible = true`. `CombatService.damageHumanoid` ne fait rien dans ce cas. Les boss (lot A) passent tous par `damageHumanoid`, ils en profitent sans rien changer.
- **Dégâts affichés (D → E)** : le Remote `DamageDealt(position, damage)` garde cette forme. Le lot E s'appuie dessus. Si D veut ajouter une info (ex. numéro du coup), il l'ajoute **à la fin** et en option.
- **Boss (A)** : `EnemyService` choisit le comportement d'un ennemi d'après sa config (`EnemyAI` par défaut, module de `Bosses/` pour un boss). Seul le lot A touche à `EnemyService` et `EnemyAI`.
- **Recul (D)** : appliqué par le serveur sur la racine de l'ennemi. La sensibilité de chaque ennemi se lit dans le champ facultatif `knockbackResistance` de `EnemyConfig` (déjà dans `Types` : 0 = recule normalement, 1 = ne recule pas). Le lot D le lit, le lot A le remplit pour ses boss.

## Ordre conseillé

Il n'y a qu'un Studio : un seul lot teste à la fois, grâce au verrou de `tools/studio.ps1` (voir le skill). Studio reste toujours connecté au port 34872 : les agents se le passent sans que le développeur ait à intervenir. Au-delà de 3 agents, ils passent leur temps à attendre Studio.

1. **Tout de suite : A, C, D** (les plus gros).
2. **Dès qu'un agent a fini : B, puis E** (petits et rapides).
3. **À la fin, une seule session** sur `main` : T2.10 (équilibrage des vagues) puis T2b.8 (ton test du ressenti). Ces deux tâches ont besoin de tout le reste.

## Fenêtre Rojo

La fenêtre « Rojo Studio (34872) - ne pas fermer » doit rester ouverte. Si elle est fermée (redémarrage du PC…), la relancer : ouvrir PowerShell dans `Documents\Roblox\Riftborn-studio`, taper `rojo serve --port 34872`, puis reconnecter Studio au port 34872.

## Message à donner à chaque agent

Ouvre un onglet PowerShell dans le dossier `Riftborn`, lance l’agent, puis colle le message de son lot :

- **A** : `Charge le skill riftborn-dev. Tu es l'agent du lot A de docs/PARALLELE.md : crée ton worktree et ta branche feat/ennemis-boss, puis fais T2.5, T2.6 et T2.7 d'une traite. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **B** : `Charge le skill riftborn-dev. Tu es l'agent du lot B de docs/PARALLELE.md : crée ton worktree et ta branche feat/defaite-debug, puis fais T2.8 et T2.9 d'une traite. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **C** : `Charge le skill riftborn-dev. Tu es l'agent du lot C de docs/PARALLELE.md : crée ton worktree et ta branche feat/mouvement, puis fais T2b.5 et T2b.6 d'une traite. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **D** : `Charge le skill riftborn-dev. Tu es l'agent du lot D de docs/PARALLELE.md : crée ton worktree et ta branche feat/frappe, puis fais T2b.1 à T2b.4 d'une traite. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **E** : `Charge le skill riftborn-dev. Tu es l'agent du lot E de docs/PARALLELE.md : crée ton worktree et ta branche feat/impacts, puis fais T2b.7. Ne modifie que les fichiers de ton lot et respecte les contrats.`

## T2c.29d — Shibuya après les incendies

NEXUS (map/asphalte), HABITANTS (map/affiches) et IMMEUBLES (map/incendie) préparent chacun un fragment local tools/map/refuge_<nom de branche sans préfixe>.luau. Le coordinateur (map/neons) assemble les blocs après Patine dans tools/map/nexus.luau, vérifie Studio et tient les documents à jour.

> T2c.29e — NEXUS (map/asphalte, nuit.luau), HABITANTS (map/affiches, tetsu.luau), IMMEUBLES (map/incendie, lettres_neon.luau). Fragments locaux de tools/map intégrés dans tools/map/nexus.luau et documentation par map/neons.
