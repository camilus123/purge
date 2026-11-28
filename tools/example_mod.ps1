# Installs, removes or checks the example mod (examples\example_mod).
#   .\tools\example_mod.ps1 -Install   copy it into mods\
#   .\tools\example_mod.ps1 -Remove    take it out again (only the files it installed)
#   .\tools\example_mod.ps1 -Check     install, validate the data, fly its stage with the automatic pilot, remove
[CmdletBinding(PositionalBinding = $false)]
param(
	[switch]$Install,
	[switch]$Remove,
	[switch]$Check,
	[string]$Godot = "H:\temp\godot\Godot_v4.7.2-stable_win64_console.exe"
)
$root = Join-Path $PSScriptRoot ".."
$source = Join-Path $root "examples\example_mod"
$mods = Join-Path $root "mods"
$files = Get-ChildItem -Path $source -Recurse -File | Where-Object { $_.Name -ne "README.md" } |
	ForEach-Object { $_.FullName.Substring((Resolve-Path $source).Path.Length + 1) }

function Install-ExampleMod {
	foreach ($rel in $files) {
		$target = Join-Path $mods $rel
		if (Test-Path $target) { Write-Warning "mods\$rel already exists and was left alone"; continue }
		New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
		Copy-Item (Join-Path $source $rel) $target
	}
	Write-Output "Example mod installed in mods\"
}

function Remove-ExampleMod {
	foreach ($rel in $files) {
		$target = Join-Path $mods $rel
		# Only remove a file that is still identical to the example, never something the player changed.
		if ((Test-Path $target) -and ((Get-FileHash $target).Hash -eq (Get-FileHash (Join-Path $source $rel)).Hash)) {
			Remove-Item $target
		}
	}
	foreach ($dir in "data\levels\example", "data\levels", "data\enemies", "data\tech", "data", "audio") {
		$path = Join-Path $mods $dir
		if ((Test-Path $path) -and -not (Get-ChildItem $path -Force)) { Remove-Item $path }
	}
	Write-Output "Example mod removed"
}

if ($Install) { Install-ExampleMod; exit 0 }
if ($Remove) { Remove-ExampleMod; exit 0 }
if ($Check) {
	Install-ExampleMod
	$failed = $false
	try {
		$project = Join-Path $root "game"
		& $Godot --headless --path $project --import *> $null
		& $Godot --headless --path $project -s res://tools/validate_data.gd
		if ($LASTEXITCODE -ne 0) { $failed = $true }
		$log = & $Godot --headless --path $project "--" --mod-check=example/1 --loadout=weapon.example.scatter.t2,weapon.laser.t3 2>&1
		$log | Select-String -Pattern "MODCHECK|WARNING: No |could not be loaded|SCRIPT ERROR" | ForEach-Object { Write-Output $_.Line }
		if (-not ($log | Select-String -Pattern "MODCHECK ok")) { $failed = $true }
	} finally {
		Remove-ExampleMod
	}
	if ($failed) { Write-Output "Example mod check FAILED"; exit 1 }
	Write-Output "Example mod check passed"
	exit 0
}
Write-Output "Use -Install, -Remove or -Check."
