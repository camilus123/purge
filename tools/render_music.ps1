# Composes the placeholder music and writes assets/audio/music_*.wav. Takes a minute or two.
[CmdletBinding(PositionalBinding = $false)]
param([string]$Godot = "H:\temp\godot\Godot_v4.7.2-stable_win64_console.exe")
& $Godot --headless --path (Join-Path $PSScriptRoot "..\game") -s res://tools/render_music.gd
