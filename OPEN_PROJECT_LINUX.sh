#!/bin/sh
# FRONTLINES launcher for old GPUs (Intel HD 4000 etc).
# Forces OpenGL instead of Vulkan - REQUIRED on HD 4000 era hardware.
# Put this file next to your Godot executable, or edit GODOT_EXE below.
GODOT_EXE="${GODOT_EXE:-$(ls Godot*.x86_64 2>/dev/null | head -1)}"
if [ ! -x "$GODOT_EXE" ]; then
    echo "Could not find Godot executable at: $GODOT_EXE"
    echo "Edit GODOT_EXE in this file, or run: GODOT_EXE=/path/to/godot ./OPEN_PROJECT_LINUX.sh"
    exit 1
fi
echo "Opening FRONTLINES project with OpenGL rendering..."
"$GODOT_EXE" --path "$(cd "$(dirname "$0")" && pwd)" --rendering-driver opengl3 -e
