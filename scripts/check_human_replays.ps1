param([string]$Root = 'build/human_playtest')
$ErrorActionPreference = 'Stop'
$cases = @(
    @('rendered_final','formal','learning_S1_none_1209'),
    @('rendered_final','formal','learning_S4_L_none_1209'),
    @('rendered_final','formal','learning_M1_none_1209'),
    @('rendered_error_v2','formal_errors','learning_S4_L_field_E4_1209')
)
function Find-Run($Directory, $Id) {
    foreach($file in (Get-ChildItem $Directory -Filter '*.json' | Where-Object {$_.Name -notmatch '_trace|manifest|hash'})) {
        $document=Get-Content $file.FullName -Raw | ConvertFrom-Json
        foreach($run in $document.runs) {if($run.id -eq $Id){return $run}}
    }
    throw "Missing run: $Id"
}
$checks=foreach($case in $cases) {
    $renderPath=Join-Path (Join-Path $Root $case[0]) ($case[2]+'_trace.json')
    $headlessPath=Join-Path (Join-Path $Root $case[1]) ($case[2]+'_trace.json')
    $rendered=Get-Content $renderPath -Raw|ConvertFrom-Json
    $headless=Get-Content $headlessPath -Raw|ConvertFrom-Json
    $renderRun=Find-Run (Join-Path $Root $case[0]) $case[2]
    $headlessRun=Find-Run (Join-Path $Root $case[1]) $case[2]
    $differentAt=$null
    for($i=0;$i -lt [Math]::Min($rendered.observations.Count,$headless.observations.Count);$i++) {
        if(($rendered.observations[$i]|ConvertTo-Json -Depth 8 -Compress) -ne ($headless.observations[$i]|ConvertTo-Json -Depth 8 -Compress)) {$differentAt=$rendered.observations[$i].time;break}
    }
    [PSCustomObject]@{
        Id=$case[2];TraceHashEqual=((Get-FileHash $renderPath).Hash -eq (Get-FileHash $headlessPath).Hash)
        FirstDifferentSampleTime=$differentAt
        OutcomeEqual=($renderRun.outcome -eq $headlessRun.outcome)
        RenderedOutcome=$renderRun.outcome;HeadlessOutcome=$headlessRun.outcome
        RenderedSeconds=$renderRun.seconds;HeadlessSeconds=$headlessRun.seconds
        RenderedFuel=$renderRun.fuel;HeadlessFuel=$headlessRun.fuel
    }
}
$checks|ConvertTo-Json -Depth 6|Set-Content (Join-Path $Root 'replay_checks.json') -Encoding utf8
$checks|ConvertTo-Json -Depth 6
# Differences are reported, never silently upgraded to equivalence.
if(@($checks|Where-Object {-not $_.TraceHashEqual}).Count) {Write-Output 'Replay differences found; report their scope before interpreting performance comparisons.'}
