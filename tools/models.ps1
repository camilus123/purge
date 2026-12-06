# Builds the ship models with Blender (no window) into assets\models. Examples:
#   .\tools\models.ps1            every model
#   .\tools\models.ps1 player     just one
[CmdletBinding(PositionalBinding = $false)]
param(
	[string]$Blender = "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe",
	[Parameter(ValueFromRemainingArguments = $true)][string[]]$Names
)
$script = Join-Path $PSScriptRoot "models\build.py"
& $Blender --background --python $script -- @Names 2>&1 | Select-String -Pattern "^MODEL|Error|Traceback"
