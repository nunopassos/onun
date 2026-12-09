# Concept lab

Concept → Tripo 3D → Blender cleanup → Godot turntable, for characters, vehicles and buildings
in a new world found through the lab (not tied to Unwound).

- `PROMPTS.md` – Nano Banana prompt pack: find the world, lock its design language, then explore, refine and turnaround each asset.
- `concepts/<asset>/` – sheets from Gemini (explore_*.png, refine_*.png, turnaround.png) and the
  cut-out views Tripo uses (front.png, left.png, back.png, right.png).
- `tripo/` – raw models straight from Tripo.
- `out/` – cleaned, game-ready GLBs.
- `blender/clean.sh IN.glb OUT.glb [--height m | --length m] [--tris n] [--yaw deg] [--separate]`
  runs Blender with no window: applies scale, puts the base on the floor, removes duplicate
  vertices, optionally reduces triangles and splits into parts. Keeps rigs and animations.
  Tested on Juno (19.5k → 8k triangles at 1.6 m, 78 bones, 4 clips kept) and the depot.

Blender 5.2.1 is at /Applications/Blender.app.

## Workflow that works (2026-12-09)

Gemini wouldn't reliably make grid sheets or turnarounds, so the lab no longer needs them:

1. Nuno makes any concept art he likes in Gemini and names the piece he wants.
2. `blender/crop.py` cuts it out onto a square grey canvas (`concepts/<asset>/source.png`).
3. Tripo `generate_multiview_images` makes front/left/back/right from that one image
   (`views.png`). If the views agree, build with `multiview_to_model`; if not, use
   `image_to_model` on the cut-out alone. HD v3.1, face_limit 150k, standard texture.
4. Export GLB, then `blender/clean.sh` (scale, ground, decimate) into `out/`.
5. `blender/render_views.py` renders four sides into `renders/` for review.

Done so far: calliope wagon (multiview, 7 m, 60k tris), moon theatre (single image, 12 m, 80k tris).
