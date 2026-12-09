# Unwound asset lab

Concept → Tripo 3D → Blender cleanup → Godot turntable, for characters, vehicles and buildings
in the Unwound world.

- `PROMPTS.md` – Nano Banana prompt pack (explore, refine, turnaround) for the first four assets.
- `concepts/<asset>/` – sheets from Gemini (explore_*.png, refine_*.png, turnaround.png) and the
  cut-out views Tripo uses (front.png, left.png, back.png, right.png).
- `tripo/` – raw models straight from Tripo.
- `out/` – cleaned, game-ready GLBs.
- `blender/clean.sh IN.glb OUT.glb [--height m | --length m] [--tris n] [--yaw deg] [--separate]`
  runs Blender with no window: applies scale, puts the base on the floor, removes duplicate
  vertices, optionally reduces triangles and splits into parts. Keeps rigs and animations.
  Tested on Juno (19.5k → 8k triangles at 1.6 m, 78 bones, 4 clips kept) and the depot.

Blender 5.2.1 is at /Applications/Blender.app.
