"""Attach a prop to a character's hand bone and render it in a few animation frames.
Usage: Blender -b --factory-startup --python render_prop_in_hand.py -- OUT.png CHAR.glb PROP.glb BONE grip_z_frac clip:frame [clip:frame ...]
grip_z_frac: height of the grip on the prop, as a fraction of the prop's height from the bottom."""
import bpy, sys, math
from mathutils import Vector, Matrix, Euler
a = sys.argv[sys.argv.index("--") + 1:]
opts = dict(s.split("=",1) for s in a if "=" in s); a = [s for s in a if "=" not in s]
dst, char, prop, bone, gz, shots = a[0], a[1], a[2], a[3], float(a[4]), a[5:]
ROT = [math.radians(float(v)) for v in opts.get("rot", "0,0,0").split(",")]
YAW = math.radians(float(opts.get("yaw", "0")))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
x = 0.0
for i, shot in enumerate(shots):
    clip, frame = shot.split(":")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=char)
    new = [o for o in bpy.data.objects if o not in before]
    arm = next(o for o in new if o.type == "ARMATURE")
    act = next(ac for ac in bpy.data.actions if ac.name == clip or ac.name.startswith(clip))
    arm.animation_data_create(); arm.animation_data.action = act
    if hasattr(arm.animation_data, "action_slot") and act.slots:
        arm.animation_data.action_slot = act.slots[0]
    # bake this one pose: evaluate at frame, then freeze via pose copy
    sc.frame_set(int(frame))
    for o in new:
        if o.parent is None: o.location.x += x
    bpy.context.view_layer.update()
    # import prop
    b2 = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=prop)
    pn = [o for o in bpy.data.objects if o not in b2]
    meshes = [o for o in pn if o.type == "MESH"]
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in meshes:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c); lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    grip = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z + (hi.z - lo.z) * gz))
    bpy.context.view_layer.update()
    pb = arm.pose.bones[bone]
    hand = arm.matrix_world @ pb.tail
    M = Matrix.Translation(hand) @ Euler(ROT, "XYZ").to_matrix().to_4x4() @ Matrix.Translation(-grip)
    tops = [o for o in pn if o.parent is None]
    for o in tops:
        o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update()
    for o in tops:
        mw = o.matrix_world.copy(); o.parent = arm; o.parent_type = "BONE"; o.parent_bone = bone
        bpy.context.view_layer.update(); o.matrix_world = mw
    arm["frame"] = int(frame)
    x += float(opts.get("gap", "1.4"))
# freeze all to the first shot's frame is wrong for multiple clips; render each shot at its own frame by baking poses
sc.frame_set(int(shots[0].split(":")[1]))
for o in sc.objects:
    if o.type == "ARMATURE" and "frame" in o:
        o.animation_data.action_extrapolation = "HOLD"
meshes = [o for o in sc.objects if o.type == "MESH"]
dg = bpy.context.evaluated_depsgraph_get()
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
for o in meshes:
    e = o.evaluated_get(dg)
    for c in e.bound_box:
        w = e.matrix_world @ Vector(c); lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
ctr = (lo + hi) / 2; size = hi - lo
sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"
sc.render.resolution_x = 1600; sc.render.resolution_y = 900
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.78, 0.78, 0.8, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 2.2
sun.rotation_euler = (math.radians(50), 0, math.radians(30)); sc.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = max(size.x, size.z * 16 / 9) * 1.1
cam.location = ctr + Vector((10 * math.sin(YAW), -10 * math.cos(YAW), 0)); cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.filepath = dst; bpy.ops.render.render(write_still=True)
print("RENDERED", dst)
