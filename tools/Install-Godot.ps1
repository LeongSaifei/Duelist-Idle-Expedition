param([string]$ArchivePath = '')
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$runtimeDirectory = Join-Path $projectRoot '.tools\Godot-4.7.2'
$enginePath = Join-Path $runtimeDirectory 'Godot_v4.7.2-stable_win64_console.exe'
$expectedSha256 = '731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953'

# An installed engine may already be running. Never extract over its executables.
if (-not $ArchivePath -and (Test-Path -LiteralPath $enginePath -PathType Leaf) -and
    (Test-Path -LiteralPath ($enginePath -replace '_console\.exe$', '.exe') -PathType Leaf)) {
    Write-Output $enginePath
    return
}

if (-not $ArchivePath) {
    $downloadDirectory = Join-Path $projectRoot '.tools\downloads'
    New-Item -ItemType Directory -Force -Path $downloadDirectory | Out-Null
    $ArchivePath = Join-Path $downloadDirectory 'Godot_v4.7.2-stable_win64.exe.zip'
    $archiveValid = (Test-Path -LiteralPath $ArchivePath -PathType Leaf) -and
        ((Get-FileHash -LiteralPath $ArchivePath -Algorithm SHA256).Hash -eq $expectedSha256)
    if (-not $archiveValid) {
        Write-Host 'Downloading Godot 4.7.2 from the official GitHub release (about 86 MB)...'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $partialPath = $ArchivePath + '.partial'
        $downloadUrl = 'https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_win64.exe.zip'
        # Avoid Windows PowerShell 5.1's slow per-chunk progress display.
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -UseBasicParsing -Uri $downloadUrl -OutFile $partialPath -TimeoutSec 300
        if ((Get-FileHash -LiteralPath $partialPath -Algorithm SHA256).Hash -ne $expectedSha256) {
            throw 'Downloaded engine checksum mismatch. The file will not be executed; please retry.'
        }
        Move-Item -LiteralPath $partialPath -Destination $ArchivePath -Force
    }
}
if ((Get-FileHash -LiteralPath $ArchivePath -Algorithm SHA256).Hash -ne $expectedSha256) {
    throw 'Engine archive checksum mismatch. Please use the official Godot 4.7.2 Windows x64 ZIP.'
}
Write-Host 'Verifying and extracting the portable engine...'
New-Item -ItemType Directory -Force -Path $runtimeDirectory | Out-Null
Expand-Archive -LiteralPath $ArchivePath -DestinationPath $runtimeDirectory -Force
if (-not (Test-Path -LiteralPath $enginePath -PathType Leaf) -or
    -not (Test-Path -LiteralPath ($enginePath -replace '_console\.exe$', '.exe') -PathType Leaf)) {
    throw 'Engine extraction is incomplete. Please retry setup.'
}
Write-Output $enginePath
