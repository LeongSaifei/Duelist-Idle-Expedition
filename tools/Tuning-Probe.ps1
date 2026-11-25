param(
    # The game takes the first free port in this range; anything that answers on one
    # of them is assumed to be the tuning server (Tuning-Window.ps1 re-checks the
    # schema shape before trusting it).
    [int]$PortBase = 8765,
    [int]$PortTries = 24,
    # Only used to tell "the player's game is running" apart from "nothing is running".
    [string]$GameExe = 'Godot_v4.7.2-stable_win64.exe'
)
# Prints exactly one token and nothing else, because the caller is a .cmd file that
# has to branch on it:
#
#   UP:<port>       something is listening - the editor window can connect right now
#   STARTING        a game started with --tune exists, but the port is not up yet
#   GAME_NO_TUNE    the game is running, but it was started WITHOUT --tune
#   NONE            no game at all
#
# Deliberately ASCII-only and single-token output: Windows PowerShell 5.1 reads a
# .ps1 without a BOM as ANSI, and the caller compares the string literally.
$ErrorActionPreference = 'Continue'

for ($offset = 0; $offset -lt $PortTries; $offset++) {
    $port = $PortBase + $offset
    $client = New-Object Net.Sockets.TcpClient
    try {
        # Connect (not ConnectAsync): a closed loopback port answers with RST
        # immediately, so 24 ports cost nothing. The async overload with a small
        # budget is here only so a firewall that DROPs cannot hang the launcher.
        $task = $client.ConnectAsync('127.0.0.1', $port)
        $done = $task.Wait(150)
        if ($done -and $client.Connected) {
            Write-Output ('UP:' + $port)
            exit 0
        }
    } catch {
    } finally {
        $client.Dispose()
    }
}

$tuned = 0
$plain = 0
foreach ($process in (Get-CimInstance Win32_Process | Where-Object { $_.Name -eq $GameExe })) {
    $commandLine = [string]$process.CommandLine
    if ($commandLine -match '--tune') {
        $tuned++
    } elseif ($commandLine -notmatch '--headless') {
        # A headless run is a test harness, not the window the player is looking at.
        $plain++
    }
}
if ($tuned -gt 0) {
    Write-Output 'STARTING'
    exit 0
}
if ($plain -gt 0) {
    Write-Output 'GAME_NO_TUNE'
    exit 0
}
Write-Output 'NONE'
