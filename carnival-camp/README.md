# The Last Carnival: Gather the troupe before dawn

A small game built from the asset lab models (Godot 4.7).

The troupe has wandered off into the dark field around the camp. Find each of them with your lantern (follow the faint blue lights), walk them back to the fire, and get all 11 home before 6:00. Each one who comes home lights up their wagon and starts performing.

Double-click **Play Night Camp.command** to play.

- WASD or arrows: walk. Hold Shift: run.
- Mouse: look around. Esc frees the mouse. Q and E also turn the camera.
- R: play again after the game ends.

The game is built in `scripts/main.gd` from the lists at the top (WAGONS, TROUPE, PROPS); `performer.gd` is one troupe member, `player.gd` the explorer.
Models in `assets/` (gitignored) are the hero models from `asset-lab/out`, textures resized (4096 wagons and sky, 2048 people and props) and meshes simplified (`gltf-transform simplify`, ratio 0.25 / 0.3).

Tests: `Godot --headless --path . -- --autotest` (a bot gathers everyone, prints AUTOTEST OK), `-- --autotest-dawn` (checks the lose screen), `-- --shots=DIR` (screenshots), `-- --fps`.
