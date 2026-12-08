# RIFTBORN : Travail en parallèle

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
