"""Render a GLB from 4 sides (front, 3/4, side, back 3/4) into one image row.
Usage: Blender -b --factory-startup --python render_views.py -- IN.glb OUT.png [size_px]"""
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
src, dst = a[0], a[1]; px = int(a[2]) if len(a) > 2 else 640
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
sc = bpy.context.scene
meshes = [o for o in sc.objects if o.type == "MESH"]
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
for o in meshes:
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c); lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
ctr = (lo + hi) / 2; rad = (hi - lo).length / 2
sc.render.engine = "BLENDER_EEVEE"
sc.render.resolution_x = sc.render.resolution_y = px
sc.render.film_transparent = False
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.78, 0.78, 0.8, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 2.2; sc.view_settings.view_transform = "Standard"
sun.rotation_euler = (math.radians(50), 0, math.radians(30)); sc.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 50
dist = rad / math.tan(cam.data.angle / 2) * 1.05
frames = []
for i, yaw in enumerate([0, 45, 90, 180]):
    t = math.radians(yaw)
    # Blender: -Y is front (glTF +Z forward)
    d = Vector((math.sin(t), -math.cos(t), 0.35)).normalized()
    cam.location = ctr + d * dist
    cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    p = f"{dst}.{i}.png"; sc.render.filepath = p; bpy.ops.render.render(write_still=True); frames.append(p)
import numpy as np
ims = [np.array(bpy.data.images.load(p).pixels[:], dtype=np.float32).reshape(px, px, 4) for p in frames]
row = np.concatenate(ims, axis=1)
out = bpy.data.images.new("row", px * len(ims), px); out.pixels[:] = row.ravel()
out.filepath_raw = dst; out.file_format = "PNG"; out.save()
import os
for p in frames: os.remove(p)
print("RENDERED", dst)
