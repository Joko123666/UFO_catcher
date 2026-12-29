param([string]$OutputDirectory='build/zero_upgrade_fuel_20261018/measurement',[ValidateSet('learning','deliberate')][string]$Profile='learning',[string]$ScenarioFilter='')
$ErrorActionPreference='Stop'
$projectRoot=Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'godot_environment.ps1')
. (Join-Path $PSScriptRoot 'godot_process.ps1')
$directory=[IO.Path]::GetFullPath((Join-Path $projectRoot $OutputDirectory))
if(-not $directory.StartsWith($projectRoot+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Output must remain inside project.'}
if(Test-Path -LiteralPath $directory){throw "Preserve previous measurements; choose fresh output: $directory"}
$resource='res://'+$directory.Substring($projectRoot.Length+1).Replace('\','/')
$arguments=@('--headless','--fixed-fps','60','--path',$projectRoot,'--script','res://scripts/verify_zero_upgrade_fuel.gd','--',"--profile=$Profile",'--runs=1','--seed=1209','--upgrades-per-stage=0',"--output=$resource")
if($ScenarioFilter){$arguments+="--scenario=$ScenarioFilter"}
$result=Invoke-ProjectGodotProcess -GodotPath (Get-ProjectGodot) -Arguments $arguments -LogDirectory $directory -Name 'zero_upgrade_fuel' -TimeoutSeconds 240
$result.Lines|Set-Content (Join-Path $directory 'execution.log') -Encoding utf8
if($result.TimedOut -or $result.ExitCode -ne 0 -or ($result.Lines -match '^ERROR:|^SCRIPT ERROR').Count -or -not ($result.Lines -match '^HUMAN_MODEL_EXECUTION: PASS').Count){throw "Measurement execution failed: $directory"}
$runs=@();foreach($file in Get-ChildItem $directory -Filter '*.json' -File){$data=Get-Content -Raw $file.FullName|ConvertFrom-Json;if($data.rules){$runs+=@($data.runs)}}
$expected=if($ScenarioFilter){$ScenarioFilter.Split(',').Count}else{15}
if($runs.Count -ne $expected -or @($runs|Where-Object {$_.violations.Count}).Count){throw "Incomplete or invalid human model: $directory"}
& (Join-Path $PSScriptRoot 'verify_human_trace.ps1') -Root $directory -Flat -ExpectedTraceIds @($runs|ForEach-Object {$_.id;$_.id+'_briefing'})
$measurements=(Get-Content -Raw (Join-Path $directory 'fuel_measurements.json')|ConvertFrom-Json).runs
if($measurements.Count -ne $expected -or @($measurements|Where-Object {-not $_.conservation_ok -or -not $_.request_sum_ok -or $_.levels.PSObject.Properties.Count}).Count){throw "Invalid fuel accounting or upgraded loadout: $directory"}
foreach($syncFile in Get-ChildItem $directory -Filter 'input_sync_stage*.json'){
 $sync=Get-Content -Raw $syncFile.FullName|ConvertFrom-Json
 if($sync.disagreements.Count){throw "Input synchronization failed: $($syncFile.FullName)"}
}
$measurements|Select-Object stage,title,outcome,seconds,fuel_on_clear,@{Name='entry';Expression={$_.by_phase.entry}},@{Name='recovery';Expression={$_.by_phase.recovery}},@{Name='escape';Expression={$_.by_phase.escape}},base_capacity,refill_count|Export-Csv -LiteralPath (Join-Path $directory 'fuel_summary.csv') -NoTypeInformation -Encoding utf8BOM
$measurements|Select-Object stage,outcome,seconds,fuel_on_clear,refill_count|Format-Table -AutoSize
Write-Output "ZERO_UPGRADE_FUEL: $(@($measurements|Where-Object {$_.success}).Count)/$expected clear; all trials retained."
