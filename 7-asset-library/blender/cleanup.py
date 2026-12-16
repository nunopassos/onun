"""Asset-lab cleanup: run Blender headless on a Tripo GLB and write a game-ready GLB.

Usage (from the asset-lab folder):
  ./blender/clean.sh IN.glb OUT.glb [options]

Options (after the two paths):
  --height 1.7        scale so the model is this many metres tall (default: keep size)
  --length 12         or: scale so the longest side is this many metres
  --tris 15000        decimate to roughly this many triangles (default: keep)
  --yaw 90            turn the model this many degrees around the up axis
  --separate          split into loose parts (useful for buildings/vehicles)
  --no-ground         don't move the feet / base onto the floor
  --report out.json   write a small JSON report (size, triangles, parts, bones)

What it always does: applies transforms, merges duplicate vertices left by
Tripo, recalculates normals, puts the origin at the centre of the base (so the
model stands on y=0 in Godot), keeps materials, rig and animations.
"""
import bpy, bmesh, sys, json, math
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) < 2:
    print(__doc__); sys.exit(1)
src, dst = argv[0], argv[1]
opt = {"height": None, "length": None, "tris": None, "yaw": 0.0,
       "separate": False, "ground": True, "report": None, "blend": None}
i = 2
while i < len(argv):
    a = argv[i]
    if a in ("--height", "--length", "--tris", "--yaw"):
        opt[a[2:]] = float(argv[i + 1]); i += 2
    elif a == "--report":
        opt["report"] = argv[i + 1]; i += 2
    elif a == "--blend":
        opt["blend"] = argv[i + 1]; i += 2
    elif a == "--separate":
        opt["separate"] = True; i += 1
    elif a == "--no-ground":
        opt["ground"] = False; i += 1
    else:
        print("unknown option", a); sys.exit(1)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
scene = bpy.context.scene
# the glTF importer adds bone-display widgets (an "Icosphere"); they are not part of the model
for a in [o for o in scene.objects if o.type == "ARMATURE"]:
    for pb in a.pose.bones:
        if pb.custom_shape and pb.custom_shape.name in bpy.data.objects:
            w = pb.custom_shape; pb.custom_shape = None; bpy.data.objects.remove(w)
objs = list(scene.objects)
meshes = [o for o in objs if o.type == "MESH"]
arms = [o for o in objs if o.type == "ARMATURE"]
roots = [o for o in objs if o.parent is None]

def tri_count():
    dg = bpy.context.evaluated_depsgraph_get()
    n = 0
    for o in meshes:
        m = o.evaluated_get(dg).to_mesh()
        n += sum(len(p.vertices) - 2 for p in m.polygons)
        o.evaluated_get(dg).to_mesh_clear()
    return n

def bounds():
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    dg = bpy.context.evaluated_depsgraph_get()
    for o in meshes:
        ev = o.evaluated_get(dg)
        for c in ev.bound_box:
            w = ev.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    return lo, hi

tris_in = tri_count()

# 1. one transform on a root empty: yaw, scale, ground
pivot = bpy.data.objects.new("pivot", None); scene.collection.objects.link(pivot)
for r in roots:
    r.parent = pivot
bpy.context.view_layer.update()
pivot.rotation_euler[2] = math.radians(opt["yaw"])  # Blender Z is up
bpy.context.view_layer.update()
lo, hi = bounds(); size = hi - lo
s = 1.0
if opt["height"]:
    s = opt["height"] / max(size.z, 1e-6)
elif opt["length"]:
    s = opt["length"] / max(size.x, size.y, size.z)
pivot.scale = (s, s, s)
bpy.context.view_layer.update()
lo, hi = bounds()
pivot.location = Vector((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z if opt["ground"] else 0)) + pivot.location
bpy.context.view_layer.update()

# 2. bake the transform into the data (keeps rigs working)
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = (arms or meshes)[0]
for o in list(pivot.children):
    mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
bpy.data.objects.remove(pivot)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
if arms:
    # animations store bone moves in the old scale; scale their location keys too
    for act in bpy.data.actions:
        for fc in getattr(act, "fcurves", []):
            if fc.data_path.endswith("location"):
                for k in fc.keyframe_points:
                    k.co.y *= s; k.handle_left.y *= s; k.handle_right.y *= s

# 3. mesh hygiene + optional decimate
for o in meshes:
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data); bm.free()
if opt["tris"] and tris_in > opt["tris"]:
    ratio = opt["tris"] / tri_count()
    for o in meshes:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True); bpy.context.view_layer.objects.active = o
        m = o.modifiers.new("decimate", "DECIMATE"); m.ratio = ratio
        # apply it above the armature modifier so skin weights are kept
        while o.modifiers[0] != m:
            bpy.ops.object.modifier_move_up(modifier=m.name)
        bpy.ops.object.modifier_apply(modifier=m.name)

if opt["separate"]:
    for o in list(meshes):
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.separate(type="LOOSE")
        bpy.ops.object.mode_set(mode="OBJECT")
    meshes = [o for o in scene.objects if o.type == "MESH"]
    # drop specks (< 0.2% of the model's size) Tripo sometimes leaves floating
    lo, hi = bounds(); big = (hi - lo).length
    for o in list(meshes):
        if o.dimensions.length < big * 0.002:
            bpy.data.objects.remove(o); meshes.remove(o)
    for n, o in enumerate(sorted(meshes, key=lambda o: -o.dimensions.length)):
        o.name = f"part_{n:02d}"
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_animations=bool(arms),
                          export_yup=True, export_apply=False)

# Sprint 0: also keep an editable .blend and an FBX (textures embedded) for Unity/Unreal
import os as _os
_blend = opt.get("blend"); _fbx = dst[:-4] + ".fbx"
bpy.ops.export_scene.fbx(filepath=_fbx, use_selection=False, path_mode="COPY", embed_textures=True,
                         add_leaf_bones=False, bake_anim=bool(arms))
if _blend:
    _os.makedirs(_os.path.dirname(_blend), exist_ok=True)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=_blend, compress=True)

lo, hi = bounds()
rep = {"in": src, "out": dst, "tris_in": tris_in, "tris_out": tri_count(),
       "size_m": [round(v, 3) for v in (hi - lo)], "parts": len(meshes),
       "bones": sum(len(a.data.bones) for a in arms), "fbx": _fbx, "blend": _blend, "animations": [a.name for a in bpy.data.actions]}
print("CLEANUP " + json.dumps(rep))
if opt["report"]:
    with open(opt["report"], "w") as f:
        json.dump(rep, f, indent=2)
