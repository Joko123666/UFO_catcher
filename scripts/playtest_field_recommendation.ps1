param([string]$OutputDirectory='build/field_recommendation_20261018/human',[string]$CaseFilter='')
$ErrorActionPreference='Stop'
$projectRoot=Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'godot_environment.ps1')
. (Join-Path $PSScriptRoot 'godot_process.ps1')
$engine=Get-ProjectGodot
$design=Get-Content -Raw (Join-Path $projectRoot 'docs/campaign_balance_v2.json')|ConvertFrom-Json
# Predeclared: 8 full-budget cases, 1 late lean case and 2 guidance-only controls.
$cases=@()
foreach($profile in @('learning','deliberate')){
 foreach($stage in @(10,11,12,15)){
  $cases+=@{Name="${profile}_M${stage}";Profile=$profile;Stage=$stage;Schedule='full'}
 }
 $cases+=@{Name="${profile}_M10_previous_purchases";Profile=$profile;Stage=10;Schedule='full';Previous=$true}
}
$cases+=@{Name='learning_M14_lean';Profile='learning';Stage=14;Schedule='lean'}
if($CaseFilter){$cases=@($cases|Where-Object {$_.Name -in $CaseFilter.Split(',')})}
if(-not $cases.Count){throw 'No matching comparison cases.'}
foreach($case in $cases){
 $directory=[IO.Path]::GetFullPath((Join-Path $projectRoot "$OutputDirectory/$($case.Name)"))
 if(-not $directory.StartsWith($projectRoot+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Output must remain inside project.'}
 if(Test-Path -LiteralPath $directory){throw "Preserve previous trials; choose fresh output: $directory"}
 $resource='res://'+$directory.Substring($projectRoot.Length+1).Replace('\','/')
 $schedule=$design.schedules.($case.Schedule) -join ','
 $arguments=@('--headless','--fixed-fps','60','--path',$projectRoot,'--script','res://scripts/verify_field_recommendation_playtest.gd','--',"--profile=$($case.Profile)",'--runs=1','--seed=1209','--upgrades-per-stage=1',"--upgrade-schedule=$schedule","--scenario=M$($case.Stage)","--output=$resource")
 if($case.Previous){$arguments+='--previous-purchases'}
 $result=Invoke-ProjectGodotProcess -GodotPath $engine -Arguments $arguments -LogDirectory $directory -Name $case.Name -TimeoutSeconds 120
 $result.Lines|Set-Content (Join-Path $directory 'execution.log') -Encoding utf8
 if($result.TimedOut -or $result.ExitCode -ne 0 -or ($result.Lines -match '^ERROR:|^SCRIPT ERROR').Count -or -not ($result.Lines -match '^HUMAN_MODEL_EXECUTION: PASS').Count){throw "Execution failed: $directory"}
 $runs=@();foreach($file in Get-ChildItem $directory -Filter '*.json' -File){$data=Get-Content -Raw $file.FullName|ConvertFrom-Json;if($data.rules){$runs+=@($data.runs)}}
 if($runs.Count -ne 1 -or @($runs|Where-Object {$_.violations.Count}).Count){throw "Incomplete/invalid model: $directory"}
 & (Join-Path $PSScriptRoot 'verify_human_trace.ps1') -Root $directory -Flat -ExpectedTraceIds @($runs|ForEach-Object {$_.id; $_.id+'_briefing'})
 $syncFiles=@(Get-ChildItem $directory -Filter 'input_sync_stage*.json')
 if($syncFiles.Count -ne 1){throw "Missing input synchronization diagnostic: $directory"}
 $sync=Get-Content -Raw $syncFiles[0].FullName|ConvertFrom-Json
 if($sync.disagreements.Count){throw "Input synchronization failed; preserve this as a technical trial: $directory"}
 Write-Output "$($case.Name): success=$($runs[0].success) seconds=$($runs[0].seconds) fuel=$($runs[0].fuel)"
}
