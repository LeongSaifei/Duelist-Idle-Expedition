@echo off
setlocal
pushd "%~dp0" || exit /b 1
if not defined LOCALAPPDATA exit /b 1
set "DUELIST_BATTLE_TEST=1"
set "DUELIST_BATTLE_PROFILE=1"
set "DUELIST_BATTLE_CORE=v2"
if /i "%~1"=="legacy" set "DUELIST_BATTLE_CORE=legacy"
set "APPDATA=%LOCALAPPDATA%\Duelist-Expedition-Stage51\%DUELIST_BATTLE_CORE%"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%APPDATA%" exit /b 1
if defined GODOT_BIN set "GODOT_PATH=%GODOT_BIN%"
echo Testing %DUELIST_BATTLE_CORE% in "%APPDATA%"
echo F6 stop / normal    F7 slower    F8 faster    X battle 1x/2x
echo Fast forward: F9 +1h    F10 +8h    F11 +24h    F12 +7 days
echo Timed fast forward runs live battles and stops for decisions.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Start-Game.ps1" -ExpeditionTest
set "RESULT=%ERRORLEVEL%"
popd
if not "%RESULT%"=="0" pause
exit /b %RESULT%
