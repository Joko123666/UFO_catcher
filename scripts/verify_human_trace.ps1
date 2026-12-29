param([string]$Root = 'build/human_playtest', [switch]$Flat, [string[]]$ExpectedTraceIds = @())
$ErrorActionPreference = 'Stop'
$limits = @{
    familiar = @{S=@(.22,.35);C=@(.20,.40);H=@(.40,.80);Tap=.10}
    learning = @{S=@(.35,.55);C=@(.45,.90);H=@(.80,1.50);Tap=.12}
    deliberate = @{S=@(.55,.85);C=@(.80,1.30);H=@(1.20,2.00);Tap=.15}
}
$failures = [Collections.Generic.List[string]]::new()
$decisionCount = 0
$keyCount = 0
function Test-Number($Value) {
    return ($Value -is [ValueType] -and $Value -isnot [bool] -and
        -not [double]::IsNaN([double]$Value) -and -not [double]::IsInfinity([double]$Value) -and $Value -ge 0)
}
function Test-Fields($Value, [string[]]$Fields) {
    if ($null -eq $Value -or $Value -isnot [pscustomobject]) { return $false }
    foreach ($field in $Fields) {
        if ($null -eq $Value.PSObject.Properties[$field] -or $null -eq $Value.$field) { return $false }
    }
    return $true
}
$traces = if ($Flat) { @(Get-ChildItem -LiteralPath $Root -Filter '*_trace.json' -File) } else { @(Get-ChildItem (Join-Path $Root 'formal'),(Join-Path $Root 'formal_errors') -Filter '*_trace.json' -File) }
if ($traces.Count -eq 0) { $failures.Add('No trace files found.') }
foreach ($id in $ExpectedTraceIds) {
    if (-not ($traces.Name -contains ($id + '_trace.json'))) { $failures.Add('Missing expected trace: ' + $id) }
}
foreach ($file in $traces) {
    $profile = $limits[$file.Name.Split('_')[0]]
    if ($null -eq $profile) { $failures.Add($file.Name + ': unknown profile'); continue }
    try { $trace = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json } catch {
        $failures.Add($file.Name + ': invalid JSON'); continue
    }
    if (-not (Test-Fields $trace @('events')) -or $trace.events -isnot [array] -or $trace.events.Count -eq 0) {
        $failures.Add($file.Name + ': nonempty events array required'); continue
    }
    $lastApplied = -1.0
    $edges = @{}
    $traceDecisions = 0
    foreach ($event in $trace.events) {
        if (-not (Test-Fields $event @('event'))) { $failures.Add($file.Name + ': event type missing'); continue }
        if ($event.event -eq 'decision') {
            $numericFields = @('t_sample','t_start','t_due','t_applied','S','C','H')
            if (-not (Test-Fields $event ($numericFields + @('choice','read'))) -or
                @($numericFields | Where-Object { -not (Test-Number $event.$_) }).Count -gt 0 -or
                $event.choice -isnot [bool] -or $event.read -isnot [bool]) {
                $failures.Add($file.Name + ': invalid or missing decision fields'); continue
            }
            # The producer omits reading when there is no additional reading cost.
            $reading = 0.0
            if ($null -ne $event.PSObject.Properties['reading']) {
                if (-not (Test-Number $event.reading)) { $failures.Add($file.Name + ': invalid reading cost'); continue }
                $reading = $event.reading
            }
            $decisionCount++
            $traceDecisions++
            if ($event.t_sample -gt $event.t_start + .00001 -or $event.t_start -lt $lastApplied - .00001) { $failures.Add($file.Name + ': observation chronology or serial decision overlap') }
            $expected = $event.t_start + $event.S + $event.C + $event.H + $reading
            if ([Math]::Abs($event.t_due - $expected) -gt .00001 -or $event.t_applied -lt $event.t_due - .00001 -or $event.t_applied - $event.t_due -gt 1/60 + .00001) { $failures.Add($file.Name + ': decision delay') }
            foreach ($cost in @('S','C','H')) {
                if ($cost -ne 'S' -and $event.$cost -eq 0) { continue }
                if ($event.$cost -lt $profile[$cost][0] - .00001 -or $event.$cost -gt $profile[$cost][1] + .00001) { $failures.Add($file.Name + ': cost outside profile') }
            }
            if (($event.C -gt 0) -ne [bool]$event.choice -or ($event.H -gt 0) -ne [bool]$event.read) { $failures.Add($file.Name + ': choice or reading cost mismatch') }
            $lastApplied = $event.t_applied
        } elseif ($event.event -eq 'key') {
            if (-not (Test-Fields $event @('key','time','pressed')) -or $event.key -isnot [string] -or
                [string]::IsNullOrWhiteSpace($event.key) -or -not (Test-Number $event.time) -or $event.pressed -isnot [bool]) {
                $failures.Add($file.Name + ': invalid or missing key fields'); continue
            }
            $keyCount++
            if ($edges.ContainsKey($event.key) -and $event.time - $edges[$event.key] -lt $profile.Tap - .00001) { $failures.Add($file.Name + ': key interval') }
            $edges[$event.key] = $event.time
        } elseif ($event.event -eq 'injection') {
            if (-not (Test-Fields $event @('data')) -or -not (Test-Fields $event.data @('kind','time','trigger')) -or
                -not (Test-Number $event.data.time)) { $failures.Add($file.Name + ': invalid injection fields') }
        } else {
            $failures.Add($file.Name + ': unknown event type')
        }
    }
    if ($traceDecisions -eq 0) { $failures.Add($file.Name + ': no valid decisions') }
}
$result = @{Traces=$traces.Count;Decisions=$decisionCount;KeyEdges=$keyCount;Failures=@($failures);Scope='Only trace files found in this audit input; completeness is checked when ExpectedTraceIds is supplied.'}
$result | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Root 'trace_audit.json') -Encoding utf8
$result | ConvertTo-Json -Depth 5
if ($failures.Count) { throw 'Trace audit failed.' }
