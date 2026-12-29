function Invoke-ProjectGodotProcess {
    param(
        [Parameter(Mandatory)][string]$GodotPath,
        [Parameter(Mandatory)][string[]]$Arguments,
        [Parameter(Mandatory)][string]$LogDirectory,
        [string]$Name = 'godot',
        [ValidateRange(1, 3600)][int]$TimeoutSeconds = 120
    )
    # Exported Windows runtimes can change cwd before opening --log-file.
    # Resolve here so their log path remains valid, including relative callers.
    $LogDirectory = [IO.Path]::GetFullPath($LogDirectory)
    New-Item -ItemType Directory -Force -Path $LogDirectory | Out-Null
    $prefix = Join-Path $LogDirectory (($Name -replace '[^a-zA-Z0-9_-]', '_') + '_' + [Guid]::NewGuid().ToString('N'))
    $stdout = "$prefix.stdout.log"
    $stderr = "$prefix.stderr.log"
    # Keep the engine log in the workspace as well as redirected streams.
    # Godot's default user directory may be unavailable in restricted runs.
    if ($Arguments -notcontains '--log-file') { $Arguments = @('--log-file', "$prefix.engine.log") + $Arguments }
    # Start-Process joins ArgumentList into one Windows command line. Quote
    # every argument, escaping embedded quotes and trailing backslashes.
    $quoted = @($Arguments | ForEach-Object {
        '"' + (($_ -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"'
    })
    $process = Start-Process -FilePath $GodotPath -ArgumentList $quoted -PassThru -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $timedOut = $false
    try {
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            $timedOut = $true
            # Only this invocation's PID and its children are terminated.
            if (-not $process.HasExited) {
                if (@($process.GetType().GetMethods() | Where-Object { $_.Name -eq 'Kill' -and $_.GetParameters().Count -eq 1 }).Count -gt 0) {
                    $process.Kill($true)
                } else {
                    $killOutput = & "$env:SystemRoot\System32\taskkill.exe" /PID $process.Id /T /F 2>&1
                    if ($LASTEXITCODE -ne 0 -and -not $process.HasExited) { throw "Could not stop Godot: $killOutput. Logs: $prefix" }
                }
            }
            if (-not $process.WaitForExit(5000)) { throw "Could not terminate timed-out Godot process $($process.Id). Logs: $prefix" }
        }
        $process.WaitForExit()
        $lines = @(Get-Content -LiteralPath $stdout) + @(Get-Content -LiteralPath $stderr)
        [pscustomobject]@{
            ExitCode = $process.ExitCode
            TimedOut = $timedOut
            Lines = $lines
            StdoutPath = $stdout
            StderrPath = $stderr
        }
    } finally {
        $process.Dispose()
    }
}
