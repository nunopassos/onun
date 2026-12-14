#!/bin/sh
# Double-click to play the Unwound wind-up key prototype.
cd "$(dirname "$0")"
GODOT="$HOME/Applications/Godot.app/Contents/MacOS/Godot"
[ -x "$GODOT" ] || GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
"$GODOT" --path . >/dev/null 2>&1 &
