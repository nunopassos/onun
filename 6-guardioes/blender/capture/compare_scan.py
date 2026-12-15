# Align an Object Capture scan to its source model and render both from the same cameras.
#   Blender -b -P compare_scan.py -- <source.blend> <scan.usdz|obj> <out_prefix>
import bpy, bmesh, sys, os, math, json
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
argv = sys.argv[sys.argv.index('--') + 1:]
SRC, SCAN, OUTP = argv
bpy.ops.wm.open_mainfile(filepath=SRC)
sc = bpy.context.scene
for o in list(sc.objects):
    if o.type in ('CAMERA', 'LIGHT') or (o.type == 'MESH' and o.name not in ('dog', 'nails')): bpy.data.objects.remove(o)
dog = sc.objects['dog']
dg = bpy.context.evaluated_depsgraph_get()
sb = bmesh.new(); sb.from_object(dog, dg); sb.transform(dog.matrix_world); src_bvh = BVHTree.FromBMesh(sb)
src = np.array([v.co for v in sb.verts]); 
before = set(sc.objects)
if SCAN.lower().endswith(('.usdz', '.usd', '.usdc')): bpy.ops.wm.usd_import(filepath=SCAN)
else: bpy.ops.wm.obj_import(filepath=SCAN)
meshes = [o for o in sc.objects if o not in before and o.type == 'MESH']
for o in sc.objects: o.select_set(o in meshes)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1: bpy.ops.object.join()
scan = bpy.context.view_layer.objects.active; scan.name = 'scan'
# bake the imported placement into the vertices, then drop the importer's empties
bpy.context.view_layer.update(); scan.data.transform(scan.matrix_world)
scan.parent = None; scan.matrix_world = Matrix.Identity(4)
for o in [o for o in sc.objects if o not in before and o != scan]: bpy.data.objects.remove(o)
nv = len(scan.data.vertices); co = np.empty(nv * 3); scan.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
# 1) coarse: centre + principal axes + size (try the 8 axis-sign flips, keep the best fit), 2) ICP refine with scale
def pca(p):
    c = p.mean(0); u, s, vt = np.linalg.svd(p - c, full_matrices=False); return c, vt, s
cs, vs, ss_ = pca(src); cn, vn, sn = pca(co)
kd = KDTree(len(src)); [kd.insert(Vector(p), i) for i, p in enumerate(src)]; kd.balance()
samp = co[np.random.default_rng(1).choice(nv, min(nv, 3000), replace=False)]
def nearest(pts): return np.array([kd.find(Vector(p))[0] for p in pts])
def err(pts): return np.mean([kd.find(Vector(p))[2] for p in pts])
def icp(R, s, t, its, fit_scale):
    for _ in range(its):   # similarity ICP (Umeyama); scale held until the pose has settled
        q = nearest(samp @ R.T * s + t)
        mp, mq = samp.mean(0), q.mean(0); A, B = samp - mp, q - mq
        U, D, Vt = np.linalg.svd(B.T @ A); Sg = np.eye(3); Sg[2, 2] = np.sign(np.linalg.det(U @ Vt))
        R = U @ Sg @ Vt
        if fit_scale: s = (D * np.diag(Sg)).sum() / (A ** 2).sum()
        t = mq - (mp @ R.T) * s
    return R, s, t
# a photo-only scan has no true scale or up direction: try all 24 axis matchings of the two shapes' main axes
import itertools
ext = lambda p, c, v: np.ptp((p - c) @ v[0])
s0 = float(ext(src, cs, vs) / ext(co, cn, vn))   # overall length ratio along the main axis
srcs = src[np.random.default_rng(2).choice(len(src), 1500, replace=False)]
def both_ways(R, s, t):   # mean distance scan->source plus source->scan (stops a shrunken fit from scoring well)
    a = samp @ R.T * s + t; k2 = KDTree(len(a)); [k2.insert(Vector(p), i) for i, p in enumerate(a)]; k2.balance()
    return err(a[:800]) + np.mean([k2.find(Vector(p))[2] for p in srcs])
best = None
for perm in itertools.permutations(range(3)):
    for sg in itertools.product((1, -1), repeat=3):
        P = np.zeros((3, 3))
        for i, j in enumerate(perm): P[i, j] = sg[i]
        R = vs.T @ P @ vn
        if np.linalg.det(R) < 0: continue
        t = cs - (cn @ R.T) * s0
        R, s, t = icp(R, s0, t, 6, False)
        e = both_ways(R, s, t)
        if best is None or e < best[0]: best = (e, R, s, t)
_, R, s, t = best
R, s, t = icp(R, s, t, 15, False)
R, s, t = icp(R, s, t, 15, False)
al = co @ R.T * s + t
scan.data.vertices.foreach_set('co', al.ravel()); scan.data.update()
# distances from the scan to the source surface
d = np.array([src_bvh.find_nearest(Vector(p))[3] for p in al[::max(1, nv // 40000)]])
bb = al.max(0) - al.min(0); bs = src.max(0) - src.min(0)
nb = bmesh.new(); nb.from_mesh(scan.data); holes = sum(1 for e in nb.edges if e.is_boundary); nb.free()
res = dict(scan_verts=nv, scan_tris=sum(len(p.vertices) - 2 for p in scan.data.polygons), scale_factor_applied=round(float(s), 4),
           mean_mm=round(float(d.mean() * 1000), 2), p95_mm=round(float(np.percentile(d, 95) * 1000), 2), max_mm=round(float(d.max() * 1000), 1),
           size_scan_m=[round(float(v), 3) for v in bb], size_source_m=[round(float(v), 3) for v in bs], open_edges=holes)
print('COMPARE', json.dumps(res)); json.dump(res, open(OUTP + '_compare.json', 'w'), indent=1)
# side by side, same cameras: source in clay on the left, scan (with its photo texture) on the right
clay = bpy.data.materials.new('clay'); clay.use_nodes = True
clay.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.55, 0.52, 0.48, 1)
dog.data.materials.clear(); dog.data.materials.append(clay)
w = bpy.data.worlds.new('w'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs['Color'].default_value = (0.08, 0.08, 0.08, 1); sc.world = w
ld = bpy.data.lights.new('key', 'SUN'); ld.energy = 3.0; ld.angle = 0.2; lo = bpy.data.objects.new('key', ld); sc.collection.objects.link(lo); lo.rotation_euler = (0.8, 0.1, 0.6)
sc.render.engine = 'CYCLES'; sc.cycles.samples = 32; sc.cycles.use_denoising = True
try:
    bpy.context.preferences.addons['cycles'].preferences.compute_device_type = 'METAL'; sc.cycles.device = 'GPU'
except Exception: pass
sc.render.resolution_x, sc.render.resolution_y = 1000, 750
cd = bpy.data.cameras.new('cam'); cd.lens = 50; cam = bpy.data.objects.new('cam', cd); sc.collection.objects.link(cam); sc.camera = cam
tgt = Vector((0.03, 0, 0.45))
views = {'side': Vector((0.02, -3.4, 0.48)), 'threequarter': Vector((1.9, -1.9, 0.75))}
for name, loc in views.items():
    cam.location = loc; cam.rotation_euler = (tgt - loc).to_track_quat('-Z', 'Y').to_euler()
    for show, tag in ((dog, 'source'), (scan, 'scan')):
        for o in (dog, scan, sc.objects.get('nails')):
            if o: o.hide_render = (o is not show) and not (o.name == 'nails' and show is dog)
        sc.render.filepath = '%s_%s_%s.png' % (OUTP, name, tag); bpy.ops.render.render(write_still=True)
print('done')
