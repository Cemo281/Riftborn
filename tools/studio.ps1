<#
	Partage de Roblox Studio entre plusieurs sessions de travail.

	Un seul `rojo serve` tourne en permanence (port 34872) dans le dossier Riftborn-studio.
	Studio y reste connecté. L'agent qui veut tester prend le verrou et copie le src/ de son
	worktree dans Riftborn-studio : Rojo l'envoie aussitôt à Studio. Il rend ensuite le verrou,
	ce qui remet le code de main dans Studio.

	À lancer depuis son propre worktree :
		tools\studio.ps1 etat
		tools\studio.ps1 prendre -Nom feat/frappe   # verrou + copie de son src/
		tools\studio.ps1 sync    -Nom feat/frappe   # recopie après une modification
		tools\studio.ps1 rendre  -Nom feat/frappe   # remet main dans Studio + libère
		tools\studio.ps1 attendre                   # bloque jusqu'à ce que Studio soit libre
#>
param(
	[Parameter(Mandatory, Position = 0)][ValidateSet('etat', 'prendre', 'sync', 'rendre', 'attendre')][string]$Action,
	[string]$Nom
)
$ErrorActionPreference = 'Stop'

$common = (Resolve-Path (git rev-parse --git-common-dir)).Path
$studio = Join-Path (Split-Path (Split-Path $common)) 'Riftborn-studio'
$lock = Join-Path $common 'studio.lock'
$source = (git rev-parse --show-toplevel).Trim()

function Get-Owner { if (Test-Path $lock) { (Get-Content $lock -TotalCount 1).Trim() } else { $null } }

function Copy-Src([string]$from) {
	robocopy (Join-Path $from 'src') (Join-Path $studio 'src') /MIR /NJH /NJS /NFL /NDL /NP | Out-Null
	if ($LASTEXITCODE -ge 8) { throw "robocopy a échoué ($LASTEXITCODE)" }
	Copy-Item (Join-Path $from 'default.project.json') (Join-Path $studio 'default.project.json') -Force
}

function Assert-Owner {
	if (-not $Nom) { throw "Donne -Nom <ta branche>" }
	$owner = Get-Owner
	if ($owner -ne $Nom) { throw "Studio n'est pas à toi (verrou : $(if ($owner) { $owner } else { 'libre' }))" }
}

switch ($Action) {
	'etat' {
		if (Test-Path $lock) { "OCCUPÉ"; Get-Content $lock } else { "LIBRE" }
	}
	'prendre' {
		if (-not $Nom) { throw "Donne -Nom <ta branche>" }
		if ((Get-Owner) -ne $Nom) {
			try {
				$fs = [IO.File]::Open($lock, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
				$w = New-Object IO.StreamWriter($fs)
				$w.WriteLine($Nom); $w.WriteLine((Get-Date -Format o)); $w.WriteLine($source)
				$w.Close()
			} catch [IO.IOException] {
				"OCCUPÉ par :"; Get-Content $lock; exit 1
			}
		}
		Copy-Src $source
		"OK : Studio est à $Nom, code de $source envoyé"
		exit 0 # robocopy laisse un code 1 (« fichiers copiés ») qui ferait croire à un échec
	}
	'sync' {
		Assert-Owner
		Copy-Src $source
		"OK : code recopié"
		exit 0
	}
	'rendre' {
		Assert-Owner
		git -C $studio fetch -q origin
		git -C $studio reset -q --hard origin/main
		git -C $studio clean -q -fd -- src
		Remove-Item $lock
		"OK : Studio libéré, code de main remis"
	}
	'attendre' {
		while (Test-Path $lock) { Start-Sleep -Seconds 15 }
		"LIBRE"
	}
}
