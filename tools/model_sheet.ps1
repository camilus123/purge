# Saves a picture of models side by side, seen from above under the game's light, with no window
# in front of you. Example:
#   .\tools\model_sheet.ps1 -Out C:\temp\sheet.png -Ids enemy.frontier.drone,enemy.frontier.dart
# Add -Old to see the built-in placeholders for the same ids; -Cell is the space each gets, in metres.
[CmdletBinding(PositionalBinding = $false)]
param(
	[Parameter(Mandatory = $true)][string]$Out,
	[Parameter(Mandatory = $true)][string]$Ids,
	[double]$Cell = 14,
	[switch]$Old,
	[string]$Godot = "H:\temp\godot\Godot_v4.7.2-stable_win64_console.exe"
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
$extra = @("--sheet=$Out", "--ids=$Ids", "--cell=$Cell")
if ($Old) { $extra += "--old" }
try {
	& $Godot --path $project --resolution 1920x1080 -s (Join-Path $PSScriptRoot "model_sheet.gd") "--" @extra
} finally {
	Remove-Item $override -ErrorAction SilentlyContinue
}
