# Unwound – character models

- `models/juno.glb`, `models/tick.glb` – Tripo models, meshopt decoded so Godot can load them
  (`npx @gltf-transform/cli dequantize X_meshopt.glb X.glb`). Originals kept as `*_meshopt.glb`.
  This Juno carries her wind-up key on her tool belt (right hip), not on her back.
- `preview/` – tiny Godot 4.7 project that renders review shots into `previews/`.
  Run (windowed): `~/Applications/Godot.app/Contents/MacOS/Godot --path unwound/preview --quit-after 5000`
  Options: `-- --yaw=-90` (models face +X in the file, so -90 turns them to camera),
  `-- --tick=0.72` (Tick's height as a fraction of Juno's; 0.72 puts his cap at her chest/shoulders).

| | Juno | Tick |
|---|---|---|
| Animations | idle (15.3s), walk (2.3s), look_around (15.6s), lift_heavy (19.5s) | idle (15.3s), walk (2.3s), look_around (15.6s), greet_04 (2.8s) |
| Triangles | 19,538 | 19,374 |
| Height in file | 1.00 (Tripo normalises to 1 unit; scale in game) | 1.00 |
| Facing | +X | +X |
| Texture | one 2048² base colour (no normal/roughness map) | same |
