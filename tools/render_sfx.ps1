# Makes every sound effect in code and writes assets/audio/sfx/*.wav. Takes about half a minute.
#   .\tools\render_sfx.ps1                 all of them
#   .\tools\render_sfx.ps1 --only=laser    only the files whose name starts with "laser"
[CmdletBinding(PositionalBinding = $false)]
param([string]$Godot = "H:\temp\godot\Godot_v4.7.2-stable_win64_console.exe", [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest)
& $Godot --headless --path (Join-Path $PSScriptRoot "..\game") -s res://tools/render_sfx.gd "--" @Rest
exit $LASTEXITCODE
