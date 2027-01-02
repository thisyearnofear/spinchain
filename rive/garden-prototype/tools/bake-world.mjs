// Bakes the dimensional Enchanted Garden prototype into CWM2 mesh packs.
// Everything is deterministic procedural geometry authored for this scene:
// no imported models, bitmaps or reference assets. Coordinates use x lateral,
// y up and z forward; the camera sits at the origin looking down +z.

import { writeFileSync } from "node:fs";

const TAU = Math.PI * 2;
const clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const mix = (a, b, t) => a + (b - a) * t;
const mix3 = (a, b, t) => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [
  a[1] * b[2] - a[2] * b[1],
  a[2] * b[0] - a[0] * b[2],
  a[0] * b[1] - a[1] * b[0],
];
const len = (a) => Math.hypot(a[0], a[1], a[2]);
const unit = (a) => {
  const l = len(a) || 1;
  return [a[0] / l, a[1] / l, a[2] / l];
};
const bezier = (p0, p1, p2, p3, t) => {
  const u = 1 - t;
  return [
    p0[0] * u ** 3 + 3 * p1[0] * u * u * t + 3 * p2[0] * u * t * t + p3[0] * t ** 3,
    p0[1] * u ** 3 + 3 * p1[1] * u * u * t + 3 * p2[1] * u * t * t + p3[1] * t ** 3,
    p0[2] * u ** 3 + 3 * p1[2] * u * u * t + 3 * p2[2] * u * t * t + p3[2] * t ** 3,
  ];
};

function mulberry(seed) {
  let a = seed >>> 0;
  return () => {
    a |= 0;
    a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

class MeshBuilder {
  constructor() {
    this.vertices = [];
    this.indices = [];
  }
  vertex(p, n, c) {
    this.vertices.push({ p, n, c });
    return this.vertices.length - 1;
  }
  tri(a, b, c) {
    this.indices.push(a, b, c);
  }
  quad(a, b, c, d) {
    this.tri(a, b, c);
    this.tri(a, c, d);
  }
  quadAt(pa, pb, pc, pd, color, normal = null, doubleSided = false) {
    const n = normal || unit(cross(sub(pb, pa), sub(pd, pa)));
    const a = this.vertex(pa, n, color);
    const b = this.vertex(pb, n, color);
    const c = this.vertex(pc, n, color);
    const d = this.vertex(pd, n, color);
    this.quad(a, b, c, d);
    if (doubleSided) {
      const nn = mul(n, -1);
      const aa = this.vertex(pa, nn, color);
      const bb = this.vertex(pb, nn, color);
      const cc = this.vertex(pc, nn, color);
      const dd = this.vertex(pd, nn, color);
      this.quad(aa, dd, cc, bb);
    }
  }
  tube(a, b, radius, color, sides = 7, radiusB = radius) {
    const axis = unit(sub(b, a));
    let u = cross(axis, Math.abs(axis[1]) > 0.86 ? [1, 0, 0] : [0, 1, 0]);
    if (len(u) < 0.001) u = [1, 0, 0];
    u = unit(u);
    const v = cross(axis, u);
    const root = this.vertices.length;
    for (const [p, r] of [[a, radius], [b, radiusB]]) {
      for (let j = 0; j < sides; j++) {
        const t = (j * TAU) / sides;
        const n = add(mul(u, Math.cos(t)), mul(v, Math.sin(t)));
        this.vertex(add(p, mul(n, r)), n, color);
      }
    }
    for (let j = 0; j < sides; j++) {
      const q = root + j;
      const w = root + ((j + 1) % sides);
      this.indices.push(q, w, q + sides, w, w + sides, q + sides);
    }
  }
  tubeCurve(points, r0, r1, color, sides = 7) {
    for (let i = 0; i < points.length - 1; i++) {
      const t0 = i / (points.length - 1);
      const t1 = (i + 1) / (points.length - 1);
      this.tube(points[i], points[i + 1], mix(r0, r1, t0), color, sides, mix(r0, r1, t1));
    }
  }
  box(center, size, color, yaw = 0) {
    const [sx, sy, sz] = size.map((v) => v / 2);
    const ca = Math.cos(yaw), sa = Math.sin(yaw);
    const rot = (p) => [
      center[0] + p[0] * ca + p[2] * sa,
      center[1] + p[1],
      center[2] - p[0] * sa + p[2] * ca,
    ];
    const corners = [];
    for (const x of [-sx, sx]) for (const y of [-sy, sy]) for (const z of [-sz, sz]) corners.push(rot([x, y, z]));
    const idx = (x, y, z) => (x ? 4 : 0) + (y ? 2 : 0) + (z ? 1 : 0);
    const face = (ids, n) => {
      const root = ids.map((id) => this.vertex(corners[id], n, color));
      this.quad(root[0], root[1], root[2], root[3]);
    };
    face([idx(0,0,0),idx(0,0,1),idx(0,1,1),idx(0,1,0)], [-1,0,0]);
    face([idx(1,0,1),idx(1,0,0),idx(1,1,0),idx(1,1,1)], [1,0,0]);
    face([idx(0,0,0),idx(1,0,0),idx(1,0,1),idx(0,0,1)], [0,-1,0]);
    face([idx(0,1,1),idx(1,1,1),idx(1,1,0),idx(0,1,0)], [0,1,0]);
    face([idx(0,0,0),idx(0,1,0),idx(1,1,0),idx(1,0,0)], [0,0,-1]);
    face([idx(1,0,1),idx(1,1,1),idx(0,1,1),idx(0,0,1)], [0,0,1]);
  }
  ellipsoid(center, radii, color, segX = 12, segY = 8, deform = null) {
    const grid = [];
    for (let iy = 0; iy <= segY; iy++) {
      const v = iy / segY;
      const phi = -Math.PI / 2 + v * Math.PI;
      const row = [];
      for (let ix = 0; ix <= segX; ix++) {
        const u = ix / segX;
        const th = u * TAU;
        const n0 = [Math.cos(phi) * Math.cos(th), Math.sin(phi), Math.cos(phi) * Math.sin(th)];
        let p = [
          center[0] + n0[0] * radii[0],
          center[1] + n0[1] * radii[1],
          center[2] + n0[2] * radii[2],
        ];
        let n = unit([n0[0] / radii[0], n0[1] / radii[1], n0[2] / radii[2]]);
        if (deform) {
          const out = deform(p, n0, u, v);
          p = out.p || p;
          n = out.n || n;
        }
        row.push(this.vertex(p, n, typeof color === "function" ? color(p, n0, u, v) : color));
      }
      grid.push(row);
    }
    for (let iy = 0; iy < segY; iy++) {
      for (let ix = 0; ix < segX; ix++) {
        this.quad(grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix]);
      }
    }
  }
  write(path) {
    const vc = this.vertices.length;
    const ic = this.indices.length;
    const data = Buffer.alloc(48 + 4 * ic + vc * 36);
    data.writeUInt32LE(0x324d5743, 0);
    data.writeUInt32LE(vc, 4);
    data.writeUInt32LE(ic, 8);
    data.writeUInt32LE(1, 12);
    data.writeFloatLE(1, 16);
    data.writeFloatLE(1, 20);
    let o = 48;
    for (const idx of this.indices) { data.writeUInt32LE(idx, o); o += 4; }
    for (const vx of this.vertices) { for (const c of vx.n) { data.writeFloatLE(c, o); o += 4; } }
    for (const vx of this.vertices) { for (const c of vx.p) { data.writeFloatLE(c, o); o += 4; } }
    for (const vx of this.vertices) { for (const c of vx.c) { data.writeFloatLE(c, o); o += 4; } }
    writeFileSync(path, data);
    console.log(`${path}: ${vc} verts, ${ic / 3} tris, ${(data.length / 1024).toFixed(1)} KiB`);
  }
}

// -----------------------------------------------------------------------------
// Shared path and palette
// -----------------------------------------------------------------------------
const WATER_Y = -5.03;
const ROAD_Y = -4.94;
function roadFrame(z) {
  const x = 1.55 * Math.sin((z - 8) * 0.072) + 0.45 * Math.sin(z * 0.19);
  const dx = 1.55 * 0.072 * Math.cos((z - 8) * 0.072) + 0.45 * 0.19 * Math.cos(z * 0.19);
  const tangent = unit([dx, 0, 1]);
  const lateral = unit([1, 0, -dx]);
  return { center: [x, ROAD_Y, z], tangent, lateral, width: 3.0 + 0.22 * Math.sin(z * 0.13 + 1.2) };
}
const roadPoint = (z, side, y = 0) => {
  const f = roadFrame(z);
  return add(add(f.center, mul(f.lateral, side)), [0, y, 0]);
};

function ribbon(builder, points, widths, color, lift = 0, sides = true) {
  // A tapered strip following a curved spine; used for leaves and petals.
  for (let i = 0; i < points.length - 1; i++) {
    const p0 = points[i], p1 = points[i + 1];
    const d = unit(sub(p1, p0));
    let side = cross(d, [0, 1, 0]);
    if (len(side) < 0.05) side = [1, 0, 0];
    side = unit(side);
    const w0 = widths[i] / 2, w1 = widths[i + 1] / 2;
    const q = [
      add(p0, mul(side, -w0)),
      add(p0, mul(side, w0)),
      add(p1, mul(side, w1)),
      add(p1, mul(side, -w1)),
    ].map((p) => add(p, [0, lift, 0]));
    builder.quadAt(q[0], q[1], q[2], q[3], color, null, false);
  }
}

function leafBlade(builder, base, direction, length, width, color, curl = 0.24, seed = 1) {
  const rnd = mulberry(seed);
  const dir = unit(direction);
  const side = unit(cross(dir, Math.abs(dir[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0]));
  const points = [];
  const widths = [];
  for (let i = 0; i <= 3; i++) {
    const t = i / 3;
    const bend = curl * Math.sin(t * Math.PI) + (rnd() - 0.5) * 0.04;
    points.push(add(base, add(mul(dir, length * t), add(mul(side, bend * length * 0.16), [0, -length * 0.10 * t * t, 0]))));
    widths.push(width * Math.sin(Math.PI * clamp(t, 0.03, 0.98)) ** 0.65 + width * 0.05);
  }
  ribbon(builder, points, widths, color, 0, true);
}

function petal(builder, center, angle, scale, color, tilt = 0.65, seed = 1) {
  const rnd = mulberry(seed);
  const outward = [Math.cos(angle), 0, Math.sin(angle)];
  const up = [0, 1, 0];
  const tangent = unit(add(mul(outward, Math.cos(tilt)), mul(up, Math.sin(tilt))));
  const base = add(center, mul(outward, scale * 0.08));
  const pts = [];
  const widths = [];
  for (let i = 0; i <= 3; i++) {
    const t = i / 3;
    const cup = Math.sin(t * Math.PI) * scale * 0.16;
    pts.push(add(base, add(mul(tangent, scale * 0.68 * t), add(mul(outward, cup), [0, scale * 0.05 * t, 0]))));
    widths.push(scale * (0.24 + 0.32 * Math.sin(t * Math.PI)) * (0.86 + rnd() * 0.2));
  }
  ribbon(builder, pts, widths, color, 0, true);
}

function poppy(builder, flowerCenter, scale, seed, stemBuilder = null) {
  const rnd = mulberry(seed);
  if (stemBuilder) {
    const foot = [flowerCenter[0] + (rnd() - 0.5) * 0.1, WATER_Y + 0.08, flowerCenter[2] + (rnd() - 0.5) * 0.08];
    stemBuilder.tubeCurve([foot, mix3(foot, flowerCenter, 0.55), flowerCenter], scale * 0.055, scale * 0.025, [0.08, 0.24, 0.15], 5);
  }
  for (let i = 0; i < 6; i++) {
    const col = mix3([0.62, 0.035, 0.018], [1.0, 0.31, 0.12], 0.3 + rnd() * 0.6);
    petal(builder, flowerCenter, (i / 6) * TAU + (rnd() - 0.5) * 0.25, scale, col, 0.72 + rnd() * 0.2, seed * 13 + i);
  }
  builder.ellipsoid(flowerCenter, [scale * 0.11, scale * 0.08, scale * 0.11], [0.10, 0.035, 0.015], 8, 5);
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * TAU;
    const tip = add(flowerCenter, [Math.cos(a) * scale * 0.22, scale * 0.12, Math.sin(a) * scale * 0.22]);
    builder.tube(add(flowerCenter, [0, scale * 0.04, 0]), tip, scale * 0.012, [1.0, 0.82, 0.28], 4);
  }
}

function daisy(builder, center, scale, seed) {
  const rnd = mulberry(seed);
  for (let i = 0; i < 8; i++) {
    petal(builder, center, (i / 8) * TAU + rnd() * 0.08, scale, mix3([0.9, 0.88, 0.74], [1, 0.98, 0.88], rnd()), 0.95, seed + i);
  }
  builder.ellipsoid(add(center, [0, scale * 0.03, 0]), [scale * 0.16, scale * 0.09, scale * 0.16], [0.95, 0.58, 0.08], 8, 5);
}

// -----------------------------------------------------------------------------
// Road: real thickness, ivory/piano rows, kerbs, moss and chipped stone
// -----------------------------------------------------------------------------
function bakeRoad() {
  const b = new MeshBuilder();
  const rows = [];
  let z = 3.25;
  let row = 0;
  while (z < 86) {
    const nearT = clamp((z - 3.25) / 60);
    const dz = mix(0.52, 1.0, nearT);
    rows.push([z, Math.min(86, z + dz), row++]);
    z += dz;
  }

  // Deep underside and side faces, so the causeway has mass instead of being a decal.
  for (const [z0, z1] of rows) {
    for (const side of [-1, 1]) {
      const f0 = roadFrame(z0), f1 = roadFrame(z1);
      const edge0 = add(f0.center, mul(f0.lateral, side * f0.width * 0.5));
      const edge1 = add(f1.center, mul(f1.lateral, side * f1.width * 0.5));
      const low0 = add(edge0, [0, -0.42, 0]);
      const low1 = add(edge1, [0, -0.42, 0]);
      if (side < 0) b.quadAt(edge0, edge1, low1, low0, [0.055, 0.12, 0.12]);
      else b.quadAt(edge1, edge0, low0, low1, [0.055, 0.12, 0.12]);
    }
  }

  const rnd = mulberry(101);
  const ivoryA = [0.92, 0.70, 0.46];
  const ivoryB = [1.0, 0.88, 0.62];
  const violet = [0.31, 0.25, 0.38];
  for (const [z0, z1, i] of rows) {
    const gap = (z1 - z0) * 0.105;
    const ya = ROAD_Y + 0.035 + rnd() * 0.008;
    const yb = ROAD_Y + 0.035 + rnd() * 0.008;
    const f0 = roadFrame(z0 + gap), f1 = roadFrame(z1 - gap);
    const w0 = f0.width * 0.47, w1 = f1.width * 0.47;
    // Split into five uneven longitudinal pieces so the edges are handmade.
    const cuts = [-1, -0.54 + rnd() * 0.08, -0.14 + rnd() * 0.08, 0.22 + rnd() * 0.08, 0.62 + rnd() * 0.08, 1];
    for (let s = 0; s < 5; s++) {
      const u0 = cuts[s], u1 = cuts[s + 1];
      const shade = clamp(0.25 + 0.75 * (1 - (z0 - 3.25) / 82));
      let col = mix3(violet, mix3(ivoryA, ivoryB, rnd()), shade);
      col = mul(col, 0.88 + rnd() * 0.20);
      const p = (f, w, u, y) => add(add(f.center, mul(f.lateral, u * w)), [0, y - ROAD_Y, 0]);
      const q0 = p(f0, w0, u0, ya), q1 = p(f0, w0, u1, ya);
      const q2 = p(f1, w1, u1, yb), q3 = p(f1, w1, u0, yb);
      b.quadAt(q0, q1, q2, q3, col, [0, 1, 0]);
    }
    // Dark accidental strips inset from the left kerb on musical rows.
    if ([0, 1, 3, 4, 5].includes(i % 7)) {
      const p = (f, w, u, y) => add(add(f.center, mul(f.lateral, u * w)), [0, y - ROAD_Y, 0]);
      const y0 = ya + 0.014, y1 = yb + 0.014;
      const uA = -0.92, uB = -0.48 + 0.05 * Math.sin(i);
      const q0 = p(f0, w0, uA, y0), q1 = p(f0, w0, uB, y0);
      const q2 = p(f1, w1, uB, y1), q3 = p(f1, w1, uA, y1);
      b.quadAt(q0, q1, q2, q3, [0.035, 0.045, 0.12], [0, 1, 0]);
    }
    // Hairline shadow at the seam.
    const seamCol = [0.06, 0.045, 0.09];
    const fS = roadFrame(z1);
    const half = fS.width * 0.48;
    b.quadAt(
      add(fS.center, mul(fS.lateral, -half)),
      add(fS.center, mul(fS.lateral, half)),
      add(add(fS.center, mul(fS.lateral, half)), [0, 0.012, 0.035]),
      add(add(fS.center, mul(fS.lateral, -half)), [0, 0.012, 0.035]),
      seamCol,
      [0, 1, 0],
    );
  }

  // Bicycle contact patches and a soft cast shadow at the prototype's fixed
  // wheel z. They are subtle pigment geometry, but keep the rider grounded.
  {
    const f = roadFrame(8.5);
    for (const dz of [-0.90, 0.90]) {
      const q = roadFrame(8.5 + dz);
      const c = add(q.center, [0, 0.062, 0]);
      b.ellipsoid(c, [0.070, 0.008, 0.145], [0.25, 0.17, 0.20], 9, 4);
    }
    const shadowBase = add(f.center, [-0.18, 0.055, -0.20]);
    leafBlade(b, shadowBase, [-0.72, 0.01, -0.42], 0.88, 0.16, [0.24, 0.16, 0.19], 0.05, 9901);
  }

  // Canopy shadows and fallen blossom fragments physically tie the theatre
  // to the causeway. They are shallow, leaf-shaped ribbons a few millimetres
  // above the stones: real geometry, not a screen-space decal.
  for (let i = 0; i < 150; i++) {
    const z = 4.0 + Math.pow(rnd(), 0.86) * 36;
    const f = roadFrame(z);
    const lateral = (rnd() - 0.5) * f.width * 0.86;
    const centre = add(f.center, mul(f.lateral, lateral));
    centre[1] = ROAD_Y + 0.052 + rnd() * 0.006;
    const angle = rnd() * TAU;
    const dir = [Math.cos(angle) * 0.75, 0.015, Math.sin(angle) * 0.75];
    const length = 0.20 + rnd() * 0.46;
    const width = 0.07 + rnd() * 0.18;
    const shade = mix3([0.28, 0.19, 0.25], [0.22, 0.30, 0.22], rnd());
    leafBlade(b, centre, dir, length, width, shade, 0.05 + rnd() * 0.12, 9100 + i);
  }
  for (let i = 0; i < 64; i++) {
    const z = 4.0 + rnd() * 22;
    const f = roadFrame(z);
    const centre = add(f.center, mul(f.lateral, (rnd() - 0.5) * f.width * 0.92));
    centre[1] = ROAD_Y + 0.058 + rnd() * 0.005;
    const angle = rnd() * TAU;
    const col = mix3([0.55, 0.055, 0.025], [1.0, 0.30, 0.12], rnd());
    petal(b, centre, angle, 0.09 + rnd() * 0.055, col, 0.18 + rnd() * 0.25, 9400 + i);
  }

  // Kerb stones and moss beads following both true edges.
  for (let zK = 4; zK < 60; zK += 1.25) {
    for (const side of [-1, 1]) {
      const f = roadFrame(zK);
      const edge = add(f.center, mul(f.lateral, side * (f.width * 0.52)));
      const yaw = Math.atan2(f.tangent[0], f.tangent[2]);
      b.box(add(edge, [0, 0.05, 0]), [0.24, 0.15, 0.58], mix3([0.22, 0.19, 0.28], [0.48, 0.36, 0.31], rnd()), yaw);
      if (rnd() > 0.34) {
        b.ellipsoid(add(edge, [side * 0.08, 0.115, (rnd() - 0.5) * 0.3]), [0.16, 0.045, 0.22], [0.08, 0.34 + rnd() * 0.2, 0.19], 7, 4);
      }
    }
  }
  b.write("world/garden-road.cwm");
}

// -----------------------------------------------------------------------------
// Trees, bark and architecture
// -----------------------------------------------------------------------------
const canopyCenters = [];
const wisteriaAnchors = [];
function bakeTreesAndArchitecture() {
  const bark = new MeshBuilder();
  const arch = new MeshBuilder();
  const rnd = mulberry(212);
  const barkDark = [0.055, 0.12, 0.13];
  const barkMid = [0.12, 0.22, 0.19];
  const barkWarm = [0.28, 0.20, 0.13];

  function tree(z, side, scale, foreground = false) {
    const f = roadFrame(z);
    const base = add(f.center, mul(f.lateral, side * (f.width * 0.5 + (foreground ? 1.35 : 1.8 + rnd() * 0.7))));
    base[1] = WATER_Y + 0.06;
    const inward = -side;
    const h = (foreground ? 7.0 : 4.2 + rnd() * 1.7) * scale;
    const lean = inward * (foreground ? 2.8 + rnd() * 0.8 : 1.0 + rnd() * 1.2) * scale;
    const p0 = base;
    const p1 = add(base, [side * 0.35 * scale, h * 0.30, 0.25 * scale]);
    const p2 = add(base, [lean * 0.45, h * 0.67, -0.15 * scale]);
    const p3 = add(base, [lean, h, -0.45 * scale]);
    const pts = [];
    for (let i = 0; i <= 10; i++) pts.push(bezier(p0, p1, p2, p3, i / 10));
    bark.tubeCurve(pts, 0.33 * scale, 0.12 * scale, barkDark, 9);
    // Warm lit grain ribbons and cool shadow seams following the trunk.
    for (const off of [-0.06, 0.04]) {
      const gpts = pts.map((p, i) => add(p, [off * scale, 0.01 * i / 10, 0.025 * scale]));
      bark.tubeCurve(gpts, 0.035 * scale, 0.014 * scale, off < 0 ? barkWarm : barkMid, 4);
    }
    // Roots gripping the bank.
    for (let j = 0; j < 5; j++) {
      const a = (j / 5) * TAU + rnd() * 0.4;
      const end = add(base, [Math.cos(a) * 0.9 * scale, -0.04, Math.sin(a) * 0.65 * scale]);
      bark.tubeCurve([add(base, [0, 0.22 * scale, 0]), add(base, [Math.cos(a) * 0.35 * scale, 0.06, Math.sin(a) * 0.22 * scale]), end], 0.12 * scale, 0.035 * scale, barkDark, 6);
    }
    // Major inward branches. Their endpoints become canopy and wisteria anchors.
    const branchCount = foreground ? 5 : 3;
    for (let j = 0; j < branchCount; j++) {
      const t = 0.45 + j * 0.11 + rnd() * 0.05;
      const start = bezier(p0, p1, p2, p3, clamp(t, 0, 0.92));
      const reach = inward * (1.3 + rnd() * 1.8) * scale;
      const up = (0.6 + rnd() * 0.9) * scale;
      const end = add(start, [reach, up, (rnd() - 0.5) * 1.3 * scale]);
      const mid = add(start, [reach * 0.42, up * 0.75 + 0.35 * scale, (rnd() - 0.5) * 0.4]);
      const bp = [];
      for (let k = 0; k <= 6; k++) bp.push(bezier(start, mid, mid, end, k / 6));
      bark.tubeCurve(bp, 0.12 * scale, 0.025 * scale, barkDark, 6);
      canopyCenters.push({ p: end, scale: scale * (foreground ? 1.15 : 0.9), seed: Math.floor(z * 31 + j * 17 + side * 7), foreground });
      if (foreground || rnd() > 0.35) wisteriaAnchors.push({ p: mix3(start, end, 0.72 + rnd() * 0.2), scale, seed: Math.floor(z * 47 + j * 19) });
    }
    canopyCenters.push({ p: p3, scale: scale * (foreground ? 1.3 : 1.0), seed: Math.floor(z * 37 + side), foreground });
  }

  // The two near trees form the theatre arch; smaller trees recede along the causeway.
  tree(5.1, -1, 1.16, true);
  tree(5.9, 1, 1.08, true);
  for (const [z, side, sc] of [[11, -1, 0.82], [14, 1, 0.76], [21, -1, 0.66], [26, 1, 0.60], [35, -1, 0.50], [42, 1, 0.44]]) {
    tree(z, side, sc, false);
  }

  // Viaduct: repeated real piers, top band and open arches. It steps back on the right.
  const stone = [0.24, 0.34, 0.28];
  const stoneLit = [0.48, 0.58, 0.42];
  const gold = [0.88, 0.57, 0.15];
  for (let i = 0; i < 7; i++) {
    const z = 35 + i * 4.2;
    const x = 4.6 + i * 0.65;
    const y = WATER_Y;
    const height = 4.6 - i * 0.12;
    const width = 0.54;
    arch.box([x, y + height / 2, z], [width, height, 0.62], i % 2 ? stone : mix3(stone, stoneLit, 0.25), 0.12);
    if (i < 6) {
      const z2 = 35 + (i + 1) * 4.2;
      const x2 = 4.6 + (i + 1) * 0.65;
      // top band spans each bay; the opening stays genuinely open below.
      const mid = [(x + x2) / 2, y + height - 0.22, (z + z2) / 2];
      const length = Math.hypot(x2 - x, z2 - z) + 0.55;
      const yaw = Math.atan2(x2 - x, z2 - z);
      arch.box(mid, [0.62, 0.55, length], stone, yaw);
      // gold arch rim following a semicircle in the vertical plane of the bay.
      const pts = [];
      const center = [(x + x2) / 2, y + 1.0, (z + z2) / 2];
      const axis = unit([x2 - x, 0, z2 - z]);
      for (let k = 0; k <= 9; k++) {
        const a = Math.PI - (k / 9) * Math.PI;
        pts.push(add(center, add(mul(axis, Math.cos(a) * length * 0.34), [0, Math.sin(a) * (height - 1.25), 0])));
      }
      arch.tubeCurve(pts, 0.065, 0.065, gold, 5);
    }
  }
  // Terracotta belltower at the far end: shaft, arcade, dome and glowing bells.
  const bx = 9.7, bz = 63.5, by = WATER_Y + 3.9;
  arch.box([bx, by, bz], [1.35, 3.7, 1.35], [0.55, 0.19, 0.10], 0.1);
  for (const dx of [-0.34, 0, 0.34]) {
    arch.box([bx + dx, by - 0.3, bz - 0.69], [0.17, 0.72, 0.06], [0.08, 0.035, 0.025], 0.1);
    arch.ellipsoid([bx + dx, by - 0.28, bz - 0.73], [0.07, 0.10, 0.04], [1.0, 0.67, 0.23], 7, 4);
  }
  arch.ellipsoid([bx, by + 2.05, bz], [0.93, 0.62, 0.93], [0.86, 0.34, 0.15], 14, 7);
  arch.tube([bx, by + 2.56, bz], [bx, by + 3.0, bz], 0.04, gold, 6);
  arch.box([bx + 0.25, by + 2.88, bz], [0.52, 0.22, 0.035], [0.9, 0.06, 0.025], 0.1);

  bark.write("world/garden-bark.cwm");
  arch.write("world/garden-architecture.cwm");
}

// -----------------------------------------------------------------------------
// Leaves, grasses, lily pads and foreground occluders
// -----------------------------------------------------------------------------
function bakeLeaves() {
  const b = new MeshBuilder();
  const rnd = mulberry(313);
  const deep = [0.025, 0.16, 0.12];
  const mid = [0.08, 0.34, 0.22];
  const lit = [0.28, 0.62, 0.34];
  const gold = [0.78, 0.68, 0.28];

  // Canopies are built from overlapping clumps, not confetti: each clump is a
  // cluster of curled almond blades radiating around a local centre.
  for (const c of canopyCenters) {
    const crnd = mulberry(c.seed + 900);
    const clumps = c.foreground ? 18 : 12;
    const radius = (c.foreground ? 1.35 : 1.0) * c.scale;
    for (let j = 0; j < clumps; j++) {
      const a = crnd() * TAU;
      const rr = Math.sqrt(crnd());
      const centre = add(c.p, [
        Math.cos(a) * radius * 1.25 * rr,
        (crnd() - 0.5) * radius * 0.78,
        Math.sin(a) * radius * 0.82 * rr,
      ]);
      const sunward = clamp(0.3 + (centre[0] + 2) * 0.08 + centre[1] * 0.06);
      const baseCol = mix3(deep, mix3(mid, lit, crnd()), sunward * 0.75);
      const count = c.foreground ? 15 : 10;
      for (let k = 0; k < count; k++) {
        const aa = crnd() * TAU;
        const dir = unit([Math.cos(aa) * 0.8, -0.25 + crnd() * 0.65, Math.sin(aa) * 0.8]);
        const col = mix3(baseCol, gold, crnd() > 0.82 ? 0.5 : crnd() * 0.12);
        leafBlade(b, centre, dir, (0.22 + crnd() * 0.22) * c.scale, (0.09 + crnd() * 0.07) * c.scale, col, 0.15 + crnd() * 0.28, c.seed * 31 + j * 17 + k);
      }
    }
  }

  // Grass and reeds massed along the road margins, always growing inward.
  for (let i = 0; i < 980; i++) {
    const z = 3.7 + Math.pow(rnd(), 0.72) * 48;
    const side = rnd() > 0.5 ? 1 : -1;
    const f = roadFrame(z);
    const off = side * (f.width * 0.52 + 0.18 + rnd() * (z < 9 ? 1.35 : 0.9));
    const base = add(f.center, mul(f.lateral, off));
    base[1] = WATER_Y + 0.05;
    const inward = -side * (0.12 + rnd() * 0.48);
    const height = (z < 10 ? 0.8 : 0.48) + rnd() * (z < 10 ? 0.8 : 0.45);
    const dir = unit([inward * f.lateral[0], 1.0, inward * f.lateral[2] + (rnd() - 0.5) * 0.15]);
    const col = mix3(deep, rnd() > 0.76 ? gold : mid, rnd() * 0.75);
    leafBlade(b, base, dir, height, 0.035 + rnd() * 0.055, col, 0.2 + rnd() * 0.35, 5000 + i);
  }

  // Monumental foreground banana/monstera-like leaves at the lower edges.
  for (const side of [-1, 1]) {
    for (let i = 0; i < 14; i++) {
      const z = 3.6 + rnd() * 3.6;
      const f = roadFrame(z);
      const base = add(f.center, mul(f.lateral, side * (f.width * 0.5 + 1.0 + rnd() * 1.25)));
      base[1] = WATER_Y + 0.02;
      const inward = -side;
      const dir = unit([inward * (0.45 + rnd() * 0.35), 0.72 + rnd() * 0.4, -0.05 + rnd() * 0.18]);
      const col = mix3([0.035, 0.19, 0.16], [0.10, 0.43, 0.28], rnd());
      leafBlade(b, base, dir, 1.35 + rnd() * 1.15, 0.30 + rnd() * 0.34, col, 0.38 + rnd() * 0.3, 6100 + i + side * 100);
      // pale midrib
      b.tube(base, add(base, mul(dir, 1.1)), 0.012, [0.42, 0.68, 0.38], 4);
    }
  }

  // Lily pads floating on the water, with lit rims and occasional buds.
  for (let i = 0; i < 78; i++) {
    const z = 7 + rnd() * 42;
    const side = rnd() > 0.5 ? 1 : -1;
    const f = roadFrame(z);
    const xoff = side * (f.width * 0.5 + 1.2 + rnd() * 4.3);
    const centre = add(f.center, mul(f.lateral, xoff));
    centre[1] = WATER_Y + 0.025;
    const r = 0.16 + rnd() * 0.38;
    b.ellipsoid(centre, [r, 0.018, r * (0.75 + rnd() * 0.3)], mix3([0.035, 0.20, 0.14], [0.18, 0.48, 0.28], rnd()), 10, 4);
    if (rnd() > 0.62) {
      b.ellipsoid(add(centre, [0, 0.035, 0]), [r * 0.25, r * 0.18, r * 0.25], [0.94, 0.72, 0.58], 7, 4);
    }
  }
  b.write("world/garden-leaves.cwm");
}

// -----------------------------------------------------------------------------
// Flowers and hanging wisteria
// -----------------------------------------------------------------------------
function bakeFlowers() {
  const b = new MeshBuilder();
  const stems = new MeshBuilder();
  const rnd = mulberry(414);

  // Large readable coral poppies close to the lens, smaller ones receding.
  for (let i = 0; i < 92; i++) {
    const near = i < 26;
    const z = near ? 4.1 + rnd() * 6.5 : 10 + rnd() * 30;
    const side = rnd() > 0.5 ? 1 : -1;
    const f = roadFrame(z);
    const off = side * (f.width * 0.5 + 0.46 + rnd() * (near ? 1.65 : 0.9));
    const p = add(f.center, mul(f.lateral, off));
    p[1] = WATER_Y + (near ? 0.65 + rnd() * 0.75 : 0.38 + rnd() * 0.42);
    poppy(b, p, near ? 0.30 + rnd() * 0.22 : 0.15 + rnd() * 0.12, 7000 + i, stems);
  }
  // Ivory daisies and small star flowers tucked into the margins.
  for (let i = 0; i < 110; i++) {
    const z = 4 + rnd() * 36;
    const side = rnd() > 0.5 ? 1 : -1;
    const f = roadFrame(z);
    const p = add(f.center, mul(f.lateral, side * (f.width * 0.5 + 0.25 + rnd() * 1.2)));
    p[1] = WATER_Y + 0.18 + rnd() * 0.34;
    daisy(b, p, 0.07 + rnd() * 0.09, 7600 + i);
  }

  // Wisteria: chained, tapered blossom curtains hanging from real branch anchors.
  for (const anchor of wisteriaAnchors) {
    const arnd = mulberry(anchor.seed + 300);
    const chains = anchor.scale > 1 ? 3 : 2;
    for (let chain = 0; chain < chains; chain++) {
      const root = add(anchor.p, [(arnd() - 0.5) * 0.45, 0, (arnd() - 0.5) * 0.35]);
      const length = (0.8 + arnd() * 1.4) * anchor.scale;
      const pieces = Math.floor(12 + length * 12);
      stems.tube(root, add(root, [0.04, -length * 0.35, 0.02]), 0.012 * anchor.scale, [0.06, 0.18, 0.11], 4);
      for (let j = 0; j < pieces; j++) {
        const t = j / pieces;
        const sway = Math.sin(t * 5 + chain) * 0.08 * (1 - t * 0.4);
        const p = add(root, [sway + (arnd() - 0.5) * 0.10, -t * length, (arnd() - 0.5) * 0.08]);
        const col = t < 0.35 ? mix3([0.28, 0.18, 0.48], [0.48, 0.32, 0.72], arnd())
          : t < 0.75 ? mix3([0.55, 0.42, 0.82], [0.73, 0.58, 0.91], arnd())
          : mix3([0.86, 0.78, 0.95], [1.0, 0.94, 0.98], arnd());
        const sc = (0.09 + 0.10 * t) * anchor.scale;
        for (let k = 0; k < 3; k++) {
          petal(b, p, (k / 3) * TAU + arnd() * 0.4, sc, col, 0.35, anchor.seed * 91 + j * 7 + k);
        }
      }
    }
  }

  // Loose petals caught in the light above the near road.
  for (let i = 0; i < 80; i++) {
    const z = 4 + rnd() * 12;
    const f = roadFrame(z);
    const p = add(f.center, mul(f.lateral, (rnd() - 0.5) * f.width * 1.4));
    p[1] = WATER_Y + 0.4 + rnd() * 2.2;
    petal(b, p, rnd() * TAU, 0.08 + rnd() * 0.06, mix3([1, 0.25, 0.10], [1, 0.72, 0.48], rnd()), rnd() * 1.2, 8300 + i);
  }
  b.write("world/garden-flowers.cwm");
  stems.write("world/garden-flowerstems.cwm");
}

// -----------------------------------------------------------------------------
// Whale: dimensional body, fins, face, terrarium and bell temple
// -----------------------------------------------------------------------------
function bakeWhale() {
  const b = new MeshBuilder();
  const rnd = mulberry(515);
  const rings = 34;
  const sides = 24;
  const grid = [];
  const topA = [0.035, 0.18, 0.35];
  const topB = [0.12, 0.42, 0.62];
  const bellyA = [0.72, 0.46, 0.32];
  const bellyB = [0.94, 0.68, 0.45];
  for (let i = 0; i <= rings; i++) {
    const t = i / rings;
    const x = mix(-4.4, 4.4, t);
    // tail stock narrow, broad chest, gently tapered head.
    const body = Math.sin(Math.PI * clamp((t - 0.02) / 0.96)) ** 0.46;
    const headBias = 0.78 + 0.30 * smooth(0.45, 0.9, t);
    const r = (0.12 + 1.15 * body) * headBias;
    const ry = r * (0.76 + 0.10 * Math.sin(t * Math.PI));
    const rz = r * 0.58;
    const row = [];
    for (let j = 0; j <= sides; j++) {
      const a = (j / sides) * TAU;
      const ny = Math.sin(a);
      const nz = Math.cos(a);
      const dorsal = Math.max(0, ny) * 0.11 * Math.sin(t * Math.PI);
      const p = [x, ny * ry + dorsal, nz * rz];
      const n = unit([0.08 * Math.sin(t * Math.PI), ny / Math.max(ry, 0.01), nz / Math.max(rz, 0.01)]);
      const topness = clamp(ny * 0.5 + 0.5);
      let col = mix3(mix3(bellyA, bellyB, t), mix3(topA, topB, t * 0.7 + rnd() * 0.08), smooth(-0.08, 0.38, ny));
      col = mul(col, 0.9 + rnd() * 0.16);
      row.push(b.vertex(p, n, col));
    }
    grid.push(row);
  }
  for (let i = 0; i < rings; i++) {
    for (let j = 0; j < sides; j++) b.quad(grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]);
  }

  function smooth(a0, a1, x) {
    const t = clamp((x - a0) / (a1 - a0));
    return t * t * (3 - 2 * t);
  }

  // Pectoral fins: broad curved triangular sails on both sides, near side larger.
  for (const side of [-1, 1]) {
    const root = [1.45, -0.34, side * 0.48];
    const pts = [
      root,
      add(root, [-0.55, -0.40, side * 0.42]),
      add(root, [-1.35, -1.36, side * 0.74]),
      add(root, [-1.72, -1.76, side * 0.62]),
      add(root, [-0.55, -1.10, side * 0.30]),
    ];
    for (let i = 1; i < pts.length - 1; i++) {
      const a = b.vertex(pts[0], [0, -0.2, side], [0.025, 0.15, 0.32]);
      const c = b.vertex(pts[i], [0, -0.2, side], [0.04, 0.22, 0.43]);
      const d = b.vertex(pts[i + 1], [0, -0.2, side], [0.025, 0.14, 0.30]);
      b.tri(a, c, d);
      const aa = b.vertex(pts[0], [0, 0.2, -side], [0.025, 0.15, 0.32]);
      const cc = b.vertex(pts[i], [0, 0.2, -side], [0.04, 0.22, 0.43]);
      const dd = b.vertex(pts[i + 1], [0, 0.2, -side], [0.025, 0.14, 0.30]);
      b.tri(aa, dd, cc);
    }
  }
  // Tail stock and two sweeping flukes.
  b.tube([-4.1, 0.02, 0], [-5.25, 0.08, 0], 0.23, [0.035, 0.18, 0.35], 10, 0.12);
  for (const up of [-1, 1]) {
    const root = [-5.05, 0.08, 0];
    const pts = [
      root,
      add(root, [-0.42, up * 0.25, 0.03]),
      add(root, [-1.05, up * 0.76, 0.04]),
      add(root, [-1.42, up * 1.05, 0.02]),
      add(root, [-0.72, up * 0.70, -0.02]),
      add(root, [-0.12, up * 0.25, -0.02]),
    ];
    for (let i = 1; i < pts.length - 1; i++) {
      const aa = b.vertex(pts[0], [0, 0, -1], [0.04, 0.20, 0.39]);
      const cc = b.vertex(pts[i], [0, 0, -1], [0.06, 0.27, 0.48]);
      const dd = b.vertex(pts[i + 1], [0, 0, -1], [0.035, 0.16, 0.33]);
      b.tri(aa, cc, dd);
      const ae = b.vertex(pts[0], [0, 0, 1], [0.04, 0.20, 0.39]);
      const ce = b.vertex(pts[i], [0, 0, 1], [0.06, 0.27, 0.48]);
      const de = b.vertex(pts[i + 1], [0, 0, 1], [0.035, 0.16, 0.33]);
      b.tri(ae, de, ce);
    }
  }
  // Eye, highlight, mouth seam and cheek blush on the camera-facing side.
  b.ellipsoid([3.26, 0.15, -0.66], [0.18, 0.16, 0.07], [0.012, 0.018, 0.025], 10, 6);
  b.ellipsoid([3.32, 0.22, -0.72], [0.052, 0.050, 0.024], [1.0, 0.92, 0.70], 7, 4);
  b.tubeCurve([[2.25, -0.28, -0.64], [2.85, -0.34, -0.73], [3.55, -0.24, -0.54]], 0.026, 0.016, [0.025, 0.045, 0.07], 4);
  b.ellipsoid([2.72, -0.10, -0.68], [0.18, 0.09, 0.025], [0.92, 0.48, 0.34], 8, 4);

  // Terrarium anchored on the dorsal ridge: moss strip, cypresses, flowering trees
  // and the little golden bell temple.
  const moss = [0.08, 0.36, 0.21];
  for (let i = 0; i < 24; i++) {
    const t = 0.30 + i / 24 * 0.43;
    const x = mix(-4.4, 4.4, t);
    const body = Math.sin(Math.PI * clamp((t - 0.02) / 0.96)) ** 0.46;
    const r = (0.12 + 1.15 * body) * (0.78 + 0.30 * smooth(0.45, 0.9, t));
    const y = r * 0.82 + 0.10 * Math.sin(t * Math.PI);
    b.ellipsoid([x, y + 0.02, 0], [0.30, 0.09, 0.34], mix3([0.03, 0.20, 0.13], moss, rnd()), 8, 4);
    if (i % 2 === 0) {
      const h = 0.32 + rnd() * 0.48;
      b.tube([x, y + 0.04, 0], [x + (rnd() - 0.5) * 0.08, y + h, (rnd() - 0.5) * 0.08], 0.055, [0.025, 0.20, 0.15], 7, 0.012);
      if (rnd() > 0.5) b.box([x + 0.07, y + h * 0.8, 0], [0.16, 0.08, 0.02], [1.0, 0.30, 0.06], 0.2);
    }
    if (rnd() > 0.72) {
      b.ellipsoid([x + 0.06, y + 0.18, -0.10], [0.16, 0.12, 0.14], [0.10, 0.36, 0.20], 8, 4);
      for (let k = 0; k < 4; k++) b.ellipsoid([x + (rnd() - 0.5) * 0.2, y + 0.27 + rnd() * 0.08, -0.10 + (rnd() - 0.5) * 0.16], [0.035, 0.03, 0.035], [1.0, 0.34, 0.14], 5, 3);
    }
  }
  // Temple on the highest point of the back.
  const tx = 0.20, ty = 1.43;
  b.box([tx, ty, 0], [0.64, 0.82, 0.58], [0.78, 0.48, 0.12], 0.05);
  b.ellipsoid([tx, ty + 0.52, 0], [0.50, 0.34, 0.47], [0.95, 0.67, 0.18], 10, 5);
  b.box([tx, ty + 0.92, 0], [0.08, 0.36, 0.055], [0.45, 0.22, 0.05], 0);
  b.box([tx + 0.22, ty + 1.05, 0], [0.42, 0.16, 0.032], [0.95, 0.05, 0.02], 0);
  b.box([tx, ty - 0.08, -0.295], [0.22, 0.33, 0.032], [0.04, 0.025, 0.06], 0);
  b.ellipsoid([tx, ty - 0.07, -0.322], [0.075, 0.095, 0.026], [1.0, 0.74, 0.28], 7, 4);

  b.write("world/garden-whale.cwm");
}

// Bake order matters only because trees register canopy and wisteria anchors.
bakeRoad();
bakeTreesAndArchitecture();
bakeLeaves();
bakeFlowers();
bakeWhale();
