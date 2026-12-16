#!/bin/zsh
# Sprint 0 batch: for every row in a manifest, download the Tripo GLB, clean it in Blender,
# save an editable .blend, export GLB + FBX, render four views and write an asset passport.
# Usage (from this folder):  ./run.sh manifests/day01.csv
# Rows already finished (out/<name>.glb exists) are skipped, so it is safe to run again.
set -u
cd "${0:A:h}"
B=/Applications/Blender.app/Contents/MacOS/Blender
M=${1:?manifest csv}
tail -n +2 "$M" | while IFS=, read -r name family subject tripo_model_id url height tris credits notes; do
  [[ -z "$name" ]] && continue
  if [[ -f out/$family/$name.glb ]]; then echo "skip $name (done)"; continue; fi
  echo "== $name"
  mkdir -p raw/$family out/$family blend/$family renders/$family passports/$family
  [[ -z "$url" && -f .links/${M:t} ]] && url=$(grep "^$name," .links/${M:t} | head -1 | cut -d, -f2-)
  if [[ ! -s raw/$family/$name.glb ]]; then
    curl -sSfL "$url" -o raw/$family/$name.glb || { echo "DOWNLOAD FAILED $name (signed link may have expired)"; continue; }
  fi
  opts=(--report out/$family/$name.json --blend blend/$family/$name.blend)
  [[ -n "$height" ]] && opts+=(--height $height)
  [[ -n "$tris" ]] && opts+=(--tris $tris)
  "$B" --background --factory-startup --python blender/cleanup.py -- raw/$family/$name.glb out/$family/$name.glb $opts 2>&1 | grep -E "CLEANUP|Error" 
  "$B" --background --factory-startup --python blender/render_views.py -- out/$family/$name.glb renders/$family/$name.png 512 2>&1 | grep -E "RENDERED|Error"
  python3 passport.py "$M" "$name"
done
python3 passport.py --index
echo "Done. See passports/INDEX.md"
