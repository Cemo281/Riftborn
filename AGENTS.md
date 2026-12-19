# Riftborn : consignes pour les agents

Jeu Roblox en Luau (vagues d'ennemis, progression, forge, pouvoirs) avec un hub, le Nexus. Le développeur parle français : réponds en français, simplement.

## Avant tout
Lis `C:\Users\alice\Documents\Roblox\Riftborn-coordination\LISEZMOI.md` (hors dépôt) : état en cours, mémoire du projet, guides détaillés, messages de reprise par rôle, boîte aux lettres entre agents.

## Organisation
- Un **coordinateur** discute avec le développeur, découpe le travail et valide ; **3 terminaux** font chacun un lot. Chaque terminal a un nom en clair (NEXUS, IMMEUBLES…) qu'il écrit en tête de chacun de ses messages.
- Chaque agent travaille dans **son propre worktree** et sur **sa propre branche** (`feat/`, `fix/`, `map/`, `ui/`, `docs/`), jamais directement sur `main` ni dans le dossier principal. Un lot ne modifie que les fichiers listés dans `docs/PARALLELE.md`.
- Fin de tâche : testée, case cochée dans `docs/TASKS.md`, `docs/ROADMAP.md` à jour, commit `T2c.28: …`, `git rebase origin/main`, `git push origin HEAD:main`.

## Code et Studio
- Le code vit dans `src/` et se modifie **uniquement dans les fichiers** ; Rojo le synchronise vers Studio. Ne jamais modifier un script dans Studio.
- **Un seul** `rojo serve` (port 34872, dossier `Riftborn-studio`). Ne jamais en lancer un autre.
- Studio est partagé par un verrou : `tools\studio.ps1 prendre -Nom <branche>` avant toute modification ou tout Play, `sync` après une modification du code, `rendre` dès que les tests sont finis (Play arrêté). Si « OCCUPÉ » : `attendre`, sans jamais forcer.
- Les tests se font par l'agent lui-même (Play, commandes, captures) ; au développeur, on ne donne que le résultat. On ne lui demande que ce qu'un outil ne peut pas juger (ressenti, goût).
- Avant une commande que le développeur doit autoriser, dire en une phrase ce qu'elle fait.
- **Aucune sauvegarde cloud ni publication de la place sans l'accord du développeur.**

## Règles du dépôt
- Aucun nom d'outil ou d'assistant d'IA dans le dépôt : ni dans les commits (pas de ligne `Co-Authored-By`), ni dans la doc, ni dans les commentaires. Dire « l'agent ».
- Modèles de la Toolbox : vérifier tous les descendants, nettoyer par liste blanche, ne jamais garder leur code.
- Toute animation et toute modélisation Blender partent du rig `blender/rig_r6.blend` (jamais modifié). Les joueurs sont en R15 depuis le 2026-12-19 : une animation faite sur ce rig se convertit avec `tools/r6_vers_r15.py` avant publication. Modèles légers, triangles comptés avant l'export.
- Direction artistique (Nexus : cyberpunk façon Shibuya la nuit, depuis le 2026-12-18) : voir le guide cité dans `LISEZMOI.md` et `docs/NEXUS.md`.

## Docs
`docs/TASKS.md` (tâches) · `docs/PARALLELE.md` (lots, contrats) · `docs/DECISIONS.md` · `docs/ARCHITECTURE.md` · `docs/NEXUS.md` · `docs/GDD.md` · `docs/ROADMAP.md`
