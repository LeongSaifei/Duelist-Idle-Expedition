@echo off
rem The player path stays visible on purpose. This window is the only progress
rem report the launcher has while the engine rebuilds its asset cache, and hiding
rem it made a 30-second import look like a program that refused to open.
if not "%~1"=="" goto developer
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Start-Game.ps1" -Quiet
exit /b %errorlevel%
:developer
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Start-Game.ps1" %*
if errorlevel 1 pause
