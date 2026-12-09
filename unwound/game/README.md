# Unwound: Brass Junction (Godot 4.7 prototype)

Brass Junction is frozen. Juno winds frozen machines with her key; each one
comes alive for a few seconds and colour floods back into the town around it.
The capital's Lamplighter drone patrols the square with a searchlight.

**Play:** double-click `Play Unwound.command`.

| Key | |
|---|---|
| WASD / arrows | move (camera-relative) |
| Shift | sprint |
| Space | jump (you can hop onto crates and ledges) |
| hold E | wind the machine you're next to: the key meter fills in clicks; **let go in the gold band** for a *Perfect wind* (+3 s). Past it, in the red, the spring overwinds and the machine jams for 3 s. |
| Mouse | camera (click to capture, Esc to free), or Z / C, or right stick |
| R | restart (there's also a Restart button top right) |
| H | show / hide the controls card |

Gamepad: left stick, A jump, X wind, right bumper sprint, right stick camera.

## The route (3-5 minutes)

1. Sneak past the Lamplighter's searchlight to the frozen lamp robot in the
   lane behind the wagon. Stay out of the light: if it rests on Juno for
   0.8 s she's caught and goes back to the last checkpoint. Crates, the
   wagon, barrels and buildings block the light.
2. Wind the lamp robot. Its light lures the drone away (winding is noisy, so
   the drone turns to look at any machine you wind).
3. Run round the back of the station to the cargo lift and wind it. A
   Perfect wind carries Juno to the top; a normal wind runs out a little
   short, so jump across to the dock near the top.
4. Wind the crane at the end of the dock, then sprint across its plank to the
   Persistence before it swings back.

Checkpoints: the start, the lamp robot's lane, the top of the dock.

## Tests (from this folder)

    G=~/Applications/Godot.app/Contents/MacOS/Godot
    $G --headless --path . --fixed-fps 60 -- --autoplay        # whole route, prints AUTOPLAY OK
    $G --headless --path . --fixed-fps 60 -- --autoplay-alt    # same, normal lift wind + jump
    $G --headless --path . --fixed-fps 60 -s tests/feel_test.gd  # movement numbers, FEEL TEST OK
    $G --path . --fixed-fps 60 -- --shots                      # screenshots into shots/
    $G --path . --write-movie shots/gameplay.avi --fixed-fps 30 --resolution 960x540 -- --capture

`--capture` also saves `shots/gameplay_01..10.jpg`. The AVI (MJPEG, ~65 MB)
is not committed; VLC plays it.

## Art

All the art is Tripo models in `models/` (dequantized from the meshopt
originals kept in `models/raw/`, which Godot ignores). Tripo props are 1 unit
at their largest side and face +X; `scripts/build.gd` places them with
`model()`, `model_h()` (by height) or `model_box()` (stretched to a box) and
gives them the toon shader with their own texture, frozen until a flood
reaches them. Collisions stay simple boxes/cylinders. Characters: Juno uses
idle/walk/run, jump (take-off, hang, landing dip), a slice of lift_heavy to
crank (she steps beside the key so her hands close on it),
victory_celebration on the train at the end and scared_01 when caught. Tick
uses idle/walk/run/greet_04. Root motion is stripped in `scripts/character.gd`.

Tools (run with `-s`): `tools/views.gd` renders every model from four sides
into `shots/views/`; `tools/poses.gd` renders Juno's gameplay poses;
`tools/probe.gd` prints sizes and clip lists.

## Layout

- `main.tscn` places every interactive prop as its own node: `LampRobot`,
  `CargoLift`, `Crane`, `Drone`, `Persistence`, `Checkpoint0-2`, and `Town`
  (whose children are named props: `Wagon`, `CrateStackLamp`, `Diner`...).
- Each prop script builds placeholder geometry under a child called
  `Visual` only if the node doesn't already have one, so a real model can be
  dropped in as `Visual`. Moving parts are found by name (`Deck`, `Gear`,
  `Arm`, `Plank`, `Head`).
- Sounds are synthesised at startup in `scripts/sfx.gd`; put a file at
  `sounds/<name>.wav` or `.ogg` to replace one (names listed in that file).
- `toon.gdshader`: stepped toon shading, frozen tint, and the colour flood
  (global shader uniforms `flood0..3`, one per machine).
- `scripts/`: `player.gd` (movement), `camera_rig.gd`, `machine.gd` (winding,
  meter, flood, countdown) with `lamp_robot.gd`, `cargo_lift.gd`, `crane.gd`;
  `drone.gd`, `tick.gd`, `hud.gd` + `key_meter.gd`, `town.gd`, `sfx.gd`.
