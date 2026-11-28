# Takes a screenshot of the game without putting a window in front of you: the window is
# created off-screen and never takes keyboard focus. Example:
#   .	ools\shot.ps1 -Out C:	emposs.png -Delay 20 --demo --level=frontier/5
[CmdletBinding(PositionalBinding = $false)]
param(
	[Parameter(Mandatory = $true)][string]$Out,
	[double]$Delay = 6,
	[string]$Resolution = "1920x1080",
	[string]$Godot = "H:\temp\godot\Godot_v4.7.2-stable_win64_console.exe",
	[Parameter(ValueFromRemainingArguments = $true)][string[]]$GameArgs
)
$project = Join-Path $PSScriptRoot "..\game"
$override = Join-Path $project "override.cfg"
@"
[display]
window/size/no_focus=true
window/size/initial_position_type=0
window/size/initial_position=Vector2i(9000, 200)
window/size/mode=0
"@ | Set-Content -Path $override -Encoding utf8
# Register any new script classes first; a class the engine has not seen yet fails to compile.
& $Godot --headless --path $project --import *> $null
try {
	& $Godot --path $project --resolution $Resolution "--" --windowed "--shot=$Out" "--shot-delay=$Delay" @GameArgs
} finally {
	Remove-Item $override -ErrorAction SilentlyContinue
}
