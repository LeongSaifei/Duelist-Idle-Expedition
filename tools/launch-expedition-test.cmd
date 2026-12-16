@echo off
setlocal
pushd "%~dp0.." || exit /b 1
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
echo F6 +1h    F7 +10h    F8 +300h    X battle 1x/2x
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-Game.ps1" -ExpeditionTest
set "RESULT=%ERRORLEVEL%"
popd
if not "%RESULT%"=="0" pause
exit /b %RESULT%
