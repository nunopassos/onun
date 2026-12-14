# The Last Line – character models

- `models/juno.glb`, `models/tick.glb` – Tripo models, meshopt decoded so Godot can import them
  (`npx @gltf-transform/cli dequantize X_meshopt.glb X.glb`). Originals kept as `*_meshopt.glb`.
- `preview/` – tiny Godot 4.7 project that renders review shots into `previews/`.
  Run (windowed): `~/Applications/Godot.app/Contents/MacOS/Godot --path last-line/preview`
  Options: `-- --only=juno`, `-- --yaw=-90` (models face +X in the file, so -90 turns them to camera).

| | Juno | Tick |
|---|---|---|
| Animations | idle, walk, look_around, lift_heavy | idle, walk, greet_04, laugh_01 |
| Triangles | 19,498 | 19,604 |
| Height in file | 1.00 (Tripo normalises to 1 unit; scale in game) | 1.00 |
| Texture | one 2048² base colour (no normal/roughness map) | same |
