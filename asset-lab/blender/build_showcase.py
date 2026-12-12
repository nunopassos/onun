"""Lay every cleaned Last Carnival model out in one .blend, textures packed, opened in Material Preview.
Usage: Blender -b --factory-startup --python build_showcase.py -- OUT_DIR SHOWCASE.blend"""
import bpy, sys, os, math
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1:]
src, dst = a[0], a[1]
YAW = math.radians(-90)  # models come out facing +X; turn them to face the front view (-Y)

ROWS = [  # (collection, y, z lift, gap, names)
    ("Characters", 0, 0, 0.6, ["ringmaster_hero", "harlequin_hero", "puppet_doctor_hero", "strongman_hero", "seamstress_hero",
                               "mechanic_hero", "lantern_explorer_hero", "acrobat_hero"]),
    ("Dancers and props", 6, 0, 0.8, ["moon_dancer_hero", "bell_dancer_hero", "skirt_dancer_hero", "marionette_hero", "dress_form_hero"]),
    ("Hand props", 10, 0, 0.4, ["megaphone_hero", "tambourine_hero", "barbell_hero", "lantern_hero"]),
    ("Wagons", 16, 0, 3, ["caravan_hero", "fortune_wagon_hero", "calliope_engine_hero", "moon_theatre_hero", "carousel_hero", "ferris_caravan_hero"]),
    ("Sky", 36, 6, 6, ["balloon_hero", "airship_stage_hero"]),
]

bpy.ops.wm.read_factory_settings(use_empty=False)
sc = bpy.context.scene
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)

def bbox(objs):
    bpy.context.view_layer.update()
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in objs:
        if o.type != "MESH":
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c); lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    return lo, hi

longest = 1
for coll_name, y, z, gap, names in ROWS:
    coll = bpy.data.collections.new(coll_name); sc.collection.children.link(coll)
    row = []
    for n in names:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(src, n + ".glb"))
        new = [o for o in bpy.data.objects if o not in before]
        for o in new:
            for c in list(o.users_collection): c.objects.unlink(o)
            coll.objects.link(o)
        for o in [o for o in new if o.type == "MESH" and o.name.startswith("Icosphere")]:
            new.remove(o); bpy.data.objects.remove(o)  # glTF bone-display sphere
        for o in new:
            if o.type == "ARMATURE":
                for b in o.pose.bones: b.custom_shape = None
        roots = [o for o in new if o.parent is None]
        empty = bpy.data.objects.new(n, None); coll.objects.link(empty)
        for r in roots: r.parent = empty
        empty.rotation_euler[2] = YAW
        arm = next((o for o in new if o.type == "ARMATURE"), None)
        if arm:
            act = next((ac for ac in bpy.data.actions if ac.name.startswith("idle") and ac.users == 0), None) \
                or next((ac for ac in bpy.data.actions if ac.name.startswith("idle")), None)
            if act:
                arm.animation_data_create(); arm.animation_data.action = act
                if hasattr(arm.animation_data, "action_slot") and act.slots:
                    arm.animation_data.action_slot = act.slots[0]
                longest = max(longest, int(act.frame_range[1]))
        row.append((empty, new))
    # place left to right, centred on x = 0
    widths = []
    for empty, new in row:
        lo, hi = bbox(new); widths.append((lo, hi))
    total = sum(hi.x - lo.x for lo, hi in widths) + gap * (len(row) - 1)
    x = -total / 2
    for (empty, new), (lo, hi) in zip(row, widths):
        empty.location.x += x - lo.x
        empty.location.y += y - (lo.y + hi.y) / 2
        empty.location.z += z - lo.z
        x += (hi.x - lo.x) + gap

# ground
bpy.ops.mesh.primitive_plane_add(size=120, location=(0, 20, 0))
g = bpy.context.object; g.name = "Ground"
m = bpy.data.materials.new("Ground"); m.use_nodes = True
m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.27, 0.22, 1)
g.data.materials.append(m)

sc.frame_start, sc.frame_end = 1, longest
sc.render.fps = 30
bpy.ops.file.pack_all()

# open in Material Preview, looking at the whole carnival from the front
for scr in bpy.data.screens:
    for area in scr.areas:
        if area.type == "VIEW_3D":
            sp = area.spaces[0]
            sp.shading.type = "MATERIAL"
            sp.overlay.show_floor = False
            r3 = sp.region_3d
            r3.view_perspective = "PERSP"
            r3.view_location = Vector((0, 14, 3))
            r3.view_distance = 55
            r3.view_rotation = (Vector((0, -1, 0.35))).to_track_quat("Z", "Y")
bpy.ops.wm.save_as_mainfile(filepath=dst, compress=True)
print("SAVED", dst, "frames", longest)
