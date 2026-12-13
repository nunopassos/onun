# The Last Carnival: night camp

A walkable night camp built from the asset lab models (Godot 4.7).

Double-click **Play Night Camp.command** to play.

- WASD or arrows: walk. Hold Shift: run.
- Click the window, then move the mouse to look around. Esc frees the mouse. Q and E also turn the camera.

The whole camp is built in `scripts/main.gd` from the lists at the top (WAGONS, TROUPE, PROPS), so moving things is a one-line change.
Models in `assets/` are the hero models from `asset-lab/out` with textures reduced (4096 for wagons and sky, 2048 for people and props); regenerate with `npx @gltf-transform/cli resize`.

Tests: `Godot --headless --path . -- --autotest` (prints AUTOTEST OK), `Godot --path . -- --shots=DIR` (saves screenshots).
