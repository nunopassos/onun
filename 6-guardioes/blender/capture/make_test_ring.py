# Render a ring of overlapping "photos" of the basedog clay model, to test build_scan.sh without a real dog.
#   Blender -b -P make_test_ring.py -- <basedog.blend> <out_folder> [per_ring=18]
import bpy, sys, math, os
from mathutils import Vector
argv = sys.argv[sys.argv.index('--') + 1:]
SRC, OUT = argv[0], argv[1]; N = int(argv[2]) if len(argv) > 2 else 18
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=SRC)
sc = bpy.context.scene
for o in list(sc.objects):
    if o.type in ('CAMERA', 'LIGHT') or (o.type == 'MESH' and o.name not in ('dog', 'nails')): bpy.data.objects.remove(o)
# speckled clay: photogrammetry needs surface features to match between photos
m = bpy.data.materials.new('speckle_clay'); m.use_nodes = True; nt = m.node_tree; N_ = nt.nodes
b = N_['Principled BSDF']; b.inputs['Roughness'].default_value = 0.7
tc = N_.new('ShaderNodeTexCoord'); nz = N_.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 140; nz.inputs['Detail'].default_value = 6
vo = N_.new('ShaderNodeTexVoronoi'); vo.inputs['Scale'].default_value = 60
ramp = N_.new('ShaderNodeValToRGB'); ramp.color_ramp.elements[0].color = (0.18, 0.16, 0.14, 1); ramp.color_ramp.elements[1].color = (0.75, 0.70, 0.62, 1)
mix = N_.new('ShaderNodeMath'); mix.operation = 'MULTIPLY'
nt.links.new(tc.outputs['Object'], nz.inputs['Vector']); nt.links.new(tc.outputs['Object'], vo.inputs['Vector'])
nt.links.new(nz.outputs['Fac'], mix.inputs[0]); nt.links.new(vo.outputs['Distance'], mix.inputs[1])
nt.links.new(mix.outputs[0], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
dog = sc.objects['dog']; dog.data.materials.clear(); dog.data.materials.append(m)
# even, soft light and a plain background
w = bpy.data.worlds.new('w'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs['Color'].default_value = (0.5, 0.5, 0.5, 1)
w.node_tree.nodes['Background'].inputs['Strength'].default_value = 1.0; sc.world = w
ld = bpy.data.lights.new('key', 'SUN'); ld.energy = 1.5; ld.angle = 0.5
lo = bpy.data.objects.new('key', ld); sc.collection.objects.link(lo); lo.rotation_euler = (0.6, 0.2, 0.8)
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.use_denoising = True
try:
    bpy.context.preferences.addons['cycles'].preferences.compute_device_type = 'METAL'; sc.cycles.device = 'GPU'
except Exception: pass
sc.render.resolution_x, sc.render.resolution_y = 1600, 1200; sc.render.image_settings.file_format = 'JPEG'
sc.render.image_settings.quality = 92; sc.render.film_transparent = False
cd = bpy.data.cameras.new('cam'); cd.lens = 50; cam = bpy.data.objects.new('cam', cd); sc.collection.objects.link(cam); sc.camera = cam
target = Vector((0.03, 0, 0.45)); k = 0
for h, r, off in ((0.20, 2.5, 0.0), (0.75, 2.4, 10.0), (1.55, 2.0, 5.0)):
    for i in range(N):
        a = math.radians(off + i * 360.0 / N)
        cam.location = target + Vector((r * math.cos(a), r * math.sin(a), h - target.z))
        cam.rotation_euler = (target - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(OUT, 'shot_%03d.jpg' % k); bpy.ops.render.render(write_still=True); k += 1
print('RING', k, 'photos')
