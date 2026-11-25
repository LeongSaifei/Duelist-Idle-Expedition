@echo off
rem Open the out-of-process number editor. The game must already be running with
rem the tuning server -- i.e. launched as `Start-Game.cmd -Tune`, or from the desktop
rem shortcut "远征旅团-数值修改器" which does exactly that. A plain launch does NOT
rem open the server, on purpose. The window scans 127.0.0.1:8765.. and reconnects on
rem its own if it is opened before the game.
setlocal
set "WINDOW=%~dp0Tuning-Window.ps1"
if not exist "%WINDOW%" (
  echo Cannot find %WINDOW%
  pause
  exit /b 1
)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%WINDOW%"
endlocal
