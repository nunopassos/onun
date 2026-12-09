"""Render rigged characters side by side, each in a chosen animation frame.
Usage: Blender -b --factory-startup --python render_lineup.py -- OUT.png yaw_deg A.glb:clip:frame B.glb:clip:frame ..."""
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
dst, yaw, items = a[0], float(a[1]), a[2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
x = 0.0
for it in items:
    path, clip, frame = it.rsplit(":", 2)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    arm = next(o for o in new if o.type == "ARMATURE")
    act = next(ac for ac in bpy.data.actions if ac.name == clip or ac.name.startswith(clip))
    arm.animation_data_create(); arm.animation_data.action = act
    if hasattr(arm.animation_data, "action_slot") and act.slots:
        arm.animation_data.action_slot = act.slots[0]
    for o in new:
        if o.type == "MESH" and o.parent is None: pass
        if o.parent is None: o.rotation_mode = "XYZ"; o.location.x += x; o.rotation_euler[2] += math.radians(yaw)
    arm["frame"] = int(frame)
    x += 1.3
sc.frame_set(1)
# each armature uses its own frame via NLA-free trick: bake by setting scene frame per object is not possible,
# so evaluate every clip at the same frame number
sc.frame_set(int(items[0].rsplit(":", 1)[1]))
meshes = [o for o in sc.objects if o.type == "MESH"]
dg = bpy.context.evaluated_depsgraph_get()
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
for o in meshes:
    e = o.evaluated_get(dg)
    for c in e.bound_box:
        w = e.matrix_world @ Vector(c); lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
ctr = (lo + hi) / 2; size = hi - lo
sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"
sc.render.resolution_x = 1600; sc.render.resolution_y = 800
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.78, 0.78, 0.8, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 2.2
sun.rotation_euler = (math.radians(50), 0, math.radians(30)); sc.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = max(size.x, size.z * 2) * 1.15
cam.location = ctr + Vector((0, -10, 0.6)); cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.filepath = dst; bpy.ops.render.render(write_still=True)
print("RENDERED", dst)
