# Blender -b -P render_web_side.py -- <web.glb> <out.png>
# Orthographic side view (dog's right side, head pointing to the right of the image), transparent background.
# Fixed scale for every dog: 850 px per metre, ground 16 px above the bottom edge.
import bpy, sys, math
argv = sys.argv[sys.argv.index("--") + 1:]
glb, out = argv[0], argv[1]
sys.argv = ['x', '--', 'none']
exec(open(__file__.replace('render_web_side.py', 'guardioes_render.py')).read().split('# ---------------------------------------------------------------- modes')[0])
from mathutils import Vector
PPM, MARGIN = 850, 16
sc = reset(); sc.render.film_transparent = True
sc.render.image_settings.color_mode = 'RGBA'; sc.render.image_settings.compression = 100
root, objs = import_glb(glb, 1.0, 'dog')
P = world_points(objs); mn, mx = P.min(0), P.max(0)
w = (mx[0] - mn[0]) + 0.06; h = (mx[2] - mn[2]) + 0.06
rx = int(round(w * PPM)); ry = int(round(h * PPM)) + MARGIN
cx = (mn[0] + mx[0]) / 2
ortho = max(rx, ry) / PPM
add_lights(Vector((cx, 0, h / 2)), max(w, h))
zc = mn[2] - MARGIN / PPM + (ry / PPM) / 2
cam = add_camera('cam', (cx, -5, zc), (cx, 0, zc), ortho=ortho)
sc.camera = cam
sc.render.resolution_x = rx; sc.render.resolution_y = ry
sc.eevee.taa_render_samples = 64
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print('SIDE', rx, ry)
