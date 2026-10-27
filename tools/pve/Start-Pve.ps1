param(
    [ValidateSet('tester', 'editor')][string]$Mode = 'tester',
    [string]$GodotPath = '',
    [switch]$Test,
    [switch]$SmokeTest,
    [switch]$Headless
)
$ErrorActionPreference = 'Stop'
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
try {
    if (-not $GodotPath) {
        $candidates = @((Join-Path $projectRoot '.tools\Godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe'), $env:GODOT_PATH)
        $installed = Get-Command godot -CommandType Application -ErrorAction SilentlyContinue
        if ($installed) { $candidates += $installed.Source }
        foreach ($candidate in $candidates) {
            if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) { $GodotPath = $candidate; break }
        }
        if (-not $GodotPath) { throw 'Godot not found. Set GODOT_PATH or pass -GodotPath.' }
    }
    $arguments = @('--path', $projectRoot)
    if ($Test -or $SmokeTest) {
        $suites = if ($SmokeTest) { @('test_pve_tools.gd') } else { @('test_pve_core.gd', 'test_pve_integration.gd') }
        $priorAppData = $env:APPDATA
        try {
            $env:APPDATA = Join-Path $projectRoot '.local/artifacts\test-appdata'
            New-Item -ItemType Directory -Force (Join-Path $projectRoot '.local/artifacts') | Out-Null
            foreach ($suite in $suites) {
                $suiteArguments = $arguments + @('--script', ('res://tests/pve/' + $suite), '--log-file', (Join-Path $projectRoot ('.local/artifacts/' + $suite + '.log')))
                if ($Test -or $Headless) { $suiteArguments += '--headless' }
                & $GodotPath @suiteArguments
                if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
            }
        } finally { $env:APPDATA = $priorAppData }
    } else {
        if ($Headless) { $arguments += '--headless' }
        $arguments += ('res://scenes/dev/battle/pve_' + $Mode + '.tscn')
        & $GodotPath @arguments
        exit $LASTEXITCODE
    }
} catch { Write-Error ('Unable to launch PvE tools: ' + $_.Exception.Message); exit 1 }
