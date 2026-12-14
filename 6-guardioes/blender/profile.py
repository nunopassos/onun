# Usage: Blender -b -P profile.py -- model.glb out.png
import bpy, sys, json
from mathutils import Vector
argv = sys.argv[sys.argv.index("--")+1:]
path, out = argv[0], argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=path)
dg = bpy.context.evaluated_depsgraph_get()
pts = []
for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        e = o.evaluated_get(dg); m = e.to_mesh()
        pts += [o.matrix_world @ v.co for v in m.vertices]
xs=[p.x for p in pts]; ys=[p.y for p in pts]; zs=[p.z for p in pts]
info = dict(n=len(pts), x=(min(xs),max(xs)), y=(min(ys),max(ys)), z=(min(zs),max(zs)))
# side profile: top z per 2% slice along Y; also bottom
y0,y1=min(ys),max(ys); N=50
top=[-9]*N; cnt=[0]*N
for p in pts:
    i=min(N-1,int((p.y-y0)/(y1-y0)*N)); cnt[i]+=1
    if p.z>top[i]: top[i]=p.z
info['profile']=[(round(y0+(i+.5)*(y1-y0)/N,3), round(top[i],3), cnt[i]) for i in range(N)]
# ground footprint: points below 3cm
low=[p for p in pts if p.z < min(zs)+0.03]
info['low_y']=sorted(set(round(p.y,2) for p in low))
info['anims']=[a.name for a in bpy.data.actions]
info['frames']=[ (a.name, tuple(a.frame_range)) for a in bpy.data.actions]
info['objects']=[(o.name,o.type) for o in bpy.context.scene.objects]
print("JSON"+json.dumps(info))
# quick side render
sc=bpy.context.scene; sc.render.engine='BLENDER_EEVEE_NEXT' if 'BLENDER_EEVEE_NEXT' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE'
cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera=cam
cam.data.type='ORTHO'; cam.data.ortho_scale=max(y1-y0,max(zs))*1.15
cam.location=(5,(y0+y1)/2,max(zs)/2); cam.rotation_euler=(1.5708,0,1.5708)
sun=bpy.data.objects.new('sun',bpy.data.lights.new('sun','SUN')); sun.data.energy=3; sun.rotation_euler=(0.8,0,1.2); sc.collection.objects.link(sun)
w=bpy.data.worlds.new('w'); w.color=(0.5,0.5,0.5); sc.world=w
sc.render.resolution_x=1200; sc.render.resolution_y=900; sc.render.filepath=out
bpy.ops.render.render(write_still=True)
