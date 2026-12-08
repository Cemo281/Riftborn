<#
	Extrait des images d'une vidéo de référence, pour pouvoir l’analyser image par image.

	tools\frames.ps1 -Video <chemin> [-Debut 1:32] [-Fin 1:40] [-Fps 10] [-Largeur 960]

	Les images vont dans Riftborn-references\images\<nom de la vidéo>_<début>\ (numérotées dans l'ordre).
	Garder des extraits courts : 5 à 20 s. Au-delà, baisser -Fps.
#>
param(
	[Parameter(Mandatory)][string]$Video,
	[string]$Debut = '0',
	[string]$Fin,
	[double]$Fps = 10,
	[int]$Largeur = 960
)
$ErrorActionPreference = 'Stop'

if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) {
	$env:Path = [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + [Environment]::GetEnvironmentVariable('Path', 'Machine')
}
$Video = (Resolve-Path $Video).Path
$references = Join-Path (Split-Path (Split-Path $PSScriptRoot)) 'Riftborn-references'
$nom = [IO.Path]::GetFileNameWithoutExtension($Video) + '_' + ($Debut -replace '[:.]', '-')
$sortie = Join-Path $references "images\$nom"
New-Item -ItemType Directory -Force $sortie | Out-Null

# -copyts garde l'heure d'origine de la vidéo : -to s'entend alors comme une heure de la vidéo (ex. 1:40).
$arguments = @('-hide_banner', '-loglevel', 'error', '-ss', $Debut, '-i', $Video, '-copyts')
if ($Fin) { $arguments += @('-to', $Fin) }
$arguments += @('-vf', "fps=$Fps,scale=${Largeur}:-2", '-q:v', '3', (Join-Path $sortie 'img_%04d.jpg'))
& ffmpeg @arguments
if ($LASTEXITCODE -ne 0) { throw "ffmpeg a échoué ($LASTEXITCODE)" }

$images = Get-ChildItem $sortie -Filter *.jpg
"$($images.Count) images dans $sortie (1 image = $([math]::Round(1000 / $Fps)) ms)"
