# RIFTBORN : Architecture

## 1. Principes

1. **Le serveur décide de tout** : dégâts, XP, drops, craft, or. Le client affiche et **envoie des demandes**.
2. **Le serveur ne fait jamais confiance au client** : il vérifie le type et la valeur de chaque argument, et limite la fréquence des demandes (`RateLimit`).
3. **Les données du jeu sont en config** (`ReplicatedStorage.Shared.Data`). Ajouter une arme = ajouter une entrée dans `Data.Weapons`.
4. **1 service = 1 responsabilité.** Seul `DataService` parle au DataStore.
5. **Le code vit dans `src/`, synchronisé par Rojo** (`default.project.json`, Rojo épinglé dans `rokit.toml`). git est la référence pour le code. Les fichiers de `src/` remplacent le code dans Studio : on ne modifie jamais un script directement dans Studio. Rojo ne gère que les 3 dossiers de code ci-dessous ; la map, les modèles (`ServerStorage`) et le reste de la place restent dans Studio, avec l'historique de versions comme filet de sécurité.

| Dossier | Dans Studio |
|---|---|
| `src/server/` | `ServerScriptService` |
| `src/shared/` | `ReplicatedStorage.Shared` |
| `src/client/` | `StarterPlayer.StarterPlayerScripts` |

Nommage : `Nom.luau` = ModuleScript, `Nom.server.luau` = Script, `Nom.client.luau` = LocalScript, un dossier = Folder.

## 2. Arborescence (dans Studio)

```
ServerScriptService
├── Main (Script)                 -> point d'entrée : démarre les services
├── Services/      (Folder)       -> CombatService, DataService, …
├── Enemies/       (Folder)       -> EnemyAI
│   └── Bosses/    (Folder)       -> Brisecoque, CapitaineVortex, Telegraph
├── Powers/        (Folder)       -> FruitFeu, EchoGardien
└── Util/          (Folder)       -> RateLimit

StarterPlayer.StarterPlayerScripts
├── Main (LocalScript)            -> point d'entrée : démarre les controllers
└── Controllers/   (Folder)       -> CombatController, HudController, …

ReplicatedStorage
└── Shared/        (Folder)
    ├── Remotes, Types (ModuleScripts)
    └── Data/      (Folder)       -> toute la config du jeu
```

Tous les fichiers des tableaux ci-dessous sont des **ModuleScripts**, sauf les deux `Main`.

**Autres éléments de la place :**
- `Workspace.Nexus` : le hub (Forge, Portail)
- `Workspace.VilleEnvahie` : la Ville envahie (map des vagues, en x = 2000). Place centrale (combat), 4 rues, 8 ruelles, `Jeu.SpawnPoints` (4 portails, un au bout de chaque rue), `Jeu.PlayerSpawn` (arrivée des joueurs), `Ambiance` (réglages de Lighting, appliqués dans `Lighting` de la place ; ses `Clouds` sont un modèle désactivé, la copie active est sous `Terrain`). Construite par `tools/map/ville_envahie.luau` (relancer = reconstruire à l'identique ; les détails des façades et des toits, et ceux des fissures, ont leur propre tirage aléatoire, donc les modifier ne déplace rien dans le plan). Fissures au sol : fente sombre, lueur au fond, bords cassés (matière du Terrain dessous). Faille du ciel : `Horizon.FailleCiel`, une image (asset 133954394856305, faite par `tools/faille_ciel_texture.py`) sur un SurfaceGui qui ignore la lumière de la scène ; `tools/map/ambiance.luau` applique ou retire son éclairage. C'est là que `WaveService` fait jouer les vagues (l'Archipel Brisé a été supprimé le 2026-12-08).
- `ServerStorage.DecorModels.Arbres` : 7 modèles d'arbres en MeshParts (Toolbox, asset 987080597, sans script), utilisés par `tools/map/ville_envahie.luau`
- `ServerStorage.DecorModels.Statue` : statue de pierre de la place (modèle Blender, asset 128848063695870 : MeshParts Socle, Statue, Vegetation), pivot au centre du bas, agrandie et posée par `tools/map/ville_envahie.luau`
- `Workspace.Enemies` : créé par `EnemyService`, contient les ennemis en jeu
- `ServerStorage.EnemyModels` : les modèles d'ennemis (Toolbox, scripts retirés)
- `ServerStorage.WeaponModels` : les modèles 3D des armes
- `ReplicatedStorage.VFX` : banque d'effets visuels (195 effets : particules, beams, trails, lumières, sons), tirée d'un pack gratuit vérifié et nettoyé par liste blanche (aucun script ; les boucles de démo sont retirées, c'est notre code qui fait `:Emit()`). Dans `ReplicatedStorage` pour que le client puisse cloner les effets. Noms d'origine gardés : renommer un effet (sans nom d'anime ni de jeu) quand on l'utilise vraiment. Le nettoyage refait par Lune : `deserializePlace`, liste blanche des classes, `serializeModel`.

## 3. Modules

### Serveur (`ServerScriptService`)
| Module | Rôle |
|---|---|
| `Main` | Démarre tous les services dans le bon ordre. |
| `Services/TravelService` | Départ en mission dans un serveur réservé, attente du groupe à l'arrivée, retour dans un Nexus public. Dans Studio, la mission se joue sur place, sauf avec l'attribut `TesterVoyages`. Écran côté joueur : `TravelController` (attribut `Voyage`). |
| `Services/DataService` | Charge et sauvegarde les données des joueurs (seul accès au DataStore). |
| `Services/CharacterService` | Fait apparaître les joueurs en R6 avec l'apparence de leur avatar (utilisé par `HubService` et `WaveService` à chaque apparition). |
| `Services/CombatService` | Valide les attaques (cooldown, portée) et applique tous les dégâts (aucun si le personnage a l'attribut `Invincible`). |
| `Services/MovementService` | Valide les esquives (cooldown) et rend le personnage invincible un court instant (attribut `Invincible`). |
| `Services/EnemyService` | Fait apparaître, suit et retire les ennemis ; choisit leur comportement (`behavior` de la config : module de `Bosses/`, sinon `EnemyAI`). |
| `Services/WaveService` | Joue une mission (une seule à la fois par serveur, pour le groupe parti d'un portail) : états des vagues, montée de la difficulté, défaite puis retour des joueurs au Nexus, réapparition des morts à la vague suivante ; commande de debug `/vague N` dans Studio (lance une mission à la vague N, ou y saute en pleine mission). |
| `Services/ProgressionService` | XP, niveaux, points de stats, effets des stats, remise à zéro. |
| `Services/LootService` | Tire au sort les drops (or, matériaux, plans) à la mort d'un ennemi. |
| `Services/InventoryService` | Matériaux, plans, armes possédées, équipement. |
| `Services/ForgeService` | Fabrication et amélioration des armes, déblocage dans le Codex. |
| `Services/PowerService` | Équipe et déclenche le pouvoir du joueur (Fruit ou Écho). |
| `Services/HubService` | Nexus : arrivée et réapparition au `Nexus.Jeu.PlayerSpawn` (`CharacterAutoLoads` coupé), chute dans le vide renvoyée au spawn sans mourir, attribut `Zone` du joueur (`Nexus` / `Mission`), portails de mission (attributs `Nom`, `Etat`, `Decompte`, `Joueurs`, `JoueursMax` ; départ du groupe du cercle à la fin du compte à rebours). |
| `Services/TrainingService` | Zone d'entraînement du Nexus : mannequins R6 qui ne meurent jamais, DPS des 5 dernières secondes au-dessus de chacun, mannequin sparring qui frappe lentement avec un signal (jamais mortel). |
| `Services/LaserService` | Lasers de la piste de dash : position suivie image par image, passage libre pendant une esquive, sinon faibles dégâts jamais mortels. |
| `Services/ChallengeService` | Défis du centre d'entraînement : départ, chrono, score et note, tout côté serveur. |
| `Services/RecordService` | Meilleurs scores des défis (un OrderedDataStore par défi) et classement sur le grand écran du centre. |
| `Enemies/EnemyAI` | Comportement d'un ennemi normal : poursuivre et attaquer le joueur de la mission (`Zone = "Mission"`) le plus proche (fonctions réutilisées par les boss). Tout droit si la voie est libre, sinon chemin calculé (PathfindingService) ; saute et recalcule s'il est bloqué. |
| `Enemies/Bosses/Brisecoque` | Mini-boss : charge en ligne droite. |
| `Enemies/Bosses/CapitaineVortex` | Boss : aspiration puis onde de choc. |
| `Enemies/Bosses/Telegraph` | Signaux visibles avant les attaques des boss (contour, ligne et disque au sol) et aides communes. |
| `Powers/FruitFeu` | Capacité du Fruit de Feu : boule de feu + brûlure. |
| `Powers/EchoGardien` | Capacité de l'Écho Gardien : esprit qui bloque une partie des coups. |
| `Util/RateLimit` | Limite le nombre de demandes par joueur et par seconde. |

### Client (`StarterPlayerScripts`)
| Module | Rôle |
|---|---|
| `Main` | Démarre tous les controllers. |
| `Controllers/CombatController` | Clic → demande d'attaque, animation de l'arme. |
| `Controllers/SwordAnimations` | Les 4 coups du combo d'épée et la garde (épée en main) : poses R6 (écrites par `tools/epee_coup.py`), lecture dans l'Animator ; déclenche les effets de lame. |
| `Controllers/FistCombat` | Combo à mains nues : animations publiées, traînée, éclat et sons de chaque coup (réglages dans `Data/Fists`), visibles sur tous les joueurs. |
| `Controllers/SlashEffects` | Effets d'un coup d'épée : grand croissant blanc, anneaux de vent, poussière et onde au sol. |
| `Controllers/PackEffects` | Effets repris de la banque `ReplicatedStorage.VFX` : copie, recolore aux couleurs de l'épée et lâche une bouffée (coup 3 : tranche montante ; coup 4 : choc au sol). |
| `Controllers/RunBlurController` | Flou de course : copies transparentes des bras et jambes aux instants précédents. **Coupé** (pas lancé par `Main`) : jugé moche, à retravailler. |
| `Controllers/MovementController` | Course (Shift, L3, bouton mobile) ; double saut ; esquive (Q, bouton mobile) : élan, demande au serveur, affichage du cooldown. |
| `Controllers/LocomotionAnimations` | Animations R6 de marche et de course : poses écrites en code, `build(nom)` construit la KeyframeSequence, lecture en priorité Movement par-dessus `Animate`. |
| `Controllers/NexusDecor` | Décor animé du Nexus (anneaux, cristaux, néons, hologrammes) et éclairage selon la zone du joueur (attribut `Zone`). |
| `Controllers/PowerController` | Touche E → demande de pouvoir, affichage du cooldown. |
| `Controllers/UiStyle` | Style commun des interfaces (bleu-violet, `docs/NEXUS.md` § 7.1) : couleurs, polices, cadres à coins coupés, boutons, grésillement, lignes de balayage, apparitions en glissé. Utilisé par tous les écrans. |
| `Controllers/FailleFont` | Écrit un titre avec la police sur mesure FAILLE : une ImageLabel par lettre, découpée dans deux planches publiées (lettres nettes et halo flou), ajustée au cadre comme TextScaled. Utilisé par `UiStyle.neon`. |
| `Controllers/FailleGlyphs` | Position des lettres de FAILLE sur les planches et identifiants des images. **Généré** par `tools/police_faille.py` (les identifiants sont gardés d'une génération à l'autre). |
| `Controllers/TitleController` | Écran titre à la connexion : RIFTBORN, bouton ENTRER (clic, Entrée, manette), caméra qui tourne autour du cristal du Nexus. Cache les autres interfaces tant qu'il est ouvert. |
| `Controllers/PortalController` | Panneaux holographiques au-dessus des portails (lus dans leurs attributs) et grand compte à rebours « Départ dans 7 » quand le joueur est dans le cercle. |
| `Controllers/StationController` | Invites (touche F) des comptoirs Boutique, Forge, Déchetterie et leurs fenêtres (onglets, « Bientôt disponible »). |
| `Controllers/HudController` | HUD des vagues (VAGUE 7, ennemis restants, boss, MISSION ÉCHOUÉE), caché au Nexus ; niveau, vie, XP et or ; barres de PV des ennemis. |
| `Controllers/ChallengeController` | Choix du défi à la borne, guidage vers le départ, chrono et score, note de fin. |
| `Controllers/EffectsController` | Nombres de dégâts, impacts, sons. |
| `Controllers/StatsController` | Écran de répartition des stats. |
| `Controllers/TabsController` | Onglets du joueur à gauche de l'écran : un clic ouvre ou ferme l'écran. |
| `Controllers/AlertsController` | Compteur de coups, lueur de vie basse, annonces de vague et de boss. |
| `Controllers/WeaponBarController` | Barre d'armes, à la place de celle de Roblox. |
| `Controllers/InputActions` | Touches de l'interface (Input Action System). |
| `Controllers/ForgeController` | Écran de la Forge (fabriquer, améliorer, équiper). |
| `Controllers/ScreenKit` | Pièces communes des écrans pleins (Stats, Forge) ; cache le reste de l'interface. |

### Partagé (`ReplicatedStorage.Shared`)
| Module | Rôle |
|---|---|
| `Remotes` | Crée (serveur) et récupère (client) tous les RemoteEvents, au même endroit. |
| `Types` | Types Luau partagés (données joueur, arme, ennemi…). |
| `Data/Weapons` | Armes : dégâts, portée, cooldown, rareté, recette, coût d'amélioration. |
| `Data/Enemies` | Ennemis et boss : PV, dégâts, vitesse, table de drops. |
| `Data/Missions` | Portails de mission : nom affiché, map, scellé ou non, compte à rebours (10 s), joueurs max (4). |
| `Data/Waves` | Durées, et `Waves.get(n)` : composition de la vague n (selon `firstWave` / `spawnWeight` des ennemis), boss, multiplicateurs de PV et de dégâts. |
| `Data/Fruits` | Fruits Primordiaux : dégâts, cooldown, effets. |
| `Data/Echoes` | Échos : capacité, cooldown, bonus par niveau. |
| `Data/Materials` | Liste des matériaux (Fer de faille, Cristal, Essence de boss). |
| `Data/Rarities` | Raretés : ordre, couleur, multiplicateur. |
| `Data/Progression` | Courbe d'XP, points par niveau, effet de chaque stat. |
| `Data/Movement` | Vitesses du joueur : marche (16) et course (24). |
| `Data/Animations` | IDs des animations R6 du joueur, une section par tâche (`Locomotion`, `Combat`, `Roll`). |
## 4. Échanges client ↔ serveur (RemoteEvents)

```mermaid
flowchart LR
    subgraph Client
        CC[CombatController]
        MC[MovementController]
        PC[PowerController]
        SC[StatsController]
        FC[ForgeController]
        HUD[HudController /<br/>EffectsController]
    end
    subgraph Serveur
        CS[CombatService]
        MS[MovementService]
        PS[PowerService]
        PR[ProgressionService]
        FS[ForgeService]
        IS[InventoryService]
        HS[HubService]
        WS[WaveService]
        DS[DataService]
    end
    CC -- AttackRequest --> CS
    MC -- DashRequest --> MS
    PC -- UsePower --> PS
    SC -- AllocateStat / ResetStats --> PR
    FC -- CraftWeapon / UpgradeWeapon --> FS
    FC -- EquipWeapon / EquipPower --> IS
    HUD -- EnterPortal --> HS
    DS -- PlayerDataChanged --> HUD
    WS -. attributs de vague .-> HUD
    CS -- DamageDealt --> HUD
    IS -- LootPicked --> HUD
```

| Remote | Sens | Arguments | Vérifié par le serveur |
|---|---|---|---|
| `AttackRequest` | C → S | *(aucun)* | cooldown de l'arme, joueur vivant |
| `DashRequest` | C → S | *(aucun)* | cooldown de l'esquive, joueur vivant |
| `UsePower` | C → S | `aim: Vector3` | type, distance raisonnable, cooldown |
| `AllocateStat` | C → S | `stat: string, amount: number` | stat connue, entier > 0, points disponibles |
| `ResetStats` | C → S | *(aucun)* | fréquence |
| `CraftWeapon` | C → S | `weaponId: string` | arme connue, plan possédé, matériaux suffisants, joueur au Nexus |
| `UpgradeWeapon` | C → S | `weaponUid: string` | arme possédée, niveau < 10, matériaux + or |
| `EquipWeapon` | C → S | `weaponUid: string` | arme possédée |
| `EquipPower` | C → S | `kind: string, id: string` | pouvoir connu et débloqué |
| `EnterPortal` | C → S | *(aucun)* | joueur au Nexus, près du Portail |
| `GetPlayerData` | C → S (RemoteFunction) | *(aucun)* | renvoie une copie des données |
| `PlayerDataChanged` | S → C | `data` (copie) | – |
| `DamageDealt` | S → C | `position: Vector3, amount: number, comboIndex: number?` (numéro du coup du combo, facultatif) | – |
| `LootPicked` | S → C | `items: {[string]: number}` | – |

**État de la partie :** pas de Remote. `WaveService` publie des attributs sur `ReplicatedStorage` (`WaveState`, `Wave`, `WaveEndsAt`, `EnemiesLeft`), copiés chez tous les clients, y compris ceux qui arrivent en cours de partie.

Exemple d'une attaque :

```mermaid
sequenceDiagram
    participant J as Joueur (client)
    participant C as CombatService (serveur)
    participant E as Ennemi
    J->>C: AttackRequest
    C->>C: cooldown OK ? joueur vivant ?
    C->>E: zone de frappe devant le joueur → dégâts (config)
    C-->>J: DamageDealt(position, montant)
    Note over J: affiche le nombre de dégâts
```

## 5. Données joueur sauvegardées (DataStore)

- DataStore : `Riftborn_v1`, clé : `Player_<UserId>` (format : `Types.PlayerData`).
- Lecture au `PlayerAdded` (`UpdateAsync`, `pcall`, 3 essais). Écriture avec `UpdateAsync` dans un `pcall`, à la sortie du joueur, toutes les 60 s si modifié et dans `game:BindToClose`.
- Lecture impossible (Studio sans accès aux API, panne) : données par défaut, jamais sauvegardées (on n'écrase pas une sauvegarde illisible).
- Verrou de session : le champ `session` de la sauvegarde dit quel serveur l'utilise. Posé à la lecture, retiré à la dernière écriture. Un autre serveur attend jusqu'à 30 s, puis prend la main ; l'ancien ne peut alors plus écrire.
- Sauvegarde d'une version plus récente que le jeu : données par défaut, jamais écrasée.
- Le champ `version` permet de migrer les anciennes sauvegardes quand le schéma change (`MIGRATIONS` dans `DataService`).
- Les autres services passent par `DataService.get` / `DataService.update` / `DataService.Loaded` ; chaque `update` envoie une copie au client (`PlayerDataChanged`).

```lua
{
    version = 1,

    -- Progression
    level = 1,
    xp = 0,
    gold = 0,
    statPoints = 0,                 -- points pas encore répartis
    stats = { Force = 0, Esprit = 0, Energie = 0, Vitalite = 0, Agilite = 0 },

    -- Inventaire
    materials = { FerDeFaille = 0, Cristal = 0, EssenceDeBoss = 0 },
    blueprints = { Katana = true },              -- plans possédés
    weapons = {                                  -- armes possédées, par identifiant unique
        ["w1"] = { id = "Epee", upgrade = 0 },   -- upgrade : 0 à 10
    },
    nextWeaponUid = 2,

    -- Équipement
    equipped = {
        weapon = "w1",                            -- uid d'une arme possédée
        power = { kind = "Fruit", id = "Feu" },   -- ou { kind = "Echo", id = "Gardien" }, ou nil
    },

    -- Collection
    codex = {
        weapons = { Epee = true },
        fruits = {},
        echoes = {},
    },

    -- Records
    bestWave = 0,
}
```

```mermaid
erDiagram
    PLAYER_DATA ||--|| STATS : a
    PLAYER_DATA ||--|| MATERIALS : possede
    PLAYER_DATA ||--o{ WEAPON : possede
    PLAYER_DATA ||--o{ BLUEPRINT : possede
    PLAYER_DATA ||--|| EQUIPPED : equipe
    PLAYER_DATA ||--|| CODEX : debloque
    EQUIPPED }o--|| WEAPON : "arme equipee"
    WEAPON {
        string uid
        string id "cle dans Data.Weapons"
        number upgrade "0 a 10"
    }
```

Les identifiants (`Epee`, `FerDeFaille`, `Feu`…) sont des **clés de config** sans accents ni espaces. Le nom affiché (« Épée », « Fer de faille ») est dans le champ `displayName` de la config.
