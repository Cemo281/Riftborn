# RIFTBORN : Décisions

| Date | Décision | Pourquoi |
|---|---|---|
| 2026-12-07 | ~~Code synchronisé par Rojo ; map et modèles dans la place Studio via MCP.~~ Remplacée le même jour par la ligne suivante. | – |
| 2026-12-07 | ~~**Pas de Rojo.** Tout le code est écrit dans Studio via le MCP ; git ne garde que la doc.~~ Remplacée le même jour par la ligne suivante. | Choix du développeur : un seul outil, pas de synchronisation à gérer. |
| 2026-12-07 | **Retour à Rojo.** Le code vit dans `src/` (git), synchronisé vers Studio par `rojo serve`. Map et modèles restent dans la place. | Permettre plusieurs sessions Claude en parallèle : chacune travaille dans son propre worktree git, et les branches se fusionnent. Sans fichiers, tous les agents écrivaient au même endroit dans Studio. |
| 2026-12-07 | **Joueur en R6** (comme les ennemis). Marche par défaut, course en tenant Shift (clavier) ou L3 (manette). L'esquive devient une roulade animée. | Les références d'animation sont en R6 ; le R6 est beaucoup plus simple à animer. La marche garde la vitesse 16 pour ne pas changer l'équilibrage des ennemis. Le R6 est fait par le code (`CharacterService`), car le réglage est introuvable dans Studio ; le joueur garde l'apparence de son avatar. |
| 2026-12-07 | Pas de bibliothèque externe (Knit, ProfileService…) au départ. | Garder le code simple et compréhensible pour un débutant en Luau. |
| 2026-12-07 | Hub et arène dans la même place, Portail = déplacement du joueur. | La téléportation entre places est complexe à tester seul et inutile pour le MVP. |
| 2026-12-07 | Une partie de vagues par serveur, partagée par tous ses joueurs. | Évite de gérer plusieurs arènes en parallèle. |
| 2026-12-07 | L'Écho Gardien monte de niveau avec la stat Esprit (pas d'XP propre dans le MVP). | Un 2e système d'XP double le travail pour peu de gain au début. |
| 2026-12-07 | Les stats changent les valeurs, pas encore le type de dégâts. | Le « type de dégâts selon les stats » demande des résistances par ennemi : à faire après le MVP. |
| 2026-12-07 | ~~Pas d'esquive dans le MVP ; l'Agilité donne de la vitesse.~~ Remplacée par la ligne « M2b » plus bas. | – |
| 2026-12-07 | Fruit de Feu et Écho Gardien choisis gratuitement au Nexus dans le MVP. | Il faut pouvoir les tester sans système d'obtention (drop de fruit, invocation) : à concevoir après le MVP. |
| 2026-12-07 | Scripts retirés de tous les modèles de la Toolbox. | Les modèles gratuits contiennent parfois des scripts malveillants (backdoors). |
| 2026-12-07 | Identifiants de config sans accents (`Epee`, `FerDeFaille`) + champ `displayName`. | Évite les soucis d'encodage dans les clés et le DataStore. |
| 2026-12-07 | Modèles Toolbox nettoyés par **liste blanche** (on ne garde que les pièces, vêtements, accessoires, Humanoid…), pas seulement en retirant les scripts visibles. | Un pirate annoncé « sans scripts » cachait une backdoor dans `Torso.NeckAttachment`. |
| 2026-12-07 | Phase démo : modèles gratuits de la Toolbox, sans perdre de temps sur le choix. Les vrais personnages (créés ou repris) viendront après ; on ne garde alors que le modèle, et tout le code (mouvement, dégâts, IA) est écrit par nous. | Avancer vite sur le gameplay ; le code des modèles gratuits n'est ni fiable ni sûr. |
| 2026-12-07 | Le client attend aussi le cooldown de l'arme ; le serveur l'accepte avec une marge de 10 %. | Pas d'animation pour un coup refusé, et pas de refus injuste dû aux écarts du réseau. |
| 2026-12-07 | Mort : en solo, mort instantanée = fin de partie. En multi, le mort revient à la vague suivante ; tous morts = fin de partie. La réanimation par un partenaire (état « à terre ») viendra après le MVP. | Choix du développeur : le solo doit être tendu ; le multi garde de l'entraide sans bloquer le MVP. |
| 2026-12-07 | L'état des vagues passe par des **attributs** sur ReplicatedStorage, pas par un Remote `WaveChanged`. | Les attributs arrivent aussi chez un joueur qui rejoint en cours de partie, sans code en plus. |
| 2026-12-07 | L'arène est au centre de la place ; la Baseplate de test est retirée. Le Nexus (M6) sera construit à part. | Tester les vagues dans le vrai décor dès M2. |
| 2026-12-07 | Composition des vagues calculée par formule (`firstWave` + `spawnWeight` dans Enemies) plutôt qu'une liste écrite à la main. | Ajouter un ennemi = une entrée dans Enemies, il entre seul dans les vagues. |
| 2026-12-07 | **Nouveau jalon M2b « Sensations de combat »** après M2 : portée plus généreuse, combo, élan, recul, double saut et **esquive dans le MVP**. | Retour de test : combat trop simple, pas fluide, il faut être collé pour toucher. Le combat est le cœur du jeu : à régler avant d'empiler la progression. |
| 2026-12-07 | Arène actuelle (4 îles rondes) gardée pour les tests ; une arène détaillée, avec un thème lié au jeu à définir, viendra en M6. L'affichage des vagues (simple) plaît : on garde ce style. | Retour de test du développeur. |
| 2026-12-07 | Mousse, Brute et Brisecoque sont des variantes du Pirate de faille (taille et couleurs) ; le Capitaine Vortex est un rig R15 gratuit nettoyé. | Les modèles Toolbox essayés pour le Mousse et la Brute cachaient une backdoor (script « Runtime » avec interface et RemoteFunction) : supprimés. Phase démo : l'apparence viendra plus tard. |
| 2026-12-07 | L'aspiration du Vortex est une contrainte `LinearVelocity` (mode Line, force limitée) posée par le serveur sur la racine du joueur. | Le personnage est simulé par son client : déplacer sa racine depuis le serveur saccade. Force réglée en jeu pour qu'on puisse s'échapper en marchant. |
