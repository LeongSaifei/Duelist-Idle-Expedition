@echo off
if not "%~1"=="" goto developer
powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0tools\Start-Game.ps1" -Quiet
exit /b %errorlevel%
:developer
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Start-Game.ps1" %*
if errorlevel 1 pause
