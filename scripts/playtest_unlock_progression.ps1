param(
    [ValidateSet('learning','deliberate')][string[]]$Profile=@('learning','deliberate'),
    # -1 uses installed rank targets. Nonnegative values reproduce historical trials.
    [ValidateRange(-1,100)][int[]]$UpgradesPerStage=@(-1),
    [ValidateRange(1,3)][int]$Runs=1,
    [ValidateSet('transport','reserve')][string]$UpgradeProfile='transport',
    [string]$OutputDirectory='build/unlock_playtest',
    [switch]$Campaign,
    [switch]$Rendered,
    [string]$ScenarioFilter='',
    [ValidateRange(1,600)][int]$TimeoutSeconds=300
)
$ErrorActionPreference='Stop'
$projectRoot=Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'godot_environment.ps1')
. (Join-Path $PSScriptRoot 'godot_process.ps1')
$engine=Get-ProjectGodot
$campaignText=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot "recovery/recovery_campaign.gd")
$stageCount=[regex]::Matches($campaignText, '"id"\s*:\s*"[^"]+"').Count
if ($stageCount -lt 1) {throw "No campaign stage inventory found."}
if ($Campaign -and ($Runs -ne 1 -or $ScenarioFilter)) {throw 'Campaign requires one sequential run without filtering.'}
foreach ($plan in $UpgradesPerStage) {
    foreach ($profileName in $Profile) {
        $policyName=if($plan -lt 0){'stage_targets'}else{"legacy_plan$plan"}
        $directory=[IO.Path]::GetFullPath((Join-Path $projectRoot "$OutputDirectory/$policyName/$profileName"))
        if (-not $directory.StartsWith($projectRoot+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) {throw 'Output must stay inside project.'}
        if (Test-Path -LiteralPath (Join-Path $directory 'execution.log')) {throw 'Choose fresh output; previous trials are preserved.'}
        $resource='res://'+$directory.Substring($projectRoot.Length+1).Replace('\','/')
        $arguments=@('--fixed-fps','60','--path',$projectRoot,'--script','res://scripts/verify_campaign_balance_playtest.gd')
        if ($Rendered) {$arguments=@('--disable-vsync')+$arguments} else {$arguments=@('--headless')+$arguments}
        $arguments+=@('--',"--profile=$profileName",'--policy=v3',"--runs=$Runs",'--seed=1209',"--upgrade-profile=$UpgradeProfile","--output=$resource")
        if($plan -ge 0){$arguments+="--upgrades-per-stage=$plan"}
        if ($Campaign) {$arguments+='--campaign'}
        if ($Rendered) {$arguments+='--no-focus'}
        if ($ScenarioFilter) {$arguments+="--scenario=$ScenarioFilter"}
        $result=Invoke-ProjectGodotProcess -GodotPath $engine -Arguments $arguments -LogDirectory $directory -Name 'unlock_playtest' -TimeoutSeconds $TimeoutSeconds
        $result.Lines|Set-Content -LiteralPath (Join-Path $directory 'execution.log') -Encoding utf8
        if ($result.TimedOut -or $result.ExitCode -ne 0 -or ($result.Lines -match 'SCRIPT ERROR|ERROR:').Count -or -not ($result.Lines -match '^HUMAN_MODEL_EXECUTION: PASS').Count) {throw "Execution failed: $directory"}
        $expected=@()
        $results=@()
        foreach ($file in Get-ChildItem -LiteralPath $directory -Filter '*.json' -File) {
            $batch=Get-Content -Raw -LiteralPath $file.FullName|ConvertFrom-Json
            if ($null -ne $batch.rules -and $null -ne $batch.runs) {
                $results+=@($batch.runs)
                $expected+=@($batch.runs|ForEach-Object {$_.id; $_.id+'_briefing'})
            }
        }
        & (Join-Path $PSScriptRoot 'verify_human_trace.ps1') -Root $directory -Flat -ExpectedTraceIds $expected
        $expectedCount=$stageCount*$Runs
        if ($ScenarioFilter) {$expectedCount=@($ScenarioFilter.Split(',')).Count*$Runs}
        if ($results.Count -ne $expectedCount -or @($results|Where-Object {-not $_.success -or $_.violations.Count}).Count) {throw "Incomplete or failed gameplay results: $directory"}
        Write-Output "$policyName/$profileName : $($results.Count) complete; model and traces verified"
    }
}
