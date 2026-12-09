# Unwound: wind-up key prototype (Godot 4.7 greybox)

Brass Junction is frozen. Juno winds a frozen machine with her key; it comes
alive for about 6 seconds, then freezes again.

**Play:** double-click `Play Unwound.command`.

Controls: WASD / arrows move, mouse (click to capture) or Z / C orbit the
camera, **E** winds the machine you're next to, R restarts, Esc frees the mouse.

Solution: wind the lamp robot by the diner (it gives a hint), walk round the
back of the station to the lift, stand on it and wind it, step onto the dock,
wind the crane, then cross the swung-over plank to the Persistence before it
swings back.

Tests (from this folder):

    ~/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -- --autoplay
    ~/Applications/Godot.app/Contents/MacOS/Godot --path . -- --shots

`--autoplay` drives Juno through the whole solution and prints `AUTOPLAY OK`
(exit code 1 and `AUTOPLAY FAIL: ...` otherwise). `--shots` does the same in a
window and saves screenshots to `shots/`.

Everything is built in code in `main.gd`; `toon.gdshader` is the stepped toon
shader with the "frozen" blue-grey control, `ring.gdshader` the countdown ring.
Models: `models/juno.glb`, `models/tick.glb` (copied from `../models`).
