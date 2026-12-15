# Guardiões: web copies of the two dogs

| File | Size | Triangles | Textures |
|---|---|---|---|
| `castro_laboreiro_web.glb` | 2.6 MB | 80,000 | base colour 2048 JPEG, normal 1024 JPEG |
| `transmontano_web.glb` | 2.7 MB | 80,000 | base colour 2048 JPEG, normal 1024 JPEG |

- Plain GLB: no meshopt, Draco or quantisation, so three.js `GLTFLoader` loads it without decoders. Static, no animation.
- Real size in metres: Castro Laboreiro withers 0.58 m (0.90 m long, 0.72 m to top of head); Transmontano (v4 fixed) withers 0.80 m (1.32 m long, 0.84 m to top of head).
- **Y up, feet on y = 0, facing +X** (nose at +X, tail at −X, dog's left side towards −Z). Centred on x = 0, z = 0. The transform is baked into the vertices, and the node has no transform.
- Metal/roughness map dropped (metallic 0, roughness 0.85).

Side drawings (`castro_side.png` 815×681, `transmontano_side.png` 1169×777) are orthographic, show the right side, and have a transparent background.
Both are at **850 px per metre** with the ground 16 px above the bottom edge, so they can sit on one baseline at true relative size.

Made with `blender/make_web_glb.mjs` (glTF-Transform + meshoptimizer + sharp) and `blender/render_web_side.py`.
