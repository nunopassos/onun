# Guardiões fur + lighting proof v3 (Transmontano on the scripted, rigged basedog body; see blender/basedog/).
# Same groom as v2; takes the object named 'dog' (nails stay as their own mesh) and skips the v4-only mesh repairs.
# v2 over v1: painted coat map (white + brindle saddle, head mask) instead of the pale AI texture,
# real eyes (iris, pupil, refracting cornea), smooth nose leather, no fur in the mouth,
# messier fur (partings, wind, two-level clumps, strays, dirt), smoothed hip/neck lumps,
# fixed horizon band, and a late warm-light shot.
# Blender 5.x, background mode:
#   Blender -b -P groom_v2.py -- <dog.glb> <out_prefix> <quality: test|final> [shots: head,side,hero,warm] [nosmooth]
# The dog GLB must be in metres, Y-up glTF, feet on the ground, facing +X (see blender/make_web_glb.mjs).
# After import: X forward (nose at +X), Z up, Y lateral.
import bpy, sys, math, time, os
import numpy as np
from mathutils import Vector, Matrix
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1:]
GLB, OUT, QUALITY = argv[0], argv[1], argv[2]
SHOTS = argv[3].split(',') if len(argv) > 3 else ['head', 'side', 'hero', 'warm']
FINAL = QUALITY == 'final'
rng = np.random.default_rng(7)
T0 = time.time()
def log(*a):
    print('GROOM %6.1fs' % (time.time() - T0), *a, flush=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=GLB)
dog = sc.objects['dog'] if 'dog' in sc.objects else [o for o in sc.objects if o.type == 'MESH'][0]
dog.name = 'dog_skin'
bpy.context.view_layer.update()
me = dog.data
M = np.array(dog.matrix_world)

def ss(a, b, t):
    t = np.clip((t - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ------------------------------------------------------------------ soften the AI lumps (hips, head-neck join)
import bmesh
bm = bmesh.new(); bm.from_mesh(me)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)   # weld glTF seam splits so smoothing cannot open cracks
_Mw = dog.matrix_world
_sv = [] if 'noseam' in argv else [v for v in bm.verts if abs((_Mw @ v.co).y) < 3e-4]  # close the slit along the mirror plane (a dark line over head and chest in v1)
bmesh.ops.remove_doubles(bm, verts=_sv, dist=0.002)
bm.to_mesh(me); bm.free()
if 'nosmooth' not in argv:
    nv0 = len(me.vertices)
    c0 = np.empty(nv0 * 3, np.float32); me.vertices.foreach_get('co', c0); c0 = c0.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    x0, z0 = c0[:, 0], c0[:, 2]
    hip = (1 - ss(-0.20, -0.10, x0)) * ss(0.40, 0.50, z0) * ss(-0.58, -0.50, x0)
    neck = ss(0.20, 0.28, x0) * (1 - ss(0.44, 0.49, x0)) * ss(0.45, 0.55, z0)
    wgt = np.clip(hip + neck, 0, 1)
    vg = dog.vertex_groups.new(name='smooth')
    for w in (0.25, 0.5, 0.75, 1.0):
        idx = np.nonzero((wgt > w - 0.25 + 1e-4) & (wgt <= w + 1e-4))[0].tolist()
        if idx: vg.add(idx, w, 'REPLACE')
    md = dog.modifiers.new('smooth', 'SMOOTH'); md.factor = 0.6; md.iterations = 14; md.vertex_group = 'smooth'
    bpy.context.view_layer.objects.active = dog; dog.select_set(True)
    bpy.ops.object.modifier_apply(modifier='smooth')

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
for _o in sc.objects:
    if _o.type == 'MESH' and _o != dog: _o.hide_render = False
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


# ------------------------------------------------------------------ face classes (by texture colour + region)
tri_c = co[tv].mean(1)
tri_uv = uv[tl].mean(1)
tc = sample_tex(tri_uv)
lum = tc @ np.array([0.2126, 0.7152, 0.0722], np.float32)
# the body builder may have moved, scaled or (in a pose) turned the kept head. The head regions below are written
# for the head as it sat in the source model, so positions are read back in those "source head" coordinates:
# fully on the head, fading out down the neck. headxf=<json> gives the 4x4 source->world matrix; hs=dx,dz is a plain shift.
import json as _json
T_HEAD = np.eye(4)
for _a in argv:
    if _a.startswith('hs='): _dx, _dz = (float(v) for v in _a[3:].split(',')); T_HEAD[0, 3], T_HEAD[2, 3] = _dx, _dz
    if _a.startswith('headxf='): T_HEAD = np.array(_json.load(open(_a[7:]))['T'], np.float64)
T_INV = np.linalg.inv(T_HEAD)
HS = T_HEAD[:3, 3].astype(np.float32)
def to_src(p):
    return (p @ T_INV[:3, :3].T + T_INV[:3, 3]).astype(np.float32)
def to_world(q):
    return (np.asarray(q, np.float64) @ T_HEAD[:3, :3].T + T_HEAD[:3, 3]).astype(np.float32)
def unshift(p):
    q = to_src(p)
    w = ss(0.25, 0.41, q[:, 0]) * ss(0.45, 0.57, q[:, 2])
    return p + (q - p) * w[:, None]
log('head transform', np.round(T_HEAD, 3).tolist())
X, Y, Z = unshift(tri_c).T
head = (X > 0.38) & (Z > 0.48)
xmax = float(unshift(co)[:, 0].max())   # nose tip, in source-head coordinates
# nose leather: a smooth ellipsoid cap fitted to the dark tip (v1 used raw faces and got a jagged edge)
core = head & (X > xmax - 0.019) & (Z > 0.645)
_tu = np.stack([X, Y, Z], 1); lo, hi = _tu[core].min(0), _tu[core].max(0)
NOSE_C = np.array([xmax + 0.004, 0.0, 0.5 * (lo[2] + hi[2]) - 0.002], np.float32)
NOSE_R = np.array([xmax - lo[0] + 0.012, max(abs(lo[1]), abs(hi[1])) + 0.006, 0.5 * (hi[2] - lo[2]) + 0.006], np.float32)
def nose_d(p):
    return np.linalg.norm((unshift(p) - NOSE_C) / NOSE_R, axis=1)
nose = nose_d(tri_c) < 1.0
log('nose ellipsoid centre', NOSE_C.round(3), 'radii', NOSE_R.round(3))
pink = (tc[:, 0] > 0.15) & (tc[:, 0] > tc[:, 1] * 1.35) & (tc[:, 0] > tc[:, 2] * 1.3)
tongue = head & pink & (Z < 0.67) & (X > 0.53) & (np.abs(Y) < 0.035)
lips = head & (X > 0.50) & (Z < 0.66) & (lum < 0.10) & ~nose
eyes = head & (X > 0.44) & (X < 0.62) & (Z > 0.62) & (Z < 0.76) & (np.abs(Y) > 0.035) & ((tc[:, 0] > 0.18) & (tc[:, 0] > tc[:, 1] * 1.6) & (tc[:, 0] > tc[:, 2] * 1.5) | (lum < 0.08))
log('faces nose', int(nose.sum()), 'tongue', int(tongue.sum()), 'lips', int(lips.sum()), 'eye-ish', int(eyes.sum()))
eye_centres = []
for s in (1, -1):
    m = eyes & (np.sign(Y) == s)
    if m.sum() > 10:
        eye_centres.append(tri_c[m].mean(0))
eye_src = [unshift(e[None, :])[0] for e in eye_centres]   # the same, in source-head coordinates
log('eye centres', [tuple(np.round(e, 3)) for e in eye_centres])
# per-polygon material index: 0 skin (+nose leather by mask), 1 lips, 2 tongue/mouth, 3 eyelid rim
mi = np.zeros(len(me.polygons), np.int32)
mi[tp[lips]] = 1; mi[tp[tongue]] = 2; mi[tp[eyes]] = 3
me.polygons.foreach_set('material_index', mi)
nohair = nose | lips | tongue | eyes
# no root may sit within 7 mm of the mouth or eyelids (stops fur creeping onto the tongue)
_bad = np.nonzero(tongue | lips | eyes)[0]
KD_MOUTH = KDTree(len(_bad))
for j, i in enumerate(_bad): KD_MOUTH.insert(tri_c[i], j)
KD_MOUTH.balance()

# ------------------------------------------------------------------ coat colour map (painted by script from the reference photo layout)
# Commons "Transmontanogado-brindle&white" (Canarian, CC BY-SA 4.0), same dog as the v4 model:
# white collar, chest, front legs, belly, lower hind legs and tail; grey-fawn brindle saddle over back, flanks and rump
# running down the back of the thighs; brindle head with a darker mask round the eyes and muzzle; white throat.
WHITE = np.array([0.80, 0.76, 0.66], np.float32)
FAWN = np.array([0.17, 0.135, 0.095], np.float32)     # hair colours are darker than they look: a dense coat
STRIPE = np.array([0.026, 0.021, 0.017], np.float32)  # scatters light many times and lightens them
MASK = np.array([0.018, 0.015, 0.013], np.float32)
DIRT = np.array([0.55, 0.47, 0.37], np.float32)

def coat(p, nrm):
    p = unshift(p)
    q = p + 0.022 * noise3(p, 7.0, 11) + 0.008 * noise3(p, 26.0, 12)
    x, y, z = q[:, 0], q[:, 1], q[:, 2]
    nz = nrm[:, 2]
    out = np.abs(np.sign(y) * nrm[:, 1])
    front = 0.13 - 0.36 * (0.80 - z)                     # back edge of the white collar/shoulder
    zb = 0.56 - 0.12 * ss(-0.12, -0.32, x)                  # lower edge of the saddle, dropping toward the thigh
    saddle = ss(-0.035, 0.035, front - x + 0.02 * noise3(p, 4.0, 51)[:, 0]) * ss(-0.04, 0.04, z - zb + 0.02 * noise3(p, 4.0, 52)[:, 1]) * ss(-0.555, -0.50, x)
    nzz = 0.02 * noise3(p, 4.5, 54)
    r_rib = ss(-0.035, 0.035, (0.17 - 0.10 * (0.76 - z)) - x + nzz[:, 0]) * ss(-0.035, 0.035, x + 0.12 + nzz[:, 1]) * ss(-0.04, 0.04, z - 0.50 + nzz[:, 2])
    r_rump = ss(-0.035, 0.035, -0.19 - x + nzz[:, 1]) * ss(-0.04, 0.04, z - (0.30 + 0.15 * ss(-0.40, -0.25, x)) + nzz[:, 0]) * ss(-0.555, -0.50, x)
    right = np.maximum(r_rib, r_rump)
    lside = ss(-0.03, 0.03, y)
    saddle = saddle * lside + right * (1 - lside)
    thigh = ss(-0.03, 0.03, (-0.22 - 0.20 * (0.52 - z)) - x + 0.015 * noise3(p, 5.0, 53)[:, 2]) * ss(0.16, 0.22, z) * (1 - ss(0.58, 0.64, z)) * ss(-0.35, 0.05, np.sign(y) * nrm[:, 1])
    tailb = (1 - ss(-0.52, -0.47, x)) * ss(0.66, 0.73, z)
    headm = ss(0.39, 0.46, x) * ss(0.58, 0.68, z) * (1 - ss(0.2, 0.7, -nz))
    b = np.clip(np.maximum.reduce([saddle, thigh, tailb, headm]), 0, 1)
    b *= ss(0.12, 0.17, z) * (1 - ss(0.35, 0.65, -nz) * (1 - headm))   # legs and belly stay white
    # brindle: irregular, mostly vertical dark streaks over a grey-fawn ground; finer on the head
    # brindle: thin, broken, wandering dark streaks (not tiger bands)
    per = np.where(headm > 0.5, 0.018, 0.027) * (0.8 + 0.4 * (0.5 + 0.5 * noise3(p, 2.0, 29)[:, 0]))
    ph = (0.62 * x - 0.78 * z) / per + 3.0 * noise3(p, 3.0, 21)[:, 0] + 1.2 * noise3(p, 9.0, 22)[:, 1] + 0.5 * noise3(p, 28.0, 26)[:, 2]
    s = np.sin(2 * np.pi * ph) + 0.35 * noise3(p, 70.0, 23)[:, 2]
    thr = 0.25 + 0.45 * noise3(p, 7.0, 28)[:, 0]            # streak width wanders
    dash = ss(-0.4, 0.4, noise3(p, 13.0, 27)[:, 1])          # streaks break into dashes
    ph2 = (0.45 * x - 0.89 * z) / (per * 0.8) + 2.5 * noise3(p, 5.0, 41)[:, 1] + 0.8 * noise3(p, 17.0, 42)[:, 0]
    s2 = np.sin(2 * np.pi * ph2)
    dash2 = ss(-0.3, 0.5, noise3(p, 21.0, 43)[:, 2])
    dark = np.maximum(ss(thr - 0.25, thr + 0.35, s) * (0.2 + 0.8 * dash), 0.7 * ss(0.4, 0.9, s2) * dash2) * 0.80
    patch = ss(-0.35, 0.35, noise3(p, 3.2, 61)[:, 0] + 0.5 * noise3(p, 8.0, 62)[:, 1])
    dark = np.clip(dark * (0.75 + 0.45 * patch) * 1.15, 0, 1)
    ear = ss(0.40, 0.44, x) * ss(0.065, 0.095, np.abs(y)) * (1 - ss(0.70, 0.77, z)) * (1 - ss(0.50, 0.56, x))
    dark = np.clip(dark + 0.35 * ear, 0, 1)
    fawn = FAWN * (0.85 + 0.3 * (0.5 + 0.5 * noise3(p, 3.0, 24)[:, :1]))
    brin = fawn * (1 - dark[:, None]) + STRIPE * dark[:, None]
    col = WHITE * (1 - b[:, None]) + brin * b[:, None]
    # dark mask: round the eyes and over the muzzle down to the lips
    m = np.zeros(len(p), np.float32)
    for e in eye_src:
        m = np.maximum(m, ss(0.040, 0.022, np.linalg.norm((p - e) * np.array([1.0, 1.3, 1.1]), axis=1)))
    m = np.maximum(m, ss(xmax - 0.085, xmax - 0.05, p[:, 0]) * ss(0.56, 0.62, p[:, 2]) * headm * 0.85)
    col = col * (1 - m[:, None]) + MASK * m[:, None]
    # dust and dirt on lower legs and belly
    dn = 0.5 + 0.5 * noise3(p, 14.0, 25)[:, 0]
    dirt = np.clip((1 - ss(0.04, 0.15, p[:, 2])) * (0.55 + 0.45 * dn) + ss(0.45, 0.8, -nz) * (1 - ss(0.40, 0.52, p[:, 2])) * 0.45 * dn, 0, 0.9)
    col = col * (1 - dirt[:, None]) + col * DIRT * dirt[:, None]
    return col.astype(np.float32), b

# per-vertex coat colour, also used for the skin under the hair
nvn = np.empty(nv * 3, np.float32); me.vertex_normals.foreach_get('vector', nvn); nvn = nvn.reshape(-1, 3) @ M[:3, :3].T
nvn /= np.linalg.norm(nvn, axis=1, keepdims=True) + 1e-9
vcol, _ = coat(co, nvn)
ca_ = me.attributes.new('coat', 'FLOAT_COLOR', 'POINT')
ca_.data.foreach_set('color', np.concatenate([vcol, np.ones((nv, 1), np.float32)], 1).reshape(-1))

# ------------------------------------------------------------------ materials
def principled(name, base=None, rough=0.5, coat=0.0, spec=0.5):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    if base is not None: b.inputs['Base Color'].default_value = (*base, 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Coat Weight'].default_value = coat; b.inputs['Coat Roughness'].default_value = 0.05
    return m, b

# skin: coat colour darkened (reads as skin and shadow under the hair), mixed to wet nose leather inside the ellipsoid
nose_empty = bpy.data.objects.new('nose_mask', None); sc.collection.objects.link(nose_empty)
nose_empty.matrix_world = Matrix([list(r) for r in T_HEAD]) @ Matrix.Translation(Vector(NOSE_C.tolist())) @ Matrix.Diagonal(Vector((*NOSE_R.tolist(), 1.0)))
mat0.node_tree.nodes.clear()
nt0 = mat0.node_tree; N0 = nt0.nodes; L0 = nt0.links
o0 = N0.new('ShaderNodeOutputMaterial')
sk = N0.new('ShaderNodeBsdfPrincipled'); sk.inputs['Roughness'].default_value = 0.9
at0 = N0.new('ShaderNodeAttribute'); at0.attribute_type = 'GEOMETRY'; at0.attribute_name = 'coat'
dk = N0.new('ShaderNodeMix'); dk.data_type = 'RGBA'; dk.blend_type = 'MULTIPLY'; dk.inputs[0].default_value = 1
L0.new(at0.outputs['Color'], dk.inputs[6]); dk.inputs[7].default_value = (0.5, 0.47, 0.45, 1)
L0.new(dk.outputs[2], sk.inputs['Base Color'])
nl_ = N0.new('ShaderNodeBsdfPrincipled')
nl_.inputs['Base Color'].default_value = (0.014, 0.012, 0.012, 1); nl_.inputs['Roughness'].default_value = 0.55
nl_.inputs['Coat Weight'].default_value = 0.18; nl_.inputs['Coat Roughness'].default_value = 0.2
# nose leather: pebbled cobblestone pattern + fine wet noise
vn = N0.new('ShaderNodeTexVoronoi'); vn.feature = 'SMOOTH_F1'; vn.inputs['Scale'].default_value = 420
vn2 = N0.new('ShaderNodeTexNoise'); vn2.inputs['Scale'].default_value = 2500
ad = N0.new('ShaderNodeMath'); ad.operation = 'MULTIPLY_ADD'; ad.inputs[1].default_value = 0.25
L0.new(vn2.outputs['Fac'], ad.inputs[0]); L0.new(vn.outputs['Distance'], ad.inputs[2])
bp = N0.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 1.0; bp.inputs['Distance'].default_value = 0.0012
L0.new(ad.outputs[0], bp.inputs['Height']); L0.new(bp.outputs['Normal'], nl_.inputs['Normal'])
tcn_ = N0.new('ShaderNodeTexCoord'); tcn_.object = nose_empty
vl = N0.new('ShaderNodeVectorMath'); vl.operation = 'LENGTH'; L0.new(tcn_.outputs['Object'], vl.inputs[0])
mr = N0.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value = 0.98; mr.inputs['From Max'].default_value = 0.90
mr.interpolation_type = 'SMOOTHSTEP'; L0.new(vl.outputs['Value'], mr.inputs['Value'])
mx = N0.new('ShaderNodeMixShader'); L0.new(mr.outputs['Result'], mx.inputs[0])
L0.new(sk.outputs[0], mx.inputs[1]); L0.new(nl_.outputs[0], mx.inputs[2]); L0.new(mx.outputs[0], o0.inputs['Surface'])
m_lips, _ = principled('lips', (0.02, 0.017, 0.016), 0.35, coat=0.3)
m_mouth, bm_ = principled('tongue_wet', (0.50, 0.15, 0.16), 0.34, coat=0.15)
bm_.inputs['Subsurface Weight'].default_value = 0.35; bm_.inputs['Subsurface Radius'].default_value = (1.0, 0.3, 0.25)
bm_.inputs['Subsurface Scale'].default_value = 0.004
m_eyerim, _ = principled('eyelid_rim', (0.010, 0.008, 0.008), 0.25, coat=0.9)
for m in (m_lips, m_mouth, m_eyerim):
    me.materials.append(m)

# ------------------------------------------------------------------ eyes: iris (radial fibres, collarette, limbus), pupil, refracting cornea
ER = 0.0105
def iris_material():
    m = bpy.data.materials.new('iris'); m.use_nodes = True
    nt = m.node_tree; N = nt.nodes; Lk = nt.links; b = N['Principled BSDF']
    b.inputs['Roughness'].default_value = 0.45
    tc_ = N.new('ShaderNodeTexCoord'); sep = N.new('ShaderNodeSeparateXYZ'); Lk.new(tc_.outputs['Object'], sep.inputs[0])
    def math(op, a, bb=None, v=None):
        n = N.new('ShaderNodeMath'); n.operation = op
        Lk.new(a, n.inputs[0]) if not isinstance(a, float) else n.inputs[0].__setattr__('default_value', a)
        if bb is not None: Lk.new(bb, n.inputs[1])
        if v is not None: n.inputs[1].default_value = v
        return n.outputs[0]
    r = math('DIVIDE', math('SQRT', math('ADD', math('POWER', sep.outputs['X'], v=2), math('POWER', sep.outputs['Y'], v=2))), v=ER)
    ang = math('ARCTAN2', sep.outputs['Y'], sep.outputs['X'])
    cmb = N.new('ShaderNodeCombineXYZ'); Lk.new(math('MULTIPLY', ang, v=9.0), cmb.inputs['X']); Lk.new(math('MULTIPLY', r, v=1.6), cmb.inputs['Y'])
    fib = N.new('ShaderNodeTexNoise'); fib.inputs['Scale'].default_value = 1.0; fib.inputs['Detail'].default_value = 6
    Lk.new(cmb.outputs[0], fib.inputs['Vector'])
    # iris colour: amber-brown with dark fibres, a lighter collarette round the pupil
    fr = N.new('ShaderNodeValToRGB'); Lk.new(fib.outputs['Fac'], fr.inputs[0])
    fr.color_ramp.elements[0].position = 0.35; fr.color_ramp.elements[0].color = (0.022, 0.009, 0.003, 1)
    fr.color_ramp.elements[1].position = 0.65; fr.color_ramp.elements[1].color = (0.13, 0.055, 0.014, 1)
    rr = N.new('ShaderNodeValToRGB'); Lk.new(r, rr.inputs[0]); cr = rr.color_ramp; cr.interpolation = 'EASE'
    cr.elements[0].position = 0.38; cr.elements[0].color = (0.004, 0.003, 0.003, 1)   # pupil
    cr.elements[1].position = 0.44; cr.elements[1].color = (1.35, 1.2, 1.0, 1)         # collarette (brightens fibres)
    e = cr.elements.new(0.55); e.color = (1.0, 1.0, 1.0, 1)
    e = cr.elements.new(0.78); e.color = (0.75, 0.75, 0.75, 1)
    e = cr.elements.new(0.88); e.color = (0.25, 0.22, 0.20, 1)                         # limbus ring
    e = cr.elements.new(0.97); e.color = (0.10, 0.07, 0.05, 1)                         # dark sclera
    mul = N.new('ShaderNodeMix'); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'; mul.inputs[0].default_value = 1
    Lk.new(fr.outputs['Color'], mul.inputs[6]); Lk.new(rr.outputs['Color'], mul.inputs[7])
    # pupil and the outer eye ignore the fibre colour
    pup = N.new('ShaderNodeMix'); pup.data_type = 'RGBA'
    Lk.new(math('LESS_THAN', r, v=0.39), pup.inputs[0]); Lk.new(mul.outputs[2], pup.inputs[6]); pup.inputs[7].default_value = (0.003, 0.003, 0.003, 1)
    Lk.new(pup.outputs[2], b.inputs['Base Color'])
    return m
def cornea_material():
    m = bpy.data.materials.new('cornea'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (1, 1, 1, 1); b.inputs['Roughness'].default_value = 0.0
    b.inputs['Transmission Weight'].default_value = 1.0; b.inputs['IOR'].default_value = 1.376
    return m
m_iris = iris_material(); m_cornea = cornea_material()
EYE_OBJS = []
_R = Matrix([list(r[:3]) for r in T_HEAD[:3]]); _hsc = _R.to_scale()[0]; _R = _R.normalized()
ER = ER * _hsc
for i, e in enumerate(eye_src):
    side = 1.0 if e[1] > 0 else -1.0
    gaze_s = Vector((1.0, 0.62 * side, 0.06)).normalized()
    loc_s = np.array((e[0] + 0.002, e[1] * 0.96, e[2] + 0.002)) - np.array(gaze_s) * 0.0022 / _hsc
    loc = Vector(to_world(loc_s[None, :])[0].tolist())
    gaze = (_R @ gaze_s).normalized()
    rot = gaze.to_track_quat('Z', 'Y').to_euler()
    bpy.ops.mesh.primitive_uv_sphere_add(radius=ER, location=loc, segments=48, ring_count=24)
    o = bpy.context.object; o.name = 'eye_%d' % i; o.rotation_euler = rot; o.data.materials.append(m_iris); bpy.ops.object.shade_smooth()
    bpy.ops.mesh.primitive_uv_sphere_add(radius=ER * 1.05, location=loc, segments=48, ring_count=24)
    c = bpy.context.object; c.name = 'cornea_%d' % i; c.rotation_euler = rot; c.scale = (1, 1, 1.10)
    c.data.materials.append(m_cornea); bpy.ops.object.shade_smooth(); c.visible_shadow = False
    EYE_OBJS.append(o)

# ------------------------------------------------------------------ fur
area = 0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)
area[nohair] = 0
total_area = float(area.sum())
log('emitting area m2', round(total_area, 3))

def roots(n):
    t = rng.choice(nt, size=n, p=area / area.sum())
    r1 = np.sqrt(rng.random(n)); r2 = rng.random(n)
    w = np.stack([1 - r1, r1 * (1 - r2), r1 * r2], 1).astype(np.float32)
    p = (co[tv[t]] * w[:, :, None]).sum(1)
    nrm = (cn[tl[t]] * w[:, :, None]).sum(1); nrm /= np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-9
    keep = nose_d(p) > 0.99
    _pu = unshift(p); hm = np.nonzero(keep & (_pu[:, 0] > 0.44) & (_pu[:, 2] > 0.5))[0]
    for i in hm:
        if KD_MOUTH.find(p[i])[2] < 0.007: keep[i] = False
    return p[keep], nrm[keep]

def lengths_and_comb(p, nrm):
    p = unshift(p)
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    headf = ss(0.34, 0.42, x) * ss(0.45, 0.55, z)
    muzz = ss(0.53, 0.60, x) * headf
    ear = headf * ss(0.07, 0.10, np.abs(y)) * (1 - ss(0.70, 0.76, z)) * (1 - ss(0.50, 0.56, x))
    leg = 1 - ss(0.30, 0.46, z)
    leg_len = 0.007 + 0.024 * ss(0.05, 0.44, z) ** 1.3
    tail = 1 - ss(-0.53, -0.47, x)
    breech = (1 - ss(-0.38, -0.28, x)) * ss(0.28, 0.36, z) * (1 - ss(0.58, 0.66, z)) * ss(0.2, 0.6, -nrm[:, 0]) * (1 - tail)
    ruff = ss(0.18, 0.26, x) * (1 - ss(0.36, 0.42, x)) * ss(0.40, 0.48, z)
    L = np.full(len(p), 0.050)
    L = L * (1 - ruff) + 0.044 * ruff
    nape = ss(0.30, 0.40, x) * (1 - headf) * ss(0.50, 0.60, z)
    L = L * (1 - nape) + 0.026 * nape
    L = L * (1 - leg) + leg_len * leg
    L = L * (1 - breech) + 0.075 * breech
    L = L * (1 - headf) + 0.016 * headf
    L = L * (1 - ear) + 0.011 * ear
    L = L * (1 - muzz) + 0.007 * muzz
    L = L * (1 - tail) + 0.064 * tail
    L *= 1 + 0.18 * noise3(p, 6.0, 31)[:, 0]          # uneven coat length, not a trimmed plush
    body = np.array([-1.0, 0.0, -0.45])
    c = np.tile(body, (len(p), 1))
    down = np.array([0.0, 0.0, -1.0])
    c = c * (1 - leg)[:, None] + down * leg[:, None] * 1.0
    c = c * (1 - headf)[:, None] + np.array([-1.0, 0.0, -0.15]) * headf[:, None]
    c = c * (1 - ear)[:, None] + down * ear[:, None]
    c = c * (1 - tail)[:, None] + np.array([-0.35, 0.0, -1.0]) * tail[:, None]
    # dorsal parting: along the spine the coat falls away to each side (the line wanders a little)
    top = ss(0.55, 0.85, nrm[:, 2]) * (1 - headf) * (1 - tail) * ss(-0.45, -0.35, x) * (1 - ss(0.22, 0.32, x))
    c[:, 1] += top * np.sign(y + 0.01 * noise3(p, 12.0, 32)[:, 0]) * 1.4
    seam = (1 - ss(0.0, 0.012, np.abs(y))) * (1 - top)
    c[:, 1] -= np.sign(y) * 0.9 * seam
    c += 0.45 * noise3(p, 9.0, 3) + 0.25 * noise3(p, 30.0, 33)   # swirls and cowlicks
    c -= nrm * (c * nrm).sum(1, keepdims=True)
    c /= np.linalg.norm(c, axis=1, keepdims=True) + 1e-9
    return L, c, headf

WIND = np.array([-0.30, -0.32, 0.10])   # light breeze from behind and the far side, lifting tips toward camera

def clump(pts, p, per, srange, headf, power):
    n, K, _ = pts.shape
    nc = max(300, n // per)
    idx = rng.choice(n, nc, replace=False)
    kd = KDTree(nc)
    for j, i in enumerate(idx): kd.insert(p[i], j)
    kd.balance()
    near = np.fromiter((kd.find(q)[1] for q in p), np.int64, n)
    cs = rng.uniform(srange[0], srange[1], nc)[near] * (1 - 0.6 * headf)
    tt = (np.arange(K) / (K - 1)) ** power
    pts = pts + (pts[idx[near]] - pts) * (cs[:, None] * tt[None, :])[:, :, None]
    pts[:, 0] = p
    return pts

def grow(n, K, lift, Lscale, droop, frizz, clumps=(), wind=1.0):
    p, nrm = roots(n); n = len(p)
    sm = (1 - ss(0.0, 0.012, np.abs(p[:, 1])))[:, None]          # on the seam, grow from a seam-free normal
    nrm = nrm * (1 - sm) + nrm * np.array([1.0, 0.0, 1.0]) * sm; nrm /= np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-9
    L, c, headf = lengths_and_comb(p, nrm)
    L = L * Lscale * rng.uniform(0.7, 1.25, n)
    d0 = nrm * lift + c * (1 - lift); d0 /= np.linalg.norm(d0, axis=1, keepdims=True)
    pts = np.zeros((n, K, 3), np.float32); pts[:, 0] = p
    d = d0.copy(); seg = (L / (K - 1))[:, None]
    g = np.array([0, 0, -1.0])
    gust = (0.6 + 0.4 * noise3(p, 2.5, 34)[:, :1]) * (L / 0.05)[:, None] * (1 - 0.8 * headf)[:, None] * wind
    fz = frizz * (0.6 + 0.8 * rng.random((n, 1)))
    for k in range(1, K):
        t = k / (K - 1)
        d = d + g * droop * t + c * 0.25 * t + WIND * (t * t) * gust
        d += rng.normal(size=d.shape) * fz * t
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        pts[:, k] = pts[:, k - 1] + d * seg
    for per, sr, pw in clumps:
        pts = clump(pts, p, per, sr, headf, pw)
    col, b = coat(p, nrm)
    return pts, col, b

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

def hair_material(name, tip_light, rough, darken=1.0, root_dark=1.0):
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
    tip = N.new('ShaderNodeMix'); tip.data_type = 'RGBA'; tip.blend_type = 'MIX'
    Lk.new(at.outputs['Color'], tip.inputs[6])
    lt = N.new('ShaderNodeMix'); lt.data_type = 'RGBA'; lt.blend_type = 'MULTIPLY'; lt.inputs[0].default_value = 1
    Lk.new(at.outputs['Color'], lt.inputs[6]); lt.inputs[7].default_value = (tip_light, tip_light, tip_light * 0.97, 1)
    Lk.new(lt.outputs[2], tip.inputs[7])
    pw = N.new('ShaderNodeMath'); pw.operation = 'POWER'; pw.inputs[1].default_value = 2.0
    Lk.new(hi.outputs['Intercept'], pw.inputs[0]); Lk.new(pw.outputs[0], tip.inputs[0])
    # per-strand value variation x darker roots
    rv = N.new('ShaderNodeMapRange'); rv.inputs['To Min'].default_value = 0.82 * darken; rv.inputs['To Max'].default_value = 1.12 * darken
    Lk.new(hi.outputs['Random'], rv.inputs['Value'])
    rd = N.new('ShaderNodeMapRange'); rd.interpolation_type = 'SMOOTHSTEP'
    rd.inputs['From Min'].default_value = 0.0; rd.inputs['From Max'].default_value = 0.4
    rd.inputs['To Min'].default_value = root_dark; rd.inputs['To Max'].default_value = 1.0
    Lk.new(hi.outputs['Intercept'], rd.inputs['Value'])
    pr = N.new('ShaderNodeMath'); pr.operation = 'MULTIPLY'; Lk.new(rv.outputs[0], pr.inputs[0]); Lk.new(rd.outputs[0], pr.inputs[1])
    var = N.new('ShaderNodeMix'); var.data_type = 'RGBA'; var.blend_type = 'MULTIPLY'; var.inputs[0].default_value = 1
    Lk.new(tip.outputs[2], var.inputs[6])
    cmb = N.new('ShaderNodeCombineColor')
    for k in range(3): Lk.new(pr.outputs[0], cmb.inputs[k])
    Lk.new(cmb.outputs[0], var.inputs[7])
    Lk.new(var.outputs[2], hb.inputs['Color'])
    Lk.new(hb.outputs[0], out.inputs[0])
    return m

dens = 1.6 if FINAL else 0.25
n_guard = int(total_area * 160000 * dens)   # strands per m2
n_under = int(total_area * 220000 * dens)
log('strands guard', n_guard, 'under', n_under)
gp, gc, gb = grow(n_guard, 8, lift=0.22, Lscale=1.0, droop=0.35, frizz=0.12,
                  clumps=((60, (0.15, 0.70), 1.3), (12, (0.10, 0.40), 1.8)))
make_curves('fur_guard', gp, gc, 0.00014, 0.000025, hair_material('hair_guard', 1.15, 0.32, root_dark=0.72))
log('guard hair done', len(gp))
sp, scol, _ = grow(max(200, n_guard // 250), 8, lift=0.50, Lscale=1.3, droop=0.25, frizz=0.35, wind=1.6)
make_curves('fur_stray', sp, scol, 0.00010, 0.00002, hair_material('hair_stray', 1.2, 0.30))
log('strays done', len(sp))
up, uc, ub = grow(n_under, 5, lift=0.55, Lscale=0.45, droop=0.15, frizz=0.25, wind=0.4)
uc = uc * (1 - 0.45 * ub[:, None]) + np.array([0.50, 0.46, 0.40], np.float32) * 0.45 * ub[:, None]   # brindle undercoat is greyer and lighter
make_curves('fur_under', up, uc.astype(np.float32), 0.00007, 0.00002, hair_material('hair_under', 1.08, 0.45, darken=0.9, root_dark=0.8))
log('undercoat done', len(up))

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
# horizon fix: beyond the near field the ground turns meadow-green (it read as a grey band in v1), and has almost no sheen
dl = N.new('ShaderNodeVectorMath'); dl.operation = 'LENGTH'; Lk.new(tcn.outputs['Object'], dl.inputs[0])
dm = N.new('ShaderNodeMapRange'); dm.inputs['From Min'].default_value = 7.0; dm.inputs['From Max'].default_value = 22.0
Lk.new(dl.outputs['Value'], dm.inputs['Value'])
gfar = N.new('ShaderNodeMix'); gfar.data_type = 'RGBA'; Lk.new(dm.outputs['Result'], gfar.inputs[0])
Lk.new(grit.outputs[2], gfar.inputs[6])
fr2 = N.new('ShaderNodeValToRGB'); Lk.new(n1.outputs['Fac'], fr2.inputs[0])
fr2.color_ramp.elements[0].color = (0.065, 0.080, 0.026, 1); fr2.color_ramp.elements[1].color = (0.100, 0.115, 0.040, 1)
Lk.new(fr2.outputs['Color'], gfar.inputs[7])
Lk.new(gfar.outputs[2], b.inputs['Base Color'])
b.inputs['Roughness'].default_value = 0.95
b.inputs['Specular IOR Level'].default_value = 0.1
bump = N.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.6; bump.inputs['Distance'].default_value = 0.004
Lk.new(vo.outputs['Distance'], bump.inputs['Height']); Lk.new(bump.outputs['Normal'], b.inputs['Normal'])
gr.data.materials.append(mg)
# a few sparse grass tufts (hair curves) so the ground is not a flat studio floor
ng = 900000 if FINAL else 150000
gp_ = np.stack([rng.uniform(-6, 6, ng), rng.uniform(-4, 7, ng), np.zeros(ng)], 1).astype(np.float32)
# far field: log-uniform in distance (about even density on screen), widening with distance, taller tufts
nf = ng // 2
fy = np.exp(rng.uniform(np.log(6.0), np.log(80.0), nf))
far = np.stack([rng.uniform(-1, 1, nf) * (6 + 0.7 * fy), fy, np.zeros(nf)], 1).astype(np.float32)
gp_ = np.concatenate([gp_, far]); ng = len(gp_)
farw = ss(6.0, 20.0, gp_[:, 1]).astype(np.float32)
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
tint = N.new('ShaderNodeMix'); tint.data_type = 'RGBA'; tint.blend_type = 'MULTIPLY'; tint.inputs[0].default_value = 1
Lk.new(env.outputs['Color'], tint.inputs[6]); tint.inputs[7].default_value = (1, 1, 1, 1)
Lk.new(tint.outputs[2], N['Background'].inputs['Color']); N['Background'].inputs['Strength'].default_value = 0.9
BG = N['Background']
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
    'head': cam('cam_head', tuple(to_world(np.array([[1.25, -0.62, 0.74]]))[0].tolist()), tuple(to_world(np.array([[0.50, -0.01, 0.65]]))[0].tolist()), 85, 2.8, near_eye),
    'side': cam('cam_side', (0.0, -3.3, 0.50), (0.0, 0.0, 0.44), 50, 5.6, (0, -0.15, 0.45)),
    'hero': cam('cam_hero', (1.95, -1.70, 0.27), (0.10, 0.0, 0.50), 50, 2.8, near_eye),
    'warm': cam('cam_warm', (2.25, -1.60, 0.55), (0.12, 0.0, 0.52), 70, 2.8, near_eye),
}
def lighting(kind):
    if kind == 'warm':   # late afternoon: low orange sun raking across the face and along the back, cooler dimmer sky
        sun.data.energy = 4.2; sun.data.color = (1.0, 0.60, 0.32); sun.data.angle = math.radians(1.0)
        sun.rotation_euler = Vector((-0.20, 0.95, -0.17)).to_track_quat('-Z', 'Y').to_euler()   # sun low on the camera's side, raking along the dog
        BG.inputs['Strength'].default_value = 0.32; tint.inputs[7].default_value = (1.0, 0.82, 0.66, 1)
    else:
        sun.data.energy = 3.2; sun.data.color = (1.0, 0.88, 0.74); sun.data.angle = math.radians(1.5)
        sun.rotation_euler = (math.radians(64), 0, math.radians(38))
        BG.inputs['Strength'].default_value = 0.9; tint.inputs[7].default_value = (1, 1, 1, 1)
log('scene ready')
for s in SHOTS:
    lighting(s)
    sc.camera = shots[s]
    sc.render.filepath = f'{OUT}_{s}.png'
    t = time.time(); bpy.ops.render.render(write_still=True)
    log('RENDER', s, 'seconds', round(time.time() - t, 1))
