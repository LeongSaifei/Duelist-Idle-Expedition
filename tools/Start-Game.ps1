param(
    [string]$GodotPath = '',
    [switch]$Editor,
    [switch]$Test,
    [switch]$SmokeTest,
    [switch]$Reimport,
    [switch]$Quiet,
    # Run a single test group only; tags live in tests/test_runner.gd (SYNC_TESTS).
    # Iteration uses this instead of the full suite (~80 s), a group takes seconds.
    [string]$Only
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot

# Launching used to happen inside a hidden PowerShell window pointed at a console
# that closed immediately, so a player who double-clicked the shortcut saw a black
# flash and then up to half a minute of nothing while the engine rebuilt its asset
# cache. Silence reads as a frozen program, so every stage now reports itself and
# the import streams the engine's own percentage.
$startedAt = [DateTime]::UtcNow
$progressWidth = 0

function Get-ElapsedText {
    return ('[{0,5:N1}s] ' -f ((Get-Date).ToUniversalTime() - $startedAt).TotalSeconds)
}

function Write-Stage([string]$Text) {
    Write-Host (Get-ElapsedText) -NoNewline -ForegroundColor DarkGray
    Write-Host $Text
}

## Redraw one line in place. The padding keeps shorter updates from leaving the tail
## of a longer one behind on the same row.
function Write-Progress-Line([string]$Text) {
    $line = (Get-ElapsedText) + '          ' + $Text
    $script:progressWidth = [Math]::Max($script:progressWidth, $line.Length)
    Write-Host ($line.PadRight($script:progressWidth)) -NoNewline -ForegroundColor Cyan
    Write-Host "`r" -NoNewline
}

function Clear-Progress-Line {
    if ($script:progressWidth -le 0) { return }
    Write-Host (' ' * $script:progressWidth) -NoNewline
    Write-Host "`r" -NoNewline
    $script:progressWidth = 0
}

## Read the tail of the engine log and pick out its newest `[ 26% ] step | message`
## banner. Godot rewrites that banner with carriage returns, so only the last few
## kilobytes matter.
function Read-EngineProgress([string]$Path) {
    try {
        $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    } catch { return '' }
    try {
        $length = $stream.Length
        if ($length -le 0) { return '' }
        $take = [Math]::Min(4096, $length)
        [void]$stream.Seek($length - $take, [IO.SeekOrigin]::Begin)
        $buffer = New-Object byte[] $take
        [void]$stream.Read($buffer, 0, $take)
    } finally { $stream.Dispose() }
    $text = [Text.Encoding]::UTF8.GetString($buffer)
    $found = [regex]::Matches($text, '\[[ \t]*(\d+)[ \t]*%[ \t]*\][ \t]*([^\[\r\n]{0,60})')
    # The file is read while the engine writes it, so the newest banner can be cut in
    # half. Walk back to the latest banner that still carries its step name.
    for ($index = $found.Count - 1; $index -ge 0; $index--) {
        $step = [regex]::Replace($found[$index].Groups[2].Value, '\x1b\[[0-9;]*[A-Za-z]', '').Trim()
        if (-not $step) { continue }
        if ($step.Length -gt 44) { $step = $step.Substring(0, 44) + '...' }
        return ('{0,3}%  {1}' -f [int]$found[$index].Groups[1].Value, $step)
    }
    return ''
}

## Run the engine once, showing live progress. Both output streams are copied to
## temporary files asynchronously rather than read through pipes: PowerShell cannot
## drain two pipes at once without deadlocking on a chatty child, and the files can be
## tailed while the engine is still working.
##
## `Start-Process` is deliberately not used. Redirecting its output forces
## `UseShellExecute = $false`, and Windows PowerShell then rebuilds the child
## environment through a case-sensitive dictionary -- which throws on a parent that
## carries the same name in two casings (`HTTP_PROXY` and `http_proxy`). Plain
## ProcessStartInfo inherits the environment block verbatim instead.
function Invoke-ImportStage([string]$Executable, [string[]]$Arguments, [string]$Label) {
    Write-Stage $Label
    $outFile = [IO.Path]::GetTempFileName()
    $errFile = [IO.Path]::GetTempFileName()
    $outStream = $null
    $errStream = $null
    try {
        $info = New-Object Diagnostics.ProcessStartInfo
        $info.FileName = $Executable
        $info.Arguments = ($Arguments -join ' ')
        # The launcher regression fixture substitutes a PowerShell script for the engine.
        # A script is not a native executable, so hand it to PowerShell instead -- this
        # keeps a single execution path (and therefore a single progress reporter) in
        # use for both the real binary and the fixture shim.
        if ($Executable -notmatch '\.exe$') {
            $info.Arguments = (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $Executable + '"')) + $Arguments) -join ' '
            $info.FileName = 'powershell.exe'
        }
        $info.WorkingDirectory = $projectRoot
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        $process = New-Object Diagnostics.Process
        $process.StartInfo = $info
        if (-not $process.Start()) { throw "Unable to run the engine at $Executable" }
        # A small write buffer keeps the log readable while the engine is still running.
        $outStream = New-Object IO.FileStream($outFile, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite, 256)
        $errStream = New-Object IO.FileStream($errFile, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite, 256)
        $outCopy = $process.StandardOutput.BaseStream.CopyToAsync($outStream)
        $errCopy = $process.StandardError.BaseStream.CopyToAsync($errStream)
        $shown = ''
        while (-not $process.HasExited) {
            Start-Sleep -Milliseconds 250
            $progress = Read-EngineProgress $outFile
            if ($progress -and $progress -ne $shown) {
                $shown = $progress
                Write-Progress-Line $progress
            }
        }
        $process.WaitForExit()
        if (-not ($outCopy.Wait(10000) -and $errCopy.Wait(10000))) {
            throw 'Timed out reading the engine output.'
        }
        # Flush before reading: the file handles are buffered, so the tail of the log
        # is still in memory until they close.
        $outStream.Dispose(); $outStream = $null
        $errStream.Dispose(); $errStream = $null
        Clear-Progress-Line
        $stdout = [IO.File]::ReadAllText($outFile, [Text.Encoding]::UTF8)
        $stderr = [IO.File]::ReadAllText($errFile, [Text.Encoding]::UTF8)
        return @{ ExitCode = $process.ExitCode; Text = ($stdout + $stderr) }
    } finally {
        if ($outStream) { $outStream.Dispose() }
        if ($errStream) { $errStream.Dispose() }
        Remove-Item -LiteralPath $outFile, $errFile -Force -ErrorAction SilentlyContinue
    }
}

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
    try { $Host.UI.RawUI.WindowTitle = 'Expedition Guild - starting' } catch { }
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
            Write-Stage 'Preparing the portable Godot engine for this project (first launch only)...'
            $GodotPath = & (Join-Path $PSScriptRoot 'Install-Godot.ps1')
        }
    }
    if (-not (Test-GodotBinary $GodotPath)) { throw 'Godot setup did not produce a usable engine.' }
    $launchArguments = @('--path', $projectRoot)
    # Start-Process joins argument lists with spaces and never quotes for us, so the
    # project path has to carry its own quotes into every detached launch.
    $quotedRoot = '"' + $projectRoot + '"'
    $needsImport = $Test -or $SmokeTest -or $Reimport
    if (-not $Editor -and -not $needsImport) {
        Write-Stage 'Checking the asset cache...'
        $needsImport = -not (Test-ProjectImportCache $projectRoot $GodotPath)
    }
    if ($needsImport) {
        # Runtime cannot create textures. Import when inputs/cache change, while
        # unchanged play sessions can skip the editor's full filesystem scan.
        $stampPath = Join-Path $projectRoot '.godot/launcher-import.json'
        if ([IO.File]::Exists($stampPath)) { [IO.File]::Delete($stampPath) }
        Reset-FailedProjectImports $projectRoot
        $importArguments = @('--path', $quotedRoot, '--headless', '--editor', '--import')
        $importLabel = 'Preparing project assets (the engine rescans and imports changed files; usually 20-40 s)...'
        $importOutput = @()
        $importExitCode = 0
        $previousErrorPreference = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            for ($attempt = 1; $attempt -le 2; $attempt++) {
                $importResult = Invoke-ImportStage $GodotPath $importArguments $importLabel
                $importExitCode = $importResult.ExitCode
                $importText = $importResult.Text
                $importOutput = $importText -split "`r?`n"
                if ($importExitCode -ne 0 -or -not ($importText -match '(SCRIPT ERROR|ERROR):')) {
                    break
                }
                # Project themes are loaded from `[gui] theme/custom` before the very
                # first import pass has created their textures, so a clean checkout
                # always reports a theme failure on attempt one and loads fine once
                # the textures exist. Retry exactly once for that reason; any other
                # error, and any theme error that survives the recheck, still blocks
                # the launch below.
                #
                # This used to be decided from where the message landed relative to
                # `first_scan_filesystem`. That ordering is not dependable any more:
                # stdout and stderr are captured into separate files so both can be
                # drained without deadlocking, and the error block is recombined at
                # the end of the text.
                if ($importText -notmatch 'Error loading custom project theme') {
                    break
                }
                if ($attempt -gt 1) {
                    break
                }
                $importLabel = 'Verifying newly imported project assets...'
            }
        } finally {
            $ErrorActionPreference = $previousErrorPreference
        }
        # Godot can report import/script errors while returning exit code zero.
        if ($importExitCode -ne 0 -or ($importOutput -match '(SCRIPT ERROR|ERROR):')) {
            $importOutput | ForEach-Object { Write-Host "$_" }
            throw 'Project asset import failed. The game was not started.'
        }
        Write-Stage 'Recording the asset cache stamp...'
        # Failed imports can be remembered as valid=false without an error on
        # the next editor scan. Never stamp or launch that incomplete cache.
        $fingerprint = Get-ProjectImportFingerprint $projectRoot $GodotPath -ValidateImports
        if (-not $fingerprint) { throw 'Project asset import failed. Cached imports are incomplete or invalid.' }
        Save-ProjectImportCache $projectRoot $GodotPath $fingerprint
    }
    if ($Test) {
        Write-Host "Using Godot: $GodotPath"
        # Everything after `--` is user arguments; the test script reads --only via
        # OS.get_cmdline_user_args().
        $testArguments = @('--headless', '--script', 'tests/test_runner.gd')
        if ($Only) { $testArguments += @('--', '--only', $Only) }
        & $GodotPath @launchArguments @testArguments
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
        Write-Stage 'Starting the game engine...'
        $gameArguments = @('--path', $quotedRoot)
        $game = Start-Process -FilePath $gameExecutable -ArgumentList $gameArguments -WorkingDirectory $projectRoot -WindowStyle Hidden -PassThru
        # The game window is a transparent dock that opens at 1x1 and is only filled
        # in once the scene is ready, so "started" has to mean "the engine owns a
        # window". Closing the console before that is exactly the dead-air feeling
        # this launcher is trying to remove. The wait is capped: a slow disk must not
        # hold the launcher open.
        $exitedEarly = $false
        $exitCode = 0
        for ($tick = 0; $tick -lt 40; $tick++) {
            Start-Sleep -Milliseconds 100
            try { $game.Refresh(); $exitedEarly = $game.HasExited } catch { $exitedEarly = $true }
            if ($exitedEarly) { $exitCode = $game.ExitCode; break }
            if ($game.MainWindowHandle -ne 0) { break }
        }
        if ($exitedEarly -and $exitCode -ne 0) {
            throw "The game exited with code $exitCode before it opened a window."
        }
        if ($exitedEarly) {
            Write-Stage 'The game started and closed on its own.'
            exit 0
        }
        Write-Stage 'The game is running - this window closes on its own.'
        exit 0
    }
    & $GodotPath @launchArguments
    exit $LASTEXITCODE
} catch {
    Clear-Progress-Line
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
