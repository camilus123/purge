# Plays the campaign with an automatic pilot, with nothing drawn, and prints how each stage went:
# damage taken, kills, time, credits. See the top of balance_sim.gd for what the numbers mean.
#   .\tools\balance_sim.ps1                                   shops as it goes with the default plan
#   .\tools\balance_sim.ps1 --plan=railgun,particle,mirror,reactive,surge,torpedo
#   .\tools\balance_sim.ps1 --tier=0 --plan=phaser,none      no shopping, gear scaled with the stage
[CmdletBinding(PositionalBinding = $false)]
param([string]$Godot = "H:\temp\godot\Godot_v4.7.2-stable_win64_console.exe", [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest)
& $Godot --headless --path (Join-Path $PSScriptRoot "..\game") -s (Join-Path $PSScriptRoot "balance_sim.gd") "--" @Rest
exit $LASTEXITCODE
