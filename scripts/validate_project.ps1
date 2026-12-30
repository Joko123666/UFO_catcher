param(
    [string]$GodotPath = $env:UFO_GODOT_PATH,
    [switch]$CaptureScreenshots,
    [ValidateRange(1, 3600)][int]$TimeoutSeconds = 120,
    [switch]$EditorOnly
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'godot_environment.ps1')
. (Join-Path $PSScriptRoot 'godot_process.ps1')
$GodotPath = Get-ProjectGodot -GodotPath $GodotPath
$runId = '{0}_{1}' -f (Get-Date -Format 'yyyyMMdd_HHmmss'), [Guid]::NewGuid().ToString('N').Substring(0, 8)
$logDirectory = Join-Path $projectRoot "build/validation/$runId"
$script:godotChecks = 0

function Invoke-GodotCheck {
    param([string]$Name, [string[]]$Arguments, [switch]$ExpectedCorruptSave, [int]$ExpectedHumanRuns=0)
    $result = Invoke-ProjectGodotProcess -GodotPath $GodotPath -Arguments $Arguments -Name $Name -LogDirectory $logDirectory -TimeoutSeconds $TimeoutSeconds
    $lines = $result.Lines
    $code = $result.ExitCode
    if ($result.TimedOut) {
        $lines | Write-Output
        throw "$Name timed out after $TimeoutSeconds seconds. Logs: $($result.StdoutPath), $($result.StderrPath)"
    }
    $errors = @($lines | Where-Object { $_ -match 'SCRIPT ERROR|ERROR:' })
    if ($code -ne 0) {
        $lines | Write-Output
        throw "$Name failed with exit code $code ($($result.ExitCodeHex)). Logs: $($result.StatusPath)"
    }
    if ($Name -in @('Import', 'Editor') -and ($lines -match 'Scan thread aborted')) {
        throw "$Name ended during the filesystem scan. Logs: $($result.StderrPath)"
    }
    if ($ExpectedCorruptSave) {
        $expected = @($errors | Where-Object { $_ -match '^ERROR: ConfigFile parse error at user://ui_ux_test_[0-9]+\.cfg:0: Unexpected EOF while parsing simple tag\.$' })
        if ($expected.Count -ne 1 -or $errors.Count -ne 1 -or -not ($lines -contains 'UI_UX_CHECKS: PASS')) {
            $lines | Write-Output
            throw "$Name did not produce exactly the expected corrupt-save result."
        }
    } elseif ($errors.Count -gt 0) {
        $lines | Write-Output
        throw "$Name reported a runtime error."
    }
    if ($ExpectedHumanRuns -gt 0) {
        $humanRuns=@($lines | Where-Object { $_.StartsWith("HUMAN_RUN: ") } | ForEach-Object { $_.Substring(11) | ConvertFrom-Json })
        if ($humanRuns.Count -ne $ExpectedHumanRuns -or @($humanRuns | Where-Object { -not $_.success -or $_.violations.Count }).Count) {
            throw "$Name did not complete all expected gameplay cases."
        }
    }
    $script:godotChecks++
    Write-Output "$Name : PASS"
    $lines | Where-Object { $_ -match '^PLAYTHROUGH:' } | Write-Output
}

# Import first. A frame count alone can expire while the editor generates
# previews on a fast GPU. Pace this editor check only, not gameplay tests.
Invoke-GodotCheck -Name 'Import' -Arguments @('--headless', '--import', '--path', $projectRoot)
if ($EditorOnly -or $CaptureScreenshots) {
    Invoke-GodotCheck -Name 'Editor' -Arguments @('--editor', '--path', $projectRoot, '--max-fps', '30', '--quit-after', '360')
}
Invoke-GodotCheck -Name 'Startup' -Arguments @('--headless', '--path', $projectRoot, '--quit-after', '2')
if ($EditorOnly) {
    Write-Output "EDITOR VALIDATION: PASS ($script:godotChecks Godot checks). Logs: $logDirectory"
    return
}
& (Join-Path $PSScriptRoot 'verify_validation_tools.ps1') -GodotPath $GodotPath

# Current campaign contracts replace historical six-stage/three-rank policies.
# Human-rule full coverage is also available via playtest_unlock_progression.ps1.
$componentChecks = @(
    'verify_recovery_flow','verify_capture_release','verify_mission_outcomes','verify_progress_records',
    'verify_routes','verify_controls','verify_fields','verify_fuel_budget','verify_gameplay_variety','verify_liveries','verify_economy_ui',
    'verify_observation','verify_cargo_guidance','verify_lift_lessons','verify_handling_improvements','verify_sandbox_features',
    'verify_ui_controls_improvements','verify_obstacles','verify_transfer_controls',
    'verify_entry_minigame','verify_mission_briefing','verify_menu_structure','verify_test_pickers',
    'verify_cockpit_ui','verify_ui_concept','verify_briefing_campaign_flow','verify_upgrade_visuals','verify_upgrade_readability',
    'verify_stage_rebuild','verify_field_props','verify_field_regions','verify_landforms','verify_cargo_impacts',
    'verify_transfer_conditions','verify_handoff_safety',
    'verify_rotation_handoff','verify_field_flow','verify_selective_slowdown',
    'verify_lateral_release','verify_tutorial_predicates','verify_tutorial_capture','verify_tutorial_interruptions','verify_training_stage','verify_review_fixes','verify_campaign_15','verify_balance_improvement','verify_event_scenes','verify_structure_improvements','verify_ui_scene_components','verify_equipment_utility','verify_field_recommendation','verify_stage_upgrade_targets','verify_slow_cancel_recovery','verify_fuel_spike_improvement','verify_target_visuals_developer','verify_earth_objects','verify_earth_difficulty','verify_campaign_earth_progression'
)
# Each component runs in a fresh process. Report all broken contracts together.
$componentFailures = [Collections.Generic.List[string]]::new()
foreach ($check in $componentChecks) {
    try {
        Invoke-GodotCheck -Name $check -Arguments @('--headless','--fixed-fps','60','--path',$projectRoot,'--script',"res://scripts/$check.gd",'--',"--output=$logDirectory/headless/$check")
    } catch {
        $componentFailures.Add($_.Exception.Message)
        Write-Warning $_.Exception.Message
    }
}
if ($componentFailures.Count) {
    throw "Component checks failed. Logs in $logDirectory`n$($componentFailures -join [Environment]::NewLine)"
}
Invoke-GodotCheck -Name 'UI and save recovery' -ExpectedCorruptSave -Arguments @('--headless','--path',$projectRoot,'--script','res://scripts/verify_ui_ux.gd','--',"--output=$logDirectory/headless/verify_ui_ux")
Invoke-GodotCheck -Name 'Equipment unlocks, five-rank pricing and lossless legacy saves' -Arguments @('--headless','--fixed-fps','60','--path',$projectRoot,'--script','res://scripts/verify_unlock_progression.gd','--',"--output=$logDirectory/unlocks")
Invoke-GodotCheck -Name 'Human-rule keyboard introduction smoke' -ExpectedHumanRuns 5 -Arguments @('--headless','--fixed-fps','60','--path',$projectRoot,'--script','res://scripts/verify_unlock_human_playtest.gd','--','--profile=learning','--runs=1','--seed=1209','--scenario=M1,M4,M7,M10,M12',"--output=$logDirectory/human")
if ($CaptureScreenshots) {
    foreach ($check in @('verify_stage_rebuild','verify_test_pickers','verify_obstacles','verify_ui_controls_improvements','verify_sandbox_features','verify_observation','verify_fields','verify_controls')) {
        Invoke-GodotCheck -Name "Rendered $check" -Arguments @('--fixed-fps','60','--path',$projectRoot,'--script',"res://scripts/$check.gd",'--',"--output=$logDirectory/rendered/$check")
    }
    Invoke-GodotCheck -Name 'Rendered initial equipment and campaign menus' -Arguments @('--fixed-fps','60','--path',$projectRoot,'--script','res://scripts/verify_unlock_progression.gd','--',"--output=$logDirectory/rendered/verify_unlock_progression")
    Invoke-GodotCheck -Name 'Rendered reusable UI scenes' -Arguments @('--fixed-fps','60','--path',$projectRoot,'--script','res://scripts/verify_ui_scene_components.gd','--',"--output=$logDirectory/rendered/verify_ui_scene_components")
}
Write-Output "VALIDATION: PASS ($script:godotChecks Godot checks plus validation-tool checks). Logs: $logDirectory"
