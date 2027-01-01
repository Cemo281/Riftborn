# RIFTBORN : Roadmap


> T2c.29a — Premier témoin du dernier refuge testé en R6 le 18 décembre. Restent la validation artistique, les parcours complets et la mesure de performance.

> T2c.29b — Première passe de vieillissement des façades vérifiée en R6.

> T2c.29c — Essai de béton vieilli et de lierre courbe contrôlé en R6.

## Avancement

| Jalon | Nom | Statut | Tâches faites |
|---|---|---|---|
| M0 | Setup | ✅ | 3 / 3 |
| M1 | Combat de base | ✅ | 9 / 9 |
| M2 | Vagues | 🟨 | 10 / 11 |
| M2b | Sensations de combat | 🟨 | 11 / 12 |
| M2c | Le Nexus (hub) | 🟨 | 21 / 30 |
| M3 | Progression | ✅ | 7 / 7 |
| M4 | Forge | ⬜ | – |
| M5 | Pouvoirs | ⬜ | – |
| M6 | Hub et polish (**MVP**) | ⬜ | – |

Légende : ⬜ pas commencé · 🟨 en cours · ✅ terminé

## Ordre et dépendances

```mermaid
flowchart LR
    M0[M0 Setup] --> M1[M1 Combat de base]
    M1 --> M2[M2 Vagues]
    M2 --> M2b[M2b Sensations<br/>de combat]
    M2 --> M2c[M2c Nexus<br/>hub]
    M2b --> M3[M3 Progression<br/>+ sauvegarde]
    M2c --> M3
    M3 --> M4[M4 Forge]
    M3 --> M5[M5 Pouvoirs]
    M4 --> M6[M6 Hub + polish<br/>= MVP]
    M5 --> M6
```

M4 et M5 dépendent tous les deux de M3 (ils ont besoin des stats et de la sauvegarde), mais pas l'un de l'autre. On peut donc les faire dans n'importe quel ordre.

### Calendrier indicatif
Hypothèse : environ 1 h à 2 h de travail par jour. C'est une estimation, on l'ajustera à la fin de chaque jalon.

```mermaid
gantt
    title RIFTBORN : planning indicatif du MVP
    dateFormat YYYY-MM-DD
    axisFormat %d/%m
    section Fondations
    M0 Setup              :m0, 2026-12-08, 1d
    M1 Combat de base     :m1, after m0, 7d
    section Boucle
    M2 Vagues             :m2, after m1, 7d
    M2b Sensations combat :m2b, after m2, 5d
    M3 Progression        :m3, after m2b, 6d
    section Systèmes
    M4 Forge              :m4, after m3, 8d
    M5 Pouvoirs           :m5, after m4, 7d
    section MVP
    M6 Hub et polish      :m6, after m5, 8d
```

---

## M0 : Setup ✅
**Objectif :** avoir une structure de scripts propre dans Studio, écrite via le MCP, et une doc versionnée avec git.

**Contenu :** structure des scripts dans Studio, messages de démarrage, Baseplate de test, sauvegarde de la place.

**C'est fini quand…**
- `ServerScriptService.Main`, `StarterPlayerScripts.Main` et `ReplicatedStorage.Shared` apparaissent dans l'Explorer ;
- en mode Play, l'Output affiche `[Riftborn] Serveur démarré` et `[Riftborn] Client démarré`, sans erreur ;
- la place est sauvegardée (nouvelle version dans l'historique).

**Ce que je peux jouer :** rien de nouveau, une Baseplate. Mais la base est prête.

---

## M1 : Combat de base ✅
**Objectif :** frapper un ennemi simple avec une arme, et se faire frapper par lui.

**Contenu :** config des armes et des ennemis, Remotes, attaque côté client → validation et dégâts côté serveur, un ennemi (modèle Toolbox) qui poursuit et attaque, PV, mort, réapparition, barre de PV simple.

**C'est fini quand…**
- un clic fait une attaque avec l'Épée, et un ennemi à portée perd des PV (visible dans l'Output ou au-dessus de sa tête) ;
- une attaque trop rapide (spam) ou hors de portée est refusée par le serveur ;
- l'ennemi suit le joueur le plus proche et l'attaque au corps à corps ;
- le joueur mort réapparaît après quelques secondes ; un ennemi mort disparaît et un nouveau apparaît ;
- changer `baseDamage` dans `Weapons` change les dégâts, sans toucher à la logique ;
- aucune erreur dans l'Output pendant 2 minutes de jeu.

**Ce que je peux jouer :** un duel joueur contre ennemi sur la Baseplate, en boucle.

---

## M2 : Vagues
**Objectif :** enchaîner les vagues 1 à 20 avec une difficulté qui monte, un mini-boss et un boss.

**Contenu :** `WaveService` (états : attente → combat → pause → vague suivante), config `Waves` (nombre d'ennemis, multiplicateur de PV et de dégâts), points d'apparition, plusieurs types d'ennemis, mini-boss **Quartier-maître Brisecoque** (vague 5), boss **Capitaine Vortex** (vague 10), affichage du numéro de vague, arène Archipel Brisé (première version).

**C'est fini quand…**
- les vagues s'enchaînent seules et le numéro s'affiche à l'écran ;
- la vague 5 fait apparaître le mini-boss et la vague 10 le Capitaine Vortex, avec son aspiration et son onde de choc ;
- après la vague 20, les vagues continuent avec une difficulté qui monte ;
- la mort de tous les joueurs arrête la partie et la remet à zéro ;
- on peut sauter à une vague précise pour tester (commande de debug réservée à Studio).

**Ce que je peux jouer :** une vraie partie de vague infinie dans la Ville envahie (sans récompenses). L'Archipel Brisé de départ a été supprimé.

---

## M2b : Sensations de combat
**Objectif :** un combat fluide et nerveux, où l'on bouge beaucoup, au lieu de devoir être collé à l'ennemi.

**Pourquoi (retour de test du 2026-12-07) :** le combat est trop simple, pas assez fluide, pas assez de mouvement ; il faut être collé à l'ennemi pour le toucher.

**Contenu :** portée et zone de frappe plus généreuses ; combo de 3 coups avec des animations différentes ; petit élan vers l'avant à chaque coup ; recul (knockback) et bref arrêt sur image à l'impact ; double saut ; esquive (dash avec un court instant d'invincibilité, cooldown) ; retours visuels et sonores à l'impact.

**C'est fini quand…**
- on touche un ennemi sans être collé à lui, et un combo de 3 coups s'enchaîne au clic ;
- chaque coup donne un léger élan, et l'ennemi touché recule un peu ;
- le double saut marche (une seule fois en l'air) ;
- l'esquive fait un dash dans la direction du mouvement, évite les dégâts pendant un court instant, avec un cooldown visible ;
- le serveur valide toujours tout (portée, cooldowns, invincibilité de l'esquive) ;
- le ressenti est validé par le développeur en jeu.

**Ce que je peux jouer :** les mêmes vagues, mais avec un combat dynamique.

---

## M2c : Le Nexus (hub)
**Objectif :** un lieu où les joueurs se retrouvent, d'où ils partent en mission et où ils reviennent.

**Pourquoi maintenant (décision du 2026-12-08) :** le développeur veut voir le hub avant la progression. On construit d'abord la map et ce qui marche sans économie (portails, entraînement) ; les stands sont des coquilles, branchées en M3, M4 et M6.

**Contenu :** map du Nexus (cité en ruines high-tech qui flotte dans un vide violet), décor animé, **tout en bleu-violet** ; portails de mission (portail de groupe, une mission à la fois par serveur), la Ville envahie comme première mission ; zone d'entraînement (mannequins, DPS, sparring) ; écran titre et interface bleu-violet ; boutique, forge et déchetterie en coquilles ; puis passes Blender (un élément à la fois) pour le vrai style.

**C'est fini quand…**
- un joueur qui rejoint passe l'écran titre et arrive au Nexus ;
- se tenir à plusieurs dans le cercle d'un portail lance, après le compte à rebours, une mission dans la Ville envahie pour ce groupe ;
- la défaite ramène le groupe au Nexus ; les joueurs restés au Nexus ne sont jamais visés ;
- les mannequins encaissent le combo et affichent le DPS ;
- chaque stand ouvre sa fenêtre (vide) ;
- le développeur valide le style à l'image.

**Ce que je peux jouer :** arriver au Nexus, s'entraîner, partir en mission à plusieurs et revenir.

---

## M3 : Progression
**Objectif :** gagner de l'XP, monter de niveau, répartir ses stats et tout retrouver à la reconnexion.

**Contenu :** `DataService` (DataStore, `UpdateAsync`, `BindToClose`, version du schéma), `ProgressionService` (XP, niveaux, 3 points par niveau, effets des stats, remise à zéro), or gagné par ennemi, écran de stats.

**C'est fini quand…**
- tuer des ennemis donne de l'XP et de l'or, et le niveau monte ;
- répartir un point en Vitalité augmente les PV max, et en Force les dégâts ;
- le client ne peut pas tricher (dépenser des points qu'il n'a pas) ;
- quitter puis revenir (avec « Enable Studio Access to API Services ») restaure niveau, stats et or ;
- la remise à zéro rend tous les points.

**Ce que je peux jouer :** des parties qui comptent : on devient plus fort à chaque fois.

---

## M4 : Forge
**Objectif :** ramasser des plans et des matériaux, fabriquer et améliorer ses armes.

**Contenu :** `LootService` (tables de drops dans la config ennemis), inventaire (matériaux, plans, armes), `ForgeService` (fabriquer, améliorer +1 à +10), Codex (débloqué à la première fabrication), raretés, interface de la Forge (dans la fenêtre du stand Forge du Nexus), équipement d'arme.

**C'est fini quand…**
- les ennemis lâchent des matériaux et parfois des plans, ramassés automatiquement ;
- avec un plan et les matériaux, on fabrique le Katana ou la Lance ; l'arme entre dans le Codex ;
- l'amélioration consomme matériaux + or et augmente les dégâts ; elle s'arrête à +10 ;
- tout est sauvegardé ;
- ajouter une 4e arme dans `Weapons` la rend fabricable sans changer le code.

**Ce que je peux jouer :** la boucle complète « combattre → récolter → forger → aller plus loin ».

---

## M5 : Pouvoirs
**Objectif :** équiper un pouvoir en plus de l'arme : le Fruit de Feu ou l'Écho Gardien.

**Contenu :** `PowerService`, Fruit de Feu (boule de feu + brûlure, faiblesse à l'eau), Écho Gardien (esprit à côté du joueur qui bloque une partie des coups), effets des stats Énergie et Esprit, choix du pouvoir.

**C'est fini quand…**
- la touche E lance une boule de feu (Fruit) ou active la garde (Écho), avec un cooldown visible ;
- l'Énergie augmente les dégâts du Fruit et l'Esprit la puissance de l'Écho ;
- dans l'eau, le Fruit ne marche pas ;
- un seul pouvoir à la fois, et le choix est sauvegardé.

**Ce que je peux jouer :** des builds différents (Force + arme, Énergie + Fruit, Esprit + Écho).

---

## M6 : Hub et polish = MVP
**Objectif :** un MVP complet et agréable, prêt à être montré à des testeurs.

**Contenu :** boutique et déchetterie du Nexus branchées (la déchetterie reprend les objets lâchés contre de l'or ; contenu de la boutique à décider), interface propre (PV, vague, XP, or), **arène détaillée avec un thème lié au jeu (à définir)**, sons et effets simples (impacts, nombres de dégâts), équilibrage des vagues 1 à 20, tests à 2 joueurs, publication en privé.

**C'est fini quand…**
- un nouveau joueur apparaît au Nexus, peut forger, acheter, revendre ses objets, passer par un portail et jouer sans aide ;
- une partie de 20 vagues est faisable par un joueur qui a progressé, mais difficile ;
- test à 2 joueurs sans bug bloquant ;
- aucune erreur dans l'Output pendant une partie complète.

**Ce que je peux jouer :** **le MVP.** 🎉

---

## Après le MVP
À ne pas commencer avant que M6 soit ✅ :
- Évolution des armes (branches)
- Bonus de partie (1 parmi 3 toutes les 5 vagues)
- Arènes Néo-Shibuya, Temple Gelé, Cœur de la Faille, et leurs boss
- Codex complet, Mur des Légendes (classement)
- Raids de boss à 4, Défi de la semaine, PvP
- Autres Fruits et Échos, XP propre aux Échos
- Multi : état « à terre » avec réanimation par un partenaire (sinon retour à la vague suivante)

> T2c.29d — Chaussée et néons intégrés. Chargement R6 et calcul du chemin sans saut vers la forge vérifiés. Restent les parcours complets et la mesure des performances de T2c.29.

> T2c.29e — Nuit contrastée et TETSU intégrées. Les parcours complets et la mesure des performances restent ouverts.

> T2c.29f — Barrières des passages piétons retirées à la demande du développeur.

### Repos R15 (19 décembre 2026)
Prototype Blender validé techniquement. Pour le reconstruire avec le Rig15ik.blend de https://github.com/TK-DZ/Roblox-IK-R15, lancer ​blender -b --factory-startup -Y Rig15ik.blend -P tools/repos_r15.py en arrière-plan. Sortie Repos_R15.blend dans le dossier temporaire Windows. Mannequin local uniquement, taille prolongée pour la respiration. Vérifier les droits et adapter les articulations avant import. Le jeu reste en R6.

Le prototype retenu pour la suite combine haut R6 et jambes R15. Placer Repos_R15.blend à côté de rig_r6.blend puis lancer blender -b --factory-startup -Y blender/rig_r6.blend -P tools/repos_hybride.py. Sortie temporaire Repos_Hybride.blend. Squelette personnalisé à adapter pour le jeu.

Course hybride sur le mannequin de repos. Lancer blender -b --factory-startup -Y blender/Repos_Hybride.blend -P tools/course_hybride.py pour produire Course_Hybride.blend dans le dossier temporaire Windows. Deux appuis par cycle de 0,567 s à 24 studs/s. Adaptation au jeu encore à faire.

Sprint V2 sur 40 images à 60 i/s, buste bas et foulée allongée. Lancer blender -b --factory-startup -Y blender/Repos_Hybride.blend -P tools/sprint_hybride_v2.py pour obtenir Sprint_V2.blend dans le dossier temporaire Windows. Calage de la vitesse en jeu à vérifier.

Sprint V2 en essai dans Studio via ReplicatedStorage.Shared.SprintV2. Hors Studio, la course publiée reste active. Pour régénérer la séquence, lancer blender -b --factory-startup -Y blender/Sprint_V2.blend -P tools/export_sprint.py puis reprendre SprintV2.rbxmx du dossier temporaire Windows dans src/shared.

Sprint V3 actif dans Studio. Même cadence que la V2, trajectoire du bassin lissée et bras légèrement décalés. Générer avec tools/sprint_hybride_v3.py sur Repos_Hybride.blend puis tools/export_sprint.py sur blender/Sprint_V3.blend. Hors Studio, course publiée inchangée.

Sprint V4 actif dans Studio. Source locale Rig15ik.blend de https://github.com/TK-DZ/Roblox-IK-R15, sans extension. Lancer blender -b --factory-startup -Y Rig15ik.blend -P tools/sprint_r15_v4.py. Les contraintes IK sont désactivées et les quatre liens circulaires détachés dans la copie. Placer Sprint_V4.blend du dossier temporaire dans blender/ puis lancer blender -b --factory-startup -Y blender/Sprint_V4.blend -P tools/export_sprint_r15.py. Copier SprintV4.rbxmx du dossier temporaire dans animations/, puis le publier et mettre son ID dans Data/Animations.

En Studio, ReposHybride joue au sol à l'arrêt sans arme, la garde prend le relais avec l'épée et SprintV4 reste la course. Export via blender -b --factory-startup -Y blender/Repos_Hybride.blend -P tools/export_repos_hybride.py puis copie de ReposHybride.rbxmx du dossier temporaire dans animations/, publication et ID dans Data/Animations.

Repos hybride R15 corrigé à -10° aux deux genoux. Contrôle de la position des genoux devant l'axe hanche-cheville sur chaque image dans tools/repos_hybride.py.

> T2c.29g — TETSU FORGE v5 au style Shibuya, posée et testée en Édition et en Play. Les machines gardent leur ancien style.

> T2c.29h — Forge parallèle à la rue, avec une cour ouverte autour du marteau-pilon. Testée en Play.

> T2c.29i — RIFT-MART refait en épicerie cyberpunk au style de la ville, posé et testé en Play.

> T2b.13 — Combo à mains nues en 4 coups (épée rangée), animations et sons publiés, testé en Play. Ressenti à valider.
>
> T2b.14 — Marche, marche à l'épée et garde refaites en R15, publiées, testées en Play. Ressenti à valider.

> T2b.15 — Épée émoussée : modèle, combo, sons et effets en jeu, testés en Play.
>
> T2b.16 — Katana : combo de 5 coups, pose de repos, traînée rouge et noire, sons ; testés en Play. Ressenti à valider.

> T2c.29j — Ciel peint du Nexus et course V5 publiée, testés en Play.

> T2c.29k — Déchetterie visitable : portique, hall et Kuzu à qui parler, testés en Play. La vente attend le butin et l'inventaire.

> T2c.29l — Portail de la déchetterie complété et tas de ferraille refaits, testés en Play.

> T2c.29m — Matières de la ville : textures photo dosées et couleurs d'immeubles variées, testées en Play.

> T3.8 — Missions séparées : chaque groupe joue dans son propre serveur. Aller et retour testés dans Studio ; à essayer à plusieurs dans le jeu publié.

> T3.9 (en cours) — Vaisseau de transport à la place des portails : départ du Nexus, largage au-dessus de la ville et sons, validés par le développeur. Le groupe saute ensemble, testé à 4 joueurs simulés ; restent la scène de retour, les plateformes et l'essai dans le jeu publié.
>
> T3.1b — Verrou de session de la sauvegarde : changer vite de serveur ne fait plus perdre de progression. Testé sur deux serveurs simulés, pas encore dans le jeu publié.

> T2c.29n — Grain léger sur les murs de la forge, de la déchetterie et de l'épicerie, couleurs inchangées.

> T2c.31 — Centre d'entraînement façon labo cyberpunk, posé, testé en Play et validé par le développeur.

> T2c.32 — Lasers de la piste de dash, trois défis notés et classement sur le grand écran, testés en Play à un joueur.

A2 (2026-12-22) : ReposHybride (123872654393689) publié : il se joue aussi en jeu publié, plus seulement dans Studio. SprintV4 publié aussi, remplacé depuis par la course V6. SprintV2 et SprintV3 retirés de src/shared (restent dans l'historique git).
