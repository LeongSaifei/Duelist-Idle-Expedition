param([string]$GodotPath = '', [switch]$Test, [switch]$SmokeTest, [ValidateSet('Duel','Pve','Editor','PveV2','EditorV2')][string]$Mode = 'Duel')
$ErrorActionPreference = 'Stop'
$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$v2Mode = $Mode -in @('PveV2','EditorV2')
$logRoot = Join-Path $repoRoot $(if ($v2Mode) { '.local/artifacts/battle_lab_v2' } else { '.local/artifacts/battle_lab' })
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
    $scenePath = switch ($Mode) { 'Pve' { 'res://tools/battle_lab/pve/main.tscn' } 'Editor' { 'res://tools/battle_lab/pve/editor.tscn' } 'PveV2' { 'res://tools/battle_lab/pve_v2/main.tscn' } 'EditorV2' { 'res://tools/battle_lab/pve_v2/editor.tscn' } default { 'res://tools/battle_lab/main.tscn' } }
    New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
    $oldAppData = $env:APPDATA
    try {
        $env:APPDATA = Join-Path $logRoot 'runtime'
        New-Item -ItemType Directory -Path $env:APPDATA -Force | Out-Null
        if ($Test -or $SmokeTest) {
            $coreCases = @('test_map_border', 'test_wall_union')
            $cases = if ($Test) { @('test_lab','test_map_gates','test_map_editor','test_map_editor_integration','test_pve_rules','test_pve_ui','test_pve_waves','test_pve_preview_model','test_pve_preview_board','test_pve_entry','test_pve_normal_fixture','test_pve_tank_lesson') + $coreCases } else { @('smoke') }
            if ($Test -and $v2Mode) {
                $cases = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'tools/battle_lab/pve_v2/tests') -Filter 'test_*.gd' -File | Sort-Object Name | ForEach-Object { $_.BaseName })
                if ($cases.Count -eq 0) { throw 'No PvE v2 test scripts found.' }
            }
            foreach ($case in $cases) {
                $stdout = Join-Path $logRoot ($case + '.stdout.log')
                $stderr = Join-Path $logRoot ($case + '.stderr.log')
                $arguments = @('--path', ('"' + $repoRoot + '"'), '--headless', '--log-file', ('"' + (Join-Path $logRoot ($case + '.engine.log')) + '"'))
                if ($case -eq 'smoke') {
                    $arguments += @($scenePath, '--quit-after', '180')
                } else {
                    $scriptRoot = if ($v2Mode) { 'res://tools/battle_lab/pve_v2/tests/' } elseif ($case -in $coreCases) { 'res://tests/battle_core/' } elseif ($case -like 'test_pve_*') { 'res://tools/battle_lab/pve/tests/' } else { 'res://tools/battle_lab/tests/' }
                    $arguments += @('--script', ($scriptRoot + $case + '.gd'), '--', ('--out="' + (Join-Path $logRoot ($case + '.json')) + '"'))
                }
                $process = Start-Process -FilePath $GodotPath -ArgumentList $arguments -WorkingDirectory $repoRoot -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
                $output = (Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue) + (Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue)
                $unexpectedErrors = @($output -split '[\r\n]+' | Where-Object { $_ -match '^(ERROR|SCRIPT ERROR):' -and $_ -ne 'ERROR: Failed to read the root certificate store.' })
                if ($process.ExitCode -ne 0 -or $unexpectedErrors.Count -gt 0 -or $output -match 'SCRIPT ERROR|Parse Error|String formatting error') {
                    Write-Host $output
                    throw "Battle lab check failed: $case (exit $($process.ExitCode))"
                }
                Write-Host "$case passed"
            }
        } else {
            $arguments = @('--path', ('"' + $repoRoot + '"'), $scenePath, '--log-file', ('"' + (Join-Path $logRoot 'last-session.log') + '"'))
            Start-Process -FilePath $GodotPath -ArgumentList $arguments -WorkingDirectory $repoRoot -WindowStyle Normal | Out-Null
        }
    } finally { $env:APPDATA = $oldAppData }
} catch {
    Write-Host ('Battle lab: ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
}

exit 0
