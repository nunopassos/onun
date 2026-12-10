"""Render two versions of a model side by side (left = A, right = B), plus a close-up of the same pair.
Usage: Blender -b --factory-startup --python render_compare.py -- OUT.png yaw_deg A.glb B.glb [zoom_centre_z_fraction]
Writes OUT.png (full view) and OUT_close.png (close-up around the given height, default 0.75 of the model)."""
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
dst, yaw = a[0], math.radians(float(a[1]))
paths = [x for x in a[2:] if ".glb" in x]
zf = float(a[-1]) if ".glb" not in a[-1] else 0.75
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def bbox(objs):
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in objs:
        if o.type != "MESH": continue
        e = o.evaluated_get(dg)
        for c in e.bound_box:
            w = e.matrix_world @ Vector(c); lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    return lo, hi

x = 0.0
for p in paths:
    p, _, extra = p.partition("@")
    before = set(bpy.data.objects); acts_before = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=p)
    new = [o for o in bpy.data.objects if o not in before]
    for o in [o for o in new if o.type == "MESH" and o.name.startswith("Icosphere")]:
        new.remove(o); bpy.data.objects.remove(o)
    arm = next((o for o in new if o.type == "ARMATURE"), None)
    if arm:
        act = next((ac for ac in bpy.data.actions if ac not in acts_before and ac.name.startswith("idle")), None)
        if act:
            arm.animation_data_create(); arm.animation_data.action = act
            if hasattr(arm.animation_data, "action_slot") and act.slots: arm.animation_data.action_slot = act.slots[0]
    e = bpy.data.objects.new("root", None); sc.collection.objects.link(e)
    for o in new:
        if o.parent is None: o.parent = e
    e.rotation_euler[2] = yaw + math.radians(float(extra or 0))
    lo, hi = bbox(new)
    e.location.x += x - lo.x; e.location.y -= (lo.y + hi.y) / 2; e.location.z -= lo.z
    x += (hi.x - lo.x) * 1.15
sc.frame_set(1)
lo, hi = bbox(list(sc.objects)); ctr = (lo + hi) / 2; size = hi - lo
sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.78, 0.78, 0.8, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 2.4
sun.rotation_euler = (math.radians(50), 0, math.radians(30)); sc.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"
cam.location = ctr + Vector((0, -20, 0)); cam.rotation_euler = (Vector((0, 1, 0))).to_track_quat("-Z", "Y").to_euler()
sc.render.resolution_x = 1200 * len(paths); sc.render.resolution_y = 1200
cam.data.ortho_scale = max(size.x, size.z * len(paths)) * 1.08
sc.render.filepath = dst; bpy.ops.render.render(write_still=True)
# close-up: each model framed on its own at the same zoom, stitched side by side
import numpy as np
centres = []
for e in [o for o in sc.objects if o.name.startswith("root")]:
    l, h = bbox([c for c in e.children_recursive]); centres.append(((l + h) / 2, h - l, l))
centres.sort(key=lambda c: c[0].x)
sc.render.resolution_x = 1200; sc.render.resolution_y = 1200
tiles = []
for i, (c, s, l) in enumerate(centres):
    cam.data.ortho_scale = max(s.x, s.z) * 0.45
    cam.location = Vector((c.x, c.y - 20, l.z + s.z * zf))
    p = dst.replace(".png", f"_tile{i}.png"); sc.render.filepath = p; bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(p); px = np.array(im.pixels[:]).reshape(1200, 1200, 4); tiles.append(px)
out = bpy.data.images.new("close", 1200 * len(tiles), 1200, alpha=True)
out.pixels[:] = np.concatenate(tiles, axis=1).ravel()
close = dst.replace(".png", "_close.png"); out.filepath_raw = close; out.file_format = "PNG"; out.save()
import os
for i in range(len(tiles)): os.remove(dst.replace(".png", f"_tile{i}.png"))
print("RENDERED", dst, close)
