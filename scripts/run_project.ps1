$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$godot = Get-Command godot -ErrorAction SilentlyContinue
if ($null -eq $godot) {
    $godot = Get-Command godot_console -ErrorAction SilentlyContinue
}

if ($null -eq $godot) {
    $godotPath = Get-ChildItem -Path "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot*_win64.exe" -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notlike "*console*" } |
        Select-Object -First 1 -ExpandProperty FullName
} else {
    $godotPath = $godot.Source
}

if ([string]::IsNullOrWhiteSpace($godotPath)) {
    throw "Godot command was not found. Install Godot Engine 4.6 or restart the shell after winget installation."
}

& $godotPath --path $projectRoot
