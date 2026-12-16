# Nexus · Bas-Fonds

La version validée est l’étude 04, à l’échelle 1,28, au crépuscule vers 17 h 43.

![Ruelle au crépuscule](docs/RueSoir.jpg)

[Forge](docs/ForgeSoir.jpg) · [Marché](docs/MarcheSoir.jpg) · [Vue aérienne](docs/HautSoir.jpg)

## Ouvrir la maquette

1. Extraire [NexusBasFonds.zip](NexusBasFonds.zip) dans un dossier vide.
2. Ouvrir le fichier NexusBasFonds.rbxlx dans Roblox Studio. La scène est déjà construite.
3. Lire les [notes de reprise](docs/HANDOFF.md) pour préparer l’intégration au jeu.

Le fichier ouvert dans Studio est une copie de travail ignorée par Git. Pour versionner
une nouvelle scène, enregistrer la place locale puis actualiser l’archive.

## Reconstruction

Dans la copie extraite, en mode Edit, exécuter [bas_fonds.luau](tools/map/bas_fonds.luau)
dans la barre de commande pour remplacer le décor et réappliquer l’éclairage.
Le script utilise NexusBlockout et DecorModels.Nexus déjà présents dans ServerStorage.
Les scripts Python produisent les plans et les volumes des études précédentes.
Exécuter leurs commandes depuis le dossier maquette.
