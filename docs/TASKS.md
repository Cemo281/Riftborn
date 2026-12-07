# RIFTBORN : Tâches

> Seuls le jalon en cours et le suivant sont découpés. Une tâche = 30 min à 2 h.
> Après chaque tâche validée : case cochée + commit git `T1.3: …`.

## M0 : Setup

- [ ] **T0.1 : Installer Rojo et le plugin Studio**
  - Fichiers : `rokit.toml`
  - Dépend de : –
  - Faire : `rokit add rojo-rbx/rojo` dans le dossier du projet, puis `rojo plugin install` ; installer l'extension VS Code « Rojo ».
  - Test dans Studio : l'onglet Plugins affiche le bouton Rojo.

- [ ] **T0.2 : Squelette du projet Rojo** *(préparé pendant la session de démarrage, à vérifier)*
  - Fichiers : `default.project.json`, `src/**`
  - Dépend de : –
  - Test : `rojo build -o test.rbxlx` réussit sans erreur (puis supprimer `test.rbxlx`).

- [ ] **T0.3 : Premier sync et messages de démarrage**
  - Fichiers : `src/server/init.server.luau`, `src/client/init.client.luau`
  - Dépend de : T0.1, T0.2
  - Faire : `rojo serve`, cliquer « Connect » dans le plugin, ajouter un `print` de démarrage dans les deux scripts.
  - Test dans Studio : l'Explorer montre `ServerScriptService.Server`, `StarterPlayerScripts.Client`, `ReplicatedStorage.Shared`. En Play, l'Output affiche `[Riftborn] Serveur démarré` et `[Riftborn] Client démarré`. Modifier le texte dans VS Code le met à jour dans Studio.

- [ ] **T0.4 : Confort de VS Code (Luau LSP + StyLua)**
  - Fichiers : `stylua.toml`, `.vscode/settings.json`
  - Dépend de : T0.1
  - Test : l'autocomplétion de `game:GetService("Players")` marche dans VS Code et l'enregistrement formate le fichier.

- [ ] **T0.5 : Baseplate de test prête**
  - Fichiers : aucun (place Studio)
  - Dépend de : T0.3
  - Faire : garder la Baseplate et le SpawnLocation, sauvegarder la place, lancer un playtest par MCP.
  - Test dans Studio : un playtest démarre et s'arrête sans erreur dans l'Output.

## M1 : Combat de base

- [ ] **T1.1 : Config des armes et des ennemis**
  - Fichiers : `src/shared/Data/Weapons.luau`, `src/shared/Data/Enemies.luau`, `src/shared/Data/Rarities.luau`, `src/shared/Types.luau`
  - Dépend de : T0.3
  - Contenu : Épée, Katana, Lance (dégâts, portée, cooldown) et un ennemi « Pirate de faille » (PV, dégâts, vitesse, portée).
  - Test dans Studio : dans la barre de commande, `require(game.ReplicatedStorage.Shared.Data.Weapons).Epee.baseDamage` affiche la bonne valeur.

- [ ] **T1.2 : Module Remotes**
  - Fichiers : `src/shared/Remotes.luau`, `src/server/init.server.luau`
  - Dépend de : T0.3
  - Contenu : le serveur crée les RemoteEvents dans un dossier `ReplicatedStorage.Remotes` ; le client les récupère avec `WaitForChild`.
  - Test dans Studio : en Play, `ReplicatedStorage.Remotes` contient `AttackRequest`.

- [ ] **T1.3 : Donner l'Épée au joueur et envoyer l'attaque**
  - Fichiers : `src/client/Controllers/CombatController.luau`, `src/server/Services/CombatService.luau`
  - Dépend de : T1.1, T1.2
  - Contenu : le serveur donne un Tool « Épée » (modèle Toolbox nettoyé) ; au clic, le client envoie `AttackRequest`.
  - Test dans Studio : en Play, l'Épée est dans la main ; chaque clic affiche `[Combat] attaque reçue de <joueur>` dans l'Output serveur.

- [ ] **T1.4 : Le serveur valide l'attaque et applique les dégâts**
  - Fichiers : `src/server/Services/CombatService.luau`, `src/server/Util/RateLimit.luau`
  - Dépend de : T1.3
  - Contenu : vérif du cooldown de l'arme, zone de frappe devant le joueur, dégâts lus dans `Weapons.luau`.
  - Test dans Studio : un mannequin (Humanoid) à portée perd des PV ; spammer le clic ne dépasse pas le cooldown ; un mannequin loin ne perd rien.

- [ ] **T1.5 : Faire apparaître un ennemi**
  - Fichiers : `src/server/Services/EnemyService.luau`, place Studio (`ServerStorage.EnemyModels`)
  - Dépend de : T1.1
  - Contenu : modèle de la Toolbox (scripts retirés) rangé dans `ServerStorage` ; l'ennemi apparaît avec les PV de la config.
  - Test dans Studio : en Play, un « Pirate de faille » apparaît avec ses PV.

- [ ] **T1.6 : L'ennemi poursuit le joueur le plus proche**
  - Fichiers : `src/server/Enemies/EnemyAI.luau`
  - Dépend de : T1.5
  - Test dans Studio : l'ennemi suit le joueur ; avec 2 joueurs (Test > Clients and Servers), il suit le plus proche.

- [ ] **T1.7 : L'ennemi attaque au corps à corps**
  - Fichiers : `src/server/Enemies/EnemyAI.luau`, `src/server/Services/CombatService.luau`
  - Dépend de : T1.6
  - Test dans Studio : au contact, le joueur perd les PV prévus dans `Enemies.luau`, au rythme du cooldown.

- [ ] **T1.8 : Mort et réapparition**
  - Fichiers : `src/server/Services/EnemyService.luau`, `src/server/Services/CombatService.luau`
  - Dépend de : T1.4, T1.7
  - Contenu : l'ennemi mort disparaît puis un nouveau apparaît ; le joueur mort réapparaît au SpawnLocation.
  - Test dans Studio : tuer l'ennemi → il revient après 3 s ; se laisser tuer → réapparition.

- [ ] **T1.9 : Retours visuels du combat**
  - Fichiers : `src/client/Controllers/HudController.luau`, `src/client/Controllers/EffectsController.luau`, `src/shared/Remotes.luau`
  - Dépend de : T1.8
  - Contenu : barre de PV au-dessus de l'ennemi, nombre de dégâts qui s'envole (Remote `DamageDealt`), animation d'attaque simple.
  - Test dans Studio : chaque coup montre un nombre ; la barre de PV baisse ; aucune erreur après 2 min de jeu.
