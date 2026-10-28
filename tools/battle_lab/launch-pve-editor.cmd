@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-BattleLab.ps1" -Mode Editor
if errorlevel 1 pause
