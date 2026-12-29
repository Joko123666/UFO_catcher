function Get-ProjectGodotSeries {
    # Godot records the engine series as the first feature in project.godot.
    $projectFile = Join-Path (Split-Path -Parent $PSScriptRoot) 'project.godot'
    $features = Get-Content -LiteralPath $projectFile -Raw -Encoding UTF8
    if ($features -notmatch '(?m)^config/features\s*=\s*PackedStringArray\(\s*"(\d+\.\d+)"') {
        throw "Cannot determine the Godot version from $projectFile"
    }
    return $Matches[1]
}

function Test-ProjectGodotVersion {
    param([string]$Version, [string]$Series = (Get-ProjectGodotSeries))
    $stable = "$Series.stable"
    return $Version -ceq $stable -or $Version.StartsWith("$stable.", [StringComparison]::Ordinal)
}

function Get-ProjectGodot {
    param([string]$GodotPath = $env:UFO_GODOT_PATH)
    $series = Get-ProjectGodotSeries
    $explicitPath = -not [string]::IsNullOrWhiteSpace($GodotPath)
    $candidates = if ($explicitPath) { @($GodotPath) } else {
        @(Get-Command godot_console, godot -ErrorAction SilentlyContinue | ForEach-Object { $_.Source })
        $desktop = [Environment]::GetFolderPath('Desktop')
        if ($desktop) {
            @(Get-ChildItem -LiteralPath $desktop -Filter "Godot_v$series-stable_win64*.exe" -File -ErrorAction SilentlyContinue |
                Sort-Object @{ Expression = { $_.Name -notlike '*_console.exe' } } | ForEach-Object { $_.FullName })
        }
        @(Get-ChildItem -Path "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot_v$series-stable_win64_console.exe" -File -ErrorAction SilentlyContinue |
            ForEach-Object { $_.FullName })
    }
    foreach ($candidate in $candidates) {
        if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            if ($explicitPath) { throw "Godot executable not found: $candidate" }
            continue
        }
        $version = (& $candidate --version | Out-String).Trim()
        if ($LASTEXITCODE -eq 0 -and (Test-ProjectGodotVersion -Version $version -Series $series)) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
        if ($explicitPath) {
            throw "This project requires Godot $series stable. Found '$version'. Set UFO_GODOT_PATH to the matching executable."
        }
    }
    throw "Godot $series stable was not found. Set UFO_GODOT_PATH or pass -GodotPath to the installed executable."
}
