param(
    [string]$GodotPath = $env:UFO_GODOT_PATH,
    [ValidateSet('familiar', 'learning', 'deliberate')][string[]]$Profile = @('familiar', 'learning', 'deliberate'),
    [string[]]$Scenario = @(),
    [ValidateRange(1, 30)][int]$Runs = 30,
    [ValidateSet('none', 'E1', 'E2', 'E3', 'E4')][string]$ErrorCase = 'none',
    [string]$OutputDirectory = ('build/human_playtest/run_' + (Get-Date -Format 'yyyyMMdd_HHmmss')),
    [ValidateSet('v1', 'v2', 'v3')][string]$Policy = 'v2',
    [ValidateRange(1, 3600)][int]$TimeoutSeconds = 600,
    [switch]$Rendered
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'godot_environment.ps1')
. (Join-Path $PSScriptRoot 'godot_process.ps1')
$GodotPath = Get-ProjectGodot -GodotPath $GodotPath
$humanOutput = [IO.Path]::GetFullPath((Join-Path $projectRoot $OutputDirectory))
if (-not $humanOutput.StartsWith($projectRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'OutputDirectory must be inside the project.'
}
New-Item -ItemType Directory -Force -Path $humanOutput | Out-Null
$humanResourceOutput = 'res://' + $humanOutput.Substring($projectRoot.Length + 1).Replace('\', '/')
foreach ($humanProfile in $Profile) {
    $humanArguments = @('--fixed-fps', '60', '--path', $projectRoot, '--script', 'res://scripts/verify_human_playtest.gd')
    if ($Rendered) { $humanArguments = @('--disable-vsync') + $humanArguments }
    else { $humanArguments = @('--headless') + $humanArguments }
    $humanArguments += @('--', "--profile=$humanProfile", "--policy=$Policy", "--runs=$Runs", "--error=$ErrorCase", "--output=$humanResourceOutput")
    if ($Scenario.Count -gt 0) { $humanArguments += '--scenario=' + ($Scenario -join ',') }
    $humanLog = Join-Path $humanOutput ($humanProfile + '_' + $ErrorCase + '.log')
    $execution = Invoke-ProjectGodotProcess -GodotPath $GodotPath -Arguments $humanArguments -LogDirectory $humanOutput -Name ($humanProfile + '_' + $ErrorCase) -TimeoutSeconds $TimeoutSeconds
    $humanLines = $execution.Lines
    $humanCode = $execution.ExitCode
    $humanLines | Set-Content -LiteralPath $humanLog -Encoding utf8
    if ($execution.TimedOut -or $humanCode -ne 0 -or ($humanLines -match 'SCRIPT ERROR|ERROR:').Count -gt 0 -or -not ($humanLines -match '^HUMAN_MODEL_EXECUTION: PASS').Count) {
        throw "Model execution failed. Inspect $humanLog"
    }
    Write-Output "$humanProfile / $ErrorCase : execution verified; gameplay outcomes are in $humanOutput"
}
