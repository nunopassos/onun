# Guardiões basedog: a reusable, scripted, rigged dog body (no paid base mesh).
# Builds an anatomical armature and a muscle-blocked body from breed parameters, keeps an existing head
# (the Tripo head of the breed model, with its texture), blends the join, rigs it and exports.
#   Blender -b -P make_basedog.py -- <breed> <head_source.glb> <out_dir> [noclay]
# Coordinates: metres, X forward (nose +X), Z up, Y = dog's left. Feet on Z=0.
import bpy, bmesh, sys, os, math, json, time
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index('--') + 1:]
BREED, HEAD_GLB, OUT = argv[0], argv[1], argv[2]
DO_CLAY = 'noclay' not in argv
FIT = 0.0 if 'nofit' in argv else 0.5   # how strongly the trunk is pulled toward the breed model
os.makedirs(OUT, exist_ok=True)
T0 = time.time()
def log(*a): print('BASEDOG %6.1fs' % (time.time() - T0), *a, flush=True)

# ------------------------------------------------------------------ breed parameters
# Joint positions are side-view (x, z) for a standing dog, written for the Transmontano (FCI 368, male, withers 0.80 m)
# and scaled for other breeds by withers height and length ratio. Leg joints carry their own lateral offset y.
# Angles: shoulder (scapula/humerus) ~105 deg, elbow under the withers, near-vertical forearm, slightly sloped
# pasterns, stifle ~120 deg, hock ~135 deg, sloping croup, tail hanging to just above the hock.
BREEDS = {
    'transmontano': dict(withers=0.80, length=1.0, width=1.0, head_cut=0.405, head_shift=(0.03, 0.07), head_scale=1.05,
        spine=[(-0.45, 0.69), (-0.31, 0.735), (-0.18, 0.755), (0.00, 0.745), (0.17, 0.735), (0.26, 0.715)],
        neck=[(0.225, 0.605), (0.335, 0.690), (0.445, 0.745)], head=[(0.445, 0.745), (0.665, 0.665)],
        tail=[(-0.45, 0.69), (-0.53, 0.63), (-0.575, 0.53), (-0.595, 0.42), (-0.60, 0.31), (-0.60, 0.24)],
        front=dict(y=0.125, scap=(0.18, 0.750), shoulder=(0.315, 0.565), elbow=(0.205, 0.420), carpus=(0.190, 0.115),
                   fetlock=(0.195, 0.042), toe=(0.248, 0.014), ypaw=0.140),
        hind=dict(y=0.115, ilium=(-0.20, 0.765), hip=(-0.335, 0.625), stifle=(-0.225, 0.420), hock=(-0.338, 0.170),
                  fetlock=(-0.312, 0.042), toe=(-0.250, 0.014), ypaw=0.148),
        # trunk masses: centre (x,z), semi-axes (a along x, b lateral, c vertical)
        trunk=[((0.07, 0.612), (0.25, 0.150, 0.190)),   # rib cage, deep to the elbow
               ((0.250, 0.595), (0.12, 0.130, 0.170)),   # forechest / prosternum
                              ((-0.15, 0.655), (0.17, 0.125, 0.160)),  # loin, with tuck-up underneath
               ((-0.288, 0.655), (0.135, 0.132, 0.148))], # pelvis / croup
    ),
}
P = BREEDS[BREED]
HX, HZ = P.get('head_shift', (0.0, 0.0))   # move the kept head forward/up (metres at 0.80 m withers), for a 40-45 deg neck
P['neck'] = [P['neck'][0], (P['neck'][1][0] + HX / 2, P['neck'][1][1] + HZ / 2), (P['neck'][2][0] + HX, P['neck'][2][1] + HZ)]
P['head'] = [(px + HX, pz + HZ) for px, pz in P['head']]
S = P['withers'] / 0.80
def V2(xz, y=0.0):
    return Vector((xz[0] * S * P['length'], y * S * P['width'], xz[1] * S))

# ------------------------------------------------------------------ scene
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
col = sc.collection

# ------------------------------------------------------------------ 1. armature
arm_data = bpy.data.armatures.new('basedog_rig'); arm = bpy.data.objects.new('basedog_rig', arm_data)
col.objects.link(arm); bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
EB = arm_data.edit_bones
def bone(name, h, t, parent=None, connect=False, deform=True):
    b = EB.new(name); b.head = h; b.tail = t; b.use_deform = deform
    if parent: b.parent = EB[parent]; b.use_connect = connect
    return b
bone('root', Vector((0, 0, 0)), Vector((0, 0, 0.2)), deform=False)
sp = P['spine']
names = ['pelvis', 'lumbar_1', 'lumbar_2', 'thoracic_1', 'thoracic_2']
prev = 'root'
for i, n in enumerate(names):
    bone(n, V2(sp[i]), V2(sp[i + 1]), prev, connect=(i > 0)); prev = n
nk = P['neck']
bone('neck_1', V2(nk[0]), V2(nk[1]), 'thoracic_2', True); bone('neck_2', V2(nk[1]), V2(nk[2]), 'neck_1', True)
bone('head', V2(P['head'][0]), V2(P['head'][1]), 'neck_2', True)
tl = P['tail']; prev = 'pelvis'
for i in range(len(tl) - 1):
    n = 'tail_%d' % (i + 1); bone(n, V2(tl[i]), V2(tl[i + 1]), prev, connect=(i > 0)); prev = n
for side, sgn in (('L', 1), ('R', -1)):
    f = P['front']; y = f['y'] * sgn; yp = f['ypaw'] * sgn
    bone('scapula.' + side, V2(f['scap'], y * 0.8), V2(f['shoulder'], y), 'thoracic_2')
    bone('humerus.' + side, V2(f['shoulder'], y), V2(f['elbow'], y), 'scapula.' + side, True)
    bone('radius.' + side, V2(f['elbow'], y), V2(f['carpus'], yp), 'humerus.' + side, True)
    bone('metacarpus.' + side, V2(f['carpus'], yp), V2(f['fetlock'], yp), 'radius.' + side, True)
    bone('front_toes.' + side, V2(f['fetlock'], yp), V2(f['toe'], yp), 'metacarpus.' + side, True)
    h = P['hind']; y = h['y'] * sgn; yp = h['ypaw'] * sgn
    bone('ilium.' + side, V2(h['ilium'], y * 0.6), V2(h['hip'], y), 'pelvis', deform=False)
    bone('femur.' + side, V2(h['hip'], y), V2(h['stifle'], y), 'pelvis')
    bone('tibia.' + side, V2(h['stifle'], y), V2(h['hock'], yp), 'femur.' + side, True)
    bone('metatarsus.' + side, V2(h['hock'], yp), V2(h['fetlock'], yp), 'tibia.' + side, True)
    bone('hind_toes.' + side, V2(h['fetlock'], yp), V2(h['toe'], yp), 'metatarsus.' + side, True)
bpy.ops.object.mode_set(mode='OBJECT')
J = {b.name: (Vector(b.head_local), Vector(b.tail_local)) for b in arm_data.bones}
def ang(a, b, c):  # angle at b in degrees
    u = (a - b).normalized(); v = (c - b).normalized(); return math.degrees(math.acos(max(-1, min(1, u.dot(v)))))
f = P['front']; h = P['hind']
angles = dict(shoulder=ang(V2(f['scap']), V2(f['shoulder']), V2(f['elbow'])),
              elbow=ang(V2(f['shoulder']), V2(f['elbow']), V2(f['carpus'])),
              stifle=ang(V2(h['hip']), V2(h['stifle']), V2(h['hock'])),
              hock=ang(V2(h['stifle']), V2(h['hock']), V2(h['fetlock'])))
log('joint angles', {k: round(v) for k, v in angles.items()})

# ------------------------------------------------------------------ 2. body blockout (metaballs = muscle masses), from the neck back
mb = bpy.data.metaballs.new('body_mb'); mb.resolution = 0.006; mb.render_resolution = 0.006; mb.threshold = 0.6
K = 0.574  # a lone element's surface sits at 0.574 x radius
def ell(c, semi, rot=None, stiff=2.0):
    e = mb.elements.new(); e.type = 'ELLIPSOID'; e.co = c; e.radius = 1.0; e.stiffness = stiff
    e.size_x, e.size_y, e.size_z = (s / K for s in semi)
    if rot is not None: e.rotation = rot
    return e
def seg_ell(a, b, r_a, r_b, lat=1.0, n=None, shift=None):
    # a chain of balls along a bone, radius tapering r_a -> r_b (lat scales lateral thickness)
    L = (b - a).length; n = n or max(2, int(L / (0.6 * min(r_a, r_b))) + 1)
    q = (b - a).to_track_quat('X', 'Z')
    for i in range(n):
        t = i / (n - 1); r = r_a + (r_b - r_a) * t
        c = a.lerp(b, t) + (shift(t) if shift else Vector())
        ell(c, (r * 1.15, r * lat, r), rot=q)
def mirror(fn):
    for sgn in (1, -1): fn(sgn)

for (cx, cz), (a, b, c) in P['trunk']:
    ell(V2((cx, cz)), (a * S * P['length'], b * S * P['width'], c * S))
# neck: thick, muscled, a modest single dewlap under the throat; it runs on into the kept head
nk = [V2(p) for p in P['neck']]
seg_ell(nk[0], nk[1], 0.098 * S, 0.088 * S, lat=0.92)
seg_ell(nk[1], nk[2] + Vector((0.02, 0, 0)), 0.088 * S, 0.078 * S, lat=0.92)
ell(V2((0.395 + HX, 0.640 + HZ)), (0.060 * S, 0.060 * S, 0.045 * S))       # modest single dewlap, tucked up under the throat
seg_ell(V2((0.290, 0.555)), V2((0.410 + HX, 0.655 + HZ)), 0.066 * S, 0.056 * S, lat=0.88)   # throat line rising forward
# tail
tv = [V2(p) for p in P['tail']]
for i in range(len(tv) - 1):
    r0 = 0.034 - 0.018 * i / (len(tv) - 1); r1 = 0.034 - 0.018 * (i + 1) / (len(tv) - 1)
    seg_ell(tv[i], tv[i + 1], r0 * S, r1 * S, lat=0.9)

def paw(sgn, fetlock, toe, ypaw, front=True):
    # four weight-bearing toes, a big pad behind them, nails as a separate mesh; dewclaw on the front inside
    fx, fz = fetlock.x, fetlock.z; tx = toe.x
    ell(Vector((fx + 0.006 * S, ypaw, 0.026 * S)), (0.034 * S, 0.030 * S, 0.024 * S))                 # metacarpal pad block
    toes = [(-0.021, 0.030), (-0.007, 0.040), (0.007, 0.040), (0.021, 0.030)]
    tips = []
    for dy, dx in toes:   # cat foot: short, tightly bunched toes, knuckles arched up
        k = Vector((fx + dx * S - 0.004 * S, ypaw + dy * S * sgn, 0.031 * S))
        ell(k, (0.015 * S, 0.0095 * S, 0.015 * S))                                    # knuckle
        c = Vector((fx + dx * S + 0.007 * S, ypaw + dy * S * sgn, 0.015 * S))
        ell(c, (0.014 * S, 0.0090 * S, 0.013 * S)); tips.append(c)                   # toe tip
    if front:
        ell(Vector((fx - 0.012 * S, ypaw - 0.022 * sgn * S, 0.075 * S)), (0.010 * S, 0.008 * S, 0.012 * S))  # dewclaw
        tips.append(Vector((fx - 0.012 * S, ypaw - 0.022 * sgn * S, 0.075 * S)))
    return tips

NAIL_TIPS = []
def legs(sgn):
    f = P['front']; y = f['y'] * sgn; yp = f['ypaw'] * sgn
    sc_, sh, el, ca, fe, to = (V2(f[k], y if k in ('shoulder', 'elbow') else (y * 0.8 if k == 'scap' else yp))
                               for k in ('scap', 'shoulder', 'elbow', 'carpus', 'fetlock', 'toe'))
    seg_ell(sc_, sh, 0.050 * S, 0.064 * S, lat=0.5)                                    # scapula + shoulder muscles
    seg_ell(sh, el, 0.064 * S, 0.052 * S, lat=0.72)                                     # upper arm
    ell(V2((f['elbow'][0] + 0.03, f['elbow'][1] + 0.075), y * 0.98), (0.058 * S, 0.040 * S, 0.072 * S))   # triceps mass
    seg_ell(el, ca, 0.044 * S, 0.026 * S, lat=0.80, shift=lambda t: Vector((0.008 * S * math.sin(math.pi * t), 0, 0)))  # forearm
    ell(el + Vector((-0.035 * S, 0, -0.005 * S)), (0.022 * S, 0.02 * S, 0.024 * S))     # olecranon (point of elbow)
    ell(ca + Vector((0.002 * S, 0, 0)), (0.020 * S, 0.020 * S, 0.016 * S))            # carpal bones (wrist)
    ell(ca + Vector((-0.020 * S, 0, 0.004 * S)), (0.011 * S, 0.010 * S, 0.013 * S))    # accessory carpal knob
    seg_ell(ca + Vector((-0.017 * S, 0, 0.11 * S)), ca + Vector((-0.019 * S, 0, 0.01 * S)), 0.010 * S, 0.008 * S, lat=0.8)  # flexor tendons
    seg_ell(ca, fe, 0.022 * S, 0.020 * S, lat=0.95)                                      # pastern
    seg_ell(ca + Vector((-0.012 * S, 0, -0.01 * S)), fe + Vector((-0.016 * S, 0, 0.005 * S)), 0.008 * S, 0.008 * S, lat=0.8)  # pastern tendons
    NAIL_TIPS.extend(paw(sgn, fe, to, yp, True))
    h = P['hind']; y = h['y'] * sgn; yp = h['ypaw'] * sgn
    hp, st, hk, fe, to = (V2(h[k], y if k in ('hip', 'stifle') else yp) for k in ('hip', 'stifle', 'hock', 'fetlock', 'toe'))
    ell(V2((-0.268, 0.555), y * 0.95), (0.125 * S, 0.075 * S, 0.148 * S))              # thigh (biceps femoris, quads)
    seg_ell(hp, st, 0.075 * S, 0.060 * S, lat=0.9)
    seg_ell(st, hk, 0.060 * S, 0.026 * S, lat=0.78)                                     # gaskin / second thigh
    ell(V2((-0.292, 0.345), yp * 0.97), (0.046 * S, 0.034 * S, 0.075 * S))             # gastrocnemius bulge
    ell(hk + Vector((-0.020 * S, 0, 0.008 * S)), (0.013 * S, 0.011 * S, 0.018 * S))     # point of hock (calcaneus)
    seg_ell(V2((-0.318, 0.290), yp) , hk + Vector((-0.022 * S, 0, 0.012 * S)), 0.011 * S, 0.009 * S, lat=0.8)  # Achilles tendon
    seg_ell(hk, fe, 0.023 * S, 0.021 * S, lat=0.95)                                     # metatarsus
    seg_ell(hk + Vector((-0.014 * S, 0, -0.01 * S)), fe + Vector((-0.016 * S, 0, 0.006 * S)), 0.008 * S, 0.008 * S, lat=0.8)  # tendons behind
    NAIL_TIPS.extend(paw(sgn, fe, to, yp, False))
mirror(legs)
body_mb = bpy.data.objects.new('body_mb', mb); col.objects.link(body_mb)
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
body_me = bpy.data.meshes.new_from_object(body_mb.evaluated_get(dg))
body = bpy.data.objects.new('body', body_me); col.objects.link(body)
bpy.data.objects.remove(body_mb)
log('body blockout verts', len(body_me.vertices))

# ------------------------------------------------------------------ 3. the body as a clean quad surface, fitted gently to the real dog
def arrays(o):
    n = len(o.data.vertices); c = np.empty(n * 3, np.float32); o.data.vertices.foreach_get('co', c); return c.reshape(-1, 3)
def vgroup(o, name, w):
    g = o.vertex_groups.new(name=name)
    for lev in np.linspace(0.05, 1.0, 20):
        idx = np.nonzero((w > lev - 0.05) & (w <= lev + 1e-6))[0].tolist()
        if idx: g.add(idx, float(lev), 'REPLACE')
    return g
def ss(a, b, t):
    t = np.clip((t - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def apply_mod(o, m):
    for ob in sc.objects: ob.select_set(False)
    o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier=m.name)

for o in sc.objects: o.select_set(False)
body.select_set(True); bpy.context.view_layer.objects.active = body
body.data.remesh_voxel_size = 0.004; bpy.ops.object.voxel_remesh()      # even quads over the whole body
cut = (P['head_cut'] + HX) * S * P['length']
co = arrays(body); x, y, z = co.T
vgroup(body, 'smooth_body', ss(0.035, 0.07, z))
m = body.modifiers.new('sm', 'SMOOTH'); m.factor = 0.5; m.iterations = 10; m.vertex_group = 'smooth_body'; apply_mod(body, m)

# the breed model (source of the head, and of the real trunk volume)
bpy.ops.import_scene.gltf(filepath=HEAD_GLB)
src = [o for o in sc.objects if o.type == 'MESH' and o.name != 'body'][0]; src.name = 'source'
bm = bmesh.new(); bm.from_mesh(src.data); bm.transform(src.matrix_world)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bm.to_mesh(src.data); bm.free(); src.matrix_world = Matrix.Identity(4)
# a heavily smoothed copy is the fitting target, so the AI model's lumps are not copied over
fit_t = src.copy(); fit_t.data = src.data.copy(); fit_t.name = 'fit_target'; col.objects.link(fit_t)
for o in sc.objects: o.select_set(False)
fit_t.select_set(True); bpy.context.view_layer.objects.active = fit_t
fit_t.data.remesh_voxel_size = 0.012; bpy.ops.object.voxel_remesh()
m = fit_t.modifiers.new('sm', 'SMOOTH'); m.factor = 1.0; m.iterations = 70; apply_mod(fit_t, m)
co = arrays(body); x, y, z = co.T
w_fit = FIT * ss(0.44, 0.62, z) * (1 - ss(cut - 0.06, cut, x)) * ss(-0.42, -0.28, x)   # rump keeps the standard's length
vgroup(body, 'fit_trunk', w_fit)
# move each vertex along its normal by a smoothed offset field (a shrinkwrap bunches vertices into ridges)
from mathutils.bvhtree import BVHTree
_tb = bmesh.new(); _tb.from_mesh(fit_t.data); _tbvh = BVHTree.FromBMesh(_tb)
body.data.update()
_n = np.empty(len(body.data.vertices) * 3, np.float32); body.data.vertices.foreach_get('normal', _n); _n = _n.reshape(-1, 3)
_d = np.zeros(len(co), np.float32)
for i in np.nonzero(w_fit > 0.005)[0]:
    loc, nrm_, fi, dist = _tbvh.find_nearest(Vector(co[i].tolist()), 0.08)
    if loc is not None: _d[i] = float(np.dot(np.array(loc) - co[i], _n[i]))
_tb.free()
# smooth the offsets on a 3 cm grid (box blur x2), then read them back
cell = 0.03; g0 = co.min(0) - cell; idx = np.floor((co - g0) / cell).astype(int); shp = idx.max(0) + 2
acc = np.zeros(shp); cnt = np.zeros(shp)
m_ = w_fit > 0.005
np.add.at(acc, tuple(idx[m_].T), _d[m_]); np.add.at(cnt, tuple(idx[m_].T), 1)
for _ in range(3):
    for ax in range(3):
        acc = (np.roll(acc, 1, ax) + acc + np.roll(acc, -1, ax)); cnt = (np.roll(cnt, 1, ax) + cnt + np.roll(cnt, -1, ax))
fld = acc / np.maximum(cnt, 1e-6)
fr_ = (co - g0) / cell - 0.5; i0 = np.clip(np.floor(fr_).astype(int), 0, np.array(shp) - 2); tf = np.clip(fr_ - i0, 0, 1)
dsm = np.zeros(len(co))
for dx in (0, 1):
    for dy in (0, 1):
        for dz in (0, 1):   # trilinear read-back, so no cell edges show
            wv = (tf[:, 0] if dx else 1 - tf[:, 0]) * (tf[:, 1] if dy else 1 - tf[:, 1]) * (tf[:, 2] if dz else 1 - tf[:, 2])
            dsm += wv * fld[i0[:, 0] + dx, i0[:, 1] + dy, i0[:, 2] + dz]
co = co + _n * (dsm * w_fit)[:, None]
body.data.vertices.foreach_set('co', co.reshape(-1)); body.data.update()
log('trunk fit offset mean/max cm', round(float(np.abs(dsm * w_fit).mean() * 100), 2), round(float(np.abs(dsm * w_fit).max() * 100), 2))
m = body.modifiers.new('sm2', 'SMOOTH'); m.factor = 0.8; m.iterations = 18; m.vertex_group = 'fit_trunk'; apply_mod(body, m)
m = body.modifiers.new('sm2b', 'SMOOTH'); m.factor = 0.5; m.iterations = 4; m.vertex_group = 'smooth_body'; apply_mod(body, m)
bpy.data.objects.remove(fit_t)
_rb = bmesh.new(); _rb.from_mesh(src.data); _rbvh = BVHTree.FromBMesh(_rb)
body.data.update(); co = arrays(body)
_n = np.empty(len(co) * 3, np.float32); body.data.vertices.foreach_get('normal', _n); _n = _n.reshape(-1, 3)
w_det = ss(0.30, 0.48, co[:, 2]) * (1 - ss(cut - HX - 0.04, cut - HX, co[:, 0])) * ss(-0.46, -0.38, co[:, 0])
w_det *= 1 - ss(0.03, 0.0, np.abs(co[:, 0] + 0.15) - 0.05)   # flank crease band (x -0.20..-0.10)
raw = np.zeros(len(co)); ok = np.zeros(len(co), bool)
for i in np.nonzero(w_det > 0.01)[0]:
    loc, nrm_, fi, dist = _rbvh.find_nearest(Vector(co[i].tolist()), 0.05)
    if loc is not None: raw[i] = float(np.dot(np.array(loc) - co[i], _n[i])); ok[i] = True
_rb.free()
# high-pass on the mesh itself: raw offset minus its neighbourhood average (about 2 cm), so only folds and bumps
# come across, not the shape (a grid average leaves cell edges)
_e = np.empty(len(body.data.edges) * 2, np.int64); body.data.edges.foreach_get('vertices', _e); _e = _e.reshape(-1, 2)
deg = np.bincount(_e.ravel(), minlength=len(co)).astype(np.float64)
okf = ok.astype(np.float64); mean = raw * okf; wsum = okf.copy()
for _ in range(60):
    a = np.zeros(len(co)); b = np.zeros(len(co))
    np.add.at(a, _e[:, 0], mean[_e[:, 1]]); np.add.at(a, _e[:, 1], mean[_e[:, 0]])
    np.add.at(b, _e[:, 0], wsum[_e[:, 1]]); np.add.at(b, _e[:, 1], wsum[_e[:, 0]])
    mean = 0.5 * mean + 0.5 * a / np.maximum(deg, 1); wsum = 0.5 * wsum + 0.5 * b / np.maximum(deg, 1)
mean = mean / np.maximum(wsum, 1e-6)
det = np.clip(raw - mean, -0.003, 0.003) * ok * w_det
co = co + _n * det[:, None]; body.data.vertices.foreach_set('co', co.reshape(-1)); body.data.update()
vgroup(body, 'detail', w_det)
m = body.modifiers.new('sm3', 'SMOOTH'); m.factor = 0.5; m.iterations = 2; m.vertex_group = 'detail'; apply_mod(body, m)
log('surface detail mm mean/max', round(float(np.abs(det).mean() * 1000), 2), round(float(np.abs(det).max() * 1000), 2))
log('body quads', len(body.data.polygons))

# ------------------------------------------------------------------ 4. keep the breed model's head untouched (UVs, eyes, ears, mouth) and union it on
_piv = Vector((P['head_cut'] * S * P['length'], 0, 0.72 * S))
T_HEAD = Matrix.Translation((HX * S, 0, HZ * S)) @ Matrix.Translation(_piv) @ Matrix.Scale(P.get('head_scale', 1.0), 4) @ Matrix.Translation(-_piv)
src.data.transform(T_HEAD); src.data.update()
json.dump({'T': [list(r) for r in T_HEAD]}, open(os.path.join(OUT, 'basedog_%s_head.json' % BREED), 'w'))
bm = bmesh.new(); bm.from_mesh(src.data)
# the source's two halves meet along the mirror plane without sharing vertices: weld them (a hard line down the face)
_mv = [v for v in bm.verts if abs(v.co.y) < 0.0015 and v.co.x > cut - 0.05]
_n0 = len(bm.verts); bmesh.ops.remove_doubles(bm, verts=_mv, dist=0.0012); log('face centre seam welded verts', _n0 - len(bm.verts))
def _throat(c):   # the source's throat stub under the jaw: the new neck covers it (ears hang outside |y| 0.07)
    return c.x < cut + 0.095 * S and c.z < (0.625 + HZ) * S and abs(c.y) < 0.07 * S
kill = [f_ for f_ in bm.faces if f_.calc_center_median().x < cut or f_.calc_center_median().z < (0.52 + HZ) * S or _throat(f_.calc_center_median())]
bmesh.ops.delete(bm, geom=kill, context='FACES')
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
# the original head surface is kept exactly as it is (ears, tongue, eyelids, UVs); a hole-filled copy is used
# only to shape the union where the new neck meets it
head_orig_me = bpy.data.meshes.new('head_orig'); bm.to_mesh(head_orig_me)
bmesh.ops.holes_fill(bm, edges=bm.edges, sides=0)
head_me = bpy.data.meshes.new('head_part'); bm.to_mesh(head_me); bm.free()
head = bpy.data.objects.new('head_part', head_me); col.objects.link(head)
mat = src.data.materials[0]; head_me.materials.append(mat)
# one watertight surface: voxel union of body + head, then snap the head region back onto the original
# head wherever the two are within 3 mm (restores lips, eyelids, nose; ears are never pulled because they are far)
head_core_me = head_me.copy()
for o in sc.objects: o.select_set(False)
body.select_set(True); head.select_set(True); bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
body.data.remesh_voxel_size = 0.0026; bpy.ops.object.voxel_remesh()
log('voxel union verts', len(body.data.vertices))
from mathutils.bvhtree import BVHTree
hb = bmesh.new(); hb.from_mesh(head_core_me)
bvh = BVHTree.FromBMesh(hb)
co = arrays(body); x, y, z = co.T
t = time.time(); moved = 0
for i in np.nonzero(x > cut - 0.03)[0]:
    loc, nrm, fi, d = bvh.find_nearest(Vector(co[i].tolist()), 0.004)
    if loc is not None:
        wgt = float(ss(cut - 0.03, cut - 0.005, x[i]))
        co[i] = co[i] * (1 - wgt) + np.array(loc) * wgt; moved += 1
body.data.vertices.foreach_set('co', co.reshape(-1)); body.data.update(); hb.free()
log('head snap verts', moved, 'seconds', round(time.time() - t, 1))
body.data.materials.clear(); body.data.materials.append(mat)
body.data.uv_layers.new(name='UVMap')
t = time.time()
m = body.modifiers.new('uv', 'DATA_TRANSFER'); m.object = src; m.use_loop_data = True
m.data_types_loops = {'UV'}; m.loop_mapping = 'POLYINTERP_NEAREST'; apply_mod(body, m)
log('uv transfer seconds', round(time.time() - t, 1))
# swap the voxel head for the original head: drop voxel faces in front of the cut, join the original, weld the seam
# (a voxel face is dropped where the original head surface lies within 4 mm of it; where the new neck is wider than
#  the old neck stub the voxel surface stays, so the union is closed)
_ob = bmesh.new(); _ob.from_mesh(head_orig_me); _obvh = BVHTree.FromBMesh(_ob)
bm = bmesh.new(); bm.from_mesh(body.data)
def _dup(c):
    if c.x < cut - 0.01: return False
    hit = _obvh.find_nearest(c, 0.004); return hit[0] is not None
bmesh.ops.delete(bm, geom=[f_ for f_ in bm.faces if _dup(f_.calc_center_median())], context='FACES')
_ob.free()
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
bm.to_mesh(body.data); bm.free()
ho = bpy.data.objects.new('head_orig', head_orig_me); col.objects.link(ho); head_orig_me.materials.append(mat)
if head_orig_me.uv_layers: head_orig_me.uv_layers[0].name = 'UVMap'
for o in sc.objects: o.select_set(False)
body.select_set(True); ho.select_set(True); bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
bm = bmesh.new(); bm.from_mesh(body.data)
edge_v = list({v for e in bm.edges if e.is_boundary for v in e.verts if v.co.x > cut - 0.02})
n0 = len(bm.verts); bmesh.ops.remove_doubles(bm, verts=edge_v, dist=0.004)
log('seam welded verts', n0 - len(bm.verts))
_holes = [e for e in bm.edges if e.is_boundary and e.verts[0].co.x > cut - 0.04 and e.verts[0].co.x < cut + 0.06]
_r = bmesh.ops.holes_fill(bm, edges=_holes, sides=80)
log('seam holes filled', len(_r['faces']))
_sv = [v for v in bm.verts if cut - 0.05 < v.co.x < cut + 0.02 and v.co.z > (0.50 + HZ) * S]
for _ in range(4): bmesh.ops.smooth_vert(bm, verts=_sv, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
bm.to_mesh(body.data); bm.free()
dog = body; dog.name = 'dog'
# soften the join ring: smooth only the body-side vertices near the cut
co = arrays(dog); x, y, z = co.T
seam = ss(cut - 0.05, cut - 0.005, x) * (1 - ss(cut + 0.005, cut + 0.03, x))
vgroup(dog, 'seam', seam)
m = dog.modifiers.new('sm3', 'SMOOTH'); m.factor = 0.5; m.iterations = 6; m.vertex_group = 'seam'; apply_mod(dog, m)
_b = bmesh.new(); _b.from_mesh(dog.data)
_be = [e for e in _b.edges if e.is_boundary and not any(abs(abs(v.co.y) - 0.041 * S) < 0.025 and abs(v.co.z - (0.76 + HZ) * S) < 0.03 and v.co.x > 0.54 * S for v in e.verts)]
_r = bmesh.ops.holes_fill(_b, edges=_be, sides=160); _b.to_mesh(dog.data); _b.free()
log('remaining openings filled', len(_r['faces']))
for p in dog.data.polygons: p.use_smooth = True
# the source's custom split normals keep the old seam down the face visible: drop them, weld what is left on the midline
if dog.data.has_custom_normals:
    for o in sc.objects: o.select_set(False)
    dog.select_set(True); bpy.context.view_layer.objects.active = dog
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
_b = bmesh.new(); _b.from_mesh(dog.data)
_mv = [v for v in _b.verts if abs(v.co.y) < 0.0015 and v.co.x > cut - 0.05]
_n0 = len(_b.verts); bmesh.ops.remove_doubles(_b, verts=_mv, dist=0.0012); _b.to_mesh(dog.data); _b.free()
log('midline welded after join', _n0 - len(dog.data.vertices))
# openings that are not simple loops (holes_fill skips them): close each with a fan to its centre
_b = bmesh.new(); _b.from_mesh(dog.data); _seen = set(); _nf = 0
for _e in [e for e in _b.edges if e.is_boundary]:
    if _e in _seen: continue
    grp = []; st = [_e]
    while st:
        e = st.pop()
        if e in _seen: continue
        _seen.add(e); grp.append(e)
        for v in e.verts:
            st.extend(e2 for e2 in v.link_edges if e2.is_boundary and e2 not in _seen)
    vs = {v for e in grp for v in e.verts}
    c = sum((v.co for v in vs), Vector()) / len(vs)
    if len(grp) > 140 or (c.x > 0.54 * S and abs(abs(c.y) - 0.041 * S) < 0.025 and abs(c.z - (0.76 + HZ) * S) < 0.03): continue
    cv = _b.verts.new(c)
    for e in grp:
        a_, b_ = e.verts
        nb = e.link_faces[0] if e.link_faces else None
        if nb is not None:   # wind the new face against its neighbour, so normals stay outward (never recalc the whole mesh:
            for lp in nb.loops:   # on the joined, non-manifold head that flips whole regions inward and the fur grows inside)
                if lp.vert == a_ and lp.link_loop_next.vert == b_: a_, b_ = b_, a_; break
        try: _b.faces.new((a_, b_, cv)); _nf += 1
        except ValueError: pass
_b.to_mesh(dog.data); _b.free(); dog.data.update()
for p in dog.data.polygons: p.use_smooth = True
log('openings fan-closed faces', _nf)
log('final dog verts', len(dog.data.vertices), 'faces', len(dog.data.polygons))

# nails: small dark claws at each toe tip (separate mesh, parented to the toe bones)
nails_bm = bmesh.new()
for c in NAIL_TIPS:
    is_dew = c.z > 0.05
    d = Vector((1, 0, -0.55 if not is_dew else -1.2)).normalized()
    base = c + Vector((0.013 * S, 0, -0.004 * S)) if not is_dew else c + Vector((0, 0, -0.006))
    r = bmesh.ops.create_cone(nails_bm, cap_ends=True, segments=8, radius1=0.0048 * S, radius2=0.0006, depth=0.016 * S)
    mtx = Matrix.Translation(base + d * 0.008 * S) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    bmesh.ops.transform(nails_bm, matrix=mtx, verts=r['verts'])
nails_me = bpy.data.meshes.new('nails'); nails_bm.to_mesh(nails_me); nails_bm.free()
nails = bpy.data.objects.new('nails', nails_me); col.objects.link(nails)
nm = bpy.data.materials.new('nail'); nm.use_nodes = True
nb = nm.node_tree.nodes['Principled BSDF']; nb.inputs['Base Color'].default_value = (0.03, 0.025, 0.022, 1); nb.inputs['Roughness'].default_value = 0.35
nails_me.materials.append(nm)

# ------------------------------------------------------------------ 5. rig: distance-based skin weights (bone heat fails on this dense mesh)
def bone_weights(co, sidemask=True, edges=None):
    bones = [b for b in arm_data.bones if b.use_deform]
    W = np.zeros((len(co), len(bones)), np.float32)
    for j, b in enumerate(bones):
        h = np.array(b.head_local); t = np.array(b.tail_local); d = t - h; L2 = max(d @ d, 1e-9)
        u = np.clip(((co - h) @ d) / L2, 0, 1)
        dist = np.linalg.norm(co - (h + u[:, None] * d), axis=1)
        w = 1.0 / (dist + 0.006) ** 8
        if b.name.endswith('.L'): w *= ss(-0.03, 0.02, co[:, 1])   # soft across the midline, no step
        if b.name.endswith('.R'): w *= ss(-0.03, 0.02, -co[:, 1])
        if b.name.startswith('tail'): w *= (co[:, 0] < -0.40 * S)
        if b.name in ('head',): w *= (co[:, 0] > (0.40 + HX) * S)
        if b.name.startswith(('humerus', 'scapula')):
            w *= 0.08 + 0.92 * ss(0.060 * S, 0.100 * S, np.abs(co[:, 1])) * (1 - 0.8 * ss(0.30 * S, 0.36 * S, co[:, 0]))
        W[:, j] = w
    W /= W.sum(1, keepdims=True) + 1e-30
    if edges is not None:
        # trunk/neck/tail blend softly; below the elbow and stifle the bones stay rigid
        leg = 1 - ss(0.30 * S, 0.44 * S, co[:, 2]); mix = (0.85 * (1 - leg) + 0.05 * leg)[:, None].astype(np.float32)
        deg = np.bincount(edges.ravel(), minlength=len(co)).astype(np.float32)[:, None]
        for _ in range(12):
            a = np.zeros_like(W); np.add.at(a, edges[:, 0], W[edges[:, 1]]); np.add.at(a, edges[:, 1], W[edges[:, 0]])
            W = W * (1 - mix) + mix * a / np.maximum(deg, 1)
    # keep the 3 strongest, normalise
    idx = np.argsort(-W, axis=1)[:, :3]
    top = np.take_along_axis(W, idx, 1); top /= top.sum(1, keepdims=True) + 1e-12
    return bones, idx, top
def bind(o):
    co = arrays(o) @ np.array(o.matrix_world)[:3, :3].T + np.array(o.matrix_world)[:3, 3]
    _e = None
    if len(o.data.vertices) > 100000:
        _e = np.empty(len(o.data.edges) * 2, np.int64); o.data.edges.foreach_get('vertices', _e); _e = _e.reshape(-1, 2)
    bones, idx, top = bone_weights(co, edges=_e)
    for j, b in enumerate(bones):
        g = o.vertex_groups.new(name=b.name)
        for k in range(3):
            sel = np.nonzero((idx[:, k] == j) & (top[:, k] > 0.01))[0]
            # group by rounded weight to keep the python calls few
            wq = np.round(top[sel, k], 2)
            for wv in np.unique(wq):
                g.add(sel[wq == wv].tolist(), float(wv), 'ADD')
    md = o.modifiers.new('rig', 'ARMATURE'); md.object = arm; md.use_deform_preserve_volume = True
    o.parent = arm
t = time.time()
bind(dog); bind(nails)
log('skin weights seconds', round(time.time() - t, 1))

# measurements against the standard
co = arrays(dog); x, y, z = co.T
withers = z[(np.abs(x - 0.17 * S) < 0.03) & (np.abs(y) < 0.03)].max()
front_pt = x[(z > 0.5 * S) & (z < 0.65 * S) & (x < cut - HX * S)].max()
rear_pt = x[(z > 0.5 * S) & (z < 0.68 * S) & (np.abs(y) > 0.06)].min()
chest_bottom = z[(np.abs(x - 0.18 * S) < 0.02) & (np.abs(y) < 0.04)].min()
def _mid(xx):   # centre of the neck's side-view cross-section at this x
    m = (np.abs(y) < 0.02) & (np.abs(x - xx) < 0.006)
    return 0.5 * (z[m].max() + z[m].min())
_x0, _x1 = 0.25 * S, cut + 0.01 * S
neck_front_angle = math.degrees(math.atan2(_mid(_x1) - _mid(_x0), _x1 - _x0))
_nb0, _nb1 = V2(P['neck'][0]), V2(P['neck'][2])
neck_axis = math.degrees(math.atan2(_nb1.z - _nb0.z, _nb1.x - _nb0.x))
meas = dict(neck_axis_angle=round(neck_axis, 1), head_shift=[HX, HZ], withers=float(withers), body_length=float(front_pt - rear_pt), length_ratio=float((front_pt - rear_pt) / withers),
            chest_bottom=float(chest_bottom), chest_depth_ratio=float((withers - chest_bottom) / withers),
            elbow_height=float(J['humerus.L'][1].z), elbow_ratio=float(J['humerus.L'][1].z / withers),
            tail_tip=float(J['tail_%d' % (len(tl) - 1)][1].z), hock=float(J['tibia.L'][1].z), **{k + '_angle': round(v, 1) for k, v in angles.items()})
log('MEASURE', json.dumps({k: (round(v, 3) if isinstance(v, float) else v) for k, v in meas.items()}))
json.dump(meas, open(os.path.join(OUT, BREED + '_measure.json'), 'w'), indent=1)

# ------------------------------------------------------------------ export (rest pose) + blend
bpy.data.objects.remove(src)
for o in sc.objects: o.select_set(o.name in ('dog', 'nails'))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'basedog_%s.glb' % BREED), use_selection=True, export_skins=False,
                          export_apply=False, export_yup=True, export_image_format='JPEG')
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'basedog_%s.blend' % BREED), compress=True)
log('saved')

# ------------------------------------------------------------------ clay renders: side, three-quarter, pose test
if DO_CLAY:
    clay = bpy.data.materials.new('clay'); clay.use_nodes = True
    cb = clay.node_tree.nodes['Principled BSDF']; cb.inputs['Base Color'].default_value = (0.55, 0.52, 0.48, 1); cb.inputs['Roughness'].default_value = 0.6
    coat_mat = dog.data.materials[0]; dog.data.materials[0] = clay
    bpy.ops.mesh.primitive_plane_add(size=20); fl = bpy.context.object
    fm = bpy.data.materials.new('floor'); fm.use_nodes = True; fm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.25, 0.25, 0.25, 1)
    fl.data.materials.append(fm)
    wd = bpy.data.worlds.new('w'); wd.use_nodes = True; wd.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.35; sc.world = wd
    sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); col.objects.link(sun)
    sun.data.energy = 3.5; sun.data.angle = math.radians(8); sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
    sc.render.engine = 'CYCLES'
    prefs = bpy.context.preferences.addons['cycles'].preferences; prefs.compute_device_type = 'METAL'; prefs.get_devices()
    for d in prefs.devices: d.use = (d.type == 'METAL')
    sc.cycles.device = 'GPU'; sc.cycles.samples = 64; sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'AgX'
    sc.render.resolution_x = 1400; sc.render.resolution_y = 933
    def shot(name, loc, target, lens):
        c = bpy.data.cameras.new(name); c.lens = lens
        o = bpy.data.objects.new(name, c); col.objects.link(o); o.location = loc
        o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        sc.camera = o; sc.render.filepath = os.path.join(OUT, 'clay_%s.png' % name)
        bpy.ops.render.render(write_still=True); log('clay', name)
    shot('side', (0.02, -3.4, 0.48), (0.02, 0, 0.45), 50)
    shot('threequarter', (1.9, -1.9, 0.75), (0.0, 0, 0.45), 50)
    # pose test: head turned toward camera and lowered a little, front-left paw lifted
    pb = arm.pose.bones
    def rot_world(bn, axis, deg):
        b = arm_data.bones[bn]; R = Matrix.Rotation(math.radians(deg), 3, axis)
        Lm = b.matrix_local.to_3x3()
        pb[bn].rotation_mode = 'QUATERNION'
        pb[bn].rotation_quaternion = (Lm.inverted() @ R @ Lm).to_quaternion() @ pb[bn].rotation_quaternion
    rot_world('neck_1', 'Y', 6); rot_world('neck_2', 'Z', 14); rot_world('head', 'Z', 12); rot_world('head', 'Y', 8)
    rot_world('humerus.L', 'Y', -18); rot_world('radius.L', 'Y', -30); rot_world('metacarpus.L', 'Y', 112); rot_world('front_toes.L', 'Y', 15)
    bpy.context.view_layer.update()
    shot('pose', (1.6, 2.2, 0.7), (0.05, 0, 0.45), 50)
    shot('pose_side', (0.02, 3.4, 0.48), (0.02, 0, 0.45), 50)
    dog.data.materials[0] = coat_mat   # the posed copy carries the coat texture, not the clay
    # the fur script reads the turned head through this matrix (pose deform of the head bone after the rest placement)
    _D = pb['head'].matrix @ arm_data.bones['head'].matrix_local.inverted()
    json.dump({'T': [list(r) for r in (arm.matrix_world @ _D @ T_HEAD)]}, open(os.path.join(OUT, 'basedog_%s_pose_head.json' % BREED), 'w'))
    for o in sc.objects: o.select_set(False)
    dog.select_set(True); nails.select_set(True); bpy.context.view_layer.objects.active = dog
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'basedog_%s_pose.glb' % BREED), use_selection=True, export_skins=False,
                              export_apply=True, export_yup=True, export_image_format='JPEG')
    log('posed copy exported')
log('done')
