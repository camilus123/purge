# Prints the balance report (weapons, specials, stages, prices) and writes it to build\balance.md.
[CmdletBinding(PositionalBinding = $false)]
param([string]$Godot = "H:\temp\godot\Godot_v4.7.2-stable_win64_console.exe")
& $Godot --headless --path (Join-Path $PSScriptRoot "..\game") -s res://tools/balance.gd
exit $LASTEXITCODE
