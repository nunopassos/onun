#!/bin/zsh
# Clean a Tripo GLB with Blender (no window opens). See cleanup.py for options.
# Example: ./blender/clean.sh tripo/inspector.glb out/inspector.glb --height 1.8 --tris 20000
B=/Applications/Blender.app/Contents/MacOS/Blender
exec "$B" --background --factory-startup --python "${0:A:h}/cleanup.py" -- "$@" 2>&1 | grep -E "CLEANUP|Error|error" 
