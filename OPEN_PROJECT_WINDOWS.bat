@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"
REM FRONTLINES launcher - works with any official Godot 4.x (4.3 up to 4.7.2+).
REM Forces OpenGL (old GPUs like Intel HD 4000 have no Vulkan) and writes a log.

set "EXE="
if exist "*console*.exe" for %%f in (*console*.exe) do set "EXE=%%f"
if "!EXE!"=="" for %%f in (Godot*.exe) do set "EXE=%%f"
if "!EXE!"=="" (
    echo No Godot .exe found in this folder.
    echo Put your Godot executable ^(e.g. Godot_v4.7.2-stable_win64.exe^) in the
    echo same folder as this .bat, then run it again.
    pause
    exit /b 1
)

echo Using: !EXE!
echo Opening FRONTLINES with OpenGL rendering... (first import can take 5-15 min)
echo A log will be saved to godot_log.txt - send that file if anything gets stuck.
"!EXE!" --path "%~dp0" --rendering-driver opengl3 -e > godot_log.txt 2>&1
echo.
echo Editor closed. Log saved to godot_log.txt
pause
