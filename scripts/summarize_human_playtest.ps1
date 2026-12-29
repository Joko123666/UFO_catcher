param([string]$Root = 'build/human_playtest')
$ErrorActionPreference = 'Stop'

function Get-Median($Values) {
    $ordered = @($Values | Sort-Object)
    if ($ordered.Count -eq 0) { return $null }
    $middle = [int][Math]::Floor($ordered.Count / 2)
    if ($ordered.Count % 2) { return [Math]::Round($ordered[$middle], 3) }
    return [Math]::Round(($ordered[$middle - 1] + $ordered[$middle]) / 2, 3)
}

$groups = @()
foreach ($dataset in @('formal', 'formal_errors', 'timing_control')) {
    $files = @(Get-ChildItem (Join-Path $Root $dataset) -Filter '*.json' | Where-Object { $_.Name -notmatch '_trace|manifest|hash|aggregate' })
    foreach ($file in $files) {
        $report = Get-Content $file.FullName -Raw | ConvertFrom-Json
        if (-not $report.runs) { continue }
        foreach ($group in ($report.runs | Group-Object { $_.profile + '/' + $_.scenario.id + '/' + $_.error })) {
            $runs = @($group.Group)
            $wins = @($runs | Where-Object success)
            $applied = @($runs | Where-Object injected)
            $badSeeds = @(Compare-Object @(1209..1238) @($runs.seed | Sort-Object -Unique))
            $groups += [PSCustomObject]@{
                Dataset = $dataset; Profile = $runs[0].profile; Scenario = $runs[0].scenario.id; Error = $runs[0].error
                Runs = $runs.Count; Success = $wins.Count
                GameFailure = @($runs | Where-Object outcome -eq 'game_failure').Count
                Timeout = @($runs | Where-Object outcome -eq 'test_timeout').Count
                Applied = $applied.Count; AppliedSuccess = @($applied | Where-Object success).Count
                CompleteSeeds = ($runs.Count -eq 30 -and $badSeeds.Count -eq 0)
                Violations = @($runs | ForEach-Object { $_.violations }).Count
                SuccessSecondsMedian = Get-Median $wins.seconds
                SuccessSecondsMin = if ($wins.Count) { ($wins.seconds | Measure-Object -Minimum).Minimum } else { $null }
                SuccessSecondsMax = if ($wins.Count) { ($wins.seconds | Measure-Object -Maximum).Maximum } else { $null }
                SuccessFuelMedian = Get-Median $wins.fuel
                AllSecondsMedian = Get-Median $runs.seconds
                AllFuelMedian = Get-Median $runs.fuel
                HullMedian = Get-Median $runs.hull
                # Legacy raw key 'damage' contains remaining target health, not damage.
                TargetRemainingHealthMedian = Get-Median @($runs | ForEach-Object { $_.damage })
                FailureReasons = @($runs | Where-Object { -not $_.success } | Group-Object reason | ForEach-Object { @{Reason=$_.Name;Count=$_.Count} })
            }
        }
    }
}
$groups | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $Root 'aggregate.json') -Encoding utf8
$groups | Select-Object Dataset,Profile,Scenario,Error,Runs,Success,GameFailure,Timeout,Applied,AppliedSuccess,CompleteSeeds,Violations,SuccessSecondsMedian,SuccessFuelMedian,TargetRemainingHealthMedian | Export-Csv (Join-Path $Root 'aggregate.csv') -NoTypeInformation -Encoding utf8
$groups | Select-Object Dataset,Profile,Scenario,Error,Runs,Success,GameFailure,Timeout,Applied,AppliedSuccess,SuccessSecondsMedian | Format-Table -AutoSize
if ($groups.Count -ne 66 -or @($groups | Where-Object { -not $_.CompleteSeeds -or $_.Violations -gt 0 }).Count) { throw 'Expected 66 complete groups without model violations; keep results provisional.' }
