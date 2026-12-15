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
