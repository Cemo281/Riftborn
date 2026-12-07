# RIFTBORN : Tâches

> Seuls le jalon en cours et le suivant sont découpés. Une tâche = 30 min à 2 h.
> La place est sauvegardée par Claude (MCP) après chaque modification. Après chaque tâche validée : case cochée + commit git de la doc `T1.3: …`.

## M0 : Setup

- [x] **T0.1 : Squelette des scripts dans Studio**
  - Scripts : les 34 scripts de `ARCHITECTURE.md`, en-tête seulement
  - Dépend de : –
  - Test dans Studio : l'Explorer montre `ServerScriptService.Main`, `StarterPlayerScripts.Main`, `ReplicatedStorage.Shared` et leurs dossiers ; un playtest se lance sans erreur.

- [ ] **T0.2 : Messages de démarrage**
  - Scripts : `ServerScriptService.Main`, `StarterPlayerScripts.Main`
  - Dépend de : T0.1
  - Faire : un `print` de démarrage dans les deux scripts.
  - Test dans Studio : en Play, l'Output affiche `[Riftborn] Serveur démarré` et `[Riftborn] Client démarré`.

- [ ] **T0.3 : Baseplate de test et sauvegarde**
  - Scripts : aucun (place Studio)
  - Dépend de : T0.2
  - Faire : garder la Baseplate et le SpawnLocation, sauvegarder la place (elle devient la référence du code).
  - Test dans Studio : File > Version History montre la nouvelle version.

## M1 : Combat de base

- [ ] **T1.1 : Config des armes et des ennemis**
  - Scripts : `ReplicatedStorage.Shared.Data.Weapons`, `ReplicatedStorage.Shared.Data.Enemies`, `ReplicatedStorage.Shared.Data.Rarities`, `ReplicatedStorage.Shared.Types`
  - Dépend de : T0.3
  - Contenu : Épée, Katana, Lance (dégâts, portée, cooldown) et un ennemi « Pirate de faille » (PV, dégâts, vitesse, portée).
  - Test dans Studio : dans la barre de commande, `require(game.ReplicatedStorage.Shared.Data.Weapons).Epee.baseDamage` affiche la bonne valeur.

- [ ] **T1.2 : Module Remotes**
  - Scripts : `ReplicatedStorage.Shared.Remotes`, `ServerScriptService.Main`
  - Dépend de : T0.3
  - Contenu : le serveur crée les RemoteEvents dans un dossier `ReplicatedStorage.Remotes` ; le client les récupère avec `WaitForChild`.
  - Test dans Studio : en Play, `ReplicatedStorage.Remotes` contient `AttackRequest`.

- [ ] **T1.3 : Donner l'Épée au joueur et envoyer l'attaque**
  - Scripts : `StarterPlayerScripts.Controllers.CombatController`, `ServerScriptService.Services.CombatService`
  - Dépend de : T1.1, T1.2
  - Contenu : le serveur donne un Tool « Épée » (modèle Toolbox nettoyé) ; au clic, le client envoie `AttackRequest`.
  - Test dans Studio : en Play, l'Épée est dans la main ; chaque clic affiche `[Combat] attaque reçue de <joueur>` dans l'Output serveur.

- [ ] **T1.4 : Le serveur valide l'attaque et applique les dégâts**
  - Scripts : `ServerScriptService.Services.CombatService`, `ServerScriptService.Util.RateLimit`
  - Dépend de : T1.3
  - Contenu : vérif du cooldown de l'arme, zone de frappe devant le joueur, dégâts lus dans `Weapons`.
  - Test dans Studio : un mannequin (Humanoid) à portée perd des PV ; spammer le clic ne dépasse pas le cooldown ; un mannequin loin ne perd rien.

- [ ] **T1.5 : Faire apparaître un ennemi**
  - Scripts : `ServerScriptService.Services.EnemyService`, place Studio (`ServerStorage.EnemyModels`)
  - Dépend de : T1.1
  - Contenu : modèle de la Toolbox (scripts retirés) rangé dans `ServerStorage` ; l'ennemi apparaît avec les PV de la config.
  - Test dans Studio : en Play, un « Pirate de faille » apparaît avec ses PV.

- [ ] **T1.6 : L'ennemi poursuit le joueur le plus proche**
  - Scripts : `ServerScriptService.Enemies.EnemyAI`
  - Dépend de : T1.5
  - Test dans Studio : l'ennemi suit le joueur ; avec 2 joueurs (Test > Clients and Servers), il suit le plus proche.

- [ ] **T1.7 : L'ennemi attaque au corps à corps**
  - Scripts : `ServerScriptService.Enemies.EnemyAI`, `ServerScriptService.Services.CombatService`
  - Dépend de : T1.6
  - Test dans Studio : au contact, le joueur perd les PV prévus dans `Enemies`, au rythme du cooldown.

- [ ] **T1.8 : Mort et réapparition**
  - Scripts : `ServerScriptService.Services.EnemyService`, `ServerScriptService.Services.CombatService`
  - Dépend de : T1.4, T1.7
  - Contenu : l'ennemi mort disparaît puis un nouveau apparaît ; le joueur mort réapparaît au SpawnLocation.
  - Test dans Studio : tuer l'ennemi → il revient après 3 s ; se laisser tuer → réapparition.

- [ ] **T1.9 : Retours visuels du combat**
  - Scripts : `StarterPlayerScripts.Controllers.HudController`, `StarterPlayerScripts.Controllers.EffectsController`, `ReplicatedStorage.Shared.Remotes`
  - Dépend de : T1.8
  - Contenu : barre de PV au-dessus de l'ennemi, nombre de dégâts qui s'envole (Remote `DamageDealt`), animation d'attaque simple.
  - Test dans Studio : chaque coup montre un nombre ; la barre de PV baisse ; aucune erreur après 2 min de jeu.
