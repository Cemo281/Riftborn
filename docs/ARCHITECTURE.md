# RIFTBORN : Architecture

## 1. Principes

1. **Le serveur décide de tout** : dégâts, XP, drops, craft, or. Le client affiche et **envoie des demandes**.
2. **Le serveur ne fait jamais confiance au client** : il vérifie le type et la valeur de chaque argument, et limite la fréquence des demandes (`RateLimit`).
3. **Les données du jeu sont en config** (`src/shared/Data/`). Ajouter une arme = ajouter une entrée dans `Weapons.luau`.
4. **1 service = 1 responsabilité.** Seul `DataService` parle au DataStore.
5. **Le code passe par Rojo** (`src/`). La map, les modèles et les décors vivent dans la place Studio (construits avec le MCP ou à la main) et ne sont pas dans git : **pensez à sauvegarder la place**.

## 2. Arborescence (Rojo)

```
Riftborn/
├── default.project.json      -> dit à Rojo où va chaque dossier dans Studio
├── rokit.toml                -> version de Rojo utilisée (créé à la tâche T0.1)
├── docs/                     -> GDD, ROADMAP, TASKS, ARCHITECTURE, DECISIONS
└── src/
    ├── server/               -> ServerScriptService.Server (Script)
    │   ├── init.server.luau  -> point d'entrée : démarre les services
    │   ├── Services/
    │   ├── Enemies/
    │   │   └── Bosses/
    │   ├── Powers/
    │   └── Util/
    ├── client/               -> StarterPlayer.StarterPlayerScripts.Client (LocalScript)
    │   ├── init.client.luau  -> point d'entrée : démarre les controllers
    │   └── Controllers/
    └── shared/               -> ReplicatedStorage.Shared (Folder)
        ├── Remotes.luau
        ├── Types.luau
        └── Data/             -> toute la config du jeu
```

**Rappel Rojo :** un dossier qui contient `init.server.luau` devient un **Script** qui porte le nom du dossier ; ses autres fichiers deviennent des **ModuleScripts** enfants. Un fichier `.luau` simple devient un ModuleScript.

**Dans la place Studio (hors git) :**
- `Workspace.Nexus` : le hub (Forge, Portail)
- `Workspace.Arena` : l'Archipel Brisé, avec un dossier `SpawnPoints`
- `ServerStorage.EnemyModels` : les modèles d'ennemis (Toolbox, scripts retirés)
- `ServerStorage.WeaponModels` : les modèles 3D des armes

## 3. Modules

### Serveur (`src/server/`)
| Module | Rôle |
|---|---|
| `init.server.luau` | Démarre tous les services dans le bon ordre. |
| `Services/DataService` | Charge et sauvegarde les données des joueurs (seul accès au DataStore). |
| `Services/CombatService` | Valide les attaques (cooldown, portée) et applique tous les dégâts. |
| `Services/EnemyService` | Fait apparaître, suit et retire les ennemis. |
| `Services/WaveService` | Gère les états des vagues et la montée de la difficulté. |
| `Services/ProgressionService` | XP, niveaux, points de stats, effets des stats, remise à zéro. |
| `Services/LootService` | Tire au sort les drops (or, matériaux, plans) à la mort d'un ennemi. |
| `Services/InventoryService` | Matériaux, plans, armes possédées, équipement. |
| `Services/ForgeService` | Fabrication et amélioration des armes, déblocage dans le Codex. |
| `Services/PowerService` | Équipe et déclenche le pouvoir du joueur (Fruit ou Écho). |
| `Services/HubService` | Nexus et Portail : envoie le joueur dans l'arène et le ramène. |
| `Enemies/EnemyAI` | Comportement d'un ennemi normal : poursuivre et attaquer. |
| `Enemies/Bosses/Brisecoque` | Mini-boss : charge en ligne droite. |
| `Enemies/Bosses/CapitaineVortex` | Boss : aspiration puis onde de choc. |
| `Powers/FruitFeu` | Capacité du Fruit de Feu : boule de feu + brûlure. |
| `Powers/EchoGardien` | Capacité de l'Écho Gardien : esprit qui bloque une partie des coups. |
| `Util/RateLimit` | Limite le nombre de demandes par joueur et par seconde. |

### Client (`src/client/`)
| Module | Rôle |
|---|---|
| `init.client.luau` | Démarre tous les controllers. |
| `Controllers/CombatController` | Clic → demande d'attaque, animation de l'arme. |
| `Controllers/PowerController` | Touche E → demande de pouvoir, affichage du cooldown. |
| `Controllers/HudController` | Affiche PV, vague, XP, niveau, or. |
| `Controllers/EffectsController` | Nombres de dégâts, impacts, sons. |
| `Controllers/StatsController` | Écran de répartition des stats. |
| `Controllers/ForgeController` | Écran de la Forge (fabriquer, améliorer, équiper). |

### Partagé (`src/shared/`)
| Module | Rôle |
|---|---|
| `Remotes` | Crée (serveur) et récupère (client) tous les RemoteEvents, au même endroit. |
| `Types` | Types Luau partagés (données joueur, arme, ennemi…). |
| `Data/Weapons` | Armes : dégâts, portée, cooldown, rareté, recette, coût d'amélioration. |
| `Data/Enemies` | Ennemis et boss : PV, dégâts, vitesse, table de drops. |
| `Data/Waves` | Composition des vagues et formules de difficulté. |
| `Data/Fruits` | Fruits Primordiaux : dégâts, cooldown, effets. |
| `Data/Echoes` | Échos : capacité, cooldown, bonus par niveau. |
| `Data/Materials` | Liste des matériaux (Fer de faille, Cristal, Essence de boss). |
| `Data/Rarities` | Raretés : ordre, couleur, multiplicateur. |
| `Data/Progression` | Courbe d'XP, points par niveau, effet de chaque stat. |

## 4. Échanges client ↔ serveur (RemoteEvents)

```mermaid
flowchart LR
    subgraph Client
        CC[CombatController]
        PC[PowerController]
        SC[StatsController]
        FC[ForgeController]
        HUD[HudController /<br/>EffectsController]
    end
    subgraph Serveur
        CS[CombatService]
        PS[PowerService]
        PR[ProgressionService]
        FS[ForgeService]
        IS[InventoryService]
        HS[HubService]
        WS[WaveService]
        DS[DataService]
    end
    CC -- AttackRequest --> CS
    PC -- UsePower --> PS
    SC -- AllocateStat / ResetStats --> PR
    FC -- CraftWeapon / UpgradeWeapon --> FS
    FC -- EquipWeapon / EquipPower --> IS
    HUD -- EnterPortal --> HS
    DS -- PlayerDataChanged --> HUD
    WS -- WaveChanged --> HUD
    CS -- DamageDealt --> HUD
    IS -- LootPicked --> HUD
```

| Remote | Sens | Arguments | Vérifié par le serveur |
|---|---|---|---|
| `AttackRequest` | C → S | *(aucun)* | cooldown de l'arme, joueur vivant |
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
| `WaveChanged` | S → C | `wave: number, state: string` | – |
| `DamageDealt` | S → C | `position: Vector3, amount: number` | – |
| `LootPicked` | S → C | `items: {[string]: number}` | – |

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

- DataStore : `RiftbornPlayerData_v1`, clé : `player_<UserId>`
- Écriture avec `UpdateAsync` dans un `pcall`, à la sortie du joueur, toutes les 2 minutes et dans `game:BindToClose`.
- Le champ `version` permet de migrer les anciennes sauvegardes quand le schéma change.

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
        string id "cle dans Weapons.luau"
        number upgrade "0 a 10"
    }
```

Les identifiants (`Epee`, `FerDeFaille`, `Feu`…) sont des **clés de config** sans accents ni espaces. Le nom affiché (« Épée », « Fer de faille ») est dans le champ `displayName` de la config.
