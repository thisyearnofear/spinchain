// Shared paint toolkit for the Dawn Chorus visual-development plates.
// @napi-rs/canvas Skia context, logical 1000x1600 units rendered at 2x.
// Everything here is scripted mark-making: seeded, deterministic,
// no imported assets.

export function mulberry(seed) {
  let a = seed >>> 0;
  return () => {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export const TAU = Math.PI * 2;

import canvasPkg from '@napi-rs/canvas';
const { createCanvas, Path2D } = canvasPkg;

export function setup() {
  const canvas = createCanvas(2000, 3200);
  const c = canvas.getContext('2d');
  c.scale(2, 2);
  c.lineCap = 'round';
  c.lineJoin = 'round';
  return { canvas, c };
}

export function P(c, d, fill, ink, w = 1) {
  const p = new Path2D(d);
  if (fill && fill !== 'none') { c.fillStyle = fill; c.fill(p); }
  if (ink) { c.lineWidth = w; c.strokeStyle = ink; c.stroke(p); }
  return p;
}

// Flood a gradient/pattern over the whole frame (respects active clip).
// Use for glows and washes — a Path2D cannot express "everywhere".
export function glaze(c, g) {
  c.save(); c.fillStyle = g; c.fillRect(-2000, -2000, 5000, 5000); c.restore();
}

export function at(c, x, y, s, a, paint) {
  c.save(); c.translate(x, y); c.rotate(a); c.scale(s, s); paint(); c.restore();
}

export function clip(c, d, paint) {
  c.save(); c.clip(new Path2D(d)); paint(); c.restore();
}

export function lin(c, x0, y0, x1, y1, stops) {
  const g = c.createLinearGradient(x0, y0, x1, y1);
  for (const [o, col] of stops) g.addColorStop(o, col);
  return g;
}

export function rad(c, x, y, r0, r1, stops) {
  const g = c.createRadialGradient(x, y, r0, x, y, r1);
  for (const [o, col] of stops) g.addColorStop(o, col);
  return g;
}

export const pt = (x, y) => `${x.toFixed(1)} ${y.toFixed(1)}`;
export const ellipseD = (x, y, rx, ry) =>
  `M${pt(x - rx, y)} A${rx.toFixed(1)} ${ry.toFixed(1)} 0 1 1 ${pt(x + rx, y)} A${rx.toFixed(1)} ${ry.toFixed(1)} 0 1 1 ${pt(x - rx, y)}Z`;

// A tapering stroke along a quadratic curve: filled sliver, not a stroked
// line, so width breathes from w0 at the root to w1 at the tip.
export function sliver(c, x0, y0, cx, cy, x1, y1, w0, w1, fill) {
  const mx = cx - x0, my = cy - y0, nx = x1 - cx, ny = y1 - cy;
  const n0 = Math.hypot(mx, my) || 1, n1 = Math.hypot(nx, ny) || 1;
  const a0x = -my / n0, a0y = mx / n0, a1x = -ny / n1, a1y = nx / n1;
  const d = `M${pt(x0 + a0x * w0, y0 + a0y * w0)} Q${pt(cx + a0x * w0, cy + a0y * w0)} ${pt(x1 + a1x * w1, y1 + a1y * w1)} L${pt(x1 - a1x * w1, y1 - a1y * w1)} Q${pt(cx - a0x * w0, cy - a0y * w0)} ${pt(x0 - a0x * w0, y0 - a0y * w0)}Z`;
  P(c, d, fill);
}

// A split leaf: two slivers curling apart from a shared stem.
export function leaf(c, x, y, len, ang, curve, w, fill, split) {
  const dx = Math.cos(ang), dy = Math.sin(ang);
  const px = -dy, py = dx;
  const mx = x + dx * len * 0.5 + px * curve, my = y + dy * len * 0.5 + py * curve;
  const tipX = x + dx * len, tipY = y + dy * len;
  sliver(c, x, y, mx, my, tipX, tipY, w, 0.4, fill);
  if (split) {
    const t2x = tipX - dx * len * 0.18 + px * curve * 0.8, t2y = tipY - dy * len * 0.18 + py * curve * 0.8;
    sliver(c, x + dx * len * 0.34, y + dy * len * 0.34,
      mx + px * len * 0.05, my + py * len * 0.05, t2x, t2y, w * 0.5, 0.3, fill);
  }
}

// A many-petalled irregular flower: veins, dark honey centre, stamens.
export function flower(c, x, y, r, petals, cA, cB, seed, opts = {}) {
  const rnd = mulberry(seed);
  for (let i = 0; i < petals; i++) {
    const a = (i / petals) * TAU + (rnd() - 0.5) * 0.24;
    const rr = r * (0.72 + rnd() * 0.5);
    const bow = (rnd() - 0.5) * r * 0.5;
    const col = i % 2 ? cA : cB;
    leaf(c, x, y, rr, a, bow, r * (0.26 + rnd() * 0.12), col, rnd() > 0.5);
    if (opts.veins) {
      const vx = x + Math.cos(a) * rr * 0.72, vy = y + Math.sin(a) * rr * 0.72;
      c.strokeStyle = opts.veins; c.lineWidth = 0.8;
      c.beginPath(); c.moveTo(x, y);
      c.quadraticCurveTo(x + Math.cos(a) * rr * 0.4 - Math.sin(a) * bow * 0.5, y + Math.sin(a) * rr * 0.4 + Math.cos(a) * bow * 0.5, vx, vy);
      c.stroke();
    }
  }
  P(c, ellipseD(x, y, r * 0.2, r * 0.17), opts.centre || '#3a1f08');
  if (opts.stamens !== false) {
    c.strokeStyle = opts.stamen || '#e8b23a'; c.lineWidth = 1.1;
    for (let i = 0; i < 7; i++) {
      const a = rnd() * TAU;
      const sx = x + Math.cos(a) * r * 0.14, sy = y + Math.sin(a) * r * 0.12;
      c.beginPath(); c.moveTo(sx, sy);
      c.lineTo(sx + Math.cos(a) * r * 0.16, sy + Math.sin(a) * r * 0.16);
      c.stroke();
      P(c, ellipseD(sx + Math.cos(a) * r * 0.16, sy + Math.sin(a) * r * 0.16, r * 0.03, r * 0.03), opts.stamen || '#f4d06a');
    }
  }
}

// Clustered paint dabs in a directional band: the lacy canopy / bush mark.
// shades: 3-5 colours dark->light; dir biases dab elongation.
export function canopy(c, x, y, w, h, shades, seed, count, dir = -0.9) {
  const rnd = mulberry(seed);
  for (let i = 0; i < count; i++) {
    const t = rnd();
    const dx = x + (rnd() - 0.5) * w;
    const dy = y + (rnd() - 0.5) * h + (t - 0.5) * h * 0.3;
    const len = 4 + rnd() * (9 + 6 * t);
    const a = dir + (rnd() - 0.5) * 0.9;
    const shade = shades[Math.min(shades.length - 1, Math.floor((t * shades.length + rnd() * 0.7)))];
    sliver(c, dx, dy, dx + Math.cos(a) * len * 0.5, dy + Math.sin(a) * len * 0.5 - 1,
      dx + Math.cos(a) * len, dy + Math.sin(a) * len, 1.5 + rnd() * 2.2, 0.3, shade);
  }
}

// A dark leafy mass with a ragged silhouette: 80-sample noisy ellipse of
// dark petrol, then subclumps of overlapping almond dabs on a polar disk.
// Sun position steers each subclump's shade (lit edge toward the light).
export function bough(c, x, y, w, h, seed, sun = [685, 551]) {
  const rnd = mulberry(seed);
  let d = '';
  for (let i = 0; i <= 80; i++) {
    const a = (i / 80) * TAU;
    const rr = 1 + 0.09 * Math.sin(7 * a + seed) + 0.15 * Math.sin(3 * a) + rnd() * 0.07;
    d += (i === 0 ? 'M' : 'L') + pt(x + Math.cos(a) * w * 0.5 * rr, y + Math.sin(a) * h * 0.5 * rr) + ' ';
  }
  P(c, d + 'Z', '#10302c');
  const darks = ['#10302c', '#143d33', '#0d2624'];
  const mids = ['#1d5a48', '#2a7a5a', '#1a4a3e'];
  const lits = ['#3fae7c', '#8fd8a0', '#bfe8b0', '#ffd9a0'];
  for (let i = 0; i < 40; i++) {
    const ang = rnd() * TAU, rr = Math.sqrt(rnd());
    const cx2 = x + Math.cos(ang) * w * 0.5 * rr * 0.94;
    const cy2 = y + Math.sin(ang) * h * 0.5 * rr * 0.94;
    // proximity to the sun: 0 deep shade, 1 sunlit edge
    const sd = Math.hypot(cx2 - sun[0], cy2 - sun[1]);
    const lit = Math.max(0, 1 - sd / 900) * (0.4 + 0.6 * Math.max(0, -Math.sin(ang)));
    const set = lit > 0.55 ? lits : lit > 0.25 ? mids : darks;
    const col = set[Math.floor(rnd() * set.length)];
    for (let j = 0; j < 14; j++) {
      const a2 = rnd() * TAU, r2 = Math.sqrt(rnd()) * 14;
      const dx = cx2 + Math.cos(a2) * r2 * (w / h) * 0.5, dy = cy2 + Math.sin(a2) * r2;
      const len = 9 + rnd() * 17;
      const da = rnd() * TAU;
      sliver(c, dx, dy, dx + Math.cos(da) * len * 0.5, dy + Math.sin(da) * len * 0.5,
        dx + Math.cos(da) * len, dy + Math.sin(da) * len, 2.2 + rnd() * 2.4, 0.4, col);
    }
    // gold/green rim on the sunward edge only
    if (lit > 0.6 && rnd() > 0.4) {
      const ea = Math.atan2(sun[1] - cy2, sun[0] - cx2);
      for (let j = 0; j < 5; j++) {
        const dx = cx2 + Math.cos(ea) * (8 + rnd() * 8), dy = cy2 + Math.sin(ea) * (6 + rnd() * 8);
        sliver(c, dx, dy, dx + 3, dy - 2, dx + 6 + rnd() * 5, dy - 3, 1.6, 0.3,
          rnd() > 0.5 ? '#ffd9a0' : '#bfe8b0');
      }
    }
    if (rnd() > 0.86) { // an occasional coral bloom inside the mass
      flower(c, cx2, cy2, 5 + rnd() * 4, 5, '#ff8a5c', '#e8602a', seed * 31 + i, { centre: '#5a1a08' });
    }
  }
}

// Fine hairline curve with slight wobble — engraved detail.
export function hair(c, x0, y0, cx, cy, x1, y1, col, w = 0.7) {
  c.strokeStyle = col; c.lineWidth = w;
  c.beginPath(); c.moveTo(x0, y0); c.quadraticCurveTo(cx, cy, x1, y1); c.stroke();
}

// Four-point seed star.
export function star4(c, x, y, r, col) {
  const s = r * 0.22;
  P(c, `M${pt(x, y - r)} Q${pt(x + s, y - s)} ${pt(x + r, y)} Q${pt(x + s, y + s)} ${pt(x, y + r)} Q${pt(x - s, y + s)} ${pt(x - r, y)} Q${pt(x - s, y - s)} ${pt(x, y - r)}Z`, col);
}

// Paper grain: random per-pixel flecks (same value added to R,G,B) — a
// soft even tooth over the frame, applied once near the end.
export function grain(c, w, h, seed, strength = 0.05) {
  const rnd = mulberry(seed);
  const img = c.getImageData(0, 0, w * 2, h * 2);
  const d = img.data;
  const W = w * 2, H = h * 2;
  for (let y = 0; y < H; y++) {
    for (let x = 0; x < W; x++) {
      const fleck = (rnd() + rnd() + rnd() - 1.5) * strength * 150;
      const i = (y * W + x) * 4;
      d[i] += fleck; d[i + 1] += fleck; d[i + 2] += fleck;
    }
  }
  c.putImageData(img, 0, 0);
}
