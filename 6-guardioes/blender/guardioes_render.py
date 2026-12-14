# Guardiões preview renderer (Blender 4.x/5.x, background mode).
# Usage:
#   Blender -b -P guardioes_render.py -- turnaround <model.glb> <withers_model_units> <target_withers_m> <out.png> <label>
#   Blender -b -P guardioes_render.py -- walk <walk.glb> <scale> <out.png> <label>
#   Blender -b -P guardioes_render.py -- compare <a.glb> <scale_a> <label_a> <b.glb> <scale_b> <label_b> <out.png>
#   Blender -b -P guardioes_render.py -- measure <model.glb> <scale>
# Models face -Y after import (Tripo convention), up is +Z. "withers" is measured by hand
# from the side profile (top of shoulder blades), so it is passed in.
import bpy, sys, json, math, os, tempfile
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
mode = argv[0]
TMP = tempfile.mkdtemp()

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]
    sc.render.engine = 'BLENDER_EEVEE_NEXT' if 'BLENDER_EEVEE_NEXT' in engines else 'BLENDER_EEVEE'
    try:
        sc.view_settings.view_transform = 'AgX'
    except TypeError:
        sc.view_settings.view_transform = 'Filmic'
    sc.view_settings.look = 'None'; sc.view_settings.exposure = -1.0
    w = bpy.data.worlds.new('grey'); w.use_nodes = True
    bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (0.32, 0.32, 0.32, 1); bg.inputs[1].default_value = 0.6
    sc.world = w
    sc.render.film_transparent = False
    try:
        sc.eevee.use_shadows = True
    except Exception:
        pass
    return sc

def import_glb(path, scale, name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    roots = [o for o in new if o.parent is None]
    root = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(root)
    for r in roots:
        r.parent = root
    root.scale = (scale,) * 3
    bpy.context.view_layer.update()
    return root, new

def world_points(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in objs:
        if o.type != 'MESH' or o.name.startswith('Icosphere') or not o.visible_get():
            continue
        e = o.evaluated_get(dg); m = e.to_mesh()
        co = np.empty(len(m.vertices) * 3, dtype=np.float32); m.vertices.foreach_get('co', co)
        co = co.reshape(-1, 3)
        mw = np.array(o.matrix_world)
        co = co @ mw[:3, :3].T + mw[:3, 3]
        pts.append(co); e.to_mesh_clear()
    return np.concatenate(pts)

def mat_emit(name, rgb, strength=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    em = nt.nodes.new('ShaderNodeEmission'); em.inputs[0].default_value = (*rgb, 1); em.inputs[1].default_value = strength
    out = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(em.outputs[0], out.inputs[0])
    return m

def mat_diffuse(name, rgb, rough=0.8):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*rgb, 1); b.inputs['Roughness'].default_value = rough
    return m

def grid_material(name, base=0.22, line=0.12, major=0.04, axis='XY'):
    """10 cm grid lines, darker 1 m lines, on object coordinates."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N = nt.nodes; L = nt.links
    bsdf = N['Principled BSDF']; bsdf.inputs['Roughness'].default_value = 0.9
    tc = N.new('ShaderNodeTexCoord'); sep = N.new('ShaderNodeSeparateXYZ'); L.new(tc.outputs['Object'], sep.inputs[0])
    a, b = {'XY': ('X', 'Y'), 'YZ': ('Y', 'Z'), 'XZ': ('X', 'Z')}[axis]
    def lines(comp, freq, width):
        mul = N.new('ShaderNodeMath'); mul.operation = 'MULTIPLY'; mul.inputs[1].default_value = freq
        L.new(sep.outputs[comp], mul.inputs[0])
        fr = N.new('ShaderNodeMath'); fr.operation = 'FRACT'; L.new(mul.outputs[0], fr.inputs[0])
        sub = N.new('ShaderNodeMath'); sub.operation = 'SUBTRACT'; sub.inputs[1].default_value = 0.5; L.new(fr.outputs[0], sub.inputs[0])
        ab = N.new('ShaderNodeMath'); ab.operation = 'ABSOLUTE'; L.new(sub.outputs[0], ab.inputs[0])
        gt = N.new('ShaderNodeMath'); gt.operation = 'GREATER_THAN'; gt.inputs[1].default_value = 0.5 - width; L.new(ab.outputs[0], gt.inputs[0])
        return gt
    def maxn(x, y):
        mx = N.new('ShaderNodeMath'); mx.operation = 'MAXIMUM'; L.new(x.outputs[0], mx.inputs[0]); L.new(y.outputs[0], mx.inputs[1]); return mx
    minor = maxn(lines(a, 10, 0.03), lines(b, 10, 0.03))
    majr = maxn(lines(a, 1, 0.004), lines(b, 1, 0.004))
    c1 = N.new('ShaderNodeMix'); c1.data_type = 'RGBA'
    c1.inputs[6].default_value = (base, base, base, 1); c1.inputs[7].default_value = (line, line, line, 1)
    L.new(minor.outputs[0], c1.inputs[0])
    c2 = N.new('ShaderNodeMix'); c2.data_type = 'RGBA'
    L.new(c1.outputs[2], c2.inputs[6]); c2.inputs[7].default_value = (major, major, major, 1)
    L.new(majr.outputs[0], c2.inputs[0])
    L.new(c2.outputs[2], bsdf.inputs['Base Color'])
    return m

def add_floor(size=8):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, 0))
    f = bpy.context.object; f.name = 'floor'; f.data.materials.append(grid_material('floor_grid'))
    return f

def add_lights(center, span):
    def area(name, loc, energy, size, color=(1, 1, 1)):
        l = bpy.data.lights.new(name, 'AREA'); l.energy = energy; l.size = size; l.color = color
        o = bpy.data.objects.new(name, l); bpy.context.scene.collection.objects.link(o)
        o.location = Vector(center) + Vector(loc) * span
        d = Vector(center) - o.location; o.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        return o
    k = span * span
    area('key', (2.2, -2.0, 2.4), 900 * k, 2.0 * span, (1.0, 0.96, 0.9))
    area('fill', (-2.4, -1.2, 1.2), 300 * k, 3.0 * span, (0.9, 0.95, 1.0))
    area('rim', (0.3, 2.6, 2.2), 700 * k, 1.5 * span)
    area('fill2', (-1.0, 2.0, 1.0), 200 * k, 3.0 * span)

def add_camera(name, loc, target, ortho=None, lens=50):
    c = bpy.data.cameras.new(name)
    if ortho:
        c.type = 'ORTHO'; c.ortho_scale = ortho
    else:
        c.lens = lens
    c.clip_end = 100
    o = bpy.data.objects.new(name, c); bpy.context.scene.collection.objects.link(o)
    o.location = loc
    d = Vector(target) - Vector(loc); o.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    return o

def add_label(cam, text, res_x, res_y, size_frac=0.06):
    """Text pinned to the top-left of an ortho or perspective camera view."""
    cu = bpy.data.curves.new('lbl', 'FONT'); cu.body = text
    o = bpy.data.objects.new('lbl_' + cam.name, cu); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(mat_emit('lbl', (0.95, 0.95, 0.95), 1.0))
    o.parent = cam
    aspect = res_y / res_x
    if cam.data.type == 'ORTHO':
        w = cam.data.ortho_scale; dist = 1.0
    else:
        dist = 1.0; w = 36.0 / cam.data.lens * dist  # sensor width 36
    h = w * aspect
    cu.size = h * size_frac
    o.location = (-w / 2 + w * 0.03, h / 2 - h * 0.03 - cu.size, -dist)
    # dark backing strip so the label reads on light or dark backgrounds
    bpy.ops.mesh.primitive_plane_add(size=1)
    p = bpy.context.object; p.name = 'lbl_bg_' + cam.name; p.parent = cam
    p.scale = (w, cu.size * 1.9, 1)
    p.location = (0, h / 2 - h * 0.03 - cu.size * 0.65, -dist - 0.002)
    p.data.materials.append(mat_emit('lblbg', (0.03, 0.03, 0.03), 1.0))
    return o

def render(cam, out, rx, ry, samples=64):
    sc = bpy.context.scene; sc.camera = cam
    sc.render.resolution_x = rx; sc.render.resolution_y = ry; sc.render.resolution_percentage = 100
    try:
        sc.eevee.taa_render_samples = samples
    except Exception:
        pass
    sc.render.filepath = out; sc.render.image_settings.file_format = 'PNG'
    for o in sc.objects:
        if o.name.startswith('lbl_') or o.name.startswith('lbl_bg_'):
            o.hide_render = (o.parent != cam)
    bpy.ops.render.render(write_still=True)
    return out

def montage(paths, cols, out, pad=6, bg=0.12):
    imgs = []
    for p in paths:
        im = bpy.data.images.load(p); w, h = im.size
        a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
        imgs.append(a); bpy.data.images.remove(im)
    h, w = imgs[0].shape[:2]
    rows = math.ceil(len(imgs) / cols)
    W = cols * w + (cols + 1) * pad; H = rows * h + (rows + 1) * pad
    canvas = np.full((H, W, 4), bg, dtype=np.float32); canvas[..., 3] = 1
    for i, a in enumerate(imgs):
        r, c = divmod(i, cols)
        y0 = H - (r + 1) * (h + pad)  # Blender pixel rows start at bottom
        x0 = pad + c * (w + pad)
        canvas[y0:y0 + h, x0:x0 + w] = a
    img = bpy.data.images.new('montage', W, H, alpha=False)
    img.pixels = canvas.ravel(); img.filepath_raw = out; img.file_format = 'PNG'; img.save()

# ---------------------------------------------------------------- modes
if mode == 'measure':
    path, scale = argv[1], float(argv[2])
    sc = reset(); root, objs = import_glb(path, scale, 'dog')
    P = world_points(objs)
    print('MEASURE' + json.dumps(dict(min=P.min(0).tolist(), max=P.max(0).tolist())))

elif mode == 'turnaround':
    path, wm, target, out, label = argv[1], float(argv[2]), float(argv[3]), argv[4], argv[5]
    s = target / wm
    sc = reset(); root, objs = import_glb(path, s, 'dog')
    P = world_points(objs)
    mn, mx = P.min(0), P.max(0)
    root.location.z -= mn[2]  # feet on the floor
    bpy.context.view_layer.update()
    ctr = Vector(((mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2, (mx[2] - mn[2]) / 2))
    L = max(mx[1] - mn[1], mx[2] - mn[2], mx[0] - mn[0])
    add_floor(); add_lights(ctr, L)
    # vertical 10 cm grid backdrops for the side views
    for nm, x in (('wallR', -1.6 * L), ('wallL', 1.6 * L)):
        bpy.ops.mesh.primitive_plane_add(size=6, location=(x, 0, 3), rotation=(0, math.radians(90), 0))
        wobj = bpy.context.object; wobj.name = nm
        wobj.data.materials.append(grid_material(nm, base=0.16, line=0.11, major=0.05))
    rx, ry = 1000, 750
    o = L * 1.42; d = 6 * L
    views = [
        ('side left', (d, ctr.y, ctr.z), None, o),
        ('front', (ctr.x, -d, ctr.z), None, o),
        ('back', (ctr.x, d, ctr.z), None, o),
        ('side right', (-d, ctr.y, ctr.z), None, o),
        ('three-quarter', (ctr.x + 1.9 * L, ctr.y - 2.1 * L, ctr.z + 1.0 * L), None, None),
        ('top', (ctr.x, ctr.y, 6 * L), None, o),
    ]
    paths = []
    for i, (nm, loc, _, orth) in enumerate(views):
        tgt = (ctr.x, ctr.y, ctr.z * (0.8 if nm == 'three-quarter' else 1))
        if nm == 'top':
            cam = add_camera('cam_top', loc, (ctr.x, ctr.y, 0), ortho=orth)
            cam.rotation_euler = (0, 0, math.radians(90))
        else:
            cam = add_camera('cam_%d' % i, loc, tgt, ortho=orth, lens=55)
        # hide the wall that would block the camera
        for wn in ('wallR', 'wallL'):
            wo = bpy.data.objects[wn]
            wo.hide_render = not ((nm == 'side left' and wn == 'wallR') or (nm == 'side right' and wn == 'wallL'))
        add_label(cam, f'{label}  |  {nm}', rx, ry, 0.045)
        paths.append(render(cam, os.path.join(TMP, f'v{i}.png'), rx, ry))
    montage(paths, 3, out)

elif mode == 'walk':
    path, s, out, label = argv[1], float(argv[2]), argv[3], argv[4]
    sc = reset(); root, objs = import_glb(path, s, 'dog')
    acts = list(bpy.data.actions)
    fr = acts[0].frame_range if acts else (1, 1)
    sc.frame_set(int(fr[0]))
    P = world_points(objs); mn, mx = P.min(0), P.max(0)
    root.location.z -= mn[2]; bpy.context.view_layer.update()
    ctr = Vector(((mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2, (mx[2] - mn[2]) / 2))
    L = max(mx[1] - mn[1], mx[2] - mn[2])
    add_floor(); add_lights(ctr, L)
    bpy.ops.mesh.primitive_plane_add(size=6, location=(-1.6 * L, 0, 3), rotation=(0, math.radians(90), 0))
    bpy.context.object.data.materials.append(grid_material('wall', base=0.16, line=0.11, major=0.05))
    cam = add_camera('cam', (6 * L, ctr.y, ctr.z + 0.05 * L), (ctr.x, ctr.y, ctr.z + 0.05 * L), ortho=L * 1.35)
    rx, ry = 700, 560
    frames = [fr[0] + (fr[1] - fr[0]) * i / 6 for i in range(6)]
    paths = []; info = []
    lbl = add_label(cam, '', rx, ry, 0.07)
    for i, f in enumerate(frames):
        sc.frame_set(int(round(f)))
        lbl.data.body = f'{label}  frame {int(round(f))}'
        Pf = world_points(objs)
        info.append(dict(frame=int(round(f)), minz=float(Pf[:, 2].min()), y=[float(Pf[:, 1].min()), float(Pf[:, 1].max())]))
        paths.append(render(cam, os.path.join(TMP, f'w{i}.png'), rx, ry, samples=32))
    montage(paths, 6, out)
    print('WALK' + json.dumps(dict(actions=[(a.name, tuple(a.frame_range)) for a in acts], fps=sc.render.fps, frames=info)))

elif mode == 'compare':
    a, sa, la, b, sb, lb, out = argv[1], float(argv[2]), argv[3], argv[4], float(argv[5]), argv[6], argv[7]
    sc = reset()
    ra, oa = import_glb(a, sa, 'A'); rb, ob = import_glb(b, sb, 'B')
    Pa = world_points(oa); Pb = world_points(ob)
    # place along Y: human at front (-Y), then dog A, then dog B; all facing -Y, side view from +X
    ra.location = (0, -Pa[:, 1].min(), -Pa[:, 2].min())
    rb.location = (0, -Pb[:, 1].min() + (Pa[:, 1].max() - Pa[:, 1].min()) + 0.35, -Pb[:, 2].min())
    bpy.context.view_layer.update()
    # simple 1.70 m human silhouette (flat dark), facing camera side-on
    hm = mat_emit('human', (0.0, 0.0, 0.0), 0.0)
    hy = -0.55
    def prim(kind, loc, scl):
        if kind == 'cyl':
            bpy.ops.mesh.primitive_cylinder_add(vertices=32, location=loc)
        else:
            bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=loc)
        o = bpy.context.object; o.scale = scl; o.data.materials.append(hm); return o
    prim('cyl', (0, hy - 0.06, 0.42), (0.065, 0.075, 0.42))   # legs (two)
    prim('cyl', (0, hy + 0.06, 0.42), (0.065, 0.075, 0.42))
    prim('cyl', (0, hy, 1.13), (0.11, 0.19, 0.30))           # torso
    prim('cyl', (0, hy - 0.24, 1.10), (0.045, 0.045, 0.30))   # arms
    prim('cyl', (0, hy + 0.24, 1.10), (0.045, 0.045, 0.30))
    prim('cyl', (0, hy, 1.46), (0.05, 0.05, 0.05))            # neck
    prim('sph', (0, hy, 1.585), (0.095, 0.085, 0.115))        # head, top at 1.70
    # 1 m scale bar with 10 cm ticks, behind everything
    bm = mat_emit('bar', (0.0, 0.0, 0.0), 0.0)
    ybar = -0.95
    bpy.ops.mesh.primitive_cube_add(location=(0.4, ybar, 0.5)); bar = bpy.context.object; bar.scale = (0.01, 0.012, 0.5); bar.data.materials.append(bm)
    for i in range(11):
        bpy.ops.mesh.primitive_cube_add(location=(0.4, ybar + 0.03, i * 0.1)); t = bpy.context.object
        t.scale = (0.01, 0.03 if i % 5 else 0.06, 0.003); t.data.materials.append(bm)
    def text(body, loc, size):
        cu = bpy.data.curves.new('t', 'FONT'); cu.body = body; cu.size = size; cu.align_x = 'CENTER'
        o = bpy.data.objects.new('t', cu); sc.collection.objects.link(o); o.location = loc
        o.rotation_euler = (math.radians(90), 0, math.radians(90)); o.data.materials.append(bm); return o
    text('1 m', (0.4, ybar, 1.04), 0.07)
    text('human 1.70 m', (0.3, hy, 1.76), 0.06)
    ya = (ra.location.y + Pa[:, 1].min() + ra.location.y + Pa[:, 1].max()) / 2
    yb = (rb.location.y + Pb[:, 1].min() + rb.location.y + Pb[:, 1].max()) / 2
    text(la, (0.3, ya, Pa[:, 2].max() - Pa[:, 2].min() + 0.08), 0.055)
    text(lb, (0.3, yb, Pb[:, 2].max() - Pb[:, 2].min() + 0.08), 0.055)
    add_floor(12)
    bpy.ops.mesh.primitive_plane_add(size=12, location=(-1.2, 0, 3), rotation=(0, math.radians(90), 0))
    bpy.context.object.data.materials.append(grid_material('wall', base=0.16, line=0.11, major=0.05))
    ymax = rb.location.y + Pb[:, 1].max()
    ctr = Vector((0, (ybar - 0.1 + ymax) / 2, 0.92))
    span = ymax - ybar + 0.4
    add_lights(ctr, 1.6)
    cam = add_camera('cam', (10, ctr.y, ctr.z), (0, ctr.y, ctr.z), ortho=span * 1.02)
    render(cam, out, 1800, int(1800 * 2.0 / (span * 1.02)) if span < 4 else 900)
