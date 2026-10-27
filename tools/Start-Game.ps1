param(
    [string]$GodotPath = '',
    [switch]$Editor,
    [switch]$Test,
    [switch]$SmokeTest,
    [switch]$Reimport,
    [switch]$Quiet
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
    . (Join-Path $PSScriptRoot 'Project-ImportCache.ps1')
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
    $needsImport = $Test -or $SmokeTest -or $Reimport
    if (-not $Editor -and -not $needsImport) {
        $needsImport = -not (Test-ProjectImportCache $projectRoot $GodotPath)
    }
    if ($needsImport) {
        # Runtime cannot create textures. Import when inputs/cache change, while
        # unchanged play sessions can skip the editor's full filesystem scan.
        $stampPath = Join-Path $projectRoot '.godot/launcher-import.json'
        if ([IO.File]::Exists($stampPath)) { [IO.File]::Delete($stampPath) }
        Write-Host 'Preparing project assets...'
        Reset-FailedProjectImports $projectRoot
        $previousErrorPreference = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            for ($attempt = 1; $attempt -le 2; $attempt++) {
                $importOutput = & $GodotPath @launchArguments --headless --editor --import 2>&1
                $importExitCode = $LASTEXITCODE
                if ($importExitCode -ne 0 -or -not ($importOutput -match '(SCRIPT ERROR|ERROR):')) {
                    break
                }
                # Project themes load before the first import creates their textures.
                # Recheck after importing; persistent errors must still block launch.
                $importText = $importOutput | Out-String
                $scanStart = $importText.IndexOf('first_scan_filesystem')
                if ($scanStart -lt 0 -or $importText -notmatch 'Error loading custom project theme' -or
                    $importText.Substring($scanStart) -match '(SCRIPT ERROR|ERROR):') {
                    break
                }
                if ($attempt -eq 1) { Write-Host 'Verifying newly imported project assets...' }
            }
        } finally {
            $ErrorActionPreference = $previousErrorPreference
        }
        # Godot can report import/script errors while returning exit code zero.
        if ($importExitCode -ne 0 -or ($importOutput -match '(SCRIPT ERROR|ERROR):')) {
            $importOutput | ForEach-Object { Write-Host "$_" }
            throw 'Project asset import failed. The game was not started.'
        }
        # Failed imports can be remembered as valid=false without an error on
        # the next editor scan. Never stamp or launch that incomplete cache.
        $fingerprint = Get-ProjectImportFingerprint $projectRoot $GodotPath -ValidateImports
        if (-not $fingerprint) { throw 'Project asset import failed. Cached imports are incomplete or invalid.' }
        Save-ProjectImportCache $projectRoot $GodotPath $fingerprint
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
    if (-not $Editor -and $GodotPath -match '\.exe$') {
        # Play uses the GUI engine directly. The console wrapper is only needed
        # for import/test output, and the launcher must not wait for game exit.
        $gameExecutable = $GodotPath -replace '_console\.exe$', '.exe'
        if (-not (Test-Path -LiteralPath $gameExecutable -PathType Leaf)) {
            throw "The Godot GUI executable does not exist: $gameExecutable"
        }
        $gameArguments = @('--path', ('"' + $projectRoot + '"'))
        Start-Process -FilePath $gameExecutable -ArgumentList $gameArguments -WorkingDirectory $projectRoot -WindowStyle Hidden | Out-Null
        exit 0
    }
    & $GodotPath @launchArguments
    exit $LASTEXITCODE
} catch {
    Write-Host ('Unable to start the game: ' + $_.Exception.Message) -ForegroundColor Red
    Write-Host 'For an offline install, extract Godot 4.7.2 into this project''s .tools\Godot-4.7.2 folder.'
    if ($Quiet) {
        $details = 'Unable to start the game: ' + $_.Exception.Message
        try {
            $logDirectory = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'DuelistDev\logs'
            [IO.Directory]::CreateDirectory($logDirectory) | Out-Null
            $errorLog = Join-Path $logDirectory 'launch-error.log'
            ($details + [Environment]::NewLine + ($importOutput | Out-String)) | Set-Content -LiteralPath $errorLog -Encoding UTF8
            $details += [Environment]::NewLine + [Environment]::NewLine + 'Details: ' + $errorLog
        } catch {
            # The error still needs to be visible when a log cannot be written.
        }
        (New-Object -ComObject WScript.Shell).Popup($details, 0, 'Expedition Guild', 16) | Out-Null
    }
    exit 1
}
