# 7 · Asset library (Sprint 0, 17 to 30 Dec 2026)

A study library of clean, documented 3D assets: man-made objects, humans, animals, plants and nature,
light and materials. Plan: the "Sprint 0" section of the Onun 3D capability roadmap.

## Folders

| Folder | What's in it |
| --- | --- |
| `manifests/` | One CSV per batch: name, family, subject, Tripo model id, download link, target height, triangles, credits, notes |
| `raw/<family>/` | GLB straight from Tripo |
| `out/<family>/` | Cleaned GLB (Godot, web, Unreal) and FBX (Unity, Unreal), plus a JSON report |
| `blend/<family>/` | Editable Blender file of the cleaned asset: open this to fix things by hand |
| `renders/<family>/` | Four views for review |
| `passports/<family>/` | One asset passport per asset; `passports/INDEX.md` lists them all |
| `blender/` | `cleanup.py` (scale, floor, merge, decimate, GLB + FBX + .blend) and `render_views.py` |

## Run a batch

```
./run.sh manifests/day01.csv
```

Needs Blender at /Applications/Blender.app. Finished rows are skipped, so re-running is safe.
Tripo download links expire after a while; if a download fails, ask Claude for fresh links.

## Fixing an asset by hand

Open `blend/<family>/<name>.blend` in Blender, fix it, then File > Export > glTF 2.0 (.glb) over
`out/<family>/<name>.glb`, and note what you changed under "Known flaws" in its passport.
