# Crée un fichier Blender de travail à partir du rig R6 du projet (blender/rig_r6.blend).
# Toute animation et toute modélisation commencent par une copie de ce rig : même échelle (1 unité = 1 stud),
# mêmes contrôles, même export vers Roblox. Le rig de référence n'est jamais modifié.
#
# Usage : tools\nouveau_blend.ps1 -Nom marche [-Categorie animations]
#   -> C:\Users\alice\Documents\Roblox\Riftborn-modeles\animations\marche\marche.blend (hors git)
# Catégories courantes : animations, personnages, armes, accessoires, nexus.
param(
	[Parameter(Mandatory = $true)][string]$Nom,
	[string]$Categorie = "animations"
)
$ErrorActionPreference = "Stop"
$rig = Join-Path (Split-Path $PSScriptRoot -Parent) "blender\rig_r6.blend"
if (-not (Test-Path $rig)) {
	# Depuis un worktree sans le rig : prendre celui du dossier principal.
	$rig = "C:\Users\alice\Documents\Roblox\Riftborn\blender\rig_r6.blend"
}
if (-not (Test-Path $rig)) { throw "Rig introuvable : $rig" }

$dossier = Join-Path "C:\Users\alice\Documents\Roblox\Riftborn-modeles" (Join-Path $Categorie $Nom)
$fichier = Join-Path $dossier "$Nom.blend"
if (Test-Path $fichier) { throw "Existe déjà, rien n'est écrasé : $fichier" }
New-Item -ItemType Directory -Force $dossier | Out-Null
Copy-Item $rig $fichier
Write-Output $fichier
