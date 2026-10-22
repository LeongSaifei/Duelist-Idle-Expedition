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
    Assert-Launch 'fresh checkout without .godot'

    $cachedTexture = Get-ChildItem -LiteralPath (Join-Path $fixtureRoot '.godot/imported') -Filter 'icon.svg-*.ctex' | Select-Object -First 1
    if (-not $cachedTexture) { throw 'Expected imported texture was not generated.' }
    Remove-Item -LiteralPath $cachedTexture.FullName
    Assert-Launch 'missing cached texture with existing import metadata'

    Write-Fixture 'assets/added.svg' $svg
    Assert-Launch 'new asset added after first launch'

    Write-Fixture 'assets/broken.svg' '<svg invalid'
    $failed = Invoke-Fixture
    if ($failed.Code -eq 0 -or $failed.Text -match 'LAUNCHER_ASSETS_OK' -or $failed.Text -notmatch 'Project asset import failed') {
        throw "Import failure did not block game launch:`n$($failed.Text)"
    }
    Write-Host 'PASS: failed import blocks game launch'
    Write-Host 'LAUNCHER_TEST_COMPLETE checks=4 failures=0'
} finally {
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
