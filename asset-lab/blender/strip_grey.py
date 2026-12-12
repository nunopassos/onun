import bpy, bmesh, sys, colorsys
a = sys.argv[sys.argv.index("--")+1:]; src, dst, smax, vmin = a[0], a[1], float(a[2]), float(a[3])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
total = 0
for o in [o for o in bpy.data.objects if o.type == "MESH"]:
    img = None
    for n in o.active_material.node_tree.nodes:
        if n.type == "TEX_IMAGE": img = n.image; break
    W, H = img.size; px = img.pixels[:]
    bm = bmesh.new(); bm.from_mesh(o.data); uv = bm.loops.layers.uv.active
    kill = []
    for f in bm.faces:
        u = sum(l[uv].uv.x for l in f.loops)/len(f.loops); v = sum(l[uv].uv.y for l in f.loops)/len(f.loops)
        x = min(W-1, max(0, int(u*W))); y = min(H-1, max(0, int(v*H))); i = (y*W+x)*4
        h, s, val = colorsys.rgb_to_hsv(px[i], px[i+1], px[i+2])
        if s < smax and val > vmin: kill.append(f)
    total += len(kill)
    bmesh.ops.delete(bm, geom=kill, context="FACES"); bm.to_mesh(o.data); bm.free()
print("DELETED", total)
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB")
