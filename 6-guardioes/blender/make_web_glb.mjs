import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { weld, simplify, textureCompress, prune, dedup, clearNodeTransform, getBounds } from '@gltf-transform/functions';
import { MeshoptSimplifier } from 'meshoptimizer';
import sharp from 'sharp';
const [inp, out, scale, targetTris, normalSize] = process.argv.slice(2);
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
const doc = await io.read(inp);
const root = doc.getRoot();
for (const a of root.listAnimations()) a.dispose();
for (const s of root.listSkins()) s.dispose();
const prim = root.listMeshes()[0].listPrimitives()[0];
for (const s of ['JOINTS_0','WEIGHTS_0']) if (prim.getAttribute(s)) prim.setAttribute(s, null);
const tris0 = prim.getIndices().getCount()/3;
await MeshoptSimplifier.ready;
await doc.transform(weld(), simplify({ simplifier: MeshoptSimplifier, ratio: Number(targetTris)/tris0, error: 0.01, lockBorder: false }));
// bake transform: scale, rotate so the dog faces +X (glTF +Z -> +X: +90 deg about Y)
const s = Number(scale), h = Math.SQRT1_2;
for (const node of root.listNodes()) {
  if (!node.getMesh()) { continue; }
  node.setScale([s,s,s]).setRotation([0, h, 0, h]).setTranslation([0,0,0]);
  node.setParent?.(null);
}
// make the mesh node a direct child of the scene and bake
const scene = root.listScenes()[0];
const meshNode = root.listNodes().find(n => n.getMesh());
for (const c of scene.listChildren()) if (c !== meshNode) scene.removeChild(c);
for (const n of root.listNodes()) if (n !== meshNode) { n.removeChild?.(meshNode); }
scene.addChild(meshNode);
clearNodeTransform(meshNode);
for (const n of root.listNodes()) if (n !== meshNode) n.dispose();
// feet on y=0, centre x/z
const b = getBounds(scene);
const pos = prim.getAttribute('POSITION'); const arr = pos.getArray();
const cx=(b.min[0]+b.max[0])/2, cz=(b.min[2]+b.max[2])/2;
for (let i=0;i<arr.length;i+=3){ arr[i]-=cx; arr[i+1]-=b.min[1]; arr[i+2]-=cz; }
pos.setArray(arr);
// textures: drop metallic-roughness, keep base colour (1024 jpeg) and normal (if asked)
const mat = prim.getMaterial();
const mr = mat.getMetallicRoughnessTexture(); mat.setMetallicRoughnessTexture(null); mat.setMetallicFactor(0).setRoughnessFactor(0.85);
if (normalSize === '0') mat.setNormalTexture(null);
await doc.transform(prune(), dedup(),
  textureCompress({ encoder: sharp, targetFormat: 'jpeg', resize: [2048,2048], quality: 82, slots: /baseColor/ }),
  textureCompress({ encoder: sharp, targetFormat: 'jpeg', resize: [Number(normalSize)||1024, Number(normalSize)||1024], quality: 85, slots: /normal/ }));
for (const e of root.listExtensionsUsed()) if (/meshopt|draco|quantiz/i.test(e.extensionName)) e.dispose();
await io.write(out, doc);
const b2 = getBounds(scene);
console.log(out, 'tris', prim.getIndices().getCount()/3, 'bounds', b2.min.map(v=>v.toFixed(3)), b2.max.map(v=>v.toFixed(3)));
