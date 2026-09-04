$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$godot = Get-Command godot_console -ErrorAction SilentlyContinue
if ($null -eq $godot) {
    $godot = Get-Command godot -ErrorAction SilentlyContinue
}

if ($null -eq $godot) {
    $godotPath = Get-ChildItem -Path "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot*_win64_console.exe" -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
} else {
    $godotPath = $godot.Source
}

if ([string]::IsNullOrWhiteSpace($godotPath)) {
    throw "Godot command was not found. Install Godot Engine 4.6 or restart the shell after winget installation."
}

$exportPath = Join-Path $projectRoot "build\windows\UFO_Catcher.exe"
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $exportPath) | Out-Null

& $godotPath --headless --path $projectRoot --export-release "Windows Desktop" $exportPath
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

Get-Item $exportPath

