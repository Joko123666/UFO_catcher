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

$importOutput = & $godotPath --headless --editor --path $projectRoot --quit 2>&1
$importOutput
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}
if ($importOutput -match "SCRIPT ERROR|ERROR:") {
    exit 1
}

$output = & $godotPath --headless --path $projectRoot --quit-after 2 2>&1
$output
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}
if ($output -match "SCRIPT ERROR|ERROR:") {
    exit 1
}

$captureOutput = & $godotPath --path $projectRoot --script "res://scripts/capture_screenshot.gd" 2>&1
$captureOutput
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}
if ($captureOutput -match "SCRIPT ERROR|ERROR:") {
    exit 1
}

$flowOutput = & $godotPath --headless --path $projectRoot --script "res://scripts/verify_recovery_flow.gd" 2>&1
$flowOutput
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}
if ($flowOutput -match "SCRIPT ERROR|ERROR:") {
    exit 1
}
