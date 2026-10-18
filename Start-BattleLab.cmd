@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Start-BattleLab.ps1" %*
exit /b %errorlevel%
