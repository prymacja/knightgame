@echo off
cd /d "%~dp0"
where py >nul 2>nul
if errorlevel 1 goto python
py -3 serve.py
if errorlevel 1 pause
exit /b
:python
python serve.py
if errorlevel 1 pause
