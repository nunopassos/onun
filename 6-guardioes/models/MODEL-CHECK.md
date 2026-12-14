# Guardiões: first Tripo models, check of 14 Dec 2026

Files (in `models/`): `castro_laboreiro_static.glb`, `castro_laboreiro_walk.glb`,
`transmontano_static.glb`, `transmontano_walk.glb`, decompressed from the Tripo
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
