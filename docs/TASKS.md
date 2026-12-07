# RIFTBORN : Tâches

> Seuls le jalon en cours et le suivant sont découpés. Une tâche = 30 min à 2 h.
> La place est sauvegardée par Claude (MCP) après chaque modification. Après chaque tâche validée : case cochée + commit git de la doc `T1.3: …`.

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

- [ ] **T2.5 : Deux nouveaux types d'ennemis**
  - Scripts : `ReplicatedStorage.Shared.Data.Enemies`, place Studio (`ServerStorage.EnemyModels`)
  - Dépend de : T2.3
  - Contenu : « Mousse de faille » (rapide, fragile) et « Brute de faille » (lente, résistante). Modèles gratuits nettoyés par liste blanche ; même IA que le pirate.
  - Test : les deux types apparaissent dans les vagues prévues, avec leurs PV et leur vitesse.

- [ ] **T2.6 : Mini-boss Quartier-maître Brisecoque (vague 5)**
  - Scripts : `ServerScriptService.Enemies.Bosses.Brisecoque`, `ReplicatedStorage.Shared.Data.Enemies`
  - Dépend de : T2.5
  - Contenu : il charge en ligne droite vers un joueur (signal visible avant la charge), puis reprend la poursuite.
  - Test : vague 5 → Brisecoque apparaît, charge, et ses dégâts de charge sont ceux de la config.

- [ ] **T2.7 : Boss Capitaine Vortex (vague 10)**
  - Scripts : `ServerScriptService.Enemies.Bosses.CapitaineVortex`, `ReplicatedStorage.Shared.Data.Enemies`
  - Dépend de : T2.6
  - Contenu : aspiration (attire les joueurs proches) puis onde de choc (dégâts autour de lui), avec un signal visible avant chaque attaque.
  - Test : vague 10 → le boss alterne aspiration et onde de choc ; on peut l'esquiver en s'éloignant.

- [ ] **T2.8 : Défaite et remise à zéro**
  - Scripts : `ServerScriptService.Services.WaveService`
  - Dépend de : T2.3
  - Contenu : en solo, la mort arrête la partie tout de suite. En multi, un joueur mort attend la vague suivante pour réapparaître ; si tous les joueurs sont morts, la partie s'arrête. Fin de partie : ennemis retirés, retour à l'état Attente (vague 1). Pas de réanimation dans le MVP.
  - Test : se laisser tuer seul → la partie revient à la vague 1 ; à 2 joueurs, un seul mort → la partie continue.

- [ ] **T2.9 : Commande de debug et passe d'équilibrage**
  - Scripts : `ServerScriptService.Services.WaveService`
  - Dépend de : T2.7, T2.8
  - Contenu : sauter à une vague précise, uniquement dans Studio (`RunService:IsStudio()`) ; jouer les vagues 1 à 20 et ajuster `Waves`.
  - Test : la commande marche dans Studio et pas en jeu publié ; vagues 1 à 20 jouables, difficiles à la fin ; aucune erreur dans l'Output.
