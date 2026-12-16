@echo off
setlocal
set "engine=%~dp0..\..\Godot_v4.8-stable_win64.exe"
if not exist "%engine%" (
    echo Open project.godot in Godot 4.8 to play.
    pause
    exit /b 1
)
if not exist "%~dp0.godot\uid_cache.bin" (
    "%engine%" --headless --path "%~dp0." --import
    if errorlevel 1 exit /b 1
)
start "" "%engine%" --path "%~dp0." --audio-driver Dummy
