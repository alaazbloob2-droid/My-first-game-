@echo off
REM FRONTLINES launcher for old GPUs (Intel HD 4000 etc).
REM Forces OpenGL instead of Vulkan - REQUIRED on HD 4000 era hardware.
REM Put this file in the SAME folder as your Godot .exe, or edit the path below.
set GODOT_EXE=Godot_v4.3-stable_win64.exe
if not exist "%GODOT_EXE%" (
    echo Could not find %GODOT_EXE% next to this file.
    echo Edit GODOT_EXE in this file to point at your Godot executable.
    pause
    exit /b 1
)
echo Opening FRONTLINES project with OpenGL rendering...
"%GODOT_EXE%" --path "%~dp0" --rendering-driver opengl3 -e
pause
