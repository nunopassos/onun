# Blender -b -P measure.py -- model.glb withers_model_units target_m
import bpy, sys, json, numpy as np
a = sys.argv[sys.argv.index("--")+1:]; path, wm, tgt = a[0], float(a[1]), float(a[2]); s = tgt/wm
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path)
dg = bpy.context.evaluated_depsgraph_get(); P=[]
for o in bpy.context.scene.objects:
    if o.type=='MESH':
        m=o.evaluated_get(dg).to_mesh(); c=np.empty(len(m.vertices)*3,np.float32); m.vertices.foreach_get('co',c)
        c=c.reshape(-1,3); M=np.array(o.matrix_world); P.append(c@M[:3,:3].T+M[:3,3])
P=np.concatenate(P)*s; P[:,2]-=P[:,2].min()
W=tgt; z=P[:,2]; y=P[:,1]; x=P[:,0]-np.median(P[:,0])
band=(z>0.55*W)&(z<0.75*W)
shoulder=y[band].min()
lat=band&(np.abs(x)>0.035*W/0.58)
buttock=y[lat].max()
nose=y.min()
# tail base: rearmost point of the top line before it drops below 85% of withers
top=[]; ys=np.linspace(y.min(),y.max(),200)
for i in range(199):
    sel=(y>=ys[i])&(y<ys[i+1]); top.append(z[sel].max() if sel.any() else 0)
top=np.array(top); mid=(ys[:-1]+ys[1:])/2
back=(mid>shoulder)
# rear of croup: last slice whose top is within 8 cm... use biggest downward step after back
idx=[i for i in range(199) if back[i] and top[i]>0.85*W]
tailbase=mid[max(idx)] if idx else None
print("M"+json.dumps(dict(scale=s,height_total=float(z.max()),length_total=float(y.max()-y.min()),width=float(P[:,0].max()-P[:,0].min()),
 point_of_shoulder=float(shoulder),point_of_buttock=float(buttock),nose=float(nose),tail_base=float(tailbase),
 body_length=float(buttock-shoulder),ratio=float((buttock-shoulder)/W),nose_to_tailbase=float(tailbase-nose))))
# loose parts
import bmesh
for o in bpy.context.scene.objects:
    if o.type!='MESH': continue
    bm=bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    seen=np.zeros(len(bm.verts),bool); comps=[]
    for v0 in bm.verts:
        if seen[v0.index]: continue
        st=[v0]; seen[v0.index]=True; n=0
        while st:
            v=st.pop(); n+=1
            for e in v.link_edges:
                w=e.other_vert(v)
                if not seen[w.index]: seen[w.index]=True; st.append(w)
        comps.append(n)
    comps.sort(reverse=True)
    bnd=sum(1 for e in bm.edges if e.is_boundary)
    print("C"+json.dumps(dict(parts=len(comps),sizes=comps[:8],boundary_edges=bnd)))
