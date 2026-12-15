# Guardiões: first Tripo models, check of 14 Dec 2026

Files (in `models/`): `castro_laboreiro_static.glb`, `castro_laboreiro_walk.glb`,
`transmontano_static_v1.glb`, `transmontano_walk_v1.glb` (v1, replaced by v3 below), decompressed from the Tripo
meshopt exports kept in `models/source/`. Textures (colour, normal, roughness) kept.
The models stay at Tripo's size (1 unit long). The scale factors below give real size in metres.

Previews (in `previews/`) are rendered from 10%-polygon copies (≈170k triangles), so
the shapes are the same and render faster. Scripts: `blender/guardioes_render.py`, `blender/measure.py`.

## Measurements

| | Castro Laboreiro (F) | Transmontano (M) |
|---|---|---|
| Tripo height (top of head), units | 0.803 | 0.829 |
| Tripo withers (top of shoulder blades, side profile), units | 0.645 | 0.71 |
| Target withers (truth sheet) | 0.58 m | 0.80 m |
| **Scale factor** | **0.899** | **1.127** |
| Real height to top of head | 0.72 m | 0.93 m |
| Nose to tail base | 0.82 m | ≈0.63 m in side view, but the head is turned 90°, so it is not a true value |
| Body length (point of shoulder to point of buttock) | 0.67 m | ≈0.78 m (read from the grid; the dewlap hides the point of shoulder) |
| Body length : withers | **1.15** (standard 7:6 = 1.17) ✓ | **≈0.98** (standard: almost square) ✓ |
| Elbow height : withers | | ≈0.54 (standard: clearly more than half) ✓ |

## Flaws

### Castro Laboreiro
- Eyes are orange-red. They should be brown.
- Visible teats (nursing female). Real, but not right for a hero dog.
- A ridge like a collar runs around the neck (a reconstruction seam).
- The coat is an even dark grey with faint brindle. The wanted "cor do monte" (grey base, black brindle, warm pine-nut to mahogany hairs) is weak.
- Lumpy blobs on the inside of both front wrists (about where dewclaws sit) and on the hind feet. The toes are mushy.
- No background objects merged in. The tail is complete and correct (scimitar to the hock). No holes seen.
- The right side is the same quality as the left (good).

### Transmontano
- **The head is turned 90° towards the camera** (the photo pose). For a game model the neck must be re-posed or regenerated.
- **The front feet float about 4 cm above the ground.** Only the hind feet touch it.
- **The tail is a fat, stiff "sausage" held out flat**, with no hair shape. The standard asks for a sabre-shaped tail hanging at rest.
- **Twigs or grass are fused to the hind legs and front feet** (thin strands in the front, back and side views). They come from the photo background.
- **The right side (the side the photo did not show) is invented.** It has a smeared grey-black blend instead of clear patches, and it does not match the left.
- The dewlap and chest are a mass of deep folds, much heavier than the "modest single dewlap" in the standard.
- No people or rocks merged in, and no holes seen.

## Walk animations (Tripo preset "quadruped walk", 62 frames at 24 fps, ≈2.6 s loop, walks in place)
Both play in Blender, but **neither plays cleanly**:
- **Castro:** the front legs twist and fold back under the chest with a knot at the wrist. Feet sink up to 4 cm into the ground in some frames.
- **Transmontano:** a hind leg stretches like rubber forward under the belly, and the inner legs are smeared brown. The head stays turned to the side the whole walk. Feet sink up to 1 cm.
- Good enough to judge size and rhythm, but not to ship. Fix in a proper rig (Blender or Mixamo-style), or regenerate from a straight side-on standing image.

---

# Transmontano v3 (15 Dec 2026): the new main Transmontano

Built from a cut-out side-on show photo. Files: `models/source/transmontano_v3_static_meshopt.glb` (Tripo export),
`models/transmontano_v3.glb` (decompressed, 45 MB, 1.43 M triangles, no rig), `previews/transmontano_v3_turnaround.png`,
`previews/size_comparison.png` (Castro + v3). The v1 files now end in `_v1`.

## Measurements
| | Transmontano v3 (M) |
|---|---|
| Orientation | Same as the others: faces −Y, upright, head straight ✓ |
| Tripo height (top of head), units | 0.690 |
| Tripo withers, units | 0.60 (the topline is level, and the withers are not prominent) |
| **Scale factor** | **1.333** |
| Real height to top of head | 0.92 m |
| Nose to tail base | ≈1.18 m (the tail root is hidden in the fused tail, ±3 cm) |
| Body length (point of shoulder to point of buttock) | ≈0.92–0.93 m |
| Body length : withers | **≈1.16**: longer than the standard's "almost square" (≈1.0–1.05). Reads like a 7:6 dog. |
| Elbow height : withers | ≈0.52 (just over half) |
| Body width (widest) | 0.34 m, too narrow for a 60–75 kg mastiff |

## Flaws
- **Tail fused to the back of the right hind leg** (the expected flaw). There is no free tail. A dark slab runs from the croup down to the foot, and it does not show from behind.
- **Body much too narrow** (front and top views): a thin chest and thin legs, as if the photo were stretched into depth. It should be broad and heavy.
- **Too long for the standard** (about 1.16 against "almost square").
- **The eyes are blue with red-pink rims.** They should be honey brown with black lids. There is also a red-pink smear on the bridge of the nose and the lips.
- **Under the jaw is a flat white shelf with a straight cut edge**, left from the photo cut-out.
- **Torn flaps and spikes hang from the chest** between the front legs. Smaller ragged bits hang under the belly.
- The topline has a ragged, hairy fringe along the back (reads as fur, acceptable).
- Coat: mostly black body with white chest, legs and blaze. The standard asks for white *with* dark patches, and solid-looking black bodies read the other way round. Acceptable as a strongly marked dog, but not the "white with black patches" hero look.
- **Good:** all four feet on the ground, head straight, no people, hands, leads or background pieces, no holes seen, and the unseen right side matches the left well.

---

# Transmontano v4 (15 Dec 2026): the new main Transmontano

Built from Commons "Transmontanogado-brindle&white4.jpg" (Canarian, CC BY-SA 4.0, handler cut out). See `reference/README.md`.
Files: `models/source/transmontano_v4_static_meshopt.glb` (Tripo export, 29 MB);
`models/transmontano_v4_lite.glb` (decompressed and reduced to 1.5 M triangles, 49 MB, **the one to use**);
`models/transmontano_v4.glb` (full 5 M triangles, 147 MB, **kept on the Mac only**, over the GitHub limit and gitignored; the command to rebuild it is in `.gitignore`).
Previews: `previews/transmontano_v4_turnaround.png`, `previews/size_comparison.png` (Castro + v4). The v3 comparison is now `size_comparison_v3.png`.

## Measurements
| | Transmontano v4 (M) |
|---|---|
| Tripo height (top of head), units | 0.669 |
| Tripo withers, units | 0.633 |
| **Scale factor** | **1.264** |
| Real height to top of head | 0.85 m (head held low) |
| Croup height | ≈0.83 m, **about 3 cm higher than the withers** |
| Body length (point of shoulder to point of buttock) | ≈0.89–0.93 m (read from the 10 cm grid; the turned head hides the chest a little) |
| Body length : withers | **≈1.1–1.16**, still longer than "almost square" (≈1.0–1.05) |
| Elbow height : withers | ≈0.51 (just over half) |
| Torso width (above the elbows) | 0.24–0.29 m, 0.33 m at the hips. Better than v3 (which was paper-thin), still on the slim side for 60–75 kg |
| Nose to tail base | not a true value: the head is turned |
| Tail | Free and hanging. About 0.45 m along the curve. The tip stops about 10 cm **above** the hock ✓ (standard: does not reach the hock) |

## Flaws
- **The head is turned about 70° to the dog's left** (looking at the camera, as in the photo), and the spine curves slightly to follow it. Needs re-posing for a game "neutral" pose.
- **A ragged "zip" ridge runs down the right flank and thigh**: the seam where the invented right side meets the photo side. It is very visible from behind.
- **The right side (unseen in the photo) is invented**: an even beige brindle with little white, and it does not match the left side's clear white-and-brindle pattern. A grey stripe runs along the spine.
- **Ragged fringe under the belly and chest** (fur strands turned into thin hanging spikes), worse than v3.
- The croup sits higher than the withers (≈3 cm). The standard wants a level topline.
- Eyes: honey to amber iris ✓, but with droopy red-pink lower lids (haws). The standard asks for black lids.
- Tongue hanging out: fine for an idle pose, but it is baked into the mesh.
- **Good:** coat white with brindle patches (allowed by the standard), free tail of the right length, all four feet on the ground, no handler, lead or background pieces, no holes seen, and a convincing broad head and ears.

---

# Transmontano v4 fixed (15 Dec 2026): the main Transmontano from now on

File: `models/transmontano_v4_fixed.glb` (56 MB, 1.73 M triangles, made from `transmontano_v4_lite.glb`, which is left untouched).
Script: `blender/fix_transmontano_v4.mjs` (Node + glTF-Transform; it edits the mesh directly, because Blender's importer is very slow on meshes this big).
Previews: `previews/transmontano_v4_fixed_turnaround.png` and `previews/size_comparison.png` (Castro + v4 fixed). The previous comparison is now `size_comparison_v4.png`.

## What was done
1. **Spine straightened.** The back bowed up to 9 cm (Tripo units) sideways. Each slice along the body is shifted so the spine runs straight down the centre line. The legs move with their slice.
2. **Head and neck turned to look straight ahead.** The head is rotated 57° about a pivot at the base of the neck, blended in softly over the neck (no tearing). The angle was chosen automatically where the nose reaches furthest forward. After the turn the nose tip sits on the centre line (x = 0.001).
3. **Right side rebuilt as a mirror of the photographed left side** (geometry and texture). The "zip" seam ridge and the invented beige right side are gone. Triangles crossing the centre plane are kept and snapped to it, and normals on the plane are flattened, so there is no crack or dark line along the join. The tail is not mirrored (it stays single and hangs to the left).
4. **Grey stripe along the spine removed.** A 2.2 cm band on the centre line takes its colour from the coat just beside it.

## Measurements (withers still 0.80 m, scale 1.264; the topline was not touched)
| | v4 fixed |
|---|---|
| Height to top of head | 0.84 m |
| Body length (point of shoulder to point of buttock) | ≈0.87 m (now measured straight) |
| Body length : withers | **≈1.09**: close to "almost square" (the standard means ≈1.0–1.05); v3 was 1.16 |
| Torso width | 0.25 m at the withers, 0.30 m at mid-body, 0.35 m at the hips (symmetrical now) |
| Elbow height : withers | ≈0.51 |
| Tail | Single and free. The tip stops about 10 cm above the hock ✓ |

## Not fixed / still visible
- **Belly and chest fur spikes**, and spiky fringes on the back edges of the thighs: not trimmed. Deleting them by rule also cut real surface (tried, then dropped). They need hand cleanup in Blender sculpt mode.
- **Red-pink lower eyelids**: not darkened. It needs a texture paint on the eye area, which I left for a hand pass.
- **Croup about 3 cm higher than the withers**: not changed. Lowering it means shortening the hind legs or bending the spine, which is better done with a rig.
- A small ridged mark on the rump just above the tail (the end of the old seam, now mirrored into a symmetric pattern), and a thin flap behind the right thigh (a sliver of the tail root that was mirrored). Both are small and seen only from behind.
- The head now looks slightly down and forward. The face is symmetric but a little narrow at the eyes, a side effect of mirroring a head that was photographed at three-quarter view.

# basedog Transmontano (15 Dec 2026): our own scripted, rigged body with the v4 head

A free, reusable dog body made by script (`blender/basedog/make_basedog.py`), not by an AI model. The breed is a set of numbers: joint positions, trunk masses, neck and head placement. The head (eyes, nose, ears, mouth, coat texture) is kept from Transmontano v4 fixed, moved 3 cm forward and 7 cm up, and joined onto the new neck. The fur comes from `blender/groom_test/groom_v3.py`, which follows the moved head (`hs=0.03,0.07`).

- Master file: `blender/basedog/transmontano_master.blend` (22 MB). It holds the rigged body, the nails and the armature. The fur is not stored in it; the groom script grows the fur at render time.
- Rebuild: `Blender -b -P make_basedog.py -- transmontano <v4_fixed.glb> <out_dir>`. The body takes about 15 s, the clay views and pose test about 12 s more.
- Fur stills: `Blender -b -P groom_v3.py -- <out_dir>/basedog_transmontano.glb previews/groom_v3 final head,side,hero,warm nosmooth noseam hs=0.03,0.07`. Each still takes about 30-40 s at 1600 px; the dog has about 1.3 M hairs.
- Pose test with fur: the same command on `basedog_transmontano_pose.glb`, with prefix `previews/groom_v3_pose`.

## Measurements against FCI 368 (target in brackets)

| | basedog | standard |
|---|---|---|
| Withers | 0.79-0.80 m | 0.80 m (male) |
| Length : height | 1.05 | 1.0-1.05 |
| Chest depth | 49 % of height, down to the elbow | about 50 % |
| Elbow height | 53 % of height | just over half |
| Shoulder angle | 107° | 105-110° |
| Elbow / stifle / hock | 146° / 128° / 144° | |
| Neck axis | 40° | about 40-45° |
| Tail | reaches just above the hock | to the hock |

## Rig

Spine, neck (2 bones), head, 5-bone tail, and per leg: scapula, humerus, radius, metacarpus, toes / femur, tibia, metatarsus, toes. The weights are distance-based:
- Each leg bone owns its own segment, so the lower legs are rigid.
- The trunk, neck and tail blend softly over the surface.
- The shoulder bones do not pull the chest front.
- Left and right blend softly across the midline.
- Deformation preserves volume (dual quaternion).

The pose test (paw lifted with the carpus folded back, head turned) bends cleanly.

## Better than v2 and v4

- Real legs and paws: bony wrists and hocks, tendons, tight arched cat feet with knuckles, a front dewclaw and nails.
- Poseable and ready to animate.
- Leg fur tapers down to the paw.
- No seam down the face, and no open gaps at the head join.

## Still visible

- **Brindle:** it reads a little too stripy from straight side-on. v2's patch edges are still more natural.
- **Head:** it looks slightly small against the stronger neck, because it is the v4 head at its original scale.
- **Flank detail:** the copied skin detail from v4 is mild, and the flank crease band is masked out.
- **Pose test:** a little chest skin still stretches above the lifted elbow.
- **Posed fur copy:** it keeps the head straight, because the groom finds the nose and eyes by position.
- **Small gaps:** a few 2-6 edge slivers remain around the mouth and ear roots. They are hidden under fur.

## Update (15 Dec 2026, later): right flank, bigger head, turned-head fur

- **Right flank from a real photo.** The right side no longer mirrors the left. It follows Commons photo `Transmontanogado-brindle&white1.jpg` (Canarian, CC BY-SA 4.0), which I viewed in the browser and did not download. The layout is:
  - a rump and thigh patch;
  - a white band across the loin;
  - a separate rib patch whose front edge slopes back.

  This is a hand-placed approximation, not a projection of the photo.
- **Head and brindle.** The kept head is 5 % larger (`head_scale=1.05`), scaled about the neck join. The brindle streaks now come and go in patches. They read softer than v2; on the right flank they're now on the faint side.
- **Fur follows a turned head.** The body builder writes the head's placement matrix (`basedog_transmontano_head.json`, and `_pose_head.json` for the pose test). The groom reads it with `headxf=<json>`, and nose, eyes, mouth, coat mask and fur lengths all follow it. The pose test with fur now has the head turned.
- **Fix: the head was bald in the round 5 fur stills.** Closing the small openings at the head join recalculated normals on the whole mesh, which flipped the original head inward, so the fur grew inside it. The new faces are now oriented against their neighbours, and the head fur is back.
- **Apple Object Capture** (`blender/capture/build_scan.sh` + `main.swift`): written but not yet compiled or tested. Building it needs the Xcode licence accepted once, with `sudo xcodebuild -license accept`. The Mac (M4 Pro, macOS 27) supports Object Capture.
