// Bakes the Sunweaver bicycle into world/bike.cwm (CWM2, one static frame).
// A purpose-built instrument bicycle — simple tube and ring objects, no
// sculpted art: two tyred hoops with brass rims, silver/gold spokes, a mint
// diamond frame, fork, bars, saddle post and a pearl lamp.
//
// All points: x lateral, y up, z forward. Wheel centres z=±0.58 to match
// the rider's reach and the crank's bottom bracket at z=0.086.
// Vertex colours are paint: spokes are marked r<0 (-1 silver, -2 gold
// accent) so the vertex shader can spin them with travel.

import { writeFileSync } from "node:fs";

const vertices = [];
const indices = [];

const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const cross = (a, b) => [
  a[1] * b[2] - a[2] * b[1],
  a[2] * b[0] - a[0] * b[2],
  a[0] * b[1] - a[1] * b[0],
];
const unit = (a) => {
  const l = Math.hypot(a[0], a[1], a[2]) || 1;
  return [a[0] / l, a[1] / l, a[2] / l];
};

// An open tube from a to b: two rings of `sides` verts (ends uncapped),
// with per-vertex radial normals.
function tube(a, b, r, paint, sides = 8) {
  const axis = unit(sub(b, a));
  const u = unit(cross(axis, Math.abs(axis[0]) > 0.88 ? [0, 1, 0] : [1, 0, 0]));
  const v = cross(axis, u);
  const root = vertices.length;
  for (const p of [a, b]) {
    for (let j = 0; j < sides; j++) {
      const t = (j * 2 * Math.PI) / sides;
      const n = u.map((x, k) => x * Math.cos(t) + v[k] * Math.sin(t));
      vertices.push({ p: p.map((x, k) => x + r * n[k]), n, c: paint });
    }
  }
  for (let j = 0; j < sides; j++) {
    const q = root + j;
    const w = root + ((j + 1) % sides);
    indices.push(q, w, q + sides, w, w + sides, q + sides);
  }
}

// A continuous torus in the y/z plane (wheel plane faces x).
function hoop(z, R, r, c) {
  const root = vertices.length;
  for (let i = 0; i < 64; i++) {
    const t = (i * Math.PI) / 32;
    for (let j = 0; j < 8; j++) {
      const a = (j * Math.PI) / 4;
      const n = [Math.sin(a), Math.cos(a) * Math.cos(t), Math.cos(a) * Math.sin(t)];
      vertices.push({
        p: [r * n[0], R * Math.cos(t) + r * n[1], z + R * Math.sin(t) + r * n[2]],
        n,
        c,
      });
      const q = root + i * 8 + j;
      const w = root + ((i + 1) % 64) * 8 + j;
      const u = root + i * 8 + ((j + 1) % 8);
      const v = root + ((i + 1) % 64) * 8 + ((j + 1) % 8);
      indices.push(q, w, u, w, v, u);
    }
  }
}

const ink = [0.025, 0.041, 0.093];
const mint = [0.13, 0.81, 0.76];
const gold = [1.0, 0.65, 0.17];
const cream = [1.0, 0.9, 0.66];
const red = [0.93, 0.17, 0.073];
const silver = [-1.0, 0, 0]; // spoke marker: warm silver
const goldSpoke = [-2.0, 0, 0]; // spoke marker: gold accent

// Wheels: ink tyre hoop, thin brass rim hoop, 10 spokes per wheel.
for (const z of [-0.58, 0.58]) {
  hoop(z, 0.398, 0.025, ink);
  hoop(z, 0.37, 0.011, gold);
  for (let i = 0; i < 10; i++) {
    const a = (i * Math.PI) / 5;
    const c = i % 5 === 4 ? goldSpoke : silver;
    tube(
      [0, 0.018 * Math.cos(a), z + 0.018 * Math.sin(a)],
      [0, 0.362 * Math.cos(a), z + 0.362 * Math.sin(a)],
      i % 5 === 4 ? 0.005 : 0.0039,
      c,
      5,
    );
  }
  // Hub axle through x, brass.
  tube([-0.061, 0, z], [0.061, 0, z], 0.033, gold);
}

// Diamond frame: bottom bracket, seat cluster, head tube, fork crown.
const bb = [0, -0.098, 0.086];
const seat = [0, 0.396, -0.16];
const head = [0, 0.46, 0.404];
const fork = [0, 0.275, 0.452];
tube(bb, seat, 0.022, mint); // seat tube
tube(bb, fork, 0.022, mint); // down tube
tube(seat, head, 0.019, gold); // top tube
tube(head, fork, 0.029, mint); // head tube
// Paired stays and fork blades.
for (const x of [-0.047, 0.047]) {
  tube([x, 0.01, -0.58], [x * 0.4, 0.37, -0.17], 0.012, mint); // seat stay
  tube([x, 0.01, -0.58], [x * 0.6, -0.09, 0.07], 0.012, mint); // chain stay
  tube([x, 0.01, 0.58], [x * 0.5, 0.25, 0.45], 0.016, mint); // fork blade
}

// Saddle post and saddle.
tube(seat, [0, 0.42, -0.17], 0.014, gold);
tube([0, 0.397, -0.25], [0, 0.406, -0.058], 0.035, ink);

// Headset rise, bars with red wrap and gold end grips, pearl lamp.
tube(head, [0, 0.48, 0.54], 0.017, gold);
tube([-0.15, 0.48, 0.54], [0.15, 0.48, 0.54], 0.017, red);
tube([-0.175, 0.48, 0.54], [-0.15, 0.48, 0.54], 0.019, gold);
tube([0.15, 0.48, 0.54], [0.175, 0.48, 0.54], 0.019, gold);
tube([0, 0.467, 0.53], [0, 0.467, 0.587], 0.038, cream); // lamp

// CWM2 pack: header 48B, u32 indices, normals, positions, colours.
const vc = vertices.length;
const ic = indices.length;
const data = Buffer.alloc(48 + 4 * ic + vc * 36);
let o = 0;
data.writeUInt32LE(0x324d5743, 0);
data.writeUInt32LE(vc, 4);
data.writeUInt32LE(ic, 8);
data.writeUInt32LE(1, 12); // frameCount
data.writeFloatLE(1.0, 16);
data.writeFloatLE(1.0, 20);
o = 48;
for (const idx of indices) { data.writeUInt32LE(idx, o); o += 4; }
for (const vx of vertices) { for (const c of vx.n) { data.writeFloatLE(c, o); o += 4; } }
for (const vx of vertices) { for (const c of vx.p) { data.writeFloatLE(c, o); o += 4; } }
for (const vx of vertices) { for (const c of vx.c) { data.writeFloatLE(c, o); o += 4; } }

for (const vx of vertices) {
  for (const c of [...vx.p, ...vx.n]) {
    if (!Number.isFinite(c)) throw new Error("non-finite vertex data");
  }
}
if (o !== data.length) throw new Error(`pack mismatch ${o} != ${data.length}`);

writeFileSync(new URL("../world/bike.cwm", import.meta.url), data);
console.log(`bike.cwm: ${vc} verts, ${ic / 3} tris, ${data.length} bytes`);
