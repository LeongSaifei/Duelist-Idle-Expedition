param(
    [string]$GodotPath = '',
    [switch]$Test,
    [switch]$SmokeTest,
    [switch]$Headless
)
$ErrorActionPreference = 'Stop'
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
try {
    if (-not $GodotPath) {
        $candidates = @(
            (Join-Path $projectRoot '.tools\Godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe'),
            $env:GODOT_PATH
        )
        $godotCommand = Get-Command godot -CommandType Application -ErrorAction SilentlyContinue
        if ($godotCommand) { $candidates += $godotCommand.Source }
        foreach ($candidate in $candidates) {
            if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
                $GodotPath = $candidate
                break
            }
        }
        if (-not $GodotPath) { $GodotPath = & (Join-Path $projectRoot 'tools\Install-Godot.ps1') }
    }
    if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) { throw 'Godot executable not found.' }
    $launchArguments = @('--path', $projectRoot)
    if ($Test) {
        foreach ($suite in @('test_battle_core.gd', 'test_battle_core_boundaries.gd', 'test_battle_core_symmetry.gd')) {
            & $GodotPath @launchArguments --headless --script ('res://tests/battle_core/' + $suite)
            if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        }
        exit 0
    } elseif ($SmokeTest) {
        if ($Headless) { $launchArguments += '--headless' }
        $launchArguments += @('--script', 'res://tests/battle_core/test_battle_lab_smoke.gd')
    } else {
        if ($Headless) { $launchArguments += '--headless' }
        $launchArguments += 'res://tools/battle_lab/legacy/battle_lab.tscn'
    }
    & $GodotPath @launchArguments
    exit $LASTEXITCODE
} catch {
    Write-Error ('Unable to launch Battle Lab: ' + $_.Exception.Message)
    exit 1
}
