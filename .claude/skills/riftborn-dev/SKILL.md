---
name: riftborn-dev
description: Règles de développement du jeu Roblox Riftborn (Luau, code écrit dans Studio via le MCP, sans Rojo) : déroulement d'une tâche, tests faits par Claude, sécurité des modèles de la Toolbox. À charger avant toute tâche de code ou d'ajout de modèle sur Riftborn.
---

# Riftborn : règles du projet

Ces règles complètent les skills `dev-luau-roblox` et `gestion-projet-jeu-roblox`, et **passent avant eux** en cas de différence.

## Code : pas de Rojo

- Tout le code vit dans la place Studio. Il est écrit avec le MCP (`multi_edit`, `execute_luau`). Il n'y a pas de dossier `src/`.
- **Sauvegarder la place** (`save_place`) après chaque modification, hors playtest, sans le demander.
- git ne versionne que `docs/` et `.claude/`. Après chaque tâche validée : case cochée dans `docs/TASKS.md`, avancement mis à jour dans `docs/ROADMAP.md`, commit `T1.3: …`.
- Architecture de référence : `docs/ARCHITECTURE.md` (serveur qui fait autorité, config dans `ReplicatedStorage.Shared.Data`, 1 service = 1 responsabilité).

## Rythme : enchaîner les tâches liées

- Quand plusieurs tâches se suivent et vont ensemble (ex. IA de l'ennemi → ses attaques → mort et réapparition → effets visuels), **les faire d'une traite**, sans s'arrêter entre elles. S'arrêter coûte trop de temps.
- Pour chaque tâche du lot : coder → tester par MCP → corriger → cocher + commit. Puis passer à la suivante sans attendre.
- S'arrêter seulement : à la fin du lot ou du jalon, quand un test manuel de l'utilisateur est indispensable pour continuer, ou quand une décision de design lui revient.
- À la fin : un seul compte rendu court de tout le lot (ce qui marche, ce qui a été corrigé, ce qu'il doit regarder lui-même).

## Tests : Claude les fait lui-même

- Tout ce qui peut se tester par MCP, Claude le teste : barre de commande, Play, `execute_luau` côté Server/Client, clics simulés, lecture de l'Output.
- À l'utilisateur, on donne **seulement le résultat** (ça marche / ça ne marche pas, et pourquoi), pas des étapes à refaire.
- On ne lui demande un test à la main que pour ce que le MCP ne peut pas juger : ressenti, rendu visuel, contrôles, test à 2 joueurs.
- `tool:Activate()` déclenche `Activated` 2 fois : pour compter des clics, utiliser un vrai clic (`user_mouse_input`).

## Modèles de la Toolbox (sécurité)

Les modèles gratuits peuvent cacher des scripts malveillants (backdoors), **même quand leur description dit « No scripts »**. Exemple vécu : un pirate « sans scripts » cachait 2 scripts, une interface et un RemoteFunction dans `Torso.NeckAttachment`.

- **Toujours vérifier** un modèle juste après l'insertion, **avant tout playtest** : parcourir tous les descendants (`GetDescendants`) et chercher les `LuaSourceContainer` (Script, LocalScript, ModuleScript), jusqu'au fond des parties et des attachments.
- **Nettoyer par liste blanche**, pas seulement en supprimant les scripts visibles : ne garder que le corps et l'apparence (Part, MeshPart, SpecialMesh, Decal, Motor6D, Weld, Attachment, Humanoid, Animator, Shirt, Pants, Accessory, BodyColors, CharacterMesh, et les Value des accessoires). Tout le reste est supprimé.
- Un modèle suspect (scripts cachés, interfaces, Remotes) : le **supprimer entièrement** et en prendre un autre. Préférer les créateurs vérifiés et les comptes encore actifs.
- **On ne garde jamais le code d'un modèle** : mouvement, dégâts, IA, animations par script… tout est écrit par nous. Le modèle ne fournit que l'apparence.
- Phase démo/test : des modèles gratuits suffisent, sans perdre de temps sur le choix. Les vrais personnages (créés ou repris) viendront plus tard, avec la même règle.
- Rangement : armes dans `ServerStorage.WeaponModels`, ennemis dans `ServerStorage.EnemyModels`, nommés avec leur clé de config (`Epee`, `PirateDeFaille`).

## Pièges Luau déjà rencontrés

- Pas de table « faible » (`__mode = "k"`) avec des Instances comme clés : Luau peut la vider alors que l'objet existe encore. Utiliser une table normale et retirer l'entrée sur `Destroying`.
- Une ligne qui commence par `(` juste après une instruction est ambiguë en Luau : passer par une variable locale.
- En mode Edit, `require` garde l'ancienne version d'un module en cache : pour tester un module modifié, utiliser un clone ou un playtest.
