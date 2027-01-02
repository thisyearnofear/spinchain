// Bake the exact metaball cumulus silhouettes used by SpinChain's cloud ride
// into Cloudway's GPU-food CWM2 mesh packs.
import { writeFileSync } from 'node:fs';
import {
  BufferAttribute,
  BufferGeometry,
  Matrix4,
  MeshLambertMaterial,
  Vector3,
} from '/tmp/cloudbake/node_modules/three/build/three.module.js';
import { MarchingCubes } from '/tmp/cloudbake/node_modules/three/examples/jsm/objects/MarchingCubes.js';

function seeded(index) {
  const n = Math.sin(index * 127.1 + 311.7) * 43758.5453;
  return n - Math.floor(n);
}

const BALLS = [
  [0.23, 0.43, 0.5],
  [0.39, 0.43, 0.5],
  [0.56, 0.43, 0.5],
  [0.73, 0.43, 0.5],
  [0.32, 0.58, 0.5],
  [0.5, 0.66, 0.5],
  [0.67, 0.57, 0.5],
  [0.43, 0.46, 0.36],
  [0.57, 0.46, 0.65],
];

function buildCloudGeometry(resolution, seedBase) {
  const mc = new MarchingCubes(resolution, new MeshLambertMaterial(), false, false, 20000);
  mc.isolation = 70;
  BALLS.forEach((b, i) => {
    mc.addBall(
      b[0] + (seeded(seedBase + i * 3) - 0.5) * 0.04,
      b[1] + (seeded(seedBase + i * 5) - 0.5) * 0.04,
      b[2] + (seeded(seedBase + i * 7) - 0.5) * 0.04,
      0.6,
      12,
    );
  });
  mc.update();
  const src = mc.geometry;
  const pos = src.getAttribute('position');
  const nor = src.getAttribute('normal');
  const count = src.drawRange.count;
  const geo = new BufferGeometry();
  geo.setAttribute('position', new BufferAttribute(pos.array.slice(0, count * 3), 3));
  geo.setAttribute('normal', new BufferAttribute(nor.array.slice(0, count * 3), 3));
  geo.computeBoundingBox();
  const bb = geo.boundingBox;
  const c = bb.getCenter(new Vector3());
  const s = bb.getSize(new Vector3());
  const m4 = new Matrix4();
  m4.makeScale(2 / Math.max(s.x, 1e-6), 2 / Math.max(s.y, 1e-6), 2 / Math.max(s.z, 1e-6));
  m4.setPosition(-c.x * (2 / s.x), -c.y * (2 / s.y), -c.z * (2 / s.z));
  geo.applyMatrix4(m4);
  geo.computeBoundingSphere();
  return geo;
}

function weldAndSmooth(geo) {
  const pos = geo.getAttribute('position').array;
  const map = new Map();
  const verts = [];
  const indices = [];
  for (let i = 0; i < pos.length / 3; i++) {
    const x = pos[i * 3], y = pos[i * 3 + 1], z = pos[i * 3 + 2];
    const key = `${x.toFixed(5)},${y.toFixed(5)},${z.toFixed(5)}`;
    let out = map.get(key);
    if (out === undefined) {
      out = verts.length / 3;
      map.set(key, out);
      verts.push(x, y, z);
    }
    indices.push(out);
  }
  const welded = new BufferGeometry();
  welded.setAttribute('position', new BufferAttribute(new Float32Array(verts), 3));
  welded.setIndex(indices);
  welded.computeVertexNormals();
  welded.computeBoundingSphere();
  return welded;
}

function writePack(path, geo) {
  const pos = geo.getAttribute('position').array;
  const nor = geo.getAttribute('normal').array;
  const vc = pos.length / 3;
  const indices = geo.index ? new Uint32Array(geo.index.array) : new Uint32Array(vc);
  if (!geo.index) for (let i = 0; i < vc; i++) indices[i] = i;
  const ic = indices.length;
  const header = Buffer.alloc(48);
  header.write('CWM2', 0, 'ascii');
  header.writeUInt32LE(vc, 4);
  header.writeUInt32LE(ic, 8);
  header.writeUInt32LE(1, 12);
  header.writeFloatLE(1, 16);
  header.writeFloatLE(1, 20);
  // centered already; remaining center/reserved fields stay zero
  const posbuf = Buffer.from(pos.buffer, pos.byteOffset, pos.byteLength);
  const norbuf = Buffer.from(nor.buffer, nor.byteOffset, nor.byteLength);
  const idxbuf = Buffer.from(indices.buffer, indices.byteOffset, indices.byteLength);
  writeFileSync(path, Buffer.concat([header, idxbuf, norbuf, posbuf]));
  console.log(path, 'verts', vc, 'tris', ic / 3, 'bytes', 48 + idxbuf.length + norbuf.length + posbuf.length);
}

const tower = buildCloudGeometry(40, 11);
const sea = buildCloudGeometry(32, 31);
const island = buildCloudGeometry(32, 71);
writePack('cloud-tower.cwm', weldAndSmooth(tower));
writePack('cloud-sea.cwm', weldAndSmooth(sea));
writePack('cloud-island.cwm', weldAndSmooth(island));
