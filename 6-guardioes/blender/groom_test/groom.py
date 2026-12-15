# Guardiões fur + lighting proof (Transmontano).
# Blender 5.x, background mode:
#   Blender -b -P groom.py -- <dog.glb> <out_prefix> <quality: test|final> [shots: head,side,hero]
# The dog GLB must be in metres, Y-up glTF, feet on the ground, facing +X (see blender/make_web_glb.mjs).
# After import: X forward (nose at +X), Z up, Y lateral.
import bpy, sys, math, time, os
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1:]
GLB, OUT, QUALITY = argv[0], argv[1], argv[2]
SHOTS = argv[3].split(',') if len(argv) > 3 else ['head', 'side', 'hero']
FINAL = QUALITY == 'final'
rng = np.random.default_rng(7)
T0 = time.time()
def log(*a):
    print('GROOM %6.1fs' % (time.time() - T0), *a, flush=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=GLB)
dog = [o for o in sc.objects if o.type == 'MESH'][0]
dog.name = 'dog_skin'
bpy.context.view_layer.update()
me = dog.data
M = np.array(dog.matrix_world)

# ------------------------------------------------------------------ mesh arrays
me.calc_loop_triangles()
nv = len(me.vertices); nt = len(me.loop_triangles)
co = np.empty(nv * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
co = co @ M[:3, :3].T + M[:3, 3]
tv = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get('vertices', tv); tv = tv.reshape(-1, 3)
tl = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get('loops', tl); tl = tl.reshape(-1, 3)
tp = np.empty(nt, np.int32); me.loop_triangles.foreach_get('polygon_index', tp)
nl = len(me.loops)
uv = np.empty(nl * 2, np.float32); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
cn = np.empty(nl * 3, np.float32); me.corner_normals.foreach_get('vector', cn); cn = cn.reshape(-1, 3)
cn = cn @ M[:3, :3].T; cn /= np.linalg.norm(cn, axis=1, keepdims=True) + 1e-9

# base colour image
mat0 = dog.material_slots[0].material
img = None
for nd in mat0.node_tree.nodes:
    if nd.type == 'TEX_IMAGE' and nd.outputs['Color'].is_linked:
        for l in nd.outputs['Color'].links:
            if l.to_socket.name == 'Base Color':
                img = nd.image
assert img is not None, 'no base colour image'
W, H = img.size
pix = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(pix); pix = pix.reshape(H, W, 4)
log('mesh', nv, 'verts', nt, 'tris; texture', W, H)

def sample_tex(uvs):
    x = np.clip((uvs[:, 0] % 1.0) * (W - 1), 0, W - 1).astype(np.int32)
    y = np.clip((uvs[:, 1] % 1.0) * (H - 1), 0, H - 1).astype(np.int32)
    return pix[y, x, :3]  # sRGB-encoded values for JPEG textures

def to_lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).astype(np.float32)

def ss(a, b, t):
    t = np.clip((t - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ------------------------------------------------------------------ face classes (by texture colour + region)
tri_c = co[tv].mean(1)
tri_uv = uv[tl].mean(1)
tc = sample_tex(tri_uv)
lum = tc @ np.array([0.2126, 0.7152, 0.0722], np.float32)
X, Y, Z = tri_c[:, 0], tri_c[:, 1], tri_c[:, 2]
head = (X > 0.38) & (Z > 0.48)
xmax = float(co[:, 0].max())
nose = head & (((X > xmax - 0.019) & (Z > 0.645)) | ((X > 0.58) & (lum < 0.16)))
pink = (tc[:, 0] > 0.18) & (tc[:, 0] > tc[:, 1] * 1.6) & (tc[:, 0] > tc[:, 2] * 1.5)
tongue = head & pink & (Z < 0.66) & (X > 0.50)
lips = head & (X > 0.52) & (Z < 0.66) & (lum < 0.10) & ~nose
eyes = head & (X > 0.44) & (X < 0.62) & (Z > 0.62) & (Z < 0.76) & (np.abs(Y) > 0.035) & (pink | (lum < 0.08))
log('faces nose', int(nose.sum()), 'tongue', int(tongue.sum()), 'lips', int(lips.sum()), 'eye-ish', int(eyes.sum()))
# eye centres (for the glossy eye spheres and the camera focus)
eye_centres = []
for s in (1, -1):
    m = eyes & (np.sign(Y) == s)
    if m.sum() > 10:
        eye_centres.append(tri_c[m].mean(0))
log('eye centres', [tuple(np.round(e, 3)) for e in eye_centres])
# per-polygon material index: 0 skin, 1 nose/lips, 2 tongue/mouth, 3 eye rim
mi = np.zeros(len(me.polygons), np.int32)
mi[tp[nose | lips]] = 1; mi[tp[tongue]] = 2; mi[tp[eyes]] = 3
me.polygons.foreach_set('material_index', mi)
nohair = nose | lips | tongue | eyes

# ------------------------------------------------------------------ materials
def principled(name, base=None, rough=0.5, coat=0.0, spec=0.5):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    if base is not None: b.inputs['Base Color'].default_value = (*base, 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Coat Weight'].default_value = coat; b.inputs['Coat Roughness'].default_value = 0.05
    return m, b
# skin: the original texture, darkened and matte, so it reads as skin and shadow under the coat
nt0 = mat0.node_tree; b0 = nt0.nodes['Principled BSDF']
src = b0.inputs['Base Color'].links[0].from_socket
mul = nt0.nodes.new('ShaderNodeMix'); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'
mul.inputs[0].default_value = 1.0; mul.inputs[7].default_value = (0.70, 0.66, 0.62, 1)
nt0.links.new(src, mul.inputs[6]); nt0.links.new(mul.outputs[2], b0.inputs['Base Color'])
b0.inputs['Roughness'].default_value = 0.92
if b0.inputs['Roughness'].is_linked:
    nt0.links.remove(b0.inputs['Roughness'].links[0])
if b0.inputs['Metallic'].is_linked:
    nt0.links.remove(b0.inputs['Metallic'].links[0])
b0.inputs['Metallic'].default_value = 0
m_nose, bn = principled("nose_wet", (0.018, 0.016, 0.016), 0.38, coat=0.35)
_nt = m_nose.node_tree; _vn = _nt.nodes.new("ShaderNodeTexVoronoi"); _vn.inputs["Scale"].default_value = 900
_bp = _nt.nodes.new("ShaderNodeBump"); _bp.inputs["Strength"].default_value = 0.5; _bp.inputs["Distance"].default_value = 0.0006
_nt.links.new(_vn.outputs["Distance"], _bp.inputs["Height"]); _nt.links.new(_bp.outputs["Normal"], bn.inputs["Normal"])
m_mouth, _ = principled('tongue_wet', (0.55, 0.16, 0.18), 0.22, coat=0.4)
m_eyerim, _ = principled('eye_rim', (0.06, 0.035, 0.03), 0.2, coat=0.8)
for m in (m_nose, m_mouth, m_eyerim):
    me.materials.append(m)
# glossy eyeballs placed at the eye centres, slightly inset
m_eye, beye = principled('eyeball', (0.10, 0.045, 0.015), 0.05, coat=1.0)
for i, e in enumerate(eye_centres):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.0105, location=(e[0] + 0.002, e[1] * 0.96, e[2] + 0.002), segments=32, ring_count=16)
    o = bpy.context.object; o.name = 'eye_%d' % i; o.data.materials.append(m_eye); bpy.ops.object.shade_smooth()

# ------------------------------------------------------------------ fur
area = 0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)
area[nohair] = 0
total_area = float(area.sum())
log('emitting area m2', round(total_area, 3))

def noise3(p, f, seed):
    # cheap smooth vector noise from sums of sines
    r = np.random.default_rng(seed)
    out = np.zeros_like(p)
    for k in range(3):
        for _ in range(3):
            d = r.normal(size=3); d /= np.linalg.norm(d)
            ph = r.uniform(0, 6.283)
            out[:, k] += np.sin((p @ d) * f * r.uniform(0.7, 1.4) + ph)
    return out / 3.0

def roots(n):
    t = rng.choice(nt, size=n, p=area / area.sum())
    r1 = np.sqrt(rng.random(n)); r2 = rng.random(n)
    w = np.stack([1 - r1, r1 * (1 - r2), r1 * r2], 1).astype(np.float32)
    p = (co[tv[t]] * w[:, :, None]).sum(1)
    nrm = (cn[tl[t]] * w[:, :, None]).sum(1); nrm /= np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-9
    u = (uv[tl[t]] * w[:, :, None]).sum(1)
    return p, nrm, u

def lengths_and_comb(p, nrm):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    headf = ss(0.34, 0.42, x) * ss(0.45, 0.55, z)
    muzz = ss(0.53, 0.60, x) * headf
    ear = headf * ss(0.07, 0.10, np.abs(y)) * (1 - ss(0.70, 0.76, z)) * (1 - ss(0.50, 0.56, x))
    leg = 1 - ss(0.20, 0.34, z)
    tail = 1 - ss(-0.53, -0.47, x)
    breech = (1 - ss(-0.38, -0.28, x)) * ss(0.28, 0.36, z) * (1 - ss(0.58, 0.66, z)) * ss(0.2, 0.6, -nrm[:, 0]) * (1 - tail)
    ruff = ss(0.18, 0.26, x) * (1 - ss(0.36, 0.42, x)) * ss(0.40, 0.48, z)
    L = np.full(len(p), 0.050)
    L = L * (1 - ruff) + 0.062 * ruff
    L = L * (1 - breech) + 0.075 * breech
    L = L * (1 - leg) + 0.014 * leg
    L = L * (1 - headf) + 0.016 * headf
    L = L * (1 - ear) + 0.011 * ear
    L = L * (1 - muzz) + 0.007 * muzz
    L = L * (1 - tail) + 0.085 * tail
    # comb directions
    body = np.array([-1.0, 0.0, -0.45])
    c = np.tile(body, (len(p), 1))
    down = np.array([0.0, 0.0, -1.0])
    c = c * (1 - leg)[:, None] + down * leg[:, None] * 1.0
    c = c * (1 - headf)[:, None] + np.array([-1.0, 0.0, -0.15]) * headf[:, None]
    c = c * (1 - ear)[:, None] + down * ear[:, None]
    c = c * (1 - tail)[:, None] + np.array([-0.35, 0.0, -1.0]) * tail[:, None]
    c += 0.35 * noise3(p, 9.0, 3)  # slow swirls in the coat
    c -= nrm * (c * nrm).sum(1, keepdims=True)
    c /= np.linalg.norm(c, axis=1, keepdims=True) + 1e-9
    return L, c, headf

def grow(n, K, lift, Lscale, droop, frizz, seed, clump=0.0, nclump=0):
    p, nrm, u = roots(n)
    L, c, headf = lengths_and_comb(p, nrm)
    L = L * Lscale * rng.uniform(0.75, 1.2, n)
    d0 = nrm * lift + c * (1 - lift); d0 /= np.linalg.norm(d0, axis=1, keepdims=True)
    pts = np.zeros((n, K, 3), np.float32); pts[:, 0] = p
    d = d0.copy(); seg = (L / (K - 1))[:, None]
    g = np.array([0, 0, -1.0])
    for k in range(1, K):
        t = k / (K - 1)
        d = d + g * droop * t + c * 0.25 * t
        d += rng.normal(scale=frizz * t, size=d.shape)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        pts[:, k] = pts[:, k - 1] + d * seg
    if clump > 0 and nclump > 0:
        idx = rng.choice(n, nclump, replace=False)
        kd = KDTree(nclump)
        for j, i in enumerate(idx): kd.insert(p[i], j)
        kd.balance()
        near = np.array([kd.find(q)[1] for q in p])
        seedpts = pts[idx[near]]
        tt = (np.arange(K) / (K - 1)) ** 1.4
        pts = pts + (seedpts - pts) * (clump * tt)[None, :, None] * (1 - 0.6 * headf)[:, None, None]
        pts[:, 0] = p
    col = to_lin(sample_tex(u))
    return pts, col, L

def make_curves(name, pts, col, r_root, r_tip, mat):
    n, K, _ = pts.shape
    cv = bpy.data.hair_curves.new(name)
    cv.add_curves([K] * n)
    cv.attributes['position'].data.foreach_set('vector', pts.reshape(-1))
    rad = np.linspace(r_root, r_tip, K, dtype=np.float32)[None, :].repeat(n, 0).reshape(-1)
    ra = cv.attributes.get('radius') or cv.attributes.new('radius', 'FLOAT', 'POINT')
    ra.data.foreach_set('value', rad)
    ca = cv.attributes.new('rootcol', 'FLOAT_COLOR', 'CURVE')
    ca.data.foreach_set('color', np.concatenate([col, np.ones((n, 1), np.float32)], 1).reshape(-1))
    ob = bpy.data.objects.new(name, cv); sc.collection.objects.link(ob)
    cv.materials.append(mat)
    return ob

def hair_material(name, tip_light, rough, darken=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N = nt.nodes; Lk = nt.links; N.clear()
    out = N.new('ShaderNodeOutputMaterial')
    hb = N.new('ShaderNodeBsdfHairPrincipled'); hb.parametrization = 'COLOR'
    hb.inputs['Roughness'].default_value = rough; hb.inputs['Radial Roughness'].default_value = 0.6
    hb.inputs['Coat'].default_value = 0.15; hb.inputs['IOR'].default_value = 1.55
    try: hb.inputs['Random Roughness'].default_value = 0.3
    except KeyError: pass
    at = N.new('ShaderNodeAttribute'); at.attribute_type = 'GEOMETRY'; at.attribute_name = 'rootcol'
    hi = N.new('ShaderNodeHairInfo')
    # tip lighter, small random value variation per strand
    tip = N.new('ShaderNodeMix'); tip.data_type = 'RGBA'; tip.blend_type = 'MIX'
    Lk.new(at.outputs['Color'], tip.inputs[6])
    lt = N.new('ShaderNodeMix'); lt.data_type = 'RGBA'; lt.blend_type = 'MULTIPLY'; lt.inputs[0].default_value = 1
    Lk.new(at.outputs['Color'], lt.inputs[6]); lt.inputs[7].default_value = (tip_light, tip_light, tip_light * 0.97, 1)
    Lk.new(lt.outputs[2], tip.inputs[7])
    pw = N.new('ShaderNodeMath'); pw.operation = 'POWER'; pw.inputs[1].default_value = 2.0
    Lk.new(hi.outputs['Intercept'], pw.inputs[0]); Lk.new(pw.outputs[0], tip.inputs[0])
    rv = N.new('ShaderNodeMapRange'); rv.inputs['To Min'].default_value = 0.85 * darken; rv.inputs['To Max'].default_value = 1.1 * darken
    Lk.new(hi.outputs['Random'], rv.inputs['Value'])
    var = N.new('ShaderNodeMix'); var.data_type = 'RGBA'; var.blend_type = 'MULTIPLY'; var.inputs[0].default_value = 1
    Lk.new(tip.outputs[2], var.inputs[6])
    cmb = N.new('ShaderNodeCombineColor'); Lk.new(rv.outputs[0], cmb.inputs[0]); Lk.new(rv.outputs[0], cmb.inputs[1]); Lk.new(rv.outputs[0], cmb.inputs[2])
    Lk.new(cmb.outputs[0], var.inputs[7])
    Lk.new(var.outputs[2], hb.inputs['Color'])
    Lk.new(hb.outputs[0], out.inputs[0])
    return m

dens = 1.6 if FINAL else 0.25
n_guard = int(total_area * 160000 * dens)   # strands per m2
n_under = int(total_area * 220000 * dens)
log('strands guard', n_guard, 'under', n_under)
gp, gc, gl = grow(n_guard, 7, lift=0.22, Lscale=1.0, droop=0.35, frizz=0.10, seed=1, clump=0.45, nclump=max(1000, n_guard // 40))
make_curves('fur_guard', gp, gc, 0.00011, 0.00002, hair_material('hair_guard', 1.18, 0.30))
log('guard hair done')
up, uc, ul = grow(n_under, 5, lift=0.55, Lscale=0.45, droop=0.15, frizz=0.25, seed=2)
make_curves('fur_under', up, uc, 0.00007, 0.00002, hair_material('hair_under', 1.08, 0.45, darken=0.9))
log('undercoat done')

# ------------------------------------------------------------------ ground: dry earth / granite grit
bpy.ops.mesh.primitive_plane_add(size=300, location=(0, 0, 0))
gr = bpy.context.object; gr.name = 'ground'
mg = bpy.data.materials.new('ground'); mg.use_nodes = True
nt = mg.node_tree; N = nt.nodes; Lk = nt.links; b = N['Principled BSDF']
tcn = N.new('ShaderNodeTexCoord')
n1 = N.new('ShaderNodeTexNoise'); n1.inputs["Scale"].default_value = 0.8; n1.inputs['Detail'].default_value = 8
vo = N.new('ShaderNodeTexVoronoi'); vo.inputs['Scale'].default_value = 140
Lk.new(tcn.outputs['Object'], n1.inputs['Vector']); Lk.new(tcn.outputs['Object'], vo.inputs['Vector'])
ramp = N.new('ShaderNodeValToRGB'); Lk.new(n1.outputs['Fac'], ramp.inputs[0])
ramp.color_ramp.elements[0].color = (0.03, 0.03, 0.012, 1); ramp.color_ramp.elements[1].color = (0.075, 0.07, 0.03, 1)
grit = N.new('ShaderNodeMix'); grit.data_type = 'RGBA'; grit.blend_type = 'MULTIPLY'
Lk.new(vo.outputs['Distance'], grit.inputs[0]); Lk.new(ramp.outputs['Color'], grit.inputs[6]); grit.inputs[7].default_value = (0.6, 0.58, 0.55, 1)
Lk.new(grit.outputs[2], b.inputs['Base Color'])
b.inputs['Roughness'].default_value = 0.95
bump = N.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.6; bump.inputs['Distance'].default_value = 0.004
Lk.new(vo.outputs['Distance'], bump.inputs['Height']); Lk.new(bump.outputs['Normal'], b.inputs['Normal'])
gr.data.materials.append(mg)
# a few sparse grass tufts (hair curves) so the ground is not a flat studio floor
ng = 900000 if FINAL else 150000
gp_ = np.stack([rng.uniform(-6, 6, ng), rng.uniform(-4, 9, ng), np.zeros(ng)], 1).astype(np.float32)
# far field: sparser, taller tufts so the meadow reaches the horizon instead of ending in a bare band
nf = ng // 2
far = np.stack([rng.uniform(-30, 30, nf), rng.uniform(9, 45, nf), np.zeros(nf)], 1).astype(np.float32)
gp_ = np.concatenate([gp_, far]); ng = len(gp_)
farw = (gp_[:, 1] > 9).astype(np.float32)
cl = np.abs(noise3(gp_, 1.3, 9)[:, 0])
gl_ = (0.01 + 0.06 * cl * rng.random(ng) ** 1.5) * (1 + 1.5 * farw).astype(np.float32)
gpts = np.zeros((ng, 4, 3), np.float32); gpts[:, 0] = gp_
dirs = np.stack([rng.normal(0, 0.35, ng), rng.normal(0, 0.35, ng), np.ones(ng)], 1); dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
for k in range(1, 4):
    gpts[:, k] = gpts[:, k - 1] + dirs * (gl_ / 3)[:, None]; dirs[:, 2] -= 0.15
gcol = np.stack([0.05 + 0.06 * cl, 0.06 + 0.05 * cl, 0.018 + 0.01 * cl], 1).astype(np.float32) * rng.uniform(0.6, 1.1, (ng, 1)).astype(np.float32)
make_curves("grass", gpts, gcol, 0.0007, 0.00008, hair_material('grass', 1.25, 0.55))
log('ground done')

# ------------------------------------------------------------------ world, sun
wd = bpy.data.worlds.new('outdoor'); wd.use_nodes = True; sc.world = wd
nt = wd.node_tree; N = nt.nodes; Lk = nt.links
env = N.new('ShaderNodeTexEnvironment')
hdri = os.path.join(os.path.dirname(bpy.app.binary_path), '..', 'Resources', '%d.%d' % bpy.app.version[:2], 'datafiles', 'studiolights', 'world', 'forest.exr')
env.image = bpy.data.images.load(os.path.abspath(hdri))
mp = N.new('ShaderNodeMapping'); tco = N.new('ShaderNodeTexCoord'); Lk.new(tco.outputs['Generated'], mp.inputs['Vector'])
mp.inputs['Rotation'].default_value[2] = math.radians(110)
Lk.new(mp.outputs['Vector'], env.inputs['Vector'])
Lk.new(env.outputs['Color'], N['Background'].inputs['Color']); N['Background'].inputs['Strength'].default_value = 0.9
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sc.collection.objects.link(sun)
sun.data.energy = 3.2; sun.data.angle = math.radians(1.5); sun.data.color = (1.0, 0.88, 0.74)
sun.rotation_euler = (math.radians(64), 0, math.radians(38))  # low sun from in front of and to the right of the dog, so the camera side is lit

# ------------------------------------------------------------------ render settings
sc.render.engine = 'CYCLES'
prefs = bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type = 'METAL'; prefs.get_devices()
for d in prefs.devices: d.use = (d.type == 'METAL')
sc.cycles.device = 'GPU'
sc.cycles.samples = 192 if FINAL else 48
sc.cycles.use_adaptive_sampling = True; sc.cycles.adaptive_threshold = 0.02
sc.cycles.use_denoising = True
try: sc.cycles.denoiser = 'OPENIMAGEDENOISE'
except TypeError: pass
sc.cycles.max_bounces = 8; sc.cycles.transparent_max_bounces = 8
try:
    sc.cycles_curves.shape = 'THICK'; sc.cycles_curves.subdivisions = 2
except Exception: pass
sc.view_settings.view_transform = 'AgX'
try: sc.view_settings.look = 'AgX - Medium High Contrast'
except TypeError: pass
sc.render.resolution_x = 1600 if FINAL else 800
sc.render.resolution_y = 1067 if FINAL else 533
sc.render.image_settings.file_format = 'PNG'

def cam(name, loc, target, lens, fstop, focus):
    c = bpy.data.cameras.new(name); c.lens = lens; c.clip_start = 0.02
    c.dof.use_dof = True; c.dof.aperture_fstop = fstop; c.dof.focus_distance = (Vector(loc) - Vector(focus)).length
    o = bpy.data.objects.new(name, c); sc.collection.objects.link(o); o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    return o

eye = Vector(eye_centres[0]) if eye_centres else Vector((0.55, -0.06, 0.68))
near_eye = min((Vector(e) for e in eye_centres), key=lambda e: e.y) if eye_centres else eye
shots = {
    'head': cam('cam_head', (1.25, -0.62, 0.74), (0.50, -0.01, 0.65), 85, 2.8, near_eye),
    'side': cam('cam_side', (0.0, -3.3, 0.50), (0.0, 0.0, 0.44), 50, 5.6, (0, -0.15, 0.45)),
    'hero': cam('cam_hero', (1.55, -1.35, 0.26), (0.10, 0.0, 0.50), 40, 2.8, near_eye),
}
log('scene ready')
for s in SHOTS:
    sc.camera = shots[s]
    sc.render.filepath = f'{OUT}_{s}.png'
    t = time.time(); bpy.ops.render.render(write_still=True)
    log('RENDER', s, 'seconds', round(time.time() - t, 1))
