// Straighten spine + head of Transmontano v4 and mirror the photographed left side (+x) onto the right.
// glTF coords: x lateral (+x = dog's left), y up, z forward (head at +z).
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
const [inp, out, phiArg, headDxArg] = process.argv.slice(2);
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
const doc = await io.read(inp);
const prim = doc.getRoot().listMeshes()[0].listPrimitives()[0];
const P = prim.getAttribute('POSITION').getArray().slice();
const N = prim.getAttribute('NORMAL').getArray().slice();
const UV = prim.getAttribute('TEXCOORD_0').getArray();
const I = prim.getIndices().getArray();
const n = P.length / 3;
// spine x per z (measured), smoothed
const spine = [[-0.40,-0.025],[-0.38,-0.018],[-0.34,-0.024],[-0.30,-0.030],[-0.26,-0.036],[-0.22,-0.049],[-0.18,-0.063],[-0.14,-0.072],[-0.10,-0.078],[-0.06,-0.087],[-0.02,-0.089],[0.02,-0.091],[0.06,-0.094],[0.10,-0.093],[0.14,-0.093],[0.18,-0.088],[0.22,-0.072],[0.26,-0.057],[0.28,-0.050]];
function m(z){ if(z<=spine[0][0]) return spine[0][1]; for(let k=1;k<spine.length;k++){ if(z<=spine[k][0]){const [z0,x0]=spine[k-1],[z1,x1]=spine[k]; return x0+(x1-x0)*(z-z0)/(z1-z0);} } return spine[spine.length-1][1]; }
const ss=(a,b,t)=>{t=Math.min(1,Math.max(0,(t-a)/(b-a)));return t*t*(3-2*t);};
// 1. shear: centre spine on x=0
for(let i=0;i<n;i++){ P[3*i] -= m(P[3*i+2]); }
// 2. head yaw around pivot (0, *, zp), weighted
const zp=0.27;
const weight=(y,z)=>ss(zp-0.03,zp+0.09,z)*ss(0.30,0.42,y);
function rotated(phi, i){ const x=P[3*i], y=P[3*i+1], z=P[3*i+2]; const w=weight(y,z); const a=phi*w; const c=Math.cos(a), s=Math.sin(a); const dz=z-zp; return [x*c+dz*s, y, -x*s+dz*c+zp, a]; }
let phi = phiArg!==undefined && phiArg!=='auto' ? parseFloat(phiArg)*Math.PI/180 : null;
if(phi===null){ let best=-9, bphi=0; for(let d=-90; d<=10; d+=1){ const ph=d*Math.PI/180; let mz=-9; for(let i=0;i<n;i+=7){ if(P[3*i+1]<0.42||P[3*i+2]<0.30) continue; const r=rotated(ph,i); if(r[2]>mz) mz=r[2]; } if(mz>best){best=mz;bphi=ph;} } phi=bphi; }
console.log('phi deg', (phi*180/Math.PI).toFixed(1));
for(let i=0;i<n;i++){ const r=rotated(phi,i); P[3*i]=r[0]; P[3*i+2]=r[2]; const c=Math.cos(r[3]), s=Math.sin(r[3]); const nx=N[3*i], nz=N[3*i+2]; N[3*i]=nx*c+nz*s; N[3*i+2]=-nx*s+nz*c; }
// head centring: nose tip x and skull x
let tipz=-9, tipx=0; const sk=[]; for(let i=0;i<n;i++){ const y=P[3*i+1], z=P[3*i+2]; if(y>0.40&&z>tipz){tipz=z;tipx=P[3*i];} if(z>0.36&&y>0.60) sk.push(P[3*i]); }
sk.sort((a,b)=>a-b); console.log('nose tip', tipx.toFixed(3), tipz.toFixed(3), 'skull x range', sk[0].toFixed(3), sk[sk.length-1].toFixed(3), 'mid', ((sk[0]+sk[sk.length-1])/2).toFixed(3));
const hdx = headDxArg!==undefined ? parseFloat(headDxArg) : 0;
if(hdx) for(let i=0;i<n;i++){ P[3*i] += hdx*weight(P[3*i+1], P[3*i+2]); }
// 2b. hide the grey stripe on the mirror line: verts with 0<=x<W take the UV of the surface point just outside the band
const W=parseFloat(process.env.BAND||"0.022"); const UVm=UV.slice();
{ const cell=0.01, grid=new Map(); const key=(a,b,c)=>a+","+b+","+c;
  for(let i=0;i<n;i++){ const x=P[3*i]; if(x<W||x>W+0.06) continue; const k=key(Math.floor(x/cell),Math.floor(P[3*i+1]/cell),Math.floor(P[3*i+2]/cell)); (grid.get(k)||grid.set(k,[]).get(k)).push(i); }
  let fixed=0;
  for(let i=0;i<n;i++){ const x=P[3*i], y=P[3*i+1], z=P[3*i+2]; if(x<0||x>=W) continue; if(z>0.30) continue; if(y>0.19&&z<-0.40) continue;
    const tx=W+(W-x)+0.004; let best=1e9,bi=-1; const cx=Math.floor(tx/cell),cy=Math.floor(y/cell),cz=Math.floor(z/cell);
    for(let a=-1;a<=1;a++)for(let b=-2;b<=2;b++)for(let c=-1;c<=1;c++){ const L=grid.get(key(cx+a,cy+b,cz+c)); if(!L) continue; for(const j of L){ const d=(P[3*j]-tx)**2+(P[3*j+1]-y)**2+(P[3*j+2]-z)**2; if(d<best){best=d;bi=j;} } }
    if(bi>=0){ UVm[2*i]=UV[2*bi]; UVm[2*i+1]=UV[2*bi+1]; fixed++; } }
  console.log("stripe band verts re-textured", fixed); }
// 3. mirror the +x half
const tail=(x,y,z)=> y>0.19 && z< -0.40 && x>-0.01;
const newP=[], newN=[], newUV=[], newI=[]; const map=new Int32Array(n).fill(-1); const mmap=new Int32Array(n).fill(-1);
function add(i, mir){ const tbl=mir?mmap:map; if(tbl[i]>=0) return tbl[i]; let x=P[3*i]; let nx=N[3*i], ny=N[3*i+1], nz=N[3*i+2]; if(x<=0.0015){ x=0; const l=Math.hypot(ny,nz)||1; nx=0; ny/=l; nz/=l; } const id=newP.length/3; newP.push(mir?-x:x, P[3*i+1], P[3*i+2]); newN.push(mir?-nx:nx, ny, nz); newUV.push(UVm[2*i], UVm[2*i+1]); tbl[i]=id; return id; }
let kept=0, mirrored=0, tailKeptNeg=0, finDropped=0; const FIN=parseFloat(process.env.FIN||"0.8");
for(let t=0;t<I.length;t+=3){ const a=I[t],b=I[t+1],c=I[t+2]; const cx=(P[3*a]+P[3*b]+P[3*c])/3, cy=(P[3*a+1]+P[3*b+1]+P[3*c+1])/3, cz=(P[3*a+2]+P[3*b+2]+P[3*c+2])/3;
  const isTail=tail(cx,cy,cz);
  if(cz< -0.26 && cy>0.30 && Math.abs(cx)<0.07 && !isTail){ const ux=P[3*b]-P[3*a],uy=P[3*b+1]-P[3*a+1],uz=P[3*b+2]-P[3*a+2],vx=P[3*c]-P[3*a],vy=P[3*c+1]-P[3*a+1],vz=P[3*c+2]-P[3*a+2]; const fx=uy*vz-uz*vy, fy=uz*vx-ux*vz, fz=ux*vy-uy*vx; const l=Math.hypot(fx,fy,fz)||1; if(Math.abs(fx)/l>FIN){ finDropped++; continue; } }
  const mx=Math.max(P[3*a],P[3*b],P[3*c]); if(mx>=0 && !(isTail && cx<0)){ newI.push(add(a,false),add(b,false),add(c,false)); kept++; if(!isTail){ newI.push(add(a,true),add(c,true),add(b,true)); mirrored++; } }
  else if(isTail){ // keep tail parts that dip below x=0 unclamped
    const ids=[a,b,c].map(i=>{ const id=newP.length/3; newP.push(P[3*i],P[3*i+1],P[3*i+2]); newN.push(N[3*i],N[3*i+1],N[3*i+2]); newUV.push(UV[2*i],UV[2*i+1]); return id;}); newI.push(...ids); tailKeptNeg++; }
}
console.log({finDropped, kept, mirrored, tailKeptNeg, verts:newP.length/3});
prim.getAttribute('POSITION').setArray(new Float32Array(newP));
prim.getAttribute('NORMAL').setArray(new Float32Array(newN));
prim.getAttribute('TEXCOORD_0').setArray(new Float32Array(newUV));
prim.getIndices().setArray(new Uint32Array(newI));
for (const s of ['JOINTS_0','WEIGHTS_0','COLOR_0','TANGENT']) if (prim.getAttribute(s)) prim.setAttribute(s,null);
await io.write(out, doc);
