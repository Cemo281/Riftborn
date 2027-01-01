# RIFTBORN : Tâches

> Seuls le jalon en cours et le suivant sont découpés. Une tâche = 30 min à 2 h.
> La place est sauvegardée par l’agent (MCP) après chaque modification. Après chaque tâche validée : case cochée + commit git de la doc `T1.3: …`.

## M0 : Setup

- [x] **T0.1 : Squelette des scripts dans Studio**
  - Scripts : les 34 scripts de `ARCHITECTURE.md`, en-tête seulement
  - Dépend de : –
  - Test dans Studio : l'Explorer montre `ServerScriptService.Main`, `StarterPlayerScripts.Main`, `ReplicatedStorage.Shared` et leurs dossiers ; un playtest se lance sans erreur.

- [x] **T0.2 : Messages de démarrage**
  - Scripts : `ServerScriptService.Main`, `StarterPlayerScripts.Main`
  - Dépend de : T0.1
  - Faire : un `print` de démarrage dans les deux scripts.
  - Test dans Studio : en Play, l'Output affiche `[Riftborn] Serveur démarré` et `[Riftborn] Client démarré`.

- [x] **T0.3 : Baseplate de test et sauvegarde**
  - Scripts : aucun (place Studio)
  - Dépend de : T0.2
  - Faire : garder la Baseplate et le SpawnLocation, sauvegarder la place (elle devient la référence du code).
  - Test dans Studio : File > Version History montre la nouvelle version.

## M1 : Combat de base

- [x] **T1.1 : Config des armes et des ennemis**
  - Scripts : `ReplicatedStorage.Shared.Data.Weapons`, `ReplicatedStorage.Shared.Data.Enemies`, `ReplicatedStorage.Shared.Data.Rarities`, `ReplicatedStorage.Shared.Types`
  - Dépend de : T0.3
  - Contenu : Épée, Katana, Lance (dégâts, portée, cooldown) et un ennemi « Pirate de faille » (PV, dégâts, vitesse, portée).
  - Test dans Studio : dans la barre de commande, `require(game.ReplicatedStorage.Shared.Data.Weapons).Epee.baseDamage` affiche la bonne valeur.

- [x] **T1.2 : Module Remotes**
  - Scripts : `ReplicatedStorage.Shared.Remotes`, `ServerScriptService.Main`
  - Dépend de : T0.3
  - Contenu : le serveur crée les RemoteEvents dans un dossier `ReplicatedStorage.Remotes` ; le client les récupère avec `WaitForChild`.
  - Test dans Studio : en Play, `ReplicatedStorage.Remotes` contient `AttackRequest`.

- [x] **T1.3 : Donner l'Épée au joueur et envoyer l'attaque**
  - Scripts : `StarterPlayerScripts.Controllers.CombatController`, `ServerScriptService.Services.CombatService`
  - Dépend de : T1.1, T1.2
  - Contenu : le serveur donne un Tool « Épée » (modèle Toolbox nettoyé) ; au clic, le client envoie `AttackRequest`.
  - Test dans Studio : en Play, l'Épée est dans la main ; chaque clic affiche `[Combat] attaque reçue de <joueur>` dans l'Output serveur.

- [x] **T1.4 : Le serveur valide l'attaque et applique les dégâts**
  - Scripts : `ServerScriptService.Services.CombatService`, `ServerScriptService.Util.RateLimit`
  - Dépend de : T1.3
  - Contenu : vérif du cooldown de l'arme, zone de frappe devant le joueur, dégâts lus dans `Weapons`.
  - Test dans Studio : un mannequin (Humanoid) à portée perd des PV ; spammer le clic ne dépasse pas le cooldown ; un mannequin loin ne perd rien.

- [x] **T1.5 : Faire apparaître un ennemi**
  - Scripts : `ServerScriptService.Services.EnemyService`, place Studio (`ServerStorage.EnemyModels`)
  - Dépend de : T1.1
  - Contenu : modèle de la Toolbox (scripts retirés) rangé dans `ServerStorage` ; l'ennemi apparaît avec les PV de la config.
  - Test dans Studio : en Play, un « Pirate de faille » apparaît avec ses PV.

- [x] **T1.6 : L'ennemi poursuit le joueur le plus proche**
  - Scripts : `ServerScriptService.Enemies.EnemyAI`
  - Dépend de : T1.5
  - Test dans Studio : l'ennemi suit le joueur ; avec 2 joueurs (Test > Clients and Servers), il suit le plus proche.

- [x] **T1.7 : L'ennemi attaque au corps à corps**
  - Scripts : `ServerScriptService.Enemies.EnemyAI`, `ServerScriptService.Services.CombatService`
  - Dépend de : T1.6
  - Test dans Studio : au contact, le joueur perd les PV prévus dans `Enemies`, au rythme du cooldown.

- [x] **T1.8 : Mort et réapparition**
  - Scripts : `ServerScriptService.Services.EnemyService`, `ServerScriptService.Services.CombatService`
  - Dépend de : T1.4, T1.7
  - Contenu : l'ennemi mort disparaît puis un nouveau apparaît ; le joueur mort réapparaît au SpawnLocation.
  - Test dans Studio : tuer l'ennemi → il revient après 3 s ; se laisser tuer → réapparition.

- [x] **T1.9 : Retours visuels du combat**
  - Scripts : `StarterPlayerScripts.Controllers.HudController`, `StarterPlayerScripts.Controllers.EffectsController`, `ReplicatedStorage.Shared.Remotes`
  - Dépend de : T1.8
  - Contenu : barre de PV au-dessus de l'ennemi, nombre de dégâts qui s'envole (Remote `DamageDealt`), animation d'attaque simple.
  - Test dans Studio : chaque coup montre un nombre ; la barre de PV baisse ; aucune erreur après 2 min de jeu.

## M2 : Vagues

États d'une partie (gérés par `WaveService`) :

```mermaid
stateDiagram-v2
    [*] --> Attente
    Attente --> Combat : un joueur est dans l'arène
    Combat --> Pause : tous les ennemis de la vague sont morts
    Pause --> Combat : vague suivante (après 5 s)
    Combat --> Defaite : tous les joueurs sont morts
    Defaite --> Attente : remise à zéro
```

- [x] **T2.1 : Config des vagues**
  - Scripts : `ReplicatedStorage.Shared.Data.Waves`, `ReplicatedStorage.Shared.Types`
  - Dépend de : M1
  - Contenu : vagues 1 à 20 (ennemis par type, multiplicateurs de PV et de dégâts), mini-boss à la vague 5, boss à la vague 10, formule de difficulté après la vague 20.
  - Test : la config de chaque vague de 1 à 30 se lit sans erreur, et la difficulté monte.

- [x] **T2.2 : Arène Archipel Brisé (première version) et points d'apparition**
  - Scripts : aucun (place Studio : `Workspace.Arena`, `Workspace.Arena.SpawnPoints`)
  - Dépend de : –
  - Contenu : quelques îles simples (Parts, modèles gratuits nettoyés), 4 à 6 points d'apparition au bord.
  - Test : capture d'écran de l'arène ; le joueur apparaît dans l'arène et peut marcher sur toutes les îles.

- [x] **T2.3 : WaveService : enchaîner les vagues**
  - Scripts : `ServerScriptService.Services.WaveService`, `ServerScriptService.Services.EnemyService`, `ServerScriptService.Main`
  - Dépend de : T2.1, T2.2
  - Contenu : états Attente → Combat → Pause → vague suivante ; les ennemis apparaissent aux SpawnPoints avec les multiplicateurs de la vague. Remplace le pirate de test de M1.
  - Test : les vagues 1, 2, 3 s'enchaînent seules ; chaque vague a le bon nombre d'ennemis et les bons PV.

- [x] **T2.4 : Afficher le numéro de vague**
  - Scripts : `ReplicatedStorage.Shared.Remotes`, `ServerScriptService.Services.WaveService`, `StarterPlayerScripts.Controllers.HudController`
  - Dépend de : T2.3
  - Contenu : Remote `WaveChanged(wave, state)` ; texte « Vague 3 » en haut de l'écran, compte à rebours pendant la pause.
  - Test : le texte change à chaque vague, y compris pour un joueur qui rejoint en cours de partie.

- [x] **T2.5 : Deux nouveaux types d'ennemis**
  - Scripts : `ReplicatedStorage.Shared.Data.Enemies`, place Studio (`ServerStorage.EnemyModels`)
  - Dépend de : T2.3
  - Contenu : « Mousse de faille » (rapide, fragile) et « Brute de faille » (lente, résistante). Modèles gratuits nettoyés par liste blanche ; même IA que le pirate.
  - Test : les deux types apparaissent dans les vagues prévues, avec leurs PV et leur vitesse.

- [x] **T2.6 : Mini-boss Quartier-maître Brisecoque (vague 5)**
  - Scripts : `ServerScriptService.Enemies.Bosses.Brisecoque`, `ReplicatedStorage.Shared.Data.Enemies`
  - Dépend de : T2.5
  - Contenu : il charge en ligne droite vers un joueur (signal visible avant la charge), puis reprend la poursuite.
  - Test : vague 5 → Brisecoque apparaît, charge, et ses dégâts de charge sont ceux de la config.

- [x] **T2.7 : Boss Capitaine Vortex (vague 10)**
  - Scripts : `ServerScriptService.Enemies.Bosses.CapitaineVortex`, `ReplicatedStorage.Shared.Data.Enemies`
  - Dépend de : T2.6
  - Contenu : aspiration (attire les joueurs proches) puis onde de choc (dégâts autour de lui), avec un signal visible avant chaque attaque.
  - Test : vague 10 → le boss alterne aspiration et onde de choc ; on peut l'esquiver en s'éloignant.

- [x] **T2.8 : Défaite et remise à zéro**
  - Scripts : `ServerScriptService.Services.WaveService`
  - Dépend de : T2.3
  - Contenu : en solo, la mort arrête la partie tout de suite. En multi, un joueur mort attend la vague suivante pour réapparaître ; si tous les joueurs sont morts, la partie s'arrête. Fin de partie : ennemis retirés, retour à l'état Attente (vague 1). Pas de réanimation dans le MVP.
  - Test : se laisser tuer seul → la partie revient à la vague 1 ; à 2 joueurs, un seul mort → la partie continue.

- [x] **T2.9 : Commande de debug (sauter à une vague)**
  - Scripts : `ServerScriptService.Services.WaveService`
  - Dépend de : T2.3
  - Contenu : sauter à une vague précise, uniquement dans Studio (`RunService:IsStudio()`).
  - Test : la commande marche dans Studio et pas en jeu publié.

- [ ] **T2.10 : Passe d'équilibrage des vagues 1 à 20**
  - Scripts : `ReplicatedStorage.Shared.Data.Waves`, `ReplicatedStorage.Shared.Data.Enemies`
  - Dépend de : T2.7, T2.8, T2.9 (et idéalement M2b, qui change la puissance du joueur)
  - Contenu : jouer les vagues 1 à 20 (avec la commande de debug) et ajuster les chiffres.
  - Test : vagues 1 à 20 jouables, difficiles à la fin ; aucune erreur dans l'Output.

- [x] **T2.11 : Les vagues se jouent dans la Ville envahie**
  - Scripts : `ServerScriptService.Services.WaveService` (et `ServerScriptService.Main` si besoin)
  - Dépend de : T2.9
  - Contenu : la mission utilise `Workspace.VilleEnvahie.Jeu` au lieu de `Workspace.Arena` : ennemis aux 4 portails (`Jeu.SpawnPoints`), joueurs de la mission à `Jeu.PlayerSpawn` (entrée dans la mission, réapparition entre deux vagues). Le centre utilisé par les vagues = le centre de la place. L'éclairage n'est **pas** appliqué par le serveur : c'est le client qui le fait selon la zone du joueur (T2c.2). `Arena` reste dans la place, inutilisée (elle sera retirée plus tard).
  - Test : en Play (commande de debug), le joueur arrive sur la place, les ennemis sortent des 4 portails et arrivent jusqu'à lui (pas coincés dans le décor), la vague 5 (Brisecoque) et la vague 10 (Vortex) marchent ; aucune erreur.
  - Fait (2026-12-08, demande du développeur : « l'archipel, j'en veux plus ») : `WaveService` lit `VilleEnvahie.Jeu` ; centre des vagues = milieu des 4 portails ; chaque personnage qui apparaît est posé sur `PlayerSpawn` (dans un rayon de 6 studs). **`Workspace.Arena` supprimé** (îles, ponts, décor, SpawnLocation), ainsi que la mer en Terrain autour de l'origine et `ServerStorage.EclairageArchipel`. L'éclairage de la ville est appliqué dans `Lighting` de la place (base ; T2c.2 le changera selon la zone). Ennemis : en ligne droite, ils restaient coincés sur le décor des rues (voitures, barricades) ; `EnemyAI` fonce droit si la voie est libre, sinon suit un chemin calculé (PathfindingService, recalcul chaque seconde), et saute puis recalcule s'il ne bouge plus pendant 1,5 s. Écran titre : sans Nexus, orbite au-dessus de la place (rayon 40, hauteur 26), le brouillard de la ville cachant tout au-delà d'une centaine de studs. Testé en Play : arrivée sur la place, vague 8 (10 ennemis, Brute comprise) tous au contact en moins de 35 s, Brisecoque (vague 5) et Vortex (vague 10) arrivent jusqu'au joueur ; aucune erreur.

- [ ] ~~**T2.12 : Bouton « Démarrer » (côté serveur)**~~ Remplacée par T2c.4 (portails de mission), décision du 2026-12-08.

- [ ] ~~**T2.13 : Interface orange-rouge et menu « Démarrer »**~~ Remplacée par T2c.6 à T2c.8 (interface bleu-violet, écran titre, panneaux des portails), décision du 2026-12-08.

## M2b : Sensations de combat

Règle commune : le client joue les animations et les effets tout de suite ; le serveur valide tout (portée, cooldowns, invincibilité).

- [x] **T2b.1 : Portée et zone de frappe plus généreuses**
  - Scripts : `ServerScriptService.Services.CombatService`, `ReplicatedStorage.Shared.Data.Weapons`
  - Dépend de : M1
  - Contenu : zone de frappe plus large et un peu plus longue ; on touche sans être collé.
  - Test : un ennemi à ~2 studs de plus qu'avant est touché ; un ennemi derrière le joueur ne l'est pas.

- [x] **T2b.2 : Combo de 3 coups**
  - Scripts : `StarterPlayerScripts.Controllers.CombatController`, `ServerScriptService.Services.CombatService`, `ReplicatedStorage.Shared.Data.Weapons`, `ReplicatedStorage.Shared.Types`
  - Dépend de : T2b.1
  - Contenu : 3 coups enchaînés au clic avec 3 animations différentes ; le combo repart à zéro après une pause. Le 3e coup peut être un peu plus fort (valeur en config). Le serveur suit lui-même le combo (il ne croit pas le numéro envoyé par le client).
  - Test : 3 clics → 3 animations différentes ; après une pause, retour au coup 1 ; le spam reste limité par le cooldown.

- [x] **T2b.3 : Élan vers l'avant à chaque coup**
  - Scripts : `StarterPlayerScripts.Controllers.CombatController`
  - Dépend de : T2b.2
  - Contenu : petite poussée vers l'avant du personnage à chaque coup (côté client, le joueur possède la physique de son personnage).
  - Test : chaque coup avance le joueur d'environ 1 à 2 studs, sans traverser les murs.

- [x] **T2b.4 : Recul des ennemis touchés**
  - Scripts : `ServerScriptService.Services.CombatService`
  - Dépend de : T2b.1
  - Contenu : l'ennemi touché recule (plus fort au 3e coup) ; les boss reculent moins ou pas du tout (valeur en config).
  - Test : un ennemi touché recule dans la direction du coup, puis reprend sa poursuite.

- [x] **T2b.5 : Double saut**
  - Scripts : `StarterPlayerScripts.Controllers.MovementController` (nouveau), `StarterPlayerScripts.Main`
  - Dépend de : M1
  - Contenu : un 2e saut en l'air, une seule fois, puis retour au sol.
  - Test : 2 sauts possibles en l'air, pas 3 ; marche aussi sur mobile (bouton de saut).

- [x] **T2b.6 : Esquive (dash) avec invincibilité**
  - Scripts : `StarterPlayerScripts.Controllers.MovementController`, `ServerScriptService.Services.MovementService` (nouveau), `ReplicatedStorage.Shared.Remotes`, `ServerScriptService.Main`, `ServerScriptService.Services.CombatService` (fonction `damageHumanoid` seulement)
  - Dépend de : T2b.5
  - Contenu : touche (Q au clavier, bouton à l'écran sur mobile) → dash dans la direction du mouvement. Le serveur valide le cooldown et met l'attribut `Invincible = true` sur le personnage pendant un court instant ; `damageHumanoid` ignore les dégâts dans ce cas. Cooldown visible (petit affichage géré par `MovementController`).
  - Test : le dash avance le joueur ; un coup d'ennemi pendant le dash ne fait rien ; spammer la touche ne passe pas le cooldown.

- [x] **T2b.7 : Retours à l'impact**
  - Scripts : `StarterPlayerScripts.Controllers.EffectsController`
  - Dépend de : M1 (utilise le Remote `DamageDealt` tel qu'il est)
  - Contenu : bref arrêt sur image (hitstop), petites particules et son à l'impact, léger tremblement de caméra.
  - Test : chaque coup qui touche montre l'effet ; pas de baisse de FPS avec 10 ennemis ; aucune erreur.

### Animations (références : `docs/REFERENCES.md`)

Méthode commune pour les animations :
1. Les poses clés sont écrites en Luau, dans le module de la tâche.
2. Le module construit une `KeyframeSequence` R6 dans Studio (via MCP), que l'on vérifie à l'œil avec des captures d'écran.
3. On publie l'animation pour obtenir un ID : par Open Cloud si c'est possible (skill `rbx-open-cloud-usage`), sinon l'utilisateur fait clic droit > « Save to Roblox ».
4. On range l'ID dans `ReplicatedStorage.Shared.Data.Animations`, chaque lot dans sa section.

On copie les références au plus près (poses, placements, rythme), voir `docs/REFERENCES.md`.

- [x] **T2b.9 : Passage du joueur en R6**
  - Scripts : `ServerScriptService.Services.CharacterService` (nouveau), `ServerScriptService.Services.WaveService` (`respawn`), `ServerScriptService.Main`
  - Dépend de : –
  - Contenu : le joueur passe en R6, comme les ennemis. Le réglage R6 étant introuvable dans les « Paramètres de l'avatar » de Studio, c'est le code qui le fait : `CharacterService.load` construit un R6 à partir de l'avatar du joueur et le pose un instant comme `StarterCharacter` avant `LoadCharacter`. On vérifie que tout marche encore : combo, élan, double saut, esquive, arrêt sur image.
  - Test : en Play, le personnage est R6 ; toutes les actions de M2b marchent, sans erreur.

- [x] **T2b.10 : Marche, course (sprint) et leurs animations**
  - Scripts : `StarterPlayerScripts.Controllers.MovementController` (partie course seulement), `StarterPlayerScripts.Controllers.LocomotionAnimations` (nouveau), `ReplicatedStorage.Shared.Data.Movement` (nouveau), `ReplicatedStorage.Shared.Data.Animations` (section `Locomotion`)
  - Dépend de : T2b.9
  - Contenu :
    - Sans appui, le joueur **marche** (vitesse 16, inchangée pour garder l'équilibrage des ennemis). En tenant **Shift** (clavier) ou **L3** (manette), il **court** (vitesse 24, valeur en config). Sur mobile, un bouton à l'écran active ou coupe la course.
    - Animations R6 de marche (calme, ~1 s pour deux pas, léger dandinement) et de course (corps penché en avant, bras qui pompent, ~0,5 s pour deux pas). Elles remplacent celles du script `Animate`.
    - Optionnel : petit effet de vent ou de poussière au démarrage de la course.
  - Test : sans Shift, la marche s'anime et va à 16 ; avec Shift ou L3, la course s'anime et va à 24 ; relâcher repasse à la marche ; aucune erreur.
  - Fait (chiffres tirés des vidéos) : marche 1 s pour deux pas, jambes ±28°, bras ±18°, dandinement 4° ; course 0,5 s, buste penché 32°, bras +63°/−58°, jambes +60°/−50° (vus du sol), buste qui descend en pleine foulée. Petit nuage de poussière au démarrage de la course. Testé en Play : 16 → 24 → 16 → arrêt avec les bonnes animations, L3 OK, aucune erreur.
  - Publiées par Open Cloud et vérifiées en Play. Méthode : `python tools/locomotion_rbxm.py` (copie des poses du module) → `rojo build` en `.rbxm` dans `Documents\Roblox\Riftborn-animations\` (dossier autorisé pour les envois MCP) → `POST /assets/v1/assets` (type `Animation`) → comparaison dans Studio avec `LocomotionAnimations.build`. Bouton de course mobile non testé par MCP (pas de toucher simulé).
  - Course v2 (retour du développeur : « trop rigide, on dirait qu'il marche vite ») : refaite d'après course.mp4 image par image. Buste penché 36 à 44°, bras qui passent devant la poitrine (+94°) et repartent loin derrière (−78°), jambe arrière tendue loin derrière (−75°, pied qui pousse), jambe avant genou haut (remontée et avancée), membres décalés (« disloqués ») pour l'effet de vitesse, épaules qui tournent avec les bras, corps qui décolle entre deux appuis. Les poses sont maintenant interpolées en linéaire (24 par cycle) : en Cubic, le membre s'arrêtait à chaque pose et le mouvement saccadait (marche aussi republiée). IDs : marche `120155682100676`, course `78811015501315`.
  - 2026-12-19 : marche et course remplacées par celles de godofsun95 (devforum « R6 Run/Walk Animations »), choisies par le développeur. Fichier `.rbxm` vérifié hors Studio (aucun script, Remote ni interface) ; seules les 2 KeyframeSequence ont été réécrites en `.rbxmx` (priorité Movement) et publiées : marche `116091487536422` (0,817 s), course `104151157365963` (0,567 s). Vérifié : poses publiées identiques au fichier, les 2 pistes jouent sur le personnage R6 en Play.
  - 2026-12-19 : passage des joueurs en R15 (voir DECISIONS). Marche, course, 4 coups d'épée, garde et roulade convertis par `tools/r6_vers_r15.py` et publiés (ID dans `Data/Animations`, sorties dans `Riftborn-uploads/animations/r15/`). Testé en Play : R15 à l'apparition, marche et course jouées au clavier, garde et 4 coups dans l'ordre, roulade jouée (point le plus bas à 0,1 stud du sol après avoir remonté le corps de 0,5), effet d'épée et flou de course compatibles R15 (flou toujours coupé), aucune erreur.
  - Course v3 (retour : « encore rigide, copier au plus près la référence ») : course.mp4 relevée image par image à 30 i/s. Le cycle (~0,55 s) est fait de deux poses tenues avec une bascule de 1 à 2 images, pas d'un balancier régulier. Mesuré en Play : buste 45°, bras +91° devant (devant la poitrine) et −106° derrière (au-dessus de l'épaule), jambe avant +42°, jambe arrière −87° (à l'horizontale), corps en l'air pendant les poses. ID course : `102932235256836`. Non fait : le tourbillon de vent 2D qui recouvre le perso à chaque bascule dans la référence (demande une image à publier).
  - Course v4 (retour : « trop rapide, pas fluide, on doit voir le bras partir en avant ») : bascule entre les deux poses élargie (~40 % du pas au lieu de 1 à 2 images), bras en léger retard sur les jambes, cycle 0,6 s. Saut maximal du bras entre deux poses clés : 42° (contre 71° en v3). ID course : `121406696097201`. Vent : module `RunWind`, image `tools/vent_tourbillon.py`. Coup fort au démarrage, discret à chaque appui (toutes les 0,3 s), testé en Play. Image du tourbillon pas encore publiée (dossier `Riftborn-uploadsfx` à autoriser) : en attendant, fumée de base dans Studio, rien en jeu publié.
  - Course v5 (retour : « les membres doivent se décoller du corps, comme sur les images ») : décalages donnés par rapport au sol puis convertis dans le repère du buste penché. En pleine foulée (mesuré en Play) : bras arrière qui flotte au-dessus des épaules (centre 1,4 stud au-dessus du buste), bras avant poussé devant la poitrine (1,4 stud devant), jambe arrière détachée loin derrière (2,3 studs). Aucun membre ne touche le décor pendant la course. ID course : `92022300315538`.
  - Marche refaite dans Blender (2026-12-09) sur le rig du projet `blender/rig_r6.blend` (skill `marche-roblox-blender`) : 60 images à 60 i/s (1 s, même vitesse de lecture qu'avant), fichier `Riftborn-modeles/animations/marche/marche.blend`, export `tools/blender_r6.py` → `tools/blender_r6_rbxmx.py`. ID marche : `120974630851973` (ancienne : `120155682100676`). Testé en Play : piste jouée en priorité Movement, vitesse 1,0 à 16 studs/s ; main gauche et pied droit devant à 0, l'inverse à 0,5 s ; pied libre levé de ~0,3 stud. Bras un peu amples (main à 1,4 stud devant/derrière à 0,33 s) : à juger par le développeur.
  - Course v6 : effet de vent retiré (jugé moche par le développeur, module `RunWind` supprimé). Buste (avec tête et bras) glissé de 0,7 stud vers les jambes le long de son inclinaison (`TORSO_SINK`), jambes compensées : pieds inchangés, corps plus ramassé comme la référence. ID course : `100222651126430`.
  - Course v7 : calée image par image sur la vidéo de référence, grâce à la capture 3D de Studio qui remarche (mannequin R6 posé en Edit, membres colorés, vu de profil comme la vidéo). Corrigé : buste de profil (plus de rotation qui envoyait les bras en profondeur), bras avant à l'horizontale à hauteur d'épaule et loin devant, bras arrière à plat au-dessus du dos, jambe arrière tendue à l'horizontale derrière les hanches. ID course : `100367099305736`.
  - Course v8 : torse un peu remonté (`TORSO_SINK` 0,7 → 0,4) et jambe arrière plus proche du corps pendant le balancement (environ 2,2 studs derrière la racine au lieu de 2,6), jugée trop éloignée par le développeur. ID course : `122049332427091`.
  - Course v9 (retour : « tu ne prends qu'une dizaine d'images, il manque le rythme de chaque pas ») : plus de formule à deux poses. Les 9 images d'un pas de la vidéo (30 i/s) sont recopiées une à une dans des tableaux (buste, hauteur, jambe avant, jambe arrière, bras avant, bras arrière), puis reliées par une courbe lisse qui passe par chaque image (36 poses par cycle). Dans chaque pas : buste plus droit juste après la bascule (32°), puis corps qui se rebaisse et se penche (50°) pendant que la jambe arrière remonte au-dessus de l'horizontale et que la jambe avant monte très haut devant (60°) ; à l'appui, le buste se redresse (38°) avant la bascule. ID course : `112126339725888`.
  - Flou de course (demande du développeur, 2026-12-08) : module `Controllers/RunBlurController`. Au-dessus de 21 studs/s au sol, 3 copies de plus en plus transparentes de chaque bras et jambe reprennent les poses d'il y a 0,025 / 0,05 / 0,075 s, placées par rapport au buste actuel : seul le balancier des membres laisse un flou, pas le déplacement du corps (pas de vent ni de traînée derrière le personnage). Fondu d'entrée et de sortie, rien au-delà de 120 studs de la caméra, visible sur tous les joueurs. Testé en Play : copies visibles en courant, cachées à l'arrêt.
  - Flou de course coupé le 2026-12-08 (jugé « moche » par le développeur) : `Main` ne lance plus `RunBlurController`, le module est gardé pour être retravaillé.
  - Course faite dans Blender (2026-12-09), validée par le développeur (« nickel ») : rig « Blender R6 », cycle de 40 images à 60 i/s (0,667 s), pose 0 / bas 5 / passage 10 / haut 15 puis seconde moitié collée en miroir (X-Flipped) et Make Cyclic. Torse qui tangue de ±6° (jambe droite devant → torse à gauche), légère torsion, bras avant rentré qui longe l'arête du torse. Conversion : `python tools/blender_r6_rbxmx.py` (os de `InternalArmature` exportés en JSON → Transform des Motor6D R6, contrôle « repos = identité »), aperçu sur mannequins colorés dans Studio, puis publication par Open Cloud. Testé en Play : piste jouée en priorité Movement à 24 studs/s, aucune erreur. ID course : `76622449205577` (la v9 `112126339725888` reste en commentaire dans `Data/Animations`).

- [x] **T2b.11 : Animations du combo d'épée et effets de lame**
  - Scripts : `StarterPlayerScripts.Controllers.CombatController`, `Controllers/SwordAnimations`, `Controllers/SlashEffects`, `ReplicatedStorage.Shared.Data.Animations` (section `Combat`)
  - Dépend de : T2b.9
  - Contenu : 4 coups R6 où tout le corps bouge et la garde quand l'épée est en main. Effets de lame d'après `combat/vfx-epee-tiktok.mp4`. Les autres joueurs voient animations et effets.
  - Fait (2026-12-08) : coup 1 = tranche en diagonale (haut droite → bas gauche), coup 2 = arc horizontal de gauche à droite, chacun part de la pose où finit le précédent. Construits par `tools/epee_coup.py` (direction de la lame et du torse, bras qui balaie autour d'un seul axe, une pose par image à 30 i/s), écrits dans `SwordAnimations` par `tools/epee_video_clips.py`. Combo de l'épée ramené à 2 coups (le 2e est le coup final). La première série d'animations (3 coups publiés, angles réglés à l'œil puis ajustement automatique sur la vidéo) est supprimée ; la leçon est dans le skill `riftborn-dev` (« Animer un coup »).
  - Effets (`SlashEffects`) : grand croissant blanc lumineux, plus grand que le personnage, dans le plan du coup (traînée qui dépasse la pointe, largeur en cloche pendant le coup, bord extérieur très brillant), deux anneaux de vent fins plus loin, bouffée de poussière et onde au sol. Coup final : tout 1,3 fois plus grand. À l'impact (`EffectsController`) : étincelles, entaille blanche (croisée au coup final). Testé en Play : 2 coups en alternance, croissant 4 studs (5,3 au coup final), effet au sol créé, aucune erreur.
  - Combo à 4 coups (2026-12-08, demande du développeur : « partir des 2 beaux coups et aller à 3 ou 4 ») : coups 1 et 2 inchangés. Coup 3 = tranche montante : le bras balaie de bas-droite à haut-gauche en passant devant le corps, la lame tournée de 45° autour du bras (`roll`) pour que la pointe parte de la hanche droite et finisse haut devant ; le torse se déroule de la droite vers la gauche. Coup 4 (final) = l'épée passe au-dessus de la tête puis s'abat devant jusqu'au sol, buste plongé et accroupi. Chaque coup part de la fin du précédent (`tools/epee_coup.py`). Durées 0,9 / 0,9 / 0,8 / 1 s. Config : dégâts ×1 / ×1 / ×1,2 / ×1,8, recul 20 / 20 / 30 / 50.
  - Effets du pack (`PackEffects`, noms dans `Data/Vfx.pack`) : coup 3 = demi-cercles, onde et éclats de « Slash Genshin Pack » devant le personnage au début de la tranche ; coup 4 = choc au sol de « GiganticCrush » et gros impact de « BasicHit » (bloc `AttachmentBig`) là où la pointe touche le sol, à la fin de la tranche. Recolorés en blanc et bleu pâle, une seule bouffée, copie détruite ensuite.
  - Testé en Play : 4 clics → 4 animations différentes, effet du coup 3 puis choc du coup 4 ; le serveur compte les coups 1 à 4 (dégâts 10 / 10 / 12 / 18 sur l'ennemi) ; aucune erreur.
  - Version « plus énervée » (retour : « plus classe, plus d'impact, plus dynamique, plus énervé ») : mêmes arcs, autre rythme et autre corps. Armé tenu plus longtemps, tranche plus sèche (4 images au lieu de 6), pose d'impact tenue (`RETIME` dans `tools/epee_coup.py`) ; corps 1,6 fois plus accroupi et 1,25 fois plus penché ; vraie fente (jambes écartées juste assez pour garder les pieds au sol, calculé : écart < 0,25 stud) ; tête qui garde le regard vers l'avant. Élan 2,2 studs (3,5 au coup final). Secousse de caméra du joueur au coup 3 (légère) et au coup final (forte). Durées 0,93 / 0,9 / 0,87 / 1,03 s. Testé en Play : 4 coups, effets et secousse, aucune erreur.
  - Demi-cercles du coup 3 dans le sens du coup (retour : « le halo dans le même sens que le coup ») : `PackEffects.rise` suit la pointe pendant la tranche, puis pose les demi-cercles dans le plan de son arc, centrés sur l'épaule, diamètre = 2,3 × le rayon de l'arc, partie brillante sur le milieu du chemin de la pointe (rotation calculée : à 0°, la partie brillante est vers le bas, puis elle tourne dans le sens des aiguilles d'une montre vue de face). L'onde et les éclats sortent au milieu de l'arc. Vérifié à l'image (chemin de la pointe sur la partie brillante) et en Play, aucune erreur.
  - Validé par le développeur (« magnifique ») et publié par Open Cloud (`tools/epee_rbxmx.py`, fichiers dans `Riftborn-uploads/animations/epee-4coups`), vérifié identique au module (écart 0 sur toutes les poses) et testé en Play avec les IDs publiés. IDs : coups 91109047696981, 109814499776728, 108290980207877, 71511660352271 ; garde 121339130297209.

- [x] **T2b.12 : Roulade (esquive animée)**
  - Scripts : `StarterPlayerScripts.Controllers.MovementController` (partie esquive seulement), `ReplicatedStorage.Shared.Data.Animations` (section `Roll`)
  - Dépend de : T2b.9, et T2b.10 ramenée dans `main` (même fichier `MovementController`)
  - Contenu : l'esquive actuelle (dash, invincibilité, cooldown) devient une roulade animée en R6, dans le même style que les autres animations. Même distance et même durée d'invincibilité : on change ce qu'on voit, pas les règles.
  - Test : Q ou B déclenche la roulade ; l'animation dure tout le dash ; l'invincibilité marche toujours ; aucune erreur.
  - Fait : module `Controllers/RollAnimation` (poses clés lissées, 60 poses/s ; corps calé au sol pendant la boule), sur la référence `mouvement/roulade.mp4` : appel, plongeon bras tendus en l'air, mains et tête au sol, boule, sortie assise, relevé (0,5 s). Élan de 0,3 s qui ralentit (même distance, 12 studs ; avant 0,18 s) pour couvrir l'invincibilité de 0,3 s ; personnage tourné vers la direction de l'esquive. Validé par le développeur (« très bien », à améliorer plus tard), publié par Open Cloud (`tools/roulade_rbxmx.py`, fichiers dans `Riftborn-uploads/animations/roulade`), identique au module (écart < 0,00001) et testé en Play avec l'ID publié : 113571775273578.

- [x] **T2b.13 : Combo à mains nues**
  - Scripts : `Controllers/FistCombat` (nouveau), `ReplicatedStorage.Shared.Data.Fists` (nouveau), `Data/Animations` (section `Fists`), `Data/Weapons` (entrée `Poings`), `CombatController`, `EffectsController`, `CombatService`
  - Dépend de : T2b.11
  - Contenu : sans outil en main (touche 1 pour ranger l'épée), le clic enchaîne 4 coups R15 : direct gauche, direct droit, crochet gauche, poing écrasé vers le sol. Traînée et éclat à chaque coup, onde violette au sol au dernier, un souffle et un impact par coup. Les autres joueurs voient les effets.
  - Fait (2026-12-29) : animé dans Blender sur un corps R15 (`Riftborn-modeles\animations\combo-poings`), mouvement validé par le développeur sur vidéo. Converti par `tools/rbxanim_rbxmx.py`, publié par Open Cloud (4 animations, 8 sons ; fichiers dans `Riftborn-uploads`, `animations/poings` et `sons/poings`). Les effets suivent la position de lecture : l'arrêt sur image d'un coup qui touche ne les décale pas.
  - Retouche (2026-12-30, retour du développeur : « avance trop loin », « trop statique ») : élan réduit (2,2 → 0,5 stud, coup final 3,5 → 0,8) ; bassin, buste, tête et jambes retravaillés, bassin avec sa propre bascule ; chaque coup finit par un pas de retour en garde au lieu d'une pose figée. Gestes des poings inchangés. Fichiers publiés : `Riftborn-uploads/animations/poings-v5`.
  - Testé en Play : 4 clics → 4 coups, dégâts 5 / 5 / 6 / 10, poing tendu devant à chaque éclat, sons chargés, épée toujours en état. Reste au développeur : ressenti, volume des sons, équilibrage des dégâts.
- [x] **T2b.14 : Marche et garde à l'épée refaites en R15**
  - Contenu : marche, marche à l'épée (`walkSword`) et garde qui respire, faites dans Blender (`tools/marche_epee_r15.py`) et publiées. La pose « bras tendu » de Roblox en R15 (507768375), qui se mélangeait à la garde, est coupée.
  - Testé en Play : 16 studs/s, un pied au sol à chaque image, passages marche ↔ épée ↔ garde ↔ combo. Le pied posé recule à 10,7 studs/s : il glisse encore un peu.
  - Retouche (2026-12-30) : poses validées par le développeur ; bassin et buste ont maintenant le même balancement (un seul bloc). 3 animations republiées, vérifiées sur le personnage en jeu. Même correction pour la course (sprint V6, `tools/sprint_r15_v6.py`), testée en Play à 24 studs/s.

- [x] **T2b.15 : Épée émoussée, première arme**
  - Scripts : `Data/Swings` (nouveau : coups, élan, traînée, sons et aspect par arme), `SwordAnimations` (réécrit), `CombatController`, `SlashEffects`, `PackEffects`, `EffectsController`, `CombatService`, `Weapons`, `Types`
  - Fait (2026-12-30) : combo de 4 coups refait en R15 (`tools/combo_epee_r15.py`), validé par le développeur sur vidéo et publié ; premiers sons de synthèse (remplacés depuis) ; effets sobres (traînée mate, étincelles, poussière, choc au sol).
  - Les dégâts tombent quand la lame arrive (`delay`), plus au clic. Recul des coups 1 à 3 réduit (20 / 20 / 30 → 9 / 9 / 12) : avant, le coup 3 ne touchait pas.
  - La Lance prend les coups, les sons et les effets de l'épée en attendant les siens.
  - Testé en Play : 4 clics → 4 coups, dégâts 10 / 10 / 12 / 18, poings toujours en état, aucune erreur de script.
  - Modèle : asset 14625936515 choisi par le développeur, nettoyé par liste blanche (17 pièces gardées, 1 script supprimé), réduit à 67 % pour garder l'allonge de l'animation, soudé à un `Handle` invisible dans `ServerStorage.WeaponModels.Epee`. Pointe toujours au-dessus du sol pendant les 4 coups.
  - Retouche (retour du développeur : « le manche est trop petit ») : manche 0,63 → 1,6 stud, plus épais, garde sortie de la main ; pointe au même endroit, les 4 coups touchent toujours.
  - Effets validés par le développeur (2026-12-30).
  - Sons refaits (retour du développeur : « j'aime pas le sfx ») : vrais enregistrements de la bibliothèque Roblox, en couches, provenance dans `docs/SONS.md`. Ils sont créés d'avance : avant, chaque son démarrait 0,3 s en retard la première fois. Mesuré en Play : pic du souffle au passage de la lame. À valider à l'oreille.
  - Retouche des sons (retour du développeur : impact « trop métallique », souffles 3 et 4 trop longs) : plus aucun métal, souffles simples aux 4 coups.
  - Poids voulu par le développeur : épée classique, entre deux, ni lourde ni légère (une grosse épée lourde viendra plus tard, à part). Impact plus sec et moins grave en conséquence.
  - Lame affinée d'un quart (largeur et épaisseur), garde de 12 % ; longueur et manche inchangés. Testé en Play.

- [x] **T2b.16 : Combo du katana**
  - 5 coups R15 presque sur place (0,5 stud, 0,8 au dernier) et pose de repos (`tools/combo_katana_r15.py`).
  - Frappe toutes les 0,3 s au lieu de 0,6, pour deux fois moins de dégâts de base : même puissance globale.
  - Traînée rouge et noire qui « bugge » (`SlashArc`), souffle à chaque coup, un son d'impact par coup, tous de type sabre laser (la première version, une taillade, faisait « trop sang »).
  - Dans Studio seulement, le katana est ajouté dans le sac pour l'essayer (`STUDIO_WEAPONS`, CombatService).
  - Reste : marche propre au katana (celle de l'épée en attendant), dash en coup spécial, deuxième coup spécial.

- [ ] **T2b.8 : Validation du ressenti**
  - Scripts : réglages dans `Weapons`, `Animations` et les constantes des controllers
  - Dépend de : T2b.1 à T2b.7, T2b.9 à T2b.13
  - Contenu : test en jeu par le développeur (ressenti, contrôles, mobile), puis réglages.
  - Test : le développeur valide le ressenti.

## M2c : Le Nexus (hub)

Le lieu où les joueurs se retrouvent entre deux missions. **Style : futuriste, apocalyptique et animé, tout en bleu-violet** : une cité en ruines high-tech qui flotte dans un vide violet, néons et hologrammes bleu électrique et violet, fissures lumineuses, débris qui flottent, portails qui tournent. Dans ce jalon, les stands (boutique, forge, déchetterie) sont des **coquilles** : bâtiment, comptoir et fenêtre vide ; ils seront branchés quand l'or, l'inventaire et les objets lâchés existeront (M3, M4). Repères et attributs partagés : contrats du tour 4 dans `docs/PARALLELE.md`. **Le design complet (plan, zones, palette, éclairage, animations, interface) est dans `docs/NEXUS.md` : c'est la référence à suivre.**

- [ ] **T2c.1 : Plan et construction du Nexus**
  - Scripts : `tools/map/nexus.luau` (nouveau, comme `tools/map/ville_envahie.luau`), place : `Workspace.Nexus`
  - Dépend de : –
  - Contenu : `Workspace.Nexus`, centré en x = −2000 (à l'écart de l'arène et de la ville), sol vers y = 100, **sans Terrain** : en dessous, le vide. Toutes les zones à moins de 15 s de marche l'une de l'autre (environ 250 × 250 studs). Zones : **place centrale** (arrivée et lieu de rencontre, grand cristal ou monolithe de faille au centre) ; **quartier des portails** : 4 portails de mission (`VilleEnvahie` ouvert, `NeoShibuya`, `TempleGele`, `CoeurDeLaFaille` scellés), chacun un grand anneau sur une estrade avec un cercle au sol où le groupe se tient ; **boutique** (échoppe high-tech, écrans holographiques) ; **forge** (enclume, foyer d'énergie bleue, bras mécaniques) ; **déchetterie** (tas de ferraille et de débris de combat, broyeur, tapis roulant) ; **zone d'entraînement** (petite arène avec emplacements de mannequins). Enseignes holographiques au-dessus de chaque zone. Repères dans `Nexus.Jeu` et éclairage dans `Nexus.Ambiance` (même format que `VilleEnvahie.Ambiance`), selon le contrat. Les pièces à animer portent un tag `CollectionService` (liste des tags notée en tête du script). **D'abord** le plan en blocs simples avec tous les repères, sauvegardé dans la place (les lots L et M en ont besoin pour tester), **puis** les détails.
  - Test : captures d'écran de chaque zone et d'une vue d'ensemble, montrées au développeur ; on marche partout sans rester coincé ; tous les repères du contrat existent (vérifiés par `execute_luau`).

- [ ] **T2c.2 : Décor animé et éclairage selon la zone**
  - Scripts : `StarterPlayerScripts.Controllers.NexusDecor` (déjà lancé par `Main`)
  - Dépend de : T2c.1
  - Contenu : côté client, anime les pièces taguées : anneaux de portail qui tournent, cristaux et débris qui flottent, néons qui pulsent, hologrammes qui grésillent ; particules (étincelles de la forge, poussière d'énergie autour des portails). Rien n'est animé au-delà de ~250 studs de la caméra. Applique l'éclairage selon l'attribut `Zone` du joueur local : `Nexus` → `Nexus.Ambiance`, `Mission` → `VilleEnvahie.Ambiance` (sans attribut : `Nexus`), avec un court fondu.
  - Test : en Play, captures et courte vidéo du décor qui bouge ; changer l'attribut `Zone` à la main change l'éclairage ; pas de baisse de FPS au Nexus ; aucune erreur.

- [x] **T2c.3 : Arrivée au Nexus et chute dans le vide**
  - Scripts : `ServerScriptService.Services.HubService`, `ServerScriptService.Services.WaveService`, `ServerScriptService.Main`
  - Dépend de : T2.11
  - Contenu : un joueur qui rejoint apparaît à `Nexus.Jeu.PlayerSpawn`, avec l'attribut `Zone = "Nexus"`. Un joueur qui tombe dans le vide revient au `PlayerSpawn` sans mourir. Mort au Nexus : réapparition au Nexus. À la fin d'une mission (défaite), tous ses joueurs reviennent au Nexus (`Zone = "Nexus"`) après l'écran de défaite.
  - Test : en Play, arrivée au Nexus ; sauter dans le vide → retour au spawn ; perdre une mission → retour au Nexus ; aucune erreur.
  - Fait (2026-12-08) : `HubService` gère les apparitions (`CharacterAutoLoads` coupé) : arrivée et réapparition au `Nexus.Jeu.PlayerSpawn` (rayon 5 studs), `Zone = "Nexus"`. Un joueur du Nexus à plus de 40 studs sous le spawn est reposé au spawn, sans mourir. Mort en mission : il attend la vague suivante (`WaveService`). Fin de mission : après les 5 s de MISSION ÉCHOUÉE, `WaveService` rend ses joueurs à `HubService` (vivants téléportés, morts réapparus au Nexus). Testé en Play : arrivée, chute sous le Nexus → spawn avec 100 PV, mort au Nexus → Nexus, défaite → Nexus avec `Zone = "Nexus"` et portail de nouveau `Libre`.

- [x] **T2c.4 : Portails de mission (portail de groupe)**
  - Scripts : `ReplicatedStorage.Shared.Data.Missions` (nouveau), `ServerScriptService.Services.HubService`, `ServerScriptService.Services.WaveService`, `ServerScriptService.Enemies.EnemyAI` (choix de la cible seulement), `ReplicatedStorage.Shared.Remotes` (retrait de `StartGame`)
  - Dépend de : T2c.3
  - Contenu : `Data/Missions` : une entrée par portail (`displayName`, map, scellé ou non, durée du compte à rebours : 10 s, joueurs max : 4). Quand un joueur vivant entre dans la `Zone` d'un portail ouvert et libre, un compte à rebours démarre ; il repart à zéro si le cercle se vide. À 0, tous les joueurs dans le cercle partent ensemble : placés au `PlayerSpawn` de la ville, `Zone = "Mission"`, et la partie de vagues démarre pour eux seuls. **Une seule mission à la fois par serveur** : pendant une mission, les portails affichent « en mission » et refusent les autres. Les ennemis ne visent que les joueurs de la mission. Le serveur écrit l'état de chaque portail dans ses attributs (contrat). Le bouton « Démarrer » et le Remote `StartGame` sont retirés. La commande de debug `/vague N` lance directement une mission à la vague N avec le joueur qui la tape.
  - Test : en Play, entrer dans le cercle → compte à rebours dans les attributs → départ dans la ville et vague 1 ; sortir du cercle avant la fin → annulé ; un portail scellé ne fait rien ; à 2 joueurs (un au Nexus, un en mission), les ennemis ne visent que celui de la mission ; aucune erreur.
  - Fait (2026-12-08) : `Data/Missions` (4 portails, seule `VilleEnvahie` ouverte, 10 s, 4 joueurs). `HubService` vérifie les cercles 10 fois par seconde (même règle que `PortalController`) et écrit `Nom`, `Etat`, `Decompte`, `Joueurs` et `JoueursMax` ; au départ, les 4 premiers du cercle partent. `WaveService.startMission(id, joueurs, vague?)` : une mission à la fois, joueurs posés au `PlayerSpawn` de la map, `Zone = "Mission"`, vagues pour eux seuls (défaite quand ils sont tous morts ou partis). `EnemyAI.findNearestPlayer` ignore les joueurs hors mission (les boss l'utilisent aussi). `StartGame` retiré. `/vague N` (ou l'attribut `DebugWave`) lance une mission à la vague N, ou y saute en pleine mission. Testé en Play : décompte 10 → 1 puis départ en vague 1, annulé en sortant du cercle, portail scellé inerte, autres portails `EnMission` pendant la mission, `DebugWave` ; ciblage vérifié à 1 joueur (les ennemis avancent de 22 studs en 2 s vers le joueur en mission, 0 quand il passe en `Zone = "Nexus"`). Test réel à 2 joueurs à faire par le développeur.

- [x] **T2c.5 : Zone d'entraînement**
  - Scripts : `ServerScriptService.Services.TrainingService` (nouveau), `ServerScriptService.Main`, `ServerScriptService.Services.CombatService` (choix des cibles seulement, si besoin)
  - Dépend de : T2c.3
  - Contenu : des mannequins R6 aux emplacements `Nexus.Jeu.Entrainement.Mannequins` : on peut les frapper avec tout le combo, ils affichent les dégâts (comme les ennemis), ne meurent jamais (PV remis au maximum) et n'attaquent pas. Au-dessus de chacun, les dégâts des 5 dernières secondes (DPS). Un mannequin « sparring » frappe lentement, avec un signal visible, pour s'entraîner à l'esquive (dégâts faibles, jamais mortels au Nexus).
  - Test : en Play, le combo touche les mannequins, les nombres et le DPS s'affichent, ils ne meurent pas ; le sparring frappe et l'esquive l'évite ; aucune erreur.
  - Fait (2026-12-08) : `TrainingService` : un mannequin R6 (métal sombre, racine ancrée, sans script) par emplacement ; PV remis au maximum à chaque coup ; au-dessus, « DPS N » et « 5 s : total ». L'emplacement `Sparring` donne le mannequin violet : toutes les 3 s, s'il y a un joueur à moins de 14 studs, il se tourne vers lui, contour et disque violets au sol (rayon 6) pendant 0,9 s, bras levé, puis frappe pour 8 dégâts, sans jamais descendre sous 1 PV ; l'esquive (`Invincible`) l'évite. Testé en Play : combo de 6 coups → dégâts affichés, PV toujours au maximum, DPS 14 (70 en 5 s) ; coup du sparring 0,9 s après le signal (100 → 92 PV), à 3 PV il reste à 1 ; esquive pendant le signal → aucun dégât ; capture de l'arène.

- [x] **T2c.6 : Interface bleu-violet et écran titre**
  - Scripts : `StarterPlayerScripts.Controllers.UiStyle` (nouveau : couleurs, polices, effets réutilisables), `StarterPlayerScripts.Controllers.TitleController` (nouveau), `StarterPlayerScripts.Controllers.HudController`, `StarterPlayerScripts.Main`
  - Dépend de : –
  - Contenu : style commun **futuriste** (cadres anguleux, fines lignes lumineuses, police technique), **apocalyptique** (fond sombre, fissures, légère usure, grésillements) et **animé** (apparitions en glissé, lignes de balayage, texte qui grésille), **tout en bleu électrique et violet** ; le rouge seulement pour les dégâts et les alertes. Écran titre **à la connexion seulement** : titre RIFTBORN, gros bouton ENTRER, caméra qui tourne lentement au-dessus du Nexus, fondu vers le jeu. Le HUD des vagues (numéro, compte à rebours, ennemis restants, écran de défaite) passe dans ce style **en restant aussi simple et lisible qu'aujourd'hui**, et il est caché quand le joueur est au Nexus (`Zone`). Jouable au doigt et à la manette.
  - Test : en Play, l'écran titre s'affiche, un vrai clic (`user_mouse_input`) sur ENTRER le ferme ; le HUD apparaît avec `Zone = "Mission"` et disparaît avec `Nexus` ; captures montrées au développeur ; aucune erreur.
  - Fait (2026-12-08) : `UiStyle` (palette de `docs/NEXUS.md`, Michroma + Builder Sans, cadres à coins coupés dessinés en pièces sans CanvasGroup pour marcher aussi dans les BillboardGui, boutons qui pulsent, grésillement bleu-violet, balayage, glissés). Écran titre : caméra en orbite autour du cristal (déduit de `Nexus.Jeu.PlayerSpawn`, sinon le personnage), fissures violettes qui pulsent, cendres qui montent, autres interfaces cachées pendant l'écran titre, fondu au noir de 0,6 s ; ENTRER au clic, à Entrée ou à la manette. HUD : VAGUE N dans un cadre anguleux, « N ennemis » ou « Vague suivante dans N », MISSION ÉCHOUÉE en rouge ; visible si `Zone` = `Mission` (sans attribut : dès qu'une partie est en cours). Barres de PV des ennemis rouge-magenta avec traînée. Testé en Play : vrai clic sur ENTRER, Entrée, caméra rendue au personnage, HUD caché au Nexus et visible en mission, écran de défaite ; aucune erreur.

- [x] **T2c.7 : Panneaux des portails**
  - Scripts : `StarterPlayerScripts.Controllers.PortalController` (nouveau)
  - Dépend de : T2c.6 (`UiStyle`)
  - Contenu : au-dessus de chaque portail, un panneau holographique (`BillboardGui` ou `SurfaceGui`, côté client) lu dans les attributs du portail : nom de la mission, état (ouvert, scellé, en mission), compte à rebours et nombre de joueurs dans le cercle. Quand le joueur local est dans le cercle : grand compte à rebours au centre de l'écran (« Départ dans 7 »), puis fondu au départ.
  - Test : en changeant les attributs à la main (avant que L soit dans `main`), puis en vrai avec L : le panneau suit l'état et le compte à rebours ; captures ; aucune erreur.
  - Fait (2026-12-08) : panneau holographique (BillboardGui de 24 × 10,7 studs, dessiné à 360 × 160 px puis mis à l'échelle) sur la Part `Panneau`, rattaché à nouveau si elle revient avec le streaming. Badges OUVERT (cyan), DÉCOMPTE N (bleu qui pulse), EN MISSION (violet), SCELLÉ (gris, sceau hexagonal qui tourne), « N / 4 » et 4 losanges (attribut `JoueursMax` s'il existe). Dans le cercle : anneau de 24 traits qui se vide, grand chiffre, nom de la mission ; flash violet quand `Zone` passe à `Mission`. Testé en Play avec un faux Nexus et des attributs posés à la main (les 4 états, décompte, départ). **À refaire en vrai quand le lot L sera dans `main`.**

- [x] **T2c.8 : Stands du Nexus (coquilles)**
  - Scripts : `StarterPlayerScripts.Controllers.StationController` (nouveau)
  - Dépend de : T2c.6 (`UiStyle`)
  - Contenu : un `ProximityPrompt` (créé côté client, touche F, car E est réservée au pouvoir) sur le `Comptoir` de chaque stand (`Boutique`, `Forge`, `Dechetterie`). Il ouvre la fenêtre du stand dans le style commun : titre, onglets prévus (Boutique : Acheter ; Forge : Fabriquer, Améliorer ; Déchetterie : Vendre les objets lâchés) et un message « Bientôt disponible ». Fermeture : bouton X, Échap ou B, ou en s'éloignant. Une seule fenêtre ouverte à la fois.
  - Test : en Play, s'approcher d'un comptoir → l'invite apparaît ; l'ouvrir (vrai clic ou touche F simulée) → la bonne fenêtre ; s'éloigner la ferme ; captures ; aucune erreur.
  - Fait (2026-12-08) : invite « Ouvrir » (F, manette X) sur chaque `Comptoir`, fenêtre 720 × 460 au plus (90 % de l'écran sur mobile) : icône dessinée, titre, onglets (Boutique : Acheter ; Forge : Fabriquer, Améliorer ; Déchetterie : Vendre), grille holographique et BIENTÔT DISPONIBLE. Fermeture : X, Échap, B ou à plus de 16 studs du comptoir. Testé en Play : touche F, vrai clic sur un onglet, Échap, éloignement ; aucune erreur. Échap ouvre aussi le menu de Roblox (impossible à empêcher) : B ou X restent les fermetures propres.

### Passes Blender (lot K, après T2c.2, une à la fois, méthode : `docs/NEXUS.md` § 8)

Chaque passe : modèle Blender stylisé → rendus montrés au développeur → validation → export FBX, envoi, `DecorModels.Nexus.<Element>` → posé par `tools/map/nexus.luau` à la place des blocs → tags d'animation remis → capture en Play.

- [ ] **T2c.9 : Cristal de faille et ses 3 anneaux**
  - Test : le cristal flotte et les anneaux tournent en Play ; le développeur valide.
- [ ] **T2c.10 : Portails (anneau segmenté, anneau intérieur, estrade, sceau des portails scellés)**
  - Test : un portail ouvert et un portail scellé en Play ; la `Zone` et le `Panneau` n'ont pas bougé ; le développeur valide.
- [ ] **T2c.11 : Sol de la place et fissures lumineuses**
  - Test : on marche partout sans accroc ; les fissures pulsent ; le développeur valide.
- [ ] **T2c.12 : Forge** : remplacée par T2c.18 à T2c.20 (fonderie TETSU FORGE).
- [ ] **T2c.13 : Tours brisées et débris (kit de morceaux réutilisables)**
  - Test : les sommets flottent ; pas de baisse de FPS ; le développeur valide.
- [x] **T2c.14 : Déchetterie (broyeur, tapis, grue, ferraille)** (la boutique est passée dans T2c.15 à T2c.17) (fait le 2026-12-17 : casse KUZU YARD, asset 102508390627121, place v60 ; 27 modèles posés autour du Comptoir, inchangé ; grue, rouleaux, tapis, balance, gyrophare animés ; invite F vérifiée en Play, 59 FPS, aucune erreur ; détail dans `docs/NEXUS.md` § 5.5)
  - Test : le comptoir n'a pas bougé ; tout ce qui doit bouger bouge ; le développeur valide.

### Boutique : le konbini 24/7 RIFT-MART (tour 5, design : `docs/NEXUS.md` § 5.4)

- [x] **T2c.15 : Police NÉON et enseignes en tubes** (fait le 2026-12-09 : asset 74981436333360 ; `Enseigne_Nom` 3 768 triangles, `Enseigne_Kana` 1 550, `Picto_Ramen` 818 ; pivots en bas, au milieu, devant, WorldPivot à l'origine, face vers −Z ; rendus dans `Riftborn-references/visuels/boutique/rendus/N/`)
  - Scripts : `tools/police_neon.py` (nouveau), `tools/blender_enseignes.py` (nouveau), place : `ServerStorage.DecorModels.Nexus.Boutique` (`Enseigne_Nom`, `Enseigne_Kana`, `Picto_Ramen`)
  - Dépend de : –
  - Contenu : glyphes en double trait sur grille (A à Z, 0 à 9, `-`, `/`, `+`, `·`, et les katakana リフトマー), rendu Pillow pour validation ; puis tubes 3D dans Blender (tube à 6 faces, une MeshPart par lettre `Lettre_<n>`, électrodes et retours sombres, cadre, équerres et câbles en métal) ; pictogramme ramen ; import par Open Cloud.
  - Test : planche de la police validée par le développeur avant Blender ; rendus Blender validés ; triangles comptés ; modèles rangés avec le bon pivot.
- [x] **T2c.16 : Bâtiment du konbini et intégration** (fait le 2026-12-16 : bâtiment Blender posé face à la place, étages du kit, collisions en un bloc, lumières de vitrine et de bandeau, flaques ; enseignes et pictogramme sur les ancres, `NexusGresille` sur le I de RIFT et le ト ; abords posés en section 5 de `nexus.luau` ; testé en Play : invite F du comptoir qui ouvre la fenêtre BOUTIQUE, captures de nuit, aucune erreur ; rendus dans `Riftborn-references/visuels/boutique/rendus/O/`)
  - Scripts : `tools/blender_konbini.py` (nouveau), `tools/map/nexus.luau` (section 5 seulement), place : `Workspace.Nexus`, `ServerStorage.DecorModels.Nexus.Boutique.Konbini`
  - Dépend de : – (pose les modèles de T2c.15 et T2c.17 quand ils sont livrés)
  - Contenu : rez-de-chaussée vitré du kit élargi, intérieur éclairé (étagères, frigos, caisse), guichet de nuit, rideau, grille, auvent ; remplace les conteneurs ; pose les enseignes, le pictogramme et les abords à leurs ancres ; tags d'animation.
  - Test : `Nexus.Jeu.Stations.Boutique.Comptoir` n'a pas bougé et l'invite F marche ; captures en Play (de la place, de près, de nuit) ; FPS stable ; le développeur valide.
- [x] **T2c.17 : Abords du konbini** (fait le 2026-12-16 : asset 112665261037408, 9 modèles dans `DecorModels.Nexus.Boutique.Abords`, tous sous 800 triangles ; pivots du kit, face vers −Z ; mise en place depuis le FBX : tailles ÷ 100, position = (−x, z, y) du centre Blender, sans rotation ; panneaux ajoutés dans Roblox : marque SYNTH·EAU et vitre du distributeur, ardoise « OUVERT 24H » du chevalet ; lanternes en `NexusBalance`, une guirlande en `NexusPulse`)
  - Scripts : `tools/blender_konbini_abords.py` (nouveau), place : `ServerStorage.DecorModels.Nexus.Boutique.Abords`
  - Dépend de : –
  - Contenu : distributeur de boissons (écran `Neon` à part), lanternes en papier ambre, caisses de livraison, poubelles et sacs, chevalet « OUVERT 24H » (SurfaceGui), affichettes ; pivot en bas, −Z vers la rue (convention du kit).
  - Test : rendus validés par le développeur ; triangles comptés ; modèles rangés.

### Forge : la fonderie TETSU FORGE (tour 6, design : `docs/NEXUS.md` § 5.3)

- [x] **T2c.18 : Bâtiment de l'usine** (fait le 2026-12-16 ; **v4** validée le même jour : asset 101408313572841, 3 924 triangles en 23 MeshParts, toit plat équipé, bardage composite, béton banché, LED fines ; v3 gardée dans `Forge.Usine_v3` ; ancres dans `Usine.Ancres`, voir `docs/NEXUS.md` § 5.3 ; rendus dans `Riftborn-references/visuels/forge/rendus/Q/`)
  - Scripts : `tools/blender_forge_usine.py` (nouveau), place : `ServerStorage.DecorModels.Nexus.Forge.Usine`
  - Dépend de : –
  - Contenu : halle en béton et tôle, toit en sheds avec verrières, 2 cheminées, porte de quai roulante à moitié levée, passerelles, escalier, tuyaux, rayures, panneaux キケン ; ancres `Ancre_EnseigneNom`, `Ancre_EnseigneKana`, `Ancre_Four`, `Ancre_PontRoulant`, `Ancre_Enclume`, `Ancre_Reacteur`, `Ancre_Fumee1`, `Ancre_Fumee2` ; moins de 7 000 triangles.
  - Test : rendus envoyés au cerveau ; triangles comptés ; modèle rangé.
- [x] **T2c.19 : Machines et enseignes de la forge**
  - Scripts : `tools/blender_forge_machines.py` (nouveau), `tools/blender_enseignes.py` (ajout), `tools/police_neon.py` (glyphes フォージ キケン si besoin), place : `ServerStorage.DecorModels.Nexus.Forge` (`Four`, `PontRoulant`, `BrasRobot`, `MarteauPilon`, `Enclume`, `Cuve`, `Reacteur`, `Ratelier`, `Enseigne_Nom`, `Enseigne_Kana`)
  - Dépend de : T2c.15 (police NÉON)
  - Contenu : chaque machine à part, avec ses parties mobiles séparées et nommées (`Chariot`, `Tete`, `Bras_1`…) ; Neon pour le métal en fusion, les écrans et l'énergie de faille ; moins de 1 500 triangles par machine.
  - Test : rendus envoyés au cerveau ; triangles comptés ; modèles rangés.
- [x] **T2c.20 : Intégration et animations de la forge** (fait le 2026-12-16 : place v58 ; machines posées et animées, tag `NexusChaine` pour le bras robot, pub sur l'écran du toit ; Comptoir inchangé, invite F vérifiée en Play, aucune erreur)
  - Scripts : `tools/map/nexus.luau` (section 4 seulement), `Controllers/NexusDecor`, place : `Workspace.Nexus`
  - Dépend de : T2c.18, T2c.19 (pose ce qui est livré)
  - Contenu : remplace la halle actuelle, pose l'usine, les machines et les enseignes aux ancres ; animations côté client (pont roulant qui va et vient, marteau-pilon qui frappe avec étincelles, bras qui bougent, fumée et braises des cheminées, balise qui clignote, métal qui coule), rien au-delà de 250 studs.
  - Test : `Nexus.Jeu.Stations.Forge.Comptoir` n'a pas bougé et l'invite F marche ; captures en Play ; FPS stable.

### Intégration du Nexus Bas-Fonds (tour 7, maquette validée : `maquette/README.md`, `maquette/docs/HANDOFF.md`)

La maquette (étude 04, échelle 1,28, crépuscule à 17 h 43) devient le vrai Nexus. Références visuelles : `maquette/docs/RueSoir.jpg`, `ForgeSoir.jpg`, `MarcheSoir.jpg`, `HautSoir.jpg`. À garder : rues étroites, façades décalées, ajouts en tôle, immeubles denses en profondeur, crépuscule.

- [ ] ~~**T2c.21 : Le Nexus prend le plan Bas-Fonds**~~ (abandonnée le 2026-12-17 : le développeur préfère reconstruire de zéro, voir T2c.24 à T2c.26 ; portage arrêté sur la branche `map/nexus-basfonds`, 7b58a7b, non ramené)
  - Scripts : `tools/map/nexus.luau` (**toutes les sections sauf la 10**), place : `Workspace.Nexus`
  - Dépend de : –
  - Contenu : porter `maquette/tools/map/bas_fonds.luau` (et les données du plan de `maquette/tools/map/nexus_blockout.luau`) dans le générateur du jeu : un seul script, sans `NexusBlockout` dans la place, origine du jeu `(-2000, 100, 0)`, échelle 1,28 appliquée aux positions finales. Les lieux (portes, forge, boutique, déchetterie, entraînement, fontaine) gardent leurs modèles `DecorModels.Nexus` et leurs tags `NexusDecor`. Immeubles : remplacer la grille au pas de 17 et la direction `versCentre` par les normales de rue pour `posePub` et `fouillisFacade` ; garder `habillerMur`, SurfaceAppearance, graine 11, plafond des lumières publicitaires, silhouettes simplifiées. Section 9 (contrat) refaite aux nouvelles positions, avec le nouveau repère `Jeu.CibleCamera` (voir PARALLELE, tour 7).
  - Test : génération dans la place (verrou Studio), comparaison aux 4 captures *Soir.jpg (mêmes cadrages) ; en Play R6 : spawn, trajets vers les 5 lieux, collisions (pas de mur invisible ni de trou), invites F des 3 comptoirs, portail VilleEnvahie et retour, mannequins ; triangles, nombre d'instances et FPS relevés avant/après.
- [x] **T2c.22 : Contrat de jeu du nouveau Nexus (code)**
  - Scripts : `Controllers/TitleController`, `Controllers/StationController`, `Controllers/PortalController` (si besoin), `Services/HubService`, `Services/TrainingService` (si besoin)
  - Dépend de : – (contrat fixé dans PARALLELE, tour 7)
  - Contenu : l'écran titre vise `Jeu.CibleCamera` (rayon et hauteur d'orbite lus dans ses attributs, ancien calcul gardé en secours) et évite que la caméra passe dans les immeubles ; les invites des comptoirs ne se déclenchent plus à travers un mur ; le retour de mission au `PlayerSpawn` garde un dégagement sûr dans des rues étroites (pas d'apparition dans un mur ou sur un toit).
  - Test : en Play, sur le Nexus actuel avec un `CibleCamera` posé pour le test (non sauvegardé), puis sur le nouveau quand T2c.21 est dans `main` : orbite dégagée, invite F absente derrière un mur et présente devant, retour de mission au bon endroit ; aucune erreur.
  - Fait (2026-12-17), testé sur le Nexus actuel : orbite forcée trop basse (rayon 120, hauteur 8) → la caméra se rapproche devant les immeubles, jamais dedans ; sans `CibleCamera`, ancien cadrage identique. Invites : 7 cas sur 7 (mur de la Déchetterie, mur provisoire devant la Forge, devant les 3 comptoirs). Spawn : 20 apparitions avec un mur et un bloc provisoires, aucune dans le décor ; retour de mission par défaite au bon endroit. Corrigé au passage : le `PrimaryPart` du personnage est la tête, la racine est désormais placée directement.
  - Règle pour la map : un mur ne cache une invite et n'arrête la caméra que si sa collision a `CanCollide` **et** `CanQuery` (elle peut rester invisible).
  - Tour 8, version 63. Écran titre observé en Play. Les trois invites sont actives devant le comptoir et bloquées par un mur de test. Retour au Nexus après défaite vérifié.
- [x] **T2c.23 : Crépuscule en jeu**
  - Scripts : `tools/map/nexus.luau` (**section 10 seulement**), `Controllers/NexusDecor`, `tools/map/ambiance.luau` (si besoin)
  - Dépend de : –
  - Contenu : traduire les réglages validés de la maquette (`ClockTime` 17,72, Brightness 2,3, Ambient, OutdoorAmbient, ExposureCompensation −0,32, brume rose-orangée, ColorShift_Top orange, Bloom 0,33 / 26 / 1) dans `Nexus.Ambiance`, que `NexusDecor` applique côté client. Attention : avec une `Atmosphere`, `FogStart`/`FogEnd` ne comptent plus : rendre la brume de la maquette par l'Atmosphere. Vérifier le passage Nexus → mission → Nexus (la lumière de VilleEnvahie revient bien, puis le crépuscule). Les néons, vitrines et pubs restent lisibles au crépuscule.
  - Test : en Play, captures aux 4 cadrages des *Soir.jpg comparées à la maquette ; aller-retour en mission ; qualité graphique basse et haute ; FPS stable.
  - Fait (2026-12-17), testé sur le Nexus actuel : `Nexus.Ambiance` reprend le crépuscule de la maquette (ClockTime 17,72, Brightness 2,3, ExposureCompensation −0,32, ColorShift_Top `#FF8844`, Bloom 0,33 / 26 / 1, ciel par défaut). **Brume rendue par le brouillard (`FogColor` `#AC716B`, 55 → 530), sans `Atmosphere`** : 5 réglages d'Atmosphere comparés à la maquette, aucun ne donne le ciel sarcelle avec les façades lointaines saumon (sans haze, la brume prend la couleur du ciel ; avec, elle grise ou rosit tout le ciel). Le brouillard reproduit la maquette (qui n'a pas d'Atmosphere non plus), en qualité basse comme en haute. Détail dans `docs/NEXUS.md` § 3.
  - `NexusDecor` corrigé : une propriété de Lighting que la zone ne donne pas reprend sa valeur par défaut (avant, la teinte orangée et le brouillard du Nexus restaient en mission) ; il ne gère plus que les effets de la place et ses copies (avant, il pouvait détruire ou reprendre `ImpactFlash` d'`EffectsController`). Aller-retour Nexus → VilleEnvahie → Nexus : chaque lieu retrouve toute sa lumière.
  - FPS en Play dans Studio (2 Studio ouverts) : qualité haute 32 (mini 18), basse 42 (mini 22). Captures basse et haute : `Riftborn-references/visuels/basfonds/V/`.
  - [Captures et mesures finales du tour 8](NEXUS.md#4-le-plan) en qualités 1 et 21.

### Reconstruction du Nexus de zéro (tour 8, d'après la maquette Bas-Fonds, sans reprendre son code)

On garde l'esprit validé de la maquette (`maquette/docs/*Soir.jpg`, échelle 1,28, rues étroites, façades décalées, tôle, densité, crépuscule) et on corrige ses défauts (liste dans `docs/PARALLELE.md`, tour 8). `bas_fonds.luau` et `nexus_blockout.luau` servent de **lecture**, pas de source à recopier. Budget : `Workspace.Nexus` ≤ 12 000 instances, au moins les i/s d'aujourd'hui (39,7 à l'écran titre, 38,1 au spawn), viser 55.

- [x] **T2c.24 : Plan, rues et contrat**
  - Scripts : `tools/map/nexus.luau` (**section 0 PLAN (nouvelle), section 2, section 9**), `tools/map/plan_nexus.py` (nouveau, dessin du plan), `docs/NEXUS.md` § 4
  - Dépend de : –
  - Contenu : dessiner un nouveau plan dans la table `PLAN` (format dans PARALLELE, tour 8) : tracé qui n'est plus en damier, îlots irréguliers, bords de carte fermés, terminal des portes visible de loin, spawn dégagé, vue de départ composée. Puis le sol, les rues, trottoirs, venelles et la vie de la rue (section 2), et les repères de jeu (section 9) avec `Jeu.CibleCamera`.
  - Test : plan PNG validé par le cerveau puis poussé dans `main` en premier ; en Play R6 : trajets vers les 5 lieux, pas de mur invisible ni de trou, spawn dégagé, invites F, portail et retour.
- [x] **T2c.25 : Immeubles et ville en profondeur**
  - Scripts : `tools/map/nexus.luau` (**sections 8 et 11**)
  - Dépend de : format `PLAN` (peut commencer avec un plan provisoire)
  - Contenu : construire les immeubles sur les îlots de `PLAN`, façades et pubs orientées par les normales de rue, façades décalées, ajouts en tôle, fouillis, câbles ; fenêtres crédibles au crépuscule et la nuit (pas d'aplats blancs ni de bandes de couleur unie) ; toits habillés (pas de dalles brunes) ; silhouettes simples au loin ; horizon visible ; MaterialVariants du jeu.
  - Test : captures aux cadrages des *Soir.jpg ; instances, triangles et i/s relevés.
- [x] **T2c.26 : Lieux à leur nouvelle place**
  - Scripts : `tools/map/nexus.luau` (**sections 1, 3, 4, 5, 6, 7**)
  - Dépend de : format `PLAN` (emplacements `PLAN.lieux`)
  - Contenu : poser fontaine et statue, terminal des portes, forge TETSU FORGE, konbini, casse KUZU YARD, cour d'entraînement aux emplacements de `PLAN.lieux`, avec leurs abords, leurs animations et leurs collisions (CanCollide ⇒ CanQuery) ; attributs d'animation en studs remis à l'échelle ; pas de toit plein au-dessus des portails ; cour d'entraînement au niveau du sol ; casse sans rotation et sans raccourci qui la traverse.
  - Test : en Play, chaque lieu vu de près et depuis la rue, animations, invites F ; captures.

- [x] **T2c.27 : Plan « l'Éclair » (remplace le plan Bas-Fonds du tour 8)**
  - Scripts : `tools/map/plan_nexus.py`, `tools/map/nexus.luau` **section 0** (`PLAN`), `docs/NEXUS.md` § 4
  - Contenu : choisi le 2026-12-18 (page « Nexus : plans de ville »). Une grande rue en zigzag du nord au sud, statue au centre d'une place ronde (r ≈ 34) sur le coude central, **sans fissure lumineuse au sol**. Coordonnées de départ (studs, centre = statue, nord = −Z) : rue A(15,−140) B(−45,−78) C(0,0) D(52,72) E(−12,138) ; fêlure C → (−55,4) → (−75,22) → (−115,22). Lieux : Terminal (28,−166), Forge (−88,−130), RIFT-MART (90,122), KUZU YARD (−34,170), Entraînement (−144,22). **Resserrer le zigzag nord** : Terminal à ≈ 160 studs de marche de la statue (≈ 10 s en marchant) ; KUZU YARD peut rester loin. Départ au sud de la place, face à la statue. Taille ≈ 380 studs. Même format `PLAN` qu'au tour 8.
  - Test : PNG du plan validé par le cerveau ; trajets statue → chaque lieu mesurés.
  - Fait (2026-12-18) : plan v1 validé par le cerveau (`docs/NEXUS_PLAN.png`). Zigzag nord resserré : A(1, −106) B(−38, −66) ; à pied depuis la statue : Terminal 168 (10,5 s), Forge 134, RIFT-MART 118, Entraînement 156, KUZU YARD 181. Zone jouable 324 × 436.
- **Gabarit à l'échelle du joueur (règle du développeur, 2026-12-18, vaut pour T2c.27 à T2c.29)** : le joueur R6 mesure 5 studs (≈ 1,75 m), donc **1 m ≈ 3 studs**. L'ancien essai était trop petit : rez-de-chaussée de 7,68 studs (2,6 m), dessous des auvents à 5,2 (1,8 m), le joueur paraissait trop grand. Cotes à respecter (en studs) :
  | Élément | Cote |
  |---|---|
  | Porte d'entrée | 3 × 7 (porte de boutique double : 6 × 7) |
  | Rez-de-chaussée (boutique) | 12 de haut |
  | Étage courant | 9 à 10 de haut |
  | Dessous d'un auvent, d'une tôle, d'une passerelle | 9 au moins |
  | Comptoir | 3 de haut |
  | Fenêtre | 4 × 5, allège à 3 |
  | Grand-Rue (chaussée) | 20 à 24, plus 2 trottoirs de 6 à 8 |
  | Venelle | 9 à 12 |
  | Marche d'escalier | 0,6 de haut, 1 de profondeur |
  | Fourgon | 15 de long, 7 de haut |
  | Lampadaire | 14 à 16 |
  Les modules du kit et les modèles Blender sont mis à l'échelle pour tenir ces cotes (et non l'inverse). **Contrôle obligatoire** : un mannequin R6 de 5 studs posé dans chaque capture d'échelle (porte, vitrine, auvent, rue, place, comptoir), et chaque cote vérifiée par script avant de montrer le rendu. Si la rue s'élargit, garder les trajets de T2c.27 (≈ 10 s jusqu'au Terminal) en ajustant le plan, pas en rétrécissant le gabarit.
- [x] **T2c.28 : Rues et chemins façon Shibuya, place, immeubles posés (revu le 2026-12-18)**
  - Scripts : `tools/map/nexus.luau` sections 2, 8, 9, 11
  - Contenu : **changement de DA du 2026-12-18** (skill `da-riftborn` § 1, références `Riftborn-references/visuels/shibuya/`, défauts relevés par le développeur sur le témoin : `defauts_nexus.md`). Chemins à refaire : chaussée d'asphalte **mouillé et réfléchissant**, **passages piétons blancs très larges** (zébras) à chaque coude et un **carrefour en diagonale** (scramble) devant la place, flèches et lignes peintes, trottoirs clairs avec bordure nette, bornes et barrières basses ; **plus de tôles ni de poteaux** (refusés) : marquises légères accrochées aux façades, rares. Les immeubles viennent du nouveau kit de T2c.30 (tant qu'il n'est pas livré : volumes provisoires aux bonnes cotes, angles arrondis compris). Façades jamais noires : chaque immeuble porte des écrans, des vitrines éclairées et des fenêtres allumées.
  - Test : captures à hauteur de joueur R6 sur chaque segment et à chaque coude, comparées aux références ; budget 12 000 instances au plus, i/s au moins ceux de la v64.
  - Contrôle du 18/12 sur copie locale. Six raccords en R6 aller-retour, deux accès au comptoir, virage et fourgon testés. Rappel TETSU visible au départ. 11 269 instances sur 12 000. Sur des échantillons courts, 58 à 61 i/s contre 60 en v64. Parité stricte à revérifier en T2c.29. Captures dans Riftborn-references/visuels/eclair/Eclair*.jpg.
- [x] **T2c.29a — Premier témoin du dernier refuge**. Rationnement par étage, veille, vivres, abris, écran et enceinte. Entrée R6 contrôlée, 2 066 collisions inchangées. Les six parcours complets restent dans T2c.29.
- [x] **T2c.29b — Vieillissement du refuge**. Vitres fissurées et condamnées, coulures, lierre. 37 façades, 1 281 pièces sans collision, contact ni requête. En R6 côté marché, 60,3 i/s sur 180 images à caméra fixe.
- [x] **T2c.29c — Béton et lierre**. 15 linteaux fissurés dont 7 avec fers apparents. Patine totalise 1 494 pièces sans collision, contact ni requête. R6 marché, 60,3 i/s sur 180 images fixes.
- [ ] **T2c.29 : Lieux à leur place, guidage et passe finale**
  - Scripts : `tools/map/nexus.luau` sections 1, 3 à 7
  - Contenu : chaque lieu à son emplacement de `PLAN.lieux`, dans l'axe du segment qui part de la place (depuis la statue on voit un bout de façade, l'angle cache le reste). Guidage sans fissure : à chaque coude, l'enseigne du lieu suivant dépasse des toits dans l'axe de la rue ; Terminal des Failles en tour visible de partout ; statue repère. Section 10 (crépuscule) inchangée.
  - Test : en Play, les 6 trajets depuis le départ, les invites F, les portails, l'écran titre ; captures aux 4 cadrages dans `Riftborn-references/visuels/eclair/` ; **pas de sauvegarde cloud ni de publication sans l'accord du développeur**.
- [x] **T2c.30 : Kit d'immeubles Shibuya (refait de zéro)**
  - Fichiers : nouveau script `tools/blender_kit_shibuya.py`, fichier Blender `Riftborn-modeles\nexus\kit-shibuya\`, asset publié par Open Cloud, rangé dans `ServerStorage.DecorModels.Nexus.KitShibuya` ; doc `docs/NEXUS.md` § 8 (une sous-partie « Kit Shibuya »). Ne touche pas à `tools/map/nexus.luau` (c'est T2c.28).
  - Contenu : les immeubles actuels ont trop de défauts (trop noirs, tôles et poteaux mal faits, façades pauvres). Nouveau kit modulaire, style **Shibuya cyberpunk** : **angles arrondis** (pièces d'angle en quart de cercle de rayon 6 à 12, et au moins une **tour ronde** repère), murs-rideaux vitrés bleu nuit, panneaux clairs à bandeaux de fenêtres, façades porte-écrans (cadre prêt à recevoir un écran SurfaceGui de `nexus.luau`), rez-de-chaussée en vitrines, couronnements (enseigne de toit, écran, édicule technique), bandes LED d'arête en MeshParts `Neon` à part. Façades **plus détaillées** (meneaux, nez d'étage, retraits, climatiseurs propres, balcons fins), lumineuses la nuit. **Gabarit de T2c.28** : rez-de-chaussée 12, étage 9,5, travée de fenêtre 4 × 5, porte 3 × 7 ; modules par travée pour couvrir des façades de 18 à 34. Pivot en bas, au milieu, devant, −Z vers la rue (comme l'ancien kit) ; liste des pièces, tailles et ancres dans un `kit-shibuya/modules.json`. Léger : ≤ 400 triangles par module, compter avant l'export.
  - Test : rendus Blender de 3 immeubles assemblés (dont un angle arrondi et la tour ronde) à côté d'un mannequin R6, montrés au développeur pour accord ; puis import dans Studio, vérification des cotes et du pivot par script ; captures. Pas de sauvegarde cloud ni de publication de la place sans accord.
  - Fait le 2026-12-18 : 41 modules (356 triangles au plus, 4 222 en tout), asset 98191876790402 dans `ServerStorage.DecorModels.Nexus.KitShibuya`, contrat `Riftborn-modeles/nexus/kit-shibuya/modules.json`, doc `docs/NEXUS.md` § 8 « Kit Shibuya ». Couleurs validées par le développeur sur le rendu de nuit `apercu_3_angle_tour.png`. Vérifié par script : 185 pièces, tailles à 0,05 près (FBX réduit d'un facteur 97,9), pivots, orientation (façade vers −Z, sans miroir, angles de (0, −r) à (−r, 0)), gabarit (porte 3 × 7, fenêtre 4 × 5 à allège 3, marquise à 9). Capture 3D de Studio noire (Edit et Play) : rendus Blender dans `Riftborn-references/visuels/kit-shibuya/`.

## M3 : Progression

Tour 9 (lots S et X de `docs/PARALLELE.md`). Format des données : `Types.PlayerData` ; Remotes `PlayerDataChanged`, `AllocateStat`, `ResetStats` déjà déclarés.

- [x] **T3.1 : DataService (charger, sauvegarder, migrer)**
  - Scripts : `ServerScriptService.Services.DataService`, `ServerScriptService.Main` (une ligne d'init)
  - Contenu : clé `Player_<UserId>` dans le DataStore `Riftborn_v1` ; chargement au `PlayerAdded` avec `pcall` et 3 essais ; sauvegarde par `UpdateAsync` au départ du joueur, toutes les 60 s si modifié, et dans `BindToClose` ; champ `version` et fonction de migration ; données par défaut si le DataStore est inaccessible (Studio sans accès aux API) **sans jamais écraser** une sauvegarde qu'on n'a pas pu lire. API du contrat (voir PARALLELE) ; chaque `update` renvoie une copie au client par `PlayerDataChanged`.
  - Test : en Play avec l'accès aux API, changer l'or, quitter, relancer : l'or revient ; sans accès : partie jouable, avertissement unique dans l'Output.
- [x] **T3.1b : Verrou de session de la sauvegarde**
  - Scripts : `ServerScriptService.Services.DataService`, `tools/test_sauvegarde.luau`
  - Contenu : un joueur qui change vite de serveur ne perd plus sa progression ; le nouveau serveur attend la dernière écriture de l'ancien (30 s au plus). Nécessaire avant la Forge et les missions sur serveurs séparés.
  - Test : 16 cas sur deux serveurs simulés, hors de Studio. Passé en Play le 2026-12-31 : verrou posé au chargement, retiré à la fin, données identiques. Reste à faire : un changement de serveur dans le jeu publié.
- [ ] **T3.9 : Vaisseau de transport à la place des portails**
  - Scripts : `Data/Ship`, `ShipModel`, `ShipController`, `TravelController`, `HubService`, `WaveService`, `TravelService`
  - Contenu : le vaisseau posé sur le cercle décolle avec le groupe, puis le largue au-dessus de la map. Scènes de 5 à 6 s, bouton « Passer » (Entrée, A).
  - Test : dans Studio, à un joueur : embarquement à pied, départ, largage, « Passer », départ raté, changement de serveur.
  - Avis du développeur (1er janvier 2027) : rythme et caméra validés. Chute animée (`tools/largage_r15.py` : plongeon, salto, atterrissage), mouvement validé sur vidéo, testée en Play à un joueur.
  - Transport militaire modélisé (`tools/blender_vaisseau.py`, 32 pièces, 3 438 triangles, modèle 104778033749971), construit par le code depuis `Data/ShipMeshes`. Poussière et éclats à l'atterrissage, rampe qui ne cache plus le saut, lumières de la place prêtes avant le saut. Testé en Play à un joueur ; avis du développeur attendu.
  - Retour du développeur : vaisseau noir, décollage au-dessus des immeubles puis accélération vers le ciel, arrivée très rapide qui s'arrête avant le point de saut, demi-tour, saut en courant par la rampe arrière. Testé en Play à un joueur. Validé par le développeur.
  - Sons (`Data/ShipSounds`, `ShipAudio`, provenance dans `docs/SONS.md`) : moteur, décollage, accélération, arrivée, rampe, saut, vent, atterrissage. Testés en Play à un joueur, bouton Passer compris. Validés par le développeur.
  - Saut d'équipe (`DropService`, Remotes `DropReady`, `DropStart`, `DropDone`) : le groupe (4 au plus) saute du même vaisseau, à 0,35 s d'écart ; places fixes au sol. Le serveur donne l'heure et l'ordre, chaque client calcule la même trajectoire. Un retardataire (4 s d'attente) saute seul, la vague attend la fin du saut. Testé à 4 joueurs simulés dans Studio (groupe complet, départ d'un joueur, « Passer », retard). Validé par le développeur.
  - Reste à faire : scène de retour, plateformes à la place des arches (masquées par le code), essai à plusieurs vrais joueurs dans le jeu publié.
- [x] **T3.8 : Missions séparées, un serveur par groupe**
  - Scripts : `ServerScriptService.Services.TravelService`, `HubService`, `WaveService`, `StarterPlayerScripts.Controllers.TravelController`, `TitleController`, `tools/test_voyages.luau`
  - Contenu : à la fin du compte à rebours, le cercle part dans un serveur réservé de la même place et le portail se libère. La mission attend le groupe (20 s) et les sauvegardes ; un retardataire la rejoint. Défaite ou « Rentrer au Nexus » : Nexus public, sans écran titre. Échec : 3 essais, puis message.
  - Test : dans Studio (`TesterVoyages`), aller, retour par le bouton et retour après une défaite, sauvegarde intacte ; 15 cas simulés (groupes, retards, échecs). Reste à faire : à plusieurs vrais joueurs dans le jeu publié ; régler la taille des serveurs (12) sur la page du jeu.
- [x] **T3.2 : HUD niveau, XP et or**
  - Scripts : `StarterPlayerScripts.Controllers.HudController`
  - Contenu : niveau, barre d'XP et or en bas de l'écran, style `UiStyle` (police FAILLE pour le niveau), mis à jour par `PlayerDataChanged` ; petite animation quand le niveau monte.
  - Test : un `DataService.update` côté serveur change aussitôt l'affichage ; aucune erreur.
- [x] **T3.3 : Correctif : un ennemi poursuit un joueur resté au Nexus**
  - Scripts : `ServerScriptService.Enemies.EnemyAI`
  - Contenu : « Attempt to shapecast with distance 2159 (max 1024) » dans `hasClearLine` (appelé par `moveToward` et `chaseStep`). Ne viser que les joueurs dont `Zone == "Mission"`, revérifier la cible à chaque pas, et borner la distance du shapecast.
  - Test : un joueur en mission et un autre au Nexus (deux personnages en Play, ou un faux joueur) : aucun ennemi ne cible celui du Nexus, aucune erreur.
- [x] **T3.4 : Récompenses : XP et or à chaque ennemi tué**
  - Scripts : `Data/Enemies` (+ `Types`, bloc `EnemyConfig`), `Data/Progression`, `EnemyService` (signal de mort), `ProgressionService`
  - Contenu : champs `xp` et `gold` par ennemi (boss bien plus) ; multipliés par `1 + 0,05 × (vague − 1)` ; **partagés : chaque joueur en mission reçoit la récompense entière**. Courbe : `xpPourNiveau(n) = arrondi(50 × n^1,5)` ; 3 points par niveau ; niveau max 100 ; plusieurs niveaux d'un coup possibles.
  - Test : tuer des ennemis (commande de debug) fait monter XP, or et niveau ; les chiffres suivent la config.
  - Fait : Pirate 10 XP / 4 or, Mousse 6 / 3, Brute 25 / 10, Brisecoque 150 / 60, Capitaine Vortex 500 / 200. Signal `EnemyService.Died` (modèle, clé, vague d'apparition). Debug Studio : « /xp N », « /tuer ». Testé : 5 ennemis de la vague 3 → 47 XP et 18 or ; boss de la vague 10 → niveau 1 à 4 d'un coup (9 points).
- [x] **T3.5 : Effets des stats et remise à zéro**
  - Scripts : `ProgressionService`, `Data/Progression`, `CombatService` (calcul des dégâts du joueur, pas `damageHumanoid`), `CharacterService` (PV max), `MovementController` / `MovementService` (vitesse)
  - Contenu : Force +2 % de dégâts par point ; Vitalité +5 PV max par point (base 100) ; Agilité +0,5 % de vitesse par point (plafond +25 %, marche et course) ; Esprit et Énergie gardés pour M5 (sans effet). `AllocateStat(statId, n)` et `ResetStats` validés par le serveur (stat connue, entier > 0, points suffisants, anti-spam). Effets appliqués au spawn et dès qu'on dépense un point.
  - Test : 10 points en Vitalité → 150 PV max ; un client qui envoie trop de points, une stat inconnue ou un nombre négatif est refusé ; la remise à zéro rend tous les points.
  - Fait : effets recopiés en attributs du joueur par `ProgressionService` (`DamageMultiplier`, `SpeedMultiplier`, `Level`, `Points`, `Stat_<Id>`), PV max posés par `ProgressionService` (CharacterService et MovementService inchangés). Testé : 150 PV, coup d'Épée 10 → 12 avec 10 en Force, vitesse 16 → 16,8 avec 10 en Agilité ; trop de points, stat inconnue, négatif, NaN, décimal, table : refusés.
- [x] **T3.6 : Écran des stats**
  - Scripts : `StarterPlayerScripts.Controllers.StatsController` (+ `Main` client)
  - Contenu : touche C (et un bouton du HUD) : niveau, points libres, les 5 stats avec leur effet en clair, boutons +1 et +5, bouton « Remettre à zéro » avec confirmation. Style `UiStyle`, DA du skill `da-riftborn`.
  - Test : dépenser des points à l'écran change les PV / la vitesse en jeu ; captures de l'écran.
  - Fait : bouton « STATS [C] » en bas à gauche avec pastille rose des points libres ; panneau au-dessus de la barre d'objets de Roblox (qui prend sinon les clics du bas du panneau). Captures : `Riftborn-references/visuels/stats/`.

- [x] **T2c.29d — Shibuya après les incendies**. NEXUS dégrade la chaussée mouillée, HABITANTS superpose des affiches déchirées, IMMEUBLES juxtapose incendies et publicités lumineuses en panne. Contrôler à hauteur R6 et préserver les accès.

- [x] **T2c.29e — Nuit, NÉON et TETSU**. Contrôle des enseignes en Édition, éclairage R6 et chemin sans saut calculé vers le comptoir.

- [x] **T2c.29f — Passages piétons dégagés**. Demande du développeur (29/12) : les 44 barrières basses blanches qui encadraient les passages piétons sont retirées. Ne pas les remettre. Contrôlé en Édition.

- [x] Repos R15 dans Blender, boucle de 84 images à 30 i/s. Pieds fixes et raccord vérifiés. Intégration en jeu à faire.

- [x] Repos hybride Blender, haut R6 rigide et jambes R15. Raccord et pieds vérifiés sur 84 images.

- [x] Course hybride dans Blender, 34 images à 60 i/s. Raccord et hauteur des semelles vérifiés.

- [x] Sprint hybride V2 sur référence vidéo, contrôle des appuis et du raccord dans Blender.

- [x] Sprint V2 importé en KeyframeSequence et testé en Play sur R15 à 24 studs/s, genoux mobiles et coudes droits.

- [x] Sprint V3 testé en Play à 24 studs/s. Appuis et raccord vérifiés dans Blender.

- [x] Sprint V4 animé sur les 29 os existants du rig TK-DZ, export des 15 pièces et essai en Play à 24 studs/s.

- [x] Repos hybride et sprint V4 en Play R15. Transitions marche, sprint, arrêt et garde testées.

- [x] Repos hybride corrigé en Play, genoux en avant et chevilles stables sur le cycle.

- [x] **T2c.29g — TETSU FORGE au style de la ville**. Usine v5 refaite dans Blender, même forme, habillage Shibuya (détail : `docs/NEXUS.md` § 5.3). Rendus validés par le développeur. Testé en Play : trajet du départ au comptoir sans saut (8 s), touche F, collisions de l'angle arrondi, 60 i/s devant la forge. Place non sauvegardée dans le cloud.
- [x] **T2c.29h — TETSU FORGE redressée, cour ouverte**. Retour du développeur : forge de travers, marteau-pilon coincé entre trois murs. Détail : `docs/NEXUS.md` § 5.3. Testé en Play : départ → cour → impasse des Cuves → derrière le marteau → annexe → comptoir sans saut, touche F, 60 i/s. Aucune pièce changée à plus de 110 studs de la forge. Place non sauvegardée dans le cloud.
- [x] **T2c.29i — RIFT-MART, épicerie au style de la ville**. Bâtiment refait dans Blender (6 210 triangles, 31 pièces) et posé à la place du konbini en conteneurs (détail : `docs/NEXUS.md` § 5.4). Testé en Play : trajet du départ au comptoir en 7 s, touche F, collisions, onigiri qui tourne, néon fatigué, aucune erreur nouvelle, 54 i/s devant la boutique. Le reste du Nexus n'a pas bougé (comparaison pièce par pièce).
- [x] **T2c.29j — Ciel du Nexus et course V5**. Ciel peint (nuages, tourbillon violet autour de la Faille ; détail : `docs/NEXUS.md` § 3), lumière de nuit réglée. Course R15 refaite dans Blender (`tools/sprint_r15_v5.py`), calée sur les proportions du joueur et publiée. Testé en Play : 24 studs/s, pieds au sol, passage course → marche → arrêt, aller-retour d'éclairage Nexus → Mission → Nexus.
- [x] **T2c.29k — Déchetterie visitable**. Portique KUZU YARD ouvert dans l'axe de la Grand-Rue, allée libre, hall « RACHAT » au fond où l'on entre, Kuzu derrière le comptoir (F « Parler », trois choix, fenêtre Vendre). Testé en Play : trajet rue → hall, collisions, esquive contre le comptoir, dialogue, fermetures, 60 images/s. La vente elle-même attend le butin et l'inventaire.
- [x] **T2c.29l — Portail complet et tas de ferraille**. À la demande du développeur : deux battants visibles, enseigne au dos, trois tas refaits en vraies pièces. Testé en Play : trajet, collisions, grue, 58 images/s.
- [x] **T2c.29m — Matières de la ville**. Essai E « dosé » choisi par le développeur : route, dalles, crépi, carreaux, brique et béton en textures photo, joints courbes autour de la place, trois familles d'immeubles (81 gardés, 53 foncés, 90 changés), quelques tuyaux, climatiseurs et affiches (détail : `docs/NEXUS.md`, « Matières de la ville »). Testé en Play : mêmes vues que l'essai, marche sur la rue, aucune erreur nouvelle, 56 images/s. Téléphone non testé.
- [x] **T2c.29n — Grain léger sur les lieux**. Murs clairs de la forge, de la déchetterie et de l'épicerie en crépi fin, bien plus propre que les immeubles, couleur inchangée à l'écran (demande du développeur). Testé en Play : couleurs comparées avant et après, 58 images/s.
- [x] **T2c.31 — Centre d'entraînement**. Labo de recherche cyberpunk au bout de la rue de la Fêlure (détail : `docs/NEXUS.md` § 5.6). Posé dans Studio et testé en Play : entrée à pied, sols et murs, 12 mannequins dont 4 qui attaquent, 60 images/s. Validé par le développeur, place sauvegardée (version 166). Lasers, défis et records : T2c.32.
- [x] **T2c.32 — Lasers, défis et records du centre**. Six lasers à passer en esquivant sur la piste de dash ; trois défis notés de S à D, lancés depuis la borne ; les 5 meilleurs de chaque défi sur le grand écran (détail : `docs/NEXUS.md` § 5.6). Testé en Play à un joueur : les trois défis, abandon, départ trop tôt, records relus après redémarrage. À essayer à plusieurs et à la manette.
- [ ] **Vente à la déchetterie** : objets, prix et échange côté serveur, quand `LootService` et `InventoryService` existeront. Le point d'entrée est `StationController` (station `Dechetterie`).
- [ ] **Esquive contre un mur** (`MovementController.tryDash`) : la force est sans limite, le joueur traverse les parois fines, grimpe sur les obstacles bas ou part en arrière et tombe.

- [x] **T3.7 : Interface « Enseignes » : combat et onglets**
  - Scripts : `UiStyle`, `HudController`, `MovementController` (case d'esquive), `StatsController` (son bouton devient un onglet), nouveaux `TabsController`, `WeaponBarController`, `InputActions` ; `FailleFont` (titres trop petits et décentrés sous un `UIScale`)
  - Contenu : vague et ennemis restants, barre du boss, niveau / vie / XP / or, barre d'armes à la place de celle de Roblox (1 à 5, L1 / R1, toucher ; rappuyer range l'arme), recharge de l'esquive ; placement dessiné par le développeur : onglets à gauche (deux par ligne), vague et boss tout en haut, Réglages en haut à droite et « Rentrer au Nexus » dessous ; seul Stats est ouvert, les autres répondent « Bientôt ».
  - Testé en Play : Nexus, vague 10 avec boss, mort et réapparition, armes au clavier et au clic, onglet Stats, retour au Nexus avec confirmation, montée de niveau, iPhone 17 Pro en paysage et au toucher. Pas testé : manette.
- [x] **Alertes de combat** : compteur de coups, gains, nom de l'arme, vie basse, annonces de vague (`AlertsController`).
- [x] **Barres aux bouts de travers** (vie, boss, XP), dessinées par le code (`UiStyle.bar`) ; à chaque coup, la partie perdue devient claire puis se vide (un morceau qui tombe a été essayé puis refusé). Validé par le développeur sur une maquette animée ; testé en Play : coups rapprochés, soin, mort et réapparition, boss.
- [x] **Images du HUD** : cadre de vague fendu (fente violette), ombre douce derrière les onglets, les armes et l'esquive, icône Missions en contrat. Testé en Play : PC, iPhone 17 Pro simulé (clavier et toucher), boss, compte à rebours, vague à trois chiffres.
- [x] **Retouches du HUD** (défauts vus sur PC et téléphone) : nombre de la vague lisible sur la fente, barres et chiffres alignés, niveau plus lisible ; au toucher, boutons Course et Esquive dessinés (`MovementController`), armes déplacées à droite, interface plus grande, lueur jusqu'aux bords ; icône d'arme parfois vide corrigée ; Réglages en engrenage. Testé en Play : PC et iPhone 17 Pro simulé.
- [x] **Écran Stats en pentagone** (`StatsController`) : plus de panneau, forme qui montre la répartition des points, une couleur par stat, Esprit et Énergie éteintes et sans boutons tant qu'elles n'ont pas d'effet ; le reste de l'interface est caché quand il est ouvert. Testé en Play : PC (clics, remise à zéro, mission), iPhone 17 Pro simulé, touches Select et B de la manette. Reste : déplacement à la croix avec une vraie manette.
- [x] **Écran de la forge** (`ForgeController`) : les armes du joueur en cases à gauche, celle qu'on choisit en grand, dix niveaux dessous (flèches de défilement essayées puis refusées) ; onglets Améliorer (armes du joueur) et Fabriquer (les autres). Vitrine seulement : ni coût ni amélioration avant M4, le bouton dit « Bientôt ». Pièces partagées avec l'écran Stats dans `ScreenKit`. Corrigé au passage : manche du katana décalé dans son image, barre d'armes comprise. Testé en Play : PC (F, B, choix d'une arme, onglets, colonne pleine, éloignement, Stats bloqué pendant la forge puis intact), iPhone 17 Pro simulé au toucher. Reste : vraie manette.
- [ ] **Interface « Enseignes » : le reste** : boutique, déchetterie (et son vendeur), borne des défis, portails, écran titre, défaite, fin de mission ; picto à part pour Codex.
