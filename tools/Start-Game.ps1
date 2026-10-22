param(
    [string]$GodotPath = '',
    [switch]$Editor,
    [switch]$Test,
    [switch]$SmokeTest
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot

function Test-GodotBinary([string]$Candidate) {
    if (-not $Candidate -or -not (Test-Path -LiteralPath $Candidate -PathType Leaf)) {
        return $false
    }
    # Godot's console executable is a wrapper, not a standalone engine.
    if ($Candidate -match '_console\.exe$') {
        return Test-Path -LiteralPath ($Candidate -replace '_console\.exe$', '.exe') -PathType Leaf
    }
    return $true
}

try {
    if ($GodotPath) {
        if (-not (Test-GodotBinary $GodotPath)) {
            throw "The specified Godot executable (or its companion engine) does not exist: $GodotPath"
        }
    } else {
        # Resolve from this project first, independent of the user's account and PATH.
        $candidates = @(
            (Join-Path $projectRoot '.tools\Godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe'),
            (Join-Path $projectRoot '.tools\Godot-4.7.2\Godot_v4.7.2-stable_win64.exe'),
            $env:GODOT_PATH
        )
        if ($env:LOCALAPPDATA) {
            $candidates += Join-Path $env:LOCALAPPDATA 'DuelistDev\Godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe'
        }
        $godotCommand = Get-Command godot -CommandType Application -ErrorAction SilentlyContinue
        if ($godotCommand) { $candidates += $godotCommand.Source }
        foreach ($candidate in $candidates) {
            if (Test-GodotBinary $candidate) {
                $GodotPath = $candidate
                break
            }
        }
        if (-not $GodotPath) {
            Write-Host 'Preparing the portable Godot engine for this project (first launch only)...'
            $GodotPath = & (Join-Path $PSScriptRoot 'Install-Godot.ps1')
        }
    }
    if (-not (Test-GodotBinary $GodotPath)) { throw 'Godot setup did not produce a usable engine.' }
    $launchArguments = @('--path', $projectRoot)
    if (-not $Editor -or $Test -or $SmokeTest) {
        # Runtime cannot create imported textures. Let the editor update the cache
        # on every launch so fresh downloads, pulled assets and lost caches work.
        Write-Host 'Preparing project assets...'
        $previousErrorPreference = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            $importOutput = & $GodotPath @launchArguments --headless --editor --import 2>&1
            $importExitCode = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $previousErrorPreference
        }
        # Godot can report import/script errors while returning exit code zero.
        if ($importExitCode -ne 0 -or ($importOutput -match '(SCRIPT ERROR|ERROR):')) {
            $importOutput | ForEach-Object { Write-Host "$_" }
            throw 'Project asset import failed. The game was not started.'
        }
    }
    if ($Test) {
        Write-Host "Using Godot: $GodotPath"
        & $GodotPath @launchArguments --headless --script tests/test_runner.gd
        exit $LASTEXITCODE
    }
    if ($SmokeTest) {
        Write-Host "Using Godot: $GodotPath"
        & $GodotPath @launchArguments -- --smoke-test
        exit $LASTEXITCODE
    }
    if ($Editor) { $launchArguments += '--editor' }
    & $GodotPath @launchArguments
    exit $LASTEXITCODE
} catch {
    Write-Host ('Unable to start the game: ' + $_.Exception.Message) -ForegroundColor Red
    Write-Host 'For an offline install, extract Godot 4.7.2 into this project''s .tools\Godot-4.7.2 folder.'
    exit 1
}
