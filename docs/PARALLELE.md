# RIFTBORN : Travail en parallèle

## Tour 2 : animations R6 (M2b)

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

Ouvre un onglet PowerShell dans le dossier `Riftborn`, lance `claude`, puis colle le message de son lot :

- **A** : `Charge le skill riftborn-dev. Tu es l'agent du lot A de docs/PARALLELE.md : crée ton worktree et ta branche feat/ennemis-boss, puis fais T2.5, T2.6 et T2.7 d'une traite. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **B** : `Charge le skill riftborn-dev. Tu es l'agent du lot B de docs/PARALLELE.md : crée ton worktree et ta branche feat/defaite-debug, puis fais T2.8 et T2.9 d'une traite. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **C** : `Charge le skill riftborn-dev. Tu es l'agent du lot C de docs/PARALLELE.md : crée ton worktree et ta branche feat/mouvement, puis fais T2b.5 et T2b.6 d'une traite. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **D** : `Charge le skill riftborn-dev. Tu es l'agent du lot D de docs/PARALLELE.md : crée ton worktree et ta branche feat/frappe, puis fais T2b.1 à T2b.4 d'une traite. Ne modifie que les fichiers de ton lot et respecte les contrats.`
- **E** : `Charge le skill riftborn-dev. Tu es l'agent du lot E de docs/PARALLELE.md : crée ton worktree et ta branche feat/impacts, puis fais T2b.7. Ne modifie que les fichiers de ton lot et respecte les contrats.`
