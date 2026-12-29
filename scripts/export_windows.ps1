param([string]$GodotPath = $env:UFO_GODOT_PATH, [ValidateRange(1, 3600)][int]$TimeoutSeconds = 180)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'godot_environment.ps1')
. (Join-Path $PSScriptRoot 'godot_process.ps1')
$GodotPath = Get-ProjectGodot -GodotPath $GodotPath
$exportPath = Join-Path $projectRoot 'build\windows\UFO_Catcher.exe'
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $exportPath) | Out-Null
$candidateDirectory = Join-Path $projectRoot ('build/export/' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $candidateDirectory | Out-Null
$candidatePath = Join-Path $candidateDirectory 'UFO_Catcher.exe'
try {
    $result = Invoke-ProjectGodotProcess -GodotPath $GodotPath -Arguments @('--headless', '--path', $projectRoot, '--export-release', 'Windows Desktop', $candidatePath) -Name 'windows_export' -LogDirectory $candidateDirectory -TimeoutSeconds $TimeoutSeconds
    $result.Lines | Write-Output
    if ($result.TimedOut -or $result.ExitCode -ne 0 -or @($result.Lines | Where-Object { $_ -match 'SCRIPT ERROR|ERROR:' }).Count -gt 0 -or
        -not (Test-Path -LiteralPath $candidatePath -PathType Leaf)) {
        throw "Windows export failed (timeout=$($result.TimedOut), exit=$($result.ExitCode)). Logs: $candidateDirectory"
    }
    Move-Item -LiteralPath $candidatePath -Destination $exportPath -Force
} finally {
    if (Test-Path -LiteralPath $candidatePath -PathType Leaf) {
        Remove-Item -LiteralPath $candidatePath -Force -ErrorAction Continue
    }
}
Get-Item -LiteralPath $exportPath
