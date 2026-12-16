@echo off
setlocal
pushd "%~dp0.."
set "DUELIST_BATTLE_TEST=1"
set "DUELIST_BATTLE_PROFILE=1"
set "DUELIST_BATTLE_CORE=v2"
if /i "%~1"=="legacy" set "DUELIST_BATTLE_CORE=legacy"
set "APPDATA=%LOCALAPPDATA%\Duelist-Expedition-Stage51\%DUELIST_BATTLE_CORE%"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%APPDATA%" exit /b 1
set "ENGINE=Godot_v4.7.2-stable_win64_console.exe"
if not defined GODOT_BIN set "GODOT_BIN=..\Duelist-Idle-Expedition\.tools\Godot-4.7.2\%ENGINE%"
if exist ".tools\Godot-4.7.2\%ENGINE%" set "GODOT_BIN=.tools\Godot-4.7.2\%ENGINE%"
if not exist "%GODOT_BIN%" (
  echo Set GODOT_BIN to the full path of the Godot 4.7.2 executable.
  pause
  exit /b 1
)
echo Testing %DUELIST_BATTLE_CORE% in "%APPDATA%"
"%GODOT_BIN%" --path .
set "RESULT=%ERRORLEVEL%"
popd
if not "%RESULT%"=="0" pause
exit /b %RESULT%
