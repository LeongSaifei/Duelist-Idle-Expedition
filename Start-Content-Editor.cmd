@echo off
where py >nul 2>&1
if errorlevel 1 goto python
py -3 "%~dp0tools\content_editor\server.py" %*
goto done

:python
where python >nul 2>&1
if errorlevel 1 (
    echo Install Python 3.9 or later, then run this launcher again.
    pause
    exit /b 1
)
python "%~dp0tools\content_editor\server.py" %*

:done
set "editor_exit=%errorlevel%"
if not "%editor_exit%"=="0" pause
exit /b %editor_exit%
