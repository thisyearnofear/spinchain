// Bakes the rider's cloak into world/cloak.cwm (CWM2, one static frame).
// The sheet is authored in rider-local space so it can share the rider's
// transform exactly: u across the shoulders, v collar -> hem, cut as part
// of a circle so the hem is twice the collar width (which is what makes
// cloth fold). Waves are NOT baked: the mesh shader animates the sheet
// from the song clock. Vertex colors carry (u, v, 0) for the shader.
//
// Written from scratch for Dawn Chorus. The method (a cloth sheet on a
// cyclist, waves running collar to hem) was inspired by a public write-up;
// no code or assets from that project are used or adapted here.

import { writeFileSync } from "node:fs";

const NU = 18; // across the shoulders
const NV = 26; // collar -> hem

// Rest drape in rider-local units (rider mesh is ~±0.74 tall, faces +z,
// so the back is -z). Collar pinned at the shoulders; hem reaches the
// upper legs and streams slightly back even at rest.
function sheetPoint(u, v) {
  // The collar spans the shoulders (back surface z -0.25 at y 0.3, width
  // 0.55) and the sheet follows the rider's back profile down past the
  // saddle before streaming free: pinned cloth, not a floating shell.
  // Hem width is twice the collar width — the circle-cut that makes folds.
  const width = 0.56 * (1 + v * 0.9);
  const x = (u - 0.5) * width;
  // Centreline tracks the back: shoulders y 0.34 z -0.27, mid back
  // y 0.05 z -0.44, past the saddle y -0.25 z -0.55, then streams.
  let y, zCen;
  // A short cloak: collar at the shoulders, hem at mid-thigh so the
  // pedalling lower legs, pedals and wheels stay visible — the pedalling
  // is the beat read and must never be covered.
  if (v < 0.55) {
    const t = v / 0.55;
    y = 0.40 - 0.40 * t;
    zCen = -0.32 - 0.22 * t - 0.06 * Math.sin(t * Math.PI);
  } else {
    const t = (v - 0.55) / 0.45;
    y = 0.0 - 0.12 * t;
    zCen = -0.54 - 0.30 * t;
  }
  // Circle-cut cloth drapes into pleats: a few cosine folds across u whose
  // depth grows toward the hem give the sheet its permanent fold structure
  // (the travelling waves then move them). Edges curl toward the camera and
  // the hem scallops so it never reads as a ruler line.
  const pleats = Math.cos(u * Math.PI * 7) * 0.030 * v + Math.cos(u * Math.PI * 3 + 1.3) * 0.022 * v;
  const curl = 0.09 * (u - 0.5) * (u - 0.5) * 4 * (0.3 + 0.7 * v);
  const scallop = v > 0.7 ? 0.05 * Math.sin(u * Math.PI * 5 + 0.7) * (v - 0.7) / 0.3 : 0;
  const z = zCen + curl * 0.4 + scallop * 0.3 + pleats;
  return [x, y - scallop * 0.5 + pleats * 0.35, z];
}

const verts = [];
for (let j = 0; j < NV; j++) {
  for (let i = 0; i < NU; i++) {
    const u = i / (NU - 1);
    const v = j / (NV - 1);
    verts.push({ u, v, p: sheetPoint(u, v) });
  }
}

// Numeric normals from grid neighbours.
function sub(a, b) { return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]; }
function cross(a, b) {
  return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
}
function norm(a) {
  const l = Math.hypot(a[0], a[1], a[2]) || 1;
  return [a[0] / l, a[1] / l, a[2] / l];
}
const at = (i, j) => verts[Math.max(0, Math.min(NV - 1, j)) * NU + Math.max(0, Math.min(NU - 1, i))].p;
for (let j = 0; j < NV; j++) {
  for (let i = 0; i < NU; i++) {
    const du = sub(at(i + 1, j), at(i - 1, j));
    const dv = sub(at(i, j + 1), at(i, j - 1));
    // Oriented toward the camera side (-z) at rest.
    let n = norm(cross(dv, du));
    if (n[2] > 0) n = [-n[0], -n[1], -n[2]];
    verts[j * NU + i].n = n;
  }
}

// Two triangles per quad.
const indices = [];
for (let j = 0; j < NV - 1; j++) {
  for (let i = 0; i < NU - 1; i++) {
    const a = j * NU + i;
    const b = a + 1;
    const c = a + NU;
    const d = c + 1;
    indices.push(a, c, b, b, c, d);
  }
}

const vc = verts.length;
const ic = indices.length;
const fc = 1;
const head = new ArrayBuffer(48);
const hv = new DataView(head);
hv.setUint32(0, 0x324d5743, true); // CWM2
hv.setUint32(4, vc, true);
hv.setUint32(8, ic, true);
hv.setUint32(12, fc, true);
hv.setFloat32(16, 1.0, true);
hv.setFloat32(20, 1.0, true);

const body = new ArrayBuffer(ic * 4 + vc * 12 + fc * vc * 12 + vc * 12);
const bv = new DataView(body);
let o = 0;
for (const idx of indices) { bv.setUint32(o, idx, true); o += 4; }
for (const vx of verts) { for (const c of vx.n) { bv.setFloat32(o, c, true); o += 4; } }
for (const vx of verts) { for (const c of vx.p) { bv.setFloat32(o, c, true); o += 4; } }
for (const vx of verts) {
  bv.setFloat32(o, vx.u, true); o += 4;
  bv.setFloat32(o, vx.v, true); o += 4;
  bv.setFloat32(o, 0, true); o += 4;
}

writeFileSync("world/cloak.cwm", Buffer.concat([Buffer.from(head), Buffer.from(body)]));
console.log(`cloak.cwm: ${vc} verts, ${ic / 3} tris, ${48 + body.byteLength} bytes`);
