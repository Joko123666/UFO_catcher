param([string]$OutputDirectory='build/stage_target_balance_review_20261023/comparisons',[switch]$Resume,[ValidateSet('main','slow_diagnostic','replay','improvement')][string]$Suite='main',[ValidateSet('transport','reserve')][string]$UpgradeProfile='transport')
$ErrorActionPreference='Stop'
$projectRoot=Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'godot_environment.ps1')
. (Join-Path $PSScriptRoot 'godot_process.ps1')
$engine=Get-ProjectGodot
$reserve='ship_fuel:0,ship_efficiency:0,beam_1_efficiency:0,beam_0_efficiency:0,beam_4_efficiency:0,beam_5_efficiency:0'
$cases=@()
foreach($profile in @('learning','deliberate')){
 foreach($stage in @(4,10,15)){
  $cases+=@{Name="${profile}_M${stage}_reserve";Profile=$profile;Stage=$stage;Caps=$reserve;Purpose='Remove fuel-capacity and efficiency recommendations together'}
 }
}
foreach($stage in @(12,15)){
 $rank=if($stage -eq 12){3}else{4}
 $cases+=@{Name="learning_M${stage}_lift_previous";Profile='learning';Stage=$stage;Caps="beam_0_effect:$rank";Purpose='Remove the latest screen-lift effect rank only'}
}
$cases+=@{Name='deliberate_M15_lift_previous';Profile='deliberate';Stage=15;Caps='beam_0_effect:4';Purpose='Remove the final effect rank under long decisions'}
$cases+=@{Name='learning_M15_unused_controls';Profile='learning';Stage=15;Caps='beam_2_effect:0,beam_3_effect:0,beam_5_effect:1,beam_5_efficiency:0';Purpose='Check unused rotation and right-transport purchases in the fixed route policy'}
foreach($stage in @(10,12)){
 $kind=if($stage -eq 10){6}else{7}
 $cases+=@{Name="learning_M${stage}_control";Profile='learning';Stage=$stage;Purpose='Check instrumented replay against the frozen continuous baseline'}
 $cases+=@{Name="learning_M${stage}_field_package";Profile='learning';Stage=$stage;Additions="beam_${kind}_effect:1,beam_${kind}_efficiency:1";Purpose='Buy a legal first-rank effect and efficiency package before its lesson'}
}
$cases+=@{Name='learning_M14_field_package';Profile='learning';Stage=14;Additions='beam_6_effect:2,beam_6_efficiency:2,beam_7_effect:2,beam_7_efficiency:2';Purpose='Check whether late paid field ranks are used by the unchanged policy'}
if($Suite -eq 'slow_diagnostic'){
 $cases=@(
  @{Name='learning_M10_effect_only';Profile='learning';Stage=10;Additions='beam_6_effect:1';Purpose='Separate changed field physics from fuel savings after the observed longer recovery'},
  @{Name='learning_M10_efficiency_only';Profile='learning';Stage=10;Additions='beam_6_efficiency:1';Purpose='Check whether efficiency alone changes the observed slower recovery'},
  @{Name='learning_M10_field_rendered';Profile='learning';Stage=10;Additions='beam_6_effect:1,beam_6_efficiency:1';Rendered=$true;Purpose='Verify the observed package regression with native rendering and input synchronization'}
 )
}
if($Suite -eq 'replay'){
 $cases=@(
  @{Name='learning_M3_endgame_replay';Profile='learning';Stage=3;Replay=$true;Purpose='Measure actual repeated payout and duration with the paid final target loadout'},
  @{Name='learning_M15_endgame_replay';Profile='learning';Stage=15;Replay=$true;Purpose='Compare late replay yield under the identical paid final target loadout'}
 )
}
if($Suite -eq 'improvement'){
 $cases=@(
  @{Name='learning_M12_field_package_final';Profile='learning';Stage=12;Additions='beam_7_effect:1,beam_7_efficiency:1';Purpose='Verify antigravity handling is preserved under the new contact-reserve rule'},
  @{Name='learning_M10_field_rendered_final';Profile='learning';Stage=10;Additions='beam_6_effect:1,beam_6_efficiency:1';Rendered=$true;Purpose='Reproduce the corrected slow-field recovery using native rendering'},
  @{Name='learning_M3_replay_final';Profile='learning';Stage=3;Replay=$true;Purpose='Measure adjusted early-repeat payout using the paid optional full loadout'},
  @{Name='learning_M15_replay_final';Profile='learning';Stage=15;Replay=$true;Purpose='Measure unchanged late-repeat payout using the identical paid loadout'}
 )
}
foreach($case in $cases){$case['UpgradeProfile']=$UpgradeProfile}
$outputRoot=[IO.Path]::GetFullPath((Join-Path $projectRoot $OutputDirectory))
if(-not $outputRoot.StartsWith($projectRoot+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Output must stay inside the project.'}
if(Test-Path -LiteralPath $outputRoot){
 if(-not $Resume){throw 'Choose a fresh output directory to preserve previous trials.'}
 $declared=@(Get-Content -Raw -LiteralPath (Join-Path $outputRoot 'declared_cases.json') | ConvertFrom-Json)
 if($declared.Count -ne $cases.Count){throw 'Cannot resume with changed cases.'}
 for($i=0;$i -lt $cases.Count;$i++){
  foreach($key in @('Name','Profile','Stage','Caps','Additions','Purpose','Rendered','Replay','UpgradeProfile')){
   if([string]$declared[$i].$key -ne [string]$cases[$i][$key]){throw 'Cannot resume with changed hypotheses or loadouts.'}
  }
 }
}else{
 New-Item -ItemType Directory -Path $outputRoot | Out-Null
# Freeze hypotheses and cases before executing any gameplay.
 $cases | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $outputRoot 'declared_cases.json') -Encoding utf8
}
foreach($case in $cases){
 $directory=Join-Path $outputRoot $case.Name
 $resource='res://'+$directory.Substring($projectRoot.Length+1).Replace('\','/')
 $arguments=@('--fixed-fps','60','--path',$projectRoot,'--script','res://scripts/verify_stage_target_balance_playtest.gd','--',"--profile=$($case.Profile)",'--runs=1','--seed=1209',"--scenario=M$($case.Stage)","--output=$resource")
 if($case.Rendered){$arguments=@('--disable-vsync')+$arguments+@('--no-focus')}else{$arguments=@('--headless')+$arguments}
 if($case.Caps){$arguments+="--review-caps=$($case.Caps)"}
 if($case.Additions){$arguments+="--review-additions=$($case.Additions)"}
 if($case.Replay){$arguments+='--review-replay'}
 $arguments+="--upgrade-profile=$UpgradeProfile"
 $log=Join-Path $directory 'execution.log'
 if($Resume -and (Test-Path -LiteralPath $log)){
  $lines=Get-Content -LiteralPath $log
 }else{
  $result=Invoke-ProjectGodotProcess -GodotPath $engine -Arguments $arguments -LogDirectory $directory -Name $case.Name -TimeoutSeconds 120
  $lines=$result.Lines
  $lines | Set-Content -LiteralPath $log -Encoding utf8
  if($result.TimedOut -or $result.ExitCode -ne 0){throw "Technical execution failure: $directory"}
 }
 if(@($lines -match '^ERROR:|^SCRIPT ERROR').Count -or -not @($lines -match '^HUMAN_MODEL_EXECUTION: PASS').Count){throw "Technical execution failure: $directory"}
 $runs=@()
 foreach($file in Get-ChildItem -LiteralPath $directory -Filter '*.json' -File){
  $data=Get-Content -Raw -LiteralPath $file.FullName | ConvertFrom-Json
  if($data.rules){$runs+=@($data.runs)}
 }
 if($runs.Count -ne 1 -or @($runs|Where-Object {$_.violations.Count}).Count){throw "Missing/invalid gameplay record: $directory"}
 & (Join-Path $PSScriptRoot 'verify_human_trace.ps1') -Root $directory -Flat -ExpectedTraceIds @($runs | ForEach-Object {$_.id; $_.id+'_briefing'})
 $sync=Get-Content -Raw -LiteralPath (Join-Path $directory "input_sync_stage$($case.Stage-1).json") | ConvertFrom-Json
 if($sync.disagreements.Count){throw "Input synchronization failed: $directory"}
 # Gameplay failures remain valid observations; never reroll or stop on one.
 Write-Output "$($case.Name): success=$($runs[0].success) seconds=$($runs[0].seconds) fuel=$($runs[0].fuel)"
}
