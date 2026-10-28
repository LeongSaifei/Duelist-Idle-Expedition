param([string]$GodotPath = '', [switch]$Test, [switch]$SmokeTest)
$ErrorActionPreference = 'Stop'
$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$logRoot = Join-Path $repoRoot '.local/artifacts\battle_lab'
try {
    if (-not $GodotPath) {
        $candidates = @((Join-Path $repoRoot '.tools\Godot-4.7.2\Godot_v4.7.2-stable_win64.exe'), $env:GODOT_PATH)
        $found = Get-Command godot -CommandType Application -ErrorAction SilentlyContinue
        if ($found) { $candidates += $found.Source }
        foreach ($candidate in $candidates) {
            if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) { $GodotPath = $candidate; break }
        }
    }
    if (-not $GodotPath -or -not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
        throw 'Godot not found. Run tools/Install-Godot.ps1 first, set GODOT_PATH, or pass -GodotPath.'
    }
    if ($GodotPath -match '_console\.exe$') {
        $engine = $GodotPath -replace '_console\.exe$', '.exe'
        if (-not (Test-Path -LiteralPath $engine -PathType Leaf)) { throw 'The console wrapper needs its companion engine executable.' }
        $GodotPath = $engine
    }
    $GodotPath = (Resolve-Path -LiteralPath $GodotPath).Path
    New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
    $oldAppData = $env:APPDATA
    try {
        $env:APPDATA = Join-Path $logRoot 'runtime'
        New-Item -ItemType Directory -Path $env:APPDATA -Force | Out-Null
        if ($Test -or $SmokeTest) {
            $coreCases = @('test_map_border', 'test_wall_union')
            $cases = if ($Test) { @('test_lab','test_map_gates','test_map_editor','test_map_editor_integration') + $coreCases } else { @('smoke') }
            foreach ($case in $cases) {
                $stdout = Join-Path $logRoot ($case + '.stdout.log')
                $stderr = Join-Path $logRoot ($case + '.stderr.log')
                $arguments = @('--path', ('"' + $repoRoot + '"'), '--headless', '--log-file', ('"' + (Join-Path $logRoot ($case + '.engine.log')) + '"'))
                if ($case -eq 'smoke') {
                    $arguments += @('res://tools/battle_lab/main.tscn', '--quit-after', '180')
                } else {
                    $scriptRoot = if ($case -in $coreCases) { 'res://tests/battle_core/' } else { 'res://tools/battle_lab/tests/' }
                    $arguments += @('--script', ($scriptRoot + $case + '.gd'), '--', ('--out="' + (Join-Path $logRoot ($case + '.json')) + '"'))
                }
                $process = Start-Process -FilePath $GodotPath -ArgumentList $arguments -WorkingDirectory $repoRoot -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
                $output = (Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue) + (Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue)
                if ($process.ExitCode -ne 0 -or $output -match 'SCRIPT ERROR|Parse Error|String formatting error') {
                    Write-Host $output
                    throw "Battle lab check failed: $case (exit $($process.ExitCode))"
                }
                Write-Host "$case passed"
            }
        } else {
            $arguments = @('--path', ('"' + $repoRoot + '"'), 'res://tools/battle_lab/main.tscn', '--log-file', ('"' + (Join-Path $logRoot 'last-session.log') + '"'))
            Start-Process -FilePath $GodotPath -ArgumentList $arguments -WorkingDirectory $repoRoot -WindowStyle Normal | Out-Null
        }
    } finally { $env:APPDATA = $oldAppData }
} catch {
    Write-Host ('Battle lab: ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
}

exit 0
