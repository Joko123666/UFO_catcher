param([string]$GodotPath = $env:UFO_GODOT_PATH)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'godot_environment.ps1')
. (Join-Path $PSScriptRoot 'godot_process.ps1')
$GodotPath = Get-ProjectGodot -GodotPath $GodotPath
$projectRoot = Split-Path -Parent $PSScriptRoot
$fixtureRoot = Join-Path $projectRoot ('build/validation_tools/' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixtureRoot -Force | Out-Null
$audit = Join-Path $PSScriptRoot 'verify_human_trace.ps1'
$caseCount = 0
function Check-Audit {
    param([string]$Name, $Payload, [bool]$ShouldFail, [string]$FileName = 'familiar_fixture_trace.json', [string[]]$Expected = @())
    $directory = Join-Path $fixtureRoot $Name
    New-Item -ItemType Directory -Path $directory | Out-Null
    if ($null -ne $Payload) {
        $json = if ($Payload -is [string]) { $Payload } else { $Payload | ConvertTo-Json -Depth 12 }
        $json | Set-Content -LiteralPath (Join-Path $directory $FileName) -Encoding utf8
    }
    $failed = $false
    try { & $audit -Root $directory -Flat -ExpectedTraceIds $Expected | Out-Null } catch { $failed = $true }
    if ($failed -ne $ShouldFail) { throw "Unexpected audit result: $Name, failed=$failed" }
    $report = Get-Content -LiteralPath (Join-Path $directory 'trace_audit.json') -Raw | ConvertFrom-Json
    if (($report.Failures.Count -gt 0) -ne $ShouldFail) { throw "Missing failure evidence: $Name" }
    $script:caseCount++
}
function New-ValidTrace {
    @{ events = @(
        @{event='decision';t_sample=0;t_start=0;t_due=.3;t_applied=.3;S=.3;C=0;H=0;choice=$false;read=$false},
        @{event='key';key='beam_fire';time=.3;pressed=$true},
        @{event='key';key='beam_fire';time=.5;pressed=$false}
    ) }
}
Check-Audit 'empty_directory' $null $true
Check-Audit 'invalid_json' '{' $true
Check-Audit 'missing_events' @{other=@()} $true
Check-Audit 'empty_events' @{events=@()} $true
Check-Audit 'unknown_profile' (New-ValidTrace) $true 'unknown_fixture_trace.json'
Check-Audit 'missing_decision_fields' @{events=@(@{event='decision'})} $true
Check-Audit 'unknown_event' @{events=@(@{event='other'})} $true
$trace = New-ValidTrace
$trace.events[1].Remove('pressed')
Check-Audit 'missing_key_fields' $trace $true
$trace = New-ValidTrace
$trace.events[0].S = '0.3'
Check-Audit 'string_cost' $trace $true
$trace = New-ValidTrace
$trace.events[0].choice = 'false'
Check-Audit 'string_boolean' $trace $true
$trace = New-ValidTrace
$trace.events[0].t_due = .1
Check-Audit 'invalid_delay' $trace $true
$trace = New-ValidTrace
$trace.events[2].time = .35
Check-Audit 'short_key_interval' $trace $true
Check-Audit 'missing_expected_trace' (New-ValidTrace) $true -Expected @('familiar_absent')
Check-Audit 'valid_subset' (New-ValidTrace) $false -Expected @('familiar_fixture')
$trace = New-ValidTrace
$trace.events[0].reading = 0.0
Check-Audit 'explicit_zero_reading' $trace $false

# A callback error stops before quit(), reproducing the previous endless check.
$probe = Join-Path $fixtureRoot 'timeout_probe.gd'
@'
extends SceneTree
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    print("TIMEOUT_PROBE_STARTED")
    var missing: Node = null
    missing.queue_free()
    quit()
'@ | Set-Content -LiteralPath $probe -Encoding utf8
function Assert-ProcessStatus {
    param($Result, [bool]$ExpectedTimeout, [int]$ExpectedCode = 0)
    $saved = Get-Content -LiteralPath $Result.StatusPath -Raw | ConvertFrom-Json
    if ($Result.TimedOut -ne $ExpectedTimeout -or $saved.TimedOut -ne $ExpectedTimeout -or
        $saved.ExitCode -ne $Result.ExitCode -or
        $saved.ExitCodeHex -ne ('0x{0:X8}' -f $Result.ExitCode) -or
        (-not $ExpectedTimeout -and $saved.ExitCode -ne $ExpectedCode)) {
        throw "Unexpected process status: $($Result.StatusPath)"
    }
}

$timer = [Diagnostics.Stopwatch]::StartNew()
$result = Invoke-ProjectGodotProcess -GodotPath $GodotPath -Arguments @('--headless','--path',$projectRoot,'--script',$probe) -Name 'timeout_probe' -LogDirectory $fixtureRoot -TimeoutSeconds 2
$timer.Stop()
if (-not $result.TimedOut -or $timer.Elapsed.TotalSeconds -gt 12 -or
    -not ($result.Lines -contains 'TIMEOUT_PROBE_STARTED') -or
    -not (@($result.Lines | Where-Object { $_ -match 'SCRIPT ERROR' }).Count -gt 0)) {
    throw "Timeout did not stop the hung check and preserve its output. Logs: $fixtureRoot"
}
Assert-ProcessStatus $result $true
$normal = Invoke-ProjectGodotProcess -GodotPath $GodotPath -Arguments @('--version') -Name 'normal_exit' -LogDirectory $fixtureRoot -TimeoutSeconds 10
if ($normal.TimedOut -or $normal.ExitCode -ne 0 -or -not (Test-ProjectGodotVersion -Version ($normal.Lines -join '').Trim())) { throw 'Normal process completion failed.' }
Assert-ProcessStatus $normal $false 0

# A process can return a failure status without emitting any error text.
$silent = Join-Path $fixtureRoot 'exit_probe.gd'
@'
extends SceneTree
func _initialize() -> void:
    quit(23)
'@ | Set-Content -LiteralPath $silent -Encoding utf8
$failure = Invoke-ProjectGodotProcess -GodotPath $GodotPath -Arguments @('--headless','--path',$projectRoot,'--script',$silent) -Name 'nonzero_exit' -LogDirectory $fixtureRoot -TimeoutSeconds 30
Assert-ProcessStatus $failure $false 23
Write-Output "VALIDATION_TOOLS_CHECKS: PASS ($caseCount trace cases, timeout, normal and nonzero exit)"
