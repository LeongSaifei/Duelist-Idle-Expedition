@echo off
setlocal
pushd "%~dp0..\.." || exit /b 1
set "ENGINE=.tools\Godot-4.7.2\Godot_v4.7.2-stable_win64.exe"
set "SIBLING=..\Duelist-Idle-Expedition"
if not exist "%ENGINE%" set "ENGINE=%GODOT_PATH%"
if not defined ENGINE set "ENGINE=%SIBLING%\.tools\Godot-4.7.2\Godot_v4.7.2-stable_win64.exe"
if not exist "%ENGINE%" (
  echo Set GODOT_PATH to your Godot 4.7.2 executable.
  pause
  exit /b 1
)
if exist "%SIBLING%\.local\artifacts\" set "APPDATA=%CD%\%SIBLING%\.local\artifacts\pve-v2-local"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist ".godot\global_script_class_cache.cfg" (
  "%ENGINE%" --headless --path . --import
  if errorlevel 1 exit /b 1
)
"%ENGINE%" --path . %* res://tools/battle_lab/pve_v2/main.tscn
set "RC=%ERRORLEVEL%"
popd
if not "%RC%"=="0" pause
exit /b %RC%
