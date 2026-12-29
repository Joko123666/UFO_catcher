param([string]$GodotPath = $env:UFO_GODOT_PATH)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'godot_environment.ps1')
$GodotPath = Get-ProjectGodot -GodotPath $GodotPath
& $GodotPath --path $projectRoot
exit $LASTEXITCODE
