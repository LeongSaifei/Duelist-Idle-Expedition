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
echo F6 normal    F7 slower    F8 faster    X battle 1x/2x
echo Camp: 1x 2x 5x 10x 30x 60x 300x 600x 3600x. Battle: up to 10x.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Start-Game.ps1" -ExpeditionTest
set "RESULT=%ERRORLEVEL%"
popd
if not "%RESULT%"=="0" pause
exit /b %RESULT%
