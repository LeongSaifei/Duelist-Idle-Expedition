param(
    [string[]]$Case = @(),
    [switch]$All,
    [string]$GodotPath = ''
)
# ASCII only: Windows PowerShell 5.1 reads BOM-less scripts as ANSI, so non-ASCII breaks parsing.
$ErrorActionPreference = 'Stop'
$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..\..'))
$testRoot = Join-Path $repoRoot 'tools\battle_lab\pve_v2\tests'
$logRoot = Join-Path $repoRoot '.local\artifacts\pve_v2_20261028'
if (-not (Test-Path -LiteralPath (Join-Path $repoRoot 'project.godot'))) {
    Write-Host "PvE v2 tests: unexpected repo root $repoRoot" -ForegroundColor Red
    exit 1
}
if (-not $GodotPath) {
    $candidates = @((Join-Path $repoRoot '.tools\Godot-4.7.2\Godot_v4.7.2-stable_win64.exe'), $env:GODOT_PATH)
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) { $GodotPath = $candidate; break }
    }
}
if (-not $GodotPath -or -not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    Write-Host 'PvE v2 tests: Godot not found (.tools/Godot-4.7.2/... or -GodotPath).' -ForegroundColor Red
    exit 1
}
$GodotPath = (Resolve-Path -LiteralPath $GodotPath).Path
if ($GodotPath -match '_console\.exe$') {
    $engine = $GodotPath -replace '_console\.exe$', '.exe'
    if (Test-Path -LiteralPath $engine -PathType Leaf) { $GodotPath = $engine }
}
$cases = @()
if ($All -or $Case.Count -eq 0) {
    $cases = @(Get-ChildItem -LiteralPath $testRoot -Filter 'test_v2_*.gd' | Sort-Object Name | ForEach-Object { $_.BaseName })
} else {
    foreach ($entry in $Case) {
        foreach ($piece in ($entry -split ',')) { if ($piece.Trim()) { $cases += $piece.Trim() } }
    }
}
if ($cases.Count -eq 0) {
    Write-Host "PvE v2 tests: no cases found under $testRoot" -ForegroundColor Yellow
    exit 1
}
New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
$env:APPDATA = Join-Path $logRoot 'runtime'
New-Item -ItemType Directory -Path $env:APPDATA -Force | Out-Null
# Very little free RAM on this host: only one Godot process at a time, repo-wide (named mutex).
$mutex = New-Object System.Threading.Mutex($false, 'Global\PvEV2GodotSerial')
$acquired = $false
try { $acquired = $mutex.WaitOne([TimeSpan]::FromMinutes(20)) } catch { $acquired = $false }
if (-not $acquired) {
    Write-Host 'PvE v2 tests: timed out waiting for another Godot process (20 minutes).' -ForegroundColor Red
    exit 1
}
$failed = @()
try {
    foreach ($caseName in $cases) {
        $scriptPath = Join-Path $testRoot ($caseName + '.gd')
        if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
            Write-Host "$caseName missing: $scriptPath" -ForegroundColor Red
            $failed += $caseName
            continue
        }
        $stdout = Join-Path $logRoot ($caseName + '.stdout.log')
        $engineLog = Join-Path $logRoot ($caseName + '.engine.log')
        $json = Join-Path $logRoot ($caseName + '.json')
        foreach ($stale in @($stdout, $engineLog, $json)) {
            if (Test-Path -LiteralPath $stale) { Remove-Item -LiteralPath $stale -Force }
        }
        $arguments = @('--path', $repoRoot, '--headless', '--log-file', $engineLog, '--script', ('res://tools/battle_lab/pve_v2/tests/' + $caseName + '.gd'), '--', ('--out=' + $json))
        $savedEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        $output = (& $GodotPath @arguments 2>&1 | Out-String)
        $code = $LASTEXITCODE
        $ErrorActionPreference = $savedEap
        Set-Content -LiteralPath $stdout -Value $output -Encoding UTF8
        $engineText = ''
        if (Test-Path -LiteralPath $engineLog) { $engineText = (Get-Content -LiteralPath $engineLog -Raw -ErrorAction SilentlyContinue) }
        $combined = $output + [Environment]::NewLine + $engineText
        $unexpected = @($combined -split '[\r\n]+' | Where-Object { $_ -match '^(ERROR|SCRIPT ERROR):' -and $_ -ne 'ERROR: Failed to read the root certificate store.' })
        $bad = ($code -ne 0) -or ($unexpected.Count -gt 0) -or ($combined -match 'Parse Error|String formatting error')
        if ($bad) {
            Write-Host "----- $caseName output -----" -ForegroundColor Yellow
            Write-Host $combined
            Write-Host "$caseName FAILED (exit $code)" -ForegroundColor Red
            $failed += $caseName
        } else {
            Write-Host "$caseName passed" -ForegroundColor Green
        }
    }
} finally {
    try { $mutex.ReleaseMutex() } catch {}
    $mutex.Dispose()
}
if ($failed.Count -gt 0) {
    Write-Host ("PvE v2 tests: {0} failed: {1}" -f $failed.Count, ($failed -join ', ')) -ForegroundColor Red
    exit 1
}
Write-Host ("PvE v2 tests: {0} passed" -f $cases.Count) -ForegroundColor Green
exit 0
