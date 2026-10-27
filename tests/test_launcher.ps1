param([Parameter(Mandatory = $true)][string]$GodotPath)
$ErrorActionPreference = 'Stop'
$GodotPath = (Resolve-Path -LiteralPath $GodotPath).Path
$projectRoot = Split-Path -Parent $PSScriptRoot
$fixtureRoot = Join-Path ([IO.Path]::GetTempPath()) ('duelist launcher ' + [guid]::NewGuid().ToString('N'))
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Write-Fixture([string]$RelativePath, [string]$Content) {
    [IO.File]::WriteAllText((Join-Path $fixtureRoot $RelativePath), $Content, $utf8)
}

function Invoke-Fixture {
    $ErrorActionPreference = 'Continue'
    $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $fixtureRoot 'tools/Start-Game.ps1') -GodotPath (Join-Path $fixtureRoot 'tools/headless-godot.ps1') 2>&1
    return @{ Code = $LASTEXITCODE; Text = ($output | Out-String) }
}

function Assert-Launch([string]$Scenario) {
    $result = Invoke-Fixture
    if ($result.Code -ne 0 -or $result.Text -notmatch 'LAUNCHER_ASSETS_OK' -or $result.Text -match '(SCRIPT ERROR|ERROR):') {
        throw "$Scenario failed:`n$($result.Text)"
    }
    Write-Host "PASS: $Scenario"
}

try {
    New-Item -ItemType Directory -Path (Join-Path $fixtureRoot 'tools'), (Join-Path $fixtureRoot 'assets') | Out-Null
    Copy-Item -LiteralPath (Join-Path $projectRoot 'tools/Start-Game.ps1') -Destination (Join-Path $fixtureRoot 'tools/Start-Game.ps1')
    # Exercise the real engine without a display/GPU dependency on CI.
    Write-Fixture 'tools/headless-godot.ps1' ("& '" + $GodotPath.Replace("'", "''") + "' --headless @args")
    Write-Fixture 'project.godot' @'
config_version=5
[application]
config/name="Launcher Regression"
run/main_scene="res://main.tscn"
[gui]
theme/custom="res://assets/theme.tres"
[rendering]
renderer/rendering_method="gl_compatibility"
'@
    Write-Fixture 'main.tscn' @'
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://probe.gd" id="1"]
[node name="Probe" type="Node"]
script = ExtResource("1")
'@
    Write-Fixture 'probe.gd' @'
extends Node
func _ready() -> void:
    var directory := DirAccess.open("res://assets")
    for file in directory.get_files():
        if file.ends_with(".svg"):
            var texture := load("res://assets/" + file) as Texture2D
            if texture == null or texture.get_width() < 1:
                push_error("Missing imported texture: " + file)
                get_tree().quit(1)
                return
    print("LAUNCHER_ASSETS_OK")
    get_tree().quit()
'@
    $svg = '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><rect width="16" height="16" fill="red"/></svg>'
    Write-Fixture 'assets/icon.svg' $svg
    Write-Fixture 'assets/theme.tres' @'
[gd_resource type="Theme" load_steps=2 format=3]
[ext_resource type="Texture2D" path="res://assets/icon.svg" id="1"]
[resource]
Button/icons/icon = ExtResource("1")
'@
    Assert-Launch 'fresh checkout without .godot'

    $cachedTexture = Get-ChildItem -LiteralPath (Join-Path $fixtureRoot '.godot/imported') -Filter 'icon.svg-*.ctex' | Select-Object -First 1
    if (-not $cachedTexture) { throw 'Expected imported texture was not generated.' }
    Remove-Item -LiteralPath $cachedTexture.FullName
    Assert-Launch 'missing cached texture with existing import metadata'

    Write-Fixture 'assets/added.svg' $svg
    Assert-Launch 'new asset added after first launch'

    $checks = 4
    if ($GodotPath -match '\.exe$') {
        # Exercise the desktop path with a tiny, isolated window and no user save.
        $fixtureConfig = Get-Content -LiteralPath (Join-Path $fixtureRoot 'project.godot') -Raw
        $fixtureConfig += "`n[display]`nwindow/size/window_width_override=1`nwindow/size/window_height_override=1`nwindow/size/borderless=true`nwindow/size/no_focus=true`n"
        Write-Fixture 'project.godot' $fixtureConfig
        Write-Fixture 'probe.gd' @'
extends Node
func _ready() -> void:
    var started := FileAccess.open("res://gui-started.json", FileAccess.WRITE)
    started.store_string(JSON.stringify({"pid": OS.get_process_id()}))
    started.close()
    await get_tree().create_timer(5.0).timeout
    var finished := FileAccess.open("res://gui-finished.txt", FileAccess.WRITE)
    finished.store_string("done")
    finished.close()
    get_tree().quit()
'@
        $desktopArguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $fixtureRoot 'tools/Start-Game.ps1') + '"'), '-GodotPath', ('"' + $GodotPath + '"'), '-Quiet')
        $launcher = Start-Process -FilePath 'powershell.exe' -ArgumentList $desktopArguments -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $fixtureRoot 'desktop-out.log') -RedirectStandardError (Join-Path $fixtureRoot 'desktop-error.log')
        # Keep the process handle so Windows PowerShell retains the exit code.
        $null = $launcher.Handle
        if (-not $launcher.WaitForExit(45000) -or $launcher.ExitCode -ne 0) { throw 'Desktop launcher did not finish successfully.' }
        $startedPath = Join-Path $fixtureRoot 'gui-started.json'
        $deadline = [DateTime]::UtcNow.AddSeconds(15)
        while (-not (Test-Path -LiteralPath $startedPath) -and [DateTime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 100 }
        if (-not (Test-Path -LiteralPath $startedPath)) { throw 'Detached GUI engine did not start.' }
        if (Test-Path -LiteralPath (Join-Path $fixtureRoot 'gui-finished.txt')) { throw 'Launcher waited for the game instead of detaching.' }
        $started = Get-Content -LiteralPath $startedPath -Raw | ConvertFrom-Json
        $gameProcess = Get-CimInstance Win32_Process -Filter "ProcessId=$($started.pid)"
        if (-not $gameProcess -or $gameProcess.Name -match '_console\.exe$' -or $gameProcess.ParentProcessId -ne $launcher.Id) {
            throw 'Desktop launch must use the GUI executable directly, without a console wrapper.'
        }
        Wait-Process -Id $started.pid -Timeout 15 -ErrorAction SilentlyContinue
        Write-Host 'PASS: desktop launcher detaches the GUI engine without a console wrapper'
        $checks++
    }

    Write-Fixture 'assets/broken.svg' '<svg invalid'
    $failed = Invoke-Fixture
    if ($failed.Code -eq 0 -or $failed.Text -match 'LAUNCHER_ASSETS_OK' -or $failed.Text -notmatch 'Project asset import failed') {
        throw "Import failure did not block game launch:`n$($failed.Text)"
    }
    Write-Host 'PASS: failed import blocks game launch'
    Write-Host "LAUNCHER_TEST_COMPLETE checks=$checks failures=0"
} finally {
    # A failed desktop assertion must not leave this fixture's engine running or
    # mask the assertion by deleting its working directory while it is in use.
    $fixtureGames = Get-CimInstance Win32_Process | Where-Object {
        $_.Name -like 'Godot*.exe' -and $_.CommandLine -like ('*"' + $fixtureRoot + '"*')
    }
    foreach ($fixtureGame in $fixtureGames) {
        $running = Get-Process -Id $fixtureGame.ProcessId -ErrorAction SilentlyContinue
        if ($running -and -not $running.WaitForExit(10000)) { $running.Kill(); $running.WaitForExit() }
    }
    # Only remove this test's unique, resolved temporary directory.
    $resolvedFixture = [IO.Path]::GetFullPath($fixtureRoot)
    $tempPrefix = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\'
    if ($resolvedFixture.StartsWith($tempPrefix, [StringComparison]::OrdinalIgnoreCase) -and
        (Split-Path -Leaf $resolvedFixture) -match '^duelist launcher [0-9a-f]{32}$' -and
        (Test-Path -LiteralPath $resolvedFixture)) {
        Remove-Item -LiteralPath $resolvedFixture -Recurse -Force
    }
}
# The final scenario intentionally runs a failing process. Report the suite's
# success instead of leaking that process's exit code to the CI shell.
exit 0
