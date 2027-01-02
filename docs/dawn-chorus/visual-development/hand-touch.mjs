// Dawn Chorus — owner hand-touch tracing/reference board.
// Deterministic SVG, no dependencies. Agent-made reference art, NOT handwork.
// Technique grammar borrowed (not assets) from open-source references:
// geomotion (MIT), vex (MIT), anidoodle (Apache-2.0),
// sketch-mechanisms (MIT), line-art-animation (MIT), manim-handdraw (MIT).
//
// Output: hand-touch-board.svg in this directory.
// Rasterize with Chrome/headless or any SVG renderer to hand-touch-board.png.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const W = 1600;
const H = 1260;
const TAU = Math.PI * 2;

const C = {
  paper: '#F2E8D7',
  panel: '#FBF5E9',
  panelEdge: '#D8C6AA',
  ink: '#4A2440',
  deep: '#33182B',
  gold: '#E8B96A',
  amber: '#FFC36B',
  warm: '#FFB079',
  cream: '#FFE8C6',
  teal: '#9BE7DA',
  water: '#5C8FA8',
  blue: '#93C5FD',
  blueLight: '#BFDBFE',
  cardDark: '#241B33',
  cardMid: '#3B2440',
  muted: '#7A6656',
};

const SERIF = "Georgia, 'Times New Roman', serif";
const SANS = "'Avenir Next', 'Helvetica Neue', Arial, sans-serif";
const MONO = "'Courier New', Courier, monospace";

const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

function mulberry(seed) {
  let a = seed >>> 0;
  return () => {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const f = (n) => Number(n).toFixed(2);
const ptsToD = (pts, close = false) => pts.map((p, i) => `${i ? 'L' : 'M'}${f(p[0])} ${f(p[1])}`).join(' ') + (close ? ' Z' : '');

function circlePts(cx, cy, r, n = 96, start = -Math.PI / 2) {
  const out = [];
  for (let i = 0; i < n; i++) {
    const a = start + (i / n) * TAU;
    out.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]);
  }
  return out;
}

function resample(pts, step = 4, closed = false) {
  const src = closed ? [...pts, pts[0]] : pts;
  const out = [src[0]];
  let carry = 0;
  for (let i = 1; i < src.length; i++) {
    const [x0, y0] = src[i - 1];
    const [x1, y1] = src[i];
    const seg = Math.hypot(x1 - x0, y1 - y0);
    if (seg < 1e-6) continue;
    let d = step - carry;
    while (d < seg) {
      const t = d / seg;
      out.push([x0 + (x1 - x0) * t, y0 + (y1 - y0) * t]);
      d += step;
    }
    carry = seg - (d - step);
  }
  if (closed && out.length > 2) {
    const first = out[0], last = out[out.length - 1];
    if (Math.hypot(first[0] - last[0], first[1] - last[1]) < step * 1.5) out.pop();
  } else if (!closed) {
    const last = src[src.length - 1];
    const prev = out[out.length - 1];
    if (Math.hypot(last[0] - prev[0], last[1] - prev[1]) > step * 0.3) out.push(last);
  }
  return out;
}

// One hand-inked ribbon along a centreline: layered wobble, width wander,
// tapered ends when open, filled outline instead of a stroked line.
function ink(pts, o = {}) {
  const {
    color = C.ink,
    width = 3,
    wobble = 1,
    taper = 0.55,
    seed = 1,
    closed = false,
    opacity = 1,
    step = 4,
    rough = 0.2,
  } = o;
  let c = pts;
  if (closed) {
    const n = Math.max(32, Math.min(240, Math.round(pts.length)));
    c = pts.map((p, i) => p); // keep caller's sample count
  } else {
    c = resample(pts, step, false);
  }
  const n = c.length;
  if (n < 2) return '';
  const rnd = mulberry(seed * 7919 + 13);
  const p1 = rnd() * TAU, p2 = rnd() * TAU, p3 = rnd() * TAU, p4 = rnd() * TAU, p5 = rnd() * TAU;
  const P = c.map((p, i) => {
    const a = c[(i - 1 + n) % n];
    const b = c[(i + 1) % n];
    let tx = b[0] - a[0], ty = b[1] - a[1];
    const len = Math.hypot(tx, ty) || 1;
    tx /= len; ty /= len;
    const nx = -ty, ny = tx;
    const s = i / n;
    const wob = wobble * (Math.sin(s * TAU * 3 + p1) * 0.55 + Math.sin(s * TAU * 7 + p2) * 0.3 + Math.sin(s * TAU * 13 + p3) * 0.15);
    let w = width * (1 + rough * (Math.sin(s * TAU * 5 + p4) * 0.6 + Math.sin(s * TAU * 11 + p5) * 0.4));
    if (!closed) {
      const edge = Math.min(i, n - 1 - i) / Math.max(1, n * 0.22);
      const e = Math.min(1, Math.max(0, edge));
      const sm = e * e * (3 - 2 * e);
      w *= (1 - taper) + taper * sm;
    }
    return { x: p[0] + nx * wob, y: p[1] + ny * wob, nx, ny, w: Math.max(0.35, w) };
  });
  if (closed) {
    const out = P.map((p) => [p.x + p.nx * p.w / 2, p.y + p.ny * p.w / 2]);
    const inn = P.map((p) => [p.x - p.nx * p.w / 2, p.y - p.ny * p.w / 2]).reverse();
    return `<path d="${ptsToD(out, true)} ${ptsToD(inn, true)}" fill="${color}" fill-rule="evenodd" opacity="${opacity}"/>`;
  }
  const left = P.map((p) => [p.x + p.nx * p.w / 2, p.y + p.ny * p.w / 2]);
  const right = P.map((p) => [p.x - p.nx * p.w / 2, p.y - p.ny * p.w / 2]).reverse();
  return `<path d="${ptsToD([...left, ...right], true)}" fill="${color}" opacity="${opacity}"/>`;
}

function ring(cx, cy, r, o = {}) {
  return ink(circlePts(cx, cy, r, o.samples || 112), {
    closed: true,
    step: 3,
    width: o.width ?? 4,
    wobble: o.wobble ?? 1,
    seed: o.seed ?? 1,
    color: o.color ?? C.ink,
    opacity: o.opacity ?? 1,
    rough: o.rough ?? 0.16,
  });
}

function quad(p0, c, p1, n = 24) {
  const out = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n, u = 1 - t;
    out.push([u * u * p0[0] + 2 * u * t * c[0] + t * t * p1[0], u * u * p0[1] + 2 * u * t * c[1] + t * t * p1[1]]);
  }
  return out;
}

function cubic(p0, c1, c2, p1, n = 30) {
  const out = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n, u = 1 - t;
    out.push([
      u * u * u * p0[0] + 3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t * t * t * p1[0],
      u * u * u * p0[1] + 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t * t * t * p1[1],
    ]);
  }
  return out;
}

function text(x, y, s, o = {}) {
  const {
    size = 14, fill = C.ink, family = SANS, weight = 400, anchor = 'start',
    opacity = 1, spacing = 0, style = '', transform = '',
  } = o;
  return `<text x="${f(x)}" y="${f(y)}" font-family="${family}" font-size="${size}" font-weight="${weight}" fill="${fill}" text-anchor="${anchor}" opacity="${opacity}" letter-spacing="${spacing}" ${style ? `font-style="${style}"` : ''} ${transform ? `transform="${transform}"` : ''}>${esc(s)}</text>`;
}

function rounded(x, y, w, h, r, fill, stroke = 'none', sw = 1, extra = '') {
  return `<rect x="${f(x)}" y="${f(y)}" width="${f(w)}" height="${f(h)}" rx="${r}" fill="${fill}" stroke="${stroke}" stroke-width="${sw}" ${extra}/>`;
}

function panel(x, y, w, h, num, title, sub) {
  let s = rounded(x, y, w, h, 20, C.panel, C.panelEdge, 1.5);
  s += text(x + 28, y + 41, `${num} · ${title}`, { family: SERIF, size: 25, weight: 700 });
  if (sub) s += text(x + 28, y + 66, sub, { size: 13.5, fill: C.muted });
  return s;
}

function badge(cx, cy, n, r = 13) {
  return `<circle cx="${f(cx)}" cy="${f(cy)}" r="${r}" fill="${C.panel}" stroke="${C.ink}" stroke-width="1.8"/>` +
    text(cx, cy + 5, String(n), { size: 15, weight: 700, anchor: 'middle' });
}

function petal(cx, cy, angle, inner, len, halfW, fill = C.amber, stroke = C.ink, seed = 1, sw = 2.2) {
  const rnd = mulberry(seed * 3301 + 7);
  const jitter = (rnd() - 0.5);
  const half = halfW * (0.94 + 0.12 * rnd());
  const tip = len * (0.95 + 0.1 * rnd());
  const ca = Math.cos(angle), sa = Math.sin(angle);
  const nx = -sa, ny = ca;
  const pt = (r, w) => [cx + ca * r + nx * w, cy + sa * r + ny * w];
  const p0 = pt(inner, 0);
  const p1 = pt(inner + (tip - inner) * 0.28, half * 0.72);
  const p2 = pt(inner + (tip - inner) * 0.62, half);
  const p3 = pt(tip, 0);
  const p4 = pt(inner + (tip - inner) * 0.62, -half);
  const p5 = pt(inner + (tip - inner) * 0.28, -half * 0.72);
  const d = `M${f(p0[0])} ${f(p0[1])} Q${f(p1[0])} ${f(p1[1])} ${f(p2[0])} ${f(p2[1])} Q${f(p3[0])} ${f(p3[1])} ${f((p2[0] + p3[0]) / 2)} ${f((p2[1] + p3[1]) / 2)} Q${f(p3[0])} ${f(p3[1])} ${f(p4[0])} ${f(p4[1])} Q${f(p5[0])} ${f(p5[1])} ${f(p0[0])} ${f(p0[1])} Z`;
  // Simpler robust petal: cubic both sides through tip/base.
  const tipP = pt(tip, 0);
  const baseP = pt(inner, 0);
  const leftA = pt(inner, half * 0.15);
  const leftC = pt(inner + (tip - inner) * 0.45, half * 0.95);
  const rightC = pt(inner + (tip - inner) * 0.45, -half * 0.95);
  const rightA = pt(inner, -half * 0.15);
  const dd = `M${f(baseP[0])} ${f(baseP[1])} C${f(leftC[0])} ${f(leftC[1])} ${f(leftC[0])} ${f(leftC[1])} ${f(tipP[0])} ${f(tipP[1])} C${f(rightC[0])} ${f(rightC[1])} ${f(rightC[0])} ${f(rightC[1])} ${f(baseP[0])} ${f(baseP[1])} Z`;
  // Gentle asymmetry via a faint offset highlight line.
  const hl0 = pt(inner + (tip - inner) * 0.16, -half * 0.28);
  const hl1 = pt(inner + (tip - inner) * 0.7, -half * 0.12);
  return `<path d="${dd}" fill="${fill}" stroke="${stroke}" stroke-width="${sw}" stroke-linejoin="round"/>` +
    `<path d="M${f(hl0[0])} ${f(hl0[1])} Q${f((hl0[0] + hl1[0]) / 2)} ${f((hl0[1] + hl1[1]) / 2 - 2)} ${f(hl1[0])} ${f(hl1[1])}" fill="none" stroke="${C.cream}" stroke-width="${f(sw * 0.55)}" stroke-linecap="round" opacity="0.55"/>`;
}

function drawDial(cx, cy, R) {
  const k = R / 160;
  let s = '';
  // soft glow / dark glass disc
  s += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(R * 0.985)}" fill="${C.deep}"/>`;
  s += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(R * 0.93)}" fill="#2A1830"/>`;
  // faint halo in centre
  s += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(62 * k)}" fill="${C.warm}" opacity="0.16"/>`;
  // 8 pins (draw before ring so outer ink ring sits over their tips)
  for (let i = 0; i < 8; i++) {
    const a = -Math.PI / 2 + i * Math.PI / 4;
    s += petal(cx, cy, a, 63 * k, 153 * k, 17.5 * k, i === 7 ? C.gold : C.amber, C.deep, 11 + i * 3, 2.2 * k);
  }
  // outer plume ink ring (variant A) + inner gold hairline
  s += ring(cx, cy, R * 0.972, { width: 14 * k, wobble: 1.8 * k, seed: 3, color: C.ink, rough: 0.2 });
  s += ring(cx, cy, R * 0.88, { width: 5.2 * k, wobble: 1.1 * k, seed: 8, color: C.gold, opacity: 0.95, rough: 0.12 });
  // Bell-sun core
  s += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(11 * k)}" fill="${C.warm}" opacity="0.22"/>`;
  const bell = `M${f(cx - 52 * k)} ${f(cy + 27 * k)} Q${f(cx - 47 * k)} ${f(cy + 1 * k)} ${f(cx - 24 * k)} ${f(cy - 19 * k)} Q${f(cx)} ${f(cy - 41 * k)} ${f(cx + 24 * k)} ${f(cy - 19 * k)} Q${f(cx + 47 * k)} ${f(cy + 1 * k)} ${f(cx + 52 * k)} ${f(cy + 27 * k)} Q${f(cx)} ${f(cy + 36 * k)} ${f(cx - 52 * k)} ${f(cy + 27 * k)} Z`;
  s += `<path d="${bell}" fill="${C.cream}" stroke="${C.ink}" stroke-width="${f(2.8 * k)}" stroke-linejoin="round"/>`;
  s += `<path d="M${f(cx - 40 * k)} ${f(cy + 15 * k)} Q${f(cx - 23 * k)} ${f(cy - 18 * k)} ${f(cx - 4 * k)} ${f(cy - 28 * k)}" fill="none" stroke="${C.gold}" stroke-width="${f(2.4 * k)}" stroke-linecap="round" opacity="0.85"/>`;
  s += `<circle cx="${f(cx)}" cy="${f(cy - 4 * k)}" r="${f(7.5 * k)}" fill="${C.warm}"/>`;
  s += `<circle cx="${f(cx)}" cy="${f(cy + 42 * k)}" r="${f(9 * k)}" fill="${C.gold}"/>`;
  // Pointer: diamond + warm dot
  const py = cy - R * 1.038;
  s += `<path d="M${f(cx)} ${f(py - 16 * k)} L${f(cx + 9 * k)} ${f(py)} L${f(cx)} ${f(py + 16 * k)} L${f(cx - 9 * k)} ${f(py)} Z" fill="${C.cream}" stroke="${C.ink}" stroke-width="${f(2.2 * k)}" stroke-linejoin="round"/>`;
  s += `<circle cx="${f(cx)}" cy="${f(py)}" r="${f(5 * k)}" fill="${C.warm}"/>`;
  // relapse hint: dashed cool arc lower-left
  const arcR = R * 1.13;
  const a0 = Math.PI * 0.52, a1 = Math.PI * 0.98;
  const p0 = [cx + Math.cos(a0) * arcR, cy + Math.sin(a0) * arcR];
  const p1 = [cx + Math.cos(a1) * arcR, cy + Math.sin(a1) * arcR];
  s += `<path d="M${f(p0[0])} ${f(p0[1])} A${f(arcR)} ${f(arcR)} 0 0 1 ${f(p1[0])} ${f(p1[1])}" fill="none" stroke="${C.blue}" stroke-width="${f(4 * k)}" stroke-linecap="round" stroke-dasharray="${f(9 * k)} ${f(7 * k)}" opacity="0.9"/>`;

  // Numbered badges
  s += badge(cx + 30 * k, py - 4 * k, 1, 13);
  s += badge(cx + R * 0.79, cy - R * 0.62, 2, 13);
  s += badge(cx + R * 0.79, cy + R * 0.79, 3, 13);
  s += badge(cx - 88 * k, cy - 46 * k, 4, 13);
  s += badge(cx - R * 0.98, cy + R * 0.72, 5, 13);
  return s;
}

function miniSigil(cx, cy, R, state = 'ready') {
  let s = '';
  const k = R / 22;
  const warm = state === 'ready' ? C.amber : state === 'active' ? C.cream : C.blueLight;
  const ringCol = state === 'relapse' ? C.blue : C.gold;
  const inkCol = state === 'relapse' ? '#3B4A64' : C.ink;
  s += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(R * 0.98)}" fill="${state === 'relapse' ? '#1E2A3A' : C.deep}"/>`;
  for (let i = 0; i < 8; i++) {
    const a = -Math.PI / 2 + i * Math.PI / 4;
    const inner = R * 0.42, outer = R * 0.9;
    const ca = Math.cos(a), sa = Math.sin(a), nx = -sa, ny = ca;
    const w = R * 0.16;
    const d = `M${f(cx + ca * inner)} ${f(cy + sa * inner)} Q${f(cx + ca * ((inner + outer) / 2) + nx * w)} ${f(cy + sa * ((inner + outer) / 2) + ny * w)} ${f(cx + ca * outer)} ${f(cy + sa * outer)} Q${f(cx + ca * ((inner + outer) / 2) - nx * w)} ${f(cy + sa * ((inner + outer) / 2) - ny * w)} ${f(cx + ca * inner)} ${f(cy + sa * inner)} Z`;
    s += `<path d="${d}" fill="${warm}" opacity="${state === 'relapse' ? 0.4 : 1}"/>`;
  }
  s += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(R)}" fill="none" stroke="${inkCol}" stroke-width="${f(3.2 * k)}"/>`;
  s += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(R * 0.91)}" fill="none" stroke="${ringCol}" stroke-width="${f(1.2 * k)}" opacity="0.85"/>`;
  s += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(R * 0.42)}" fill="${warm}" opacity="${state === 'active' ? 0.4 : 0.18}"/>`;
  // bell
  s += `<path d="M${f(cx - R * 0.29)} ${f(cy + R * 0.15)} Q${f(cx - R * 0.25)} ${f(cy - R * 0.05)} ${f(cx)} ${f(cy - R * 0.24)} Q${f(cx + R * 0.25)} ${f(cy - R * 0.05)} ${f(cx + R * 0.29)} ${f(cy + R * 0.15)} Q${f(cx)} ${f(cy + R * 0.21)} ${f(cx - R * 0.29)} ${f(cy + R * 0.15)} Z" fill="${state === 'relapse' ? C.blueLight : C.cream}"/>`;
  s += `<circle cx="${f(cx)}" cy="${f(cy - R * 0.02)}" r="${f(R * 0.045)}" fill="${C.warm}" opacity="${state === 'relapse' ? 0.5 : 1}"/>`;
  // pointer
  s += `<path d="M${f(cx)} ${f(cy - R * 1.22)} L${f(cx + R * 0.08)} ${f(cy - R * 1.06)} L${f(cx)} ${f(cy - R * 0.9)} L${f(cx - R * 0.08)} ${f(cy - R * 1.06)} Z" fill="${state === 'relapse' ? C.blueLight : C.cream}"/>`;
  if (state === 'relapse') {
    s += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(R * 0.55)}" fill="${C.blue}" opacity="0.22"/>`;
  }
  return s;
}

function drawCard(x, y, w, h, kind) {
  const cx = x + w / 2;
  let s = `<g>`;
  // card body + frame grammar (scale ~3.4x from 97x59)
  s += rounded(x, y, w, h, 17, C.cardDark);
  s += rounded(x, y, w, h, 17, 'none', C.ink, 11);
  s += rounded(x + 14, y + 14, w - 28, h - 28, 12, 'none', C.gold, 3.2);
  // top ticks + dots, slightly uneven by hand
  for (const dx of [-0.2, -0.1, 0, 0.1, 0.2]) {
    s += rounded(cx + dx * w - 2.2, y + 6, 4.4, 13, 2, C.gold);
  }
  for (const dx of [-0.28, 0.28]) {
    s += `<circle cx="${f(cx + dx * w)}" cy="${f(y + 8)}" r="4.2" fill="${C.gold}"/>`;
  }
  // bottom band
  s += rounded(cx - w * 0.36, y + h - 24, w * 0.72, 9, 3, C.ink, C.gold, 1.2);

  if (kind === 'highwater') {
    // low water wash
    s += `<path d="M${f(x + 26)} ${f(y + h - 48)} Q${f(x + w * 0.26)} ${f(y + h - 62)} ${f(x + w * 0.5)} ${f(y + h - 50)} T${f(x + w - 26)} ${f(y + h - 50)} L${f(x + w - 26)} ${f(y + h - 28)} L${f(x + 26)} ${f(y + h - 28)} Z" fill="${C.water}" opacity="0.38"/>`;
    // three teal water ribbons
    for (let i = 0; i < 3; i++) {
      const yy = y + h - 57 + i * 12;
      const pts = [];
      for (let j = 0; j <= 26; j++) {
        const t = j / 26;
        const xx = x + 34 + t * (w - 68);
        pts.push([xx, yy + Math.sin(t * TAU * (1.7 + i * 0.22) + i * 1.8) * (4.6 - i * 0.7) + (i - 1) * 2]);
      }
      s += ink(pts, { width: i === 0 ? 5 : 3.2, wobble: 1.2, seed: 41 + i, color: i === 2 ? C.water : C.teal, opacity: i === 0 ? 0.95 : 0.8, taper: 0.4 });
    }
    // reeds, left and right edges
    for (let i = 0; i < 7; i++) {
      const rightSide = i > 3;
      const baseX = rightSide ? x + w - 48 - (i - 4) * 16 : x + 44 + i * 15;
      const baseY = y + h - 40;
      const lean = (i - 3) * 5.5;
      const topX = baseX + lean + (rightSide ? 9 : -7);
      const topY = y + 40 + (i % 3) * 12;
      const pts = quad([baseX, baseY], [baseX + lean * 0.25, (baseY + topY) / 2], [topX, topY], 14);
      s += ink(pts, { width: 3.2, wobble: 0.5, seed: 50 + i, color: i % 2 ? C.gold : C.amber, taper: 0.55 });
      if (i === 0 || i === 3 || i === 5) {
        // seed head: short tapered capsule
        s += ink([[topX, topY - 11], [topX + 1.5, topY + 3]], { width: 8, wobble: 0.4, seed: 70 + i, color: i % 2 ? C.amber : C.gold, taper: 0.22 });
      }
    }
    // heron standing left-lower, in cream/gold ink
    const hx = x + 132, hy = y + h - 74;
    // legs
    s += ink([[hx + 6, hy + 15], [hx + 4, hy + 32], [hx + 11, hy + 38]], { width: 2.4, seed: 81, color: C.gold, taper: 0.35 });
    s += ink([[hx - 4, hy + 15], [hx - 2, hy + 30], [hx - 9, hy + 36]], { width: 2.4, seed: 82, color: C.gold, taper: 0.35 });
    // body
    s += `<ellipse cx="${f(hx)}" cy="${f(hy)}" rx="30" ry="17" fill="${C.cream}" transform="rotate(-12 ${f(hx)} ${f(hy)})"/>`;
    s += `<path d="M${f(hx - 18)} ${f(hy - 3)} Q${f(hx - 4)} ${f(hy + 10)} ${f(hx + 18)} ${f(hy + 2)}" fill="none" stroke="${C.gold}" stroke-width="2.2" stroke-linecap="round"/>`;
    // S-neck and head
    const neck = cubic([hx + 21, hy - 9], [hx + 40, hy - 36], [hx + 12, hy - 52], [hx + 28, hy - 64], 26);
    s += ink(neck, { width: 8.5, wobble: 0.8, seed: 83, color: C.cream, taper: 0.22, rough: 0.1 });
    s += `<circle cx="${f(hx + 29)}" cy="${f(hy - 66)}" r="9" fill="${C.cream}"/>`;
    s += `<path d="M${f(hx + 36)} ${f(hy - 70)} L${f(hx + 66)} ${f(hy - 64)} L${f(hx + 37)} ${f(hy - 60)} Z" fill="${C.warm}"/>`;
    s += `<circle cx="${f(hx + 31)}" cy="${f(hy - 69)}" r="1.7" fill="${C.ink}"/>`;
    // floating seed lights
    for (const [sx, sy, r] of [[x + 236, y + 55, 4.5], [x + 268, y + 78, 3.2], [x + 247, y + 105, 2.8], [x + 288, y + 112, 2.4], [x + 73, y + 100, 3]]) {
      s += `<circle cx="${f(sx)}" cy="${f(sy)}" r="${f(r)}" fill="${C.cream}" opacity="0.9"/>`;
      s += `<path d="M${f(sx - r * 2)} ${f(sy)} L${f(sx + r * 2)} ${f(sy)} M${f(sx)} ${f(sy - r * 2)} L${f(sx)} ${f(sy + r * 2)}" stroke="${C.amber}" stroke-width="1.2" opacity="0.7"/>`;
    }
  } else {
    // First Sun: stepped citadel left/centre
    const baseY = y + h - 38;
    const tier = (bx, by, bw, bh) => rounded(bx, by, bw, bh, 2, C.cardMid, C.gold, 2);
    const cxC = x + 126;
    s += tier(cxC - 44, baseY - 26, 88, 26);
    s += tier(cxC - 34, baseY - 52, 68, 26);
    s += tier(cxC - 24, baseY - 76, 48, 24);
    s += tier(cxC - 14, baseY - 98, 28, 22);
    s += `<path d="M${f(cxC - 18)} ${f(baseY - 98)} L${f(cxC)} ${f(baseY - 124)} L${f(cxC + 18)} ${f(baseY - 98)} Z" fill="${C.cardMid}" stroke="${C.gold}" stroke-width="2"/>`;
    s += `<path d="M${f(cxC)} ${f(baseY - 124)} L${f(cxC)} ${f(baseY - 142)} L${f(cxC + 18)} ${f(baseY - 135)} L${f(cxC)} ${f(baseY - 128)}" fill="${C.warm}" stroke="${C.gold}" stroke-width="1.5"/>`;
    // windows
    for (const [wx, wy] of [[cxC - 24, baseY - 20], [cxC + 12, baseY - 20], [cxC - 14, baseY - 45], [cxC + 8, baseY - 45], [cxC - 2, baseY - 68], [cxC - 4, baseY - 90]]) {
      s += rounded(wx, wy, 5.5, 9, 1.5, C.amber);
    }
    // bell-sun on the right, low
    const sx = x + w - 98, sy = baseY - 48;
    s += `<circle cx="${f(sx)}" cy="${f(sy)}" r="48" fill="${C.warm}" opacity="0.2"/>`;
    for (let i = 0; i < 9; i++) {
      const a = -Math.PI * 0.95 + i * (Math.PI * 1.9 / 8);
      const r0 = 37, r1 = 47 + (i % 2) * 4;
      s += ink([[sx + Math.cos(a) * r0, sy + Math.sin(a) * r0], [sx + Math.cos(a) * r1, sy + Math.sin(a) * r1]], { width: 4, seed: 90 + i, color: i % 2 ? C.gold : C.amber, taper: 0.55, step: 2 });
    }
    const dome = `M${f(sx - 34)} ${f(sy + 20)} Q${f(sx - 29)} ${f(sy - 6)} ${f(sx - 12)} ${f(sy - 20)} Q${f(sx)} ${f(sy - 34)} ${f(sx + 12)} ${f(sy - 20)} Q${f(sx + 29)} ${f(sy - 6)} ${f(sx + 34)} ${f(sy + 20)} Q${f(sx)} ${f(sy + 28)} ${f(sx - 34)} ${f(sy + 20)} Z`;
    s += `<path d="${dome}" fill="${C.cream}" stroke="${C.warm}" stroke-width="2.5"/>`;
    s += `<path d="M${f(sx - 24)} ${f(sy + 12)} Q${f(sx)} ${f(sy + 18)} ${f(sx + 24)} ${f(sy + 12)}" fill="none" stroke="${C.gold}" stroke-width="2" stroke-linecap="round"/>`;
    s += `<circle cx="${f(sx)}" cy="${f(sy - 2)}" r="5.5" fill="${C.warm}"/>`;
    // ground line
    s += ink([[x + 42, baseY + 2], [x + w * 0.36, baseY - 1], [x + w * 0.66, baseY + 2], [x + w - 42, baseY]], { width: 3, seed: 101, color: C.gold, opacity: 0.7, taper: 0.3 });
    // lantern glints
    for (const [lx, ly, r] of [[x + 226, y + 54, 4.4], [x + 276, y + 42, 3.2], [x + 292, y + 78, 3.8], [x + 58, y + 78, 3.4], [x + 83, y + 52, 2.6], [x + 176, y + 44, 3]]) {
      s += `<path d="M${f(lx)} ${f(ly - r * 1.9)} L${f(lx + r)} ${f(ly)} L${f(lx)} ${f(ly + r * 1.9)} L${f(lx - r)} ${f(ly)} Z" fill="${C.amber}" opacity="0.95"/>`;
      s += `<circle cx="${f(lx)}" cy="${f(ly)}" r="${f(r * 0.45)}" fill="${C.cream}"/>`;
      s += `<circle cx="${f(lx)}" cy="${f(ly)}" r="${f(r * 2.2)}" fill="${C.amber}" opacity="0.12"/>`;
    }
  }
  s += `</g>`;
  return s;
}

function drawBoard() {
  let s = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">`;
  s += `<defs>
    <radialGradient id="paperGlow" cx="35%" cy="20%" r="90%">
      <stop offset="0" stop-color="#FFF9EC"/><stop offset="1" stop-color="${C.paper}"/>
    </radialGradient>
  </defs>`;
  s += `<rect width="${W}" height="${H}" fill="url(#paperGlow)"/>`;

  // Header
  s += text(48, 42, 'DAWN CHORUS · HUMAN-TOUCH REFERENCE', { size: 13, weight: 700, spacing: 3, fill: C.ink, opacity: 0.72 });
  s += text(48, 90, 'Owner hand-touch tracing board', { family: SERIF, size: 43, weight: 700 });
  s += text(48, 117, 'Agent-made guide for the Rive Editor pass — technique reference only, not handwork.', { size: 15.5, fill: C.muted });
  // right header note
  s += rounded(1056, 34, 500, 74, 12, '#F7EEDC', C.panelEdge, 1.2);
  s += text(1074, 58, 'TRACE / REFERENCE ONLY — DO NOT SHIP AS GAME ART', { size: 11.5, weight: 700, spacing: 1.4, fill: C.ink });
  s += text(1074, 80, 'Board v1 · 2 Jan 2027 · deterministic ink code (Dev C)', { size: 12.5, fill: C.muted });
  s += text(1074, 97, 'Borrowed as grammar: geomotion, vex, anidoodle, sketch-mechanisms, line-art-animation, manim-handdraw.', { size: 9.6, fill: C.muted });

  // ---------- Panel 1: Dawn Sigil ----------
  const p1 = { x: 44, y: 138, w: 900, h: 692 };
  s += panel(p1.x, p1.y, p1.w, p1.h, '1', 'DAWN SIGIL — music-box dawn dial',
    '128 × 128 artboard · displays at 42–48 px · Ray1–Ray8 are rotated 45° clockwise by their parent, so draw each pin pointing UP.');
  const dcx = p1.x + 272, dcy = p1.y + 362, DR = 158;
  s += drawDial(dcx, dcy, DR);

  // Legend
  const lx = p1.x + 502, ly = p1.y + 100;
  const legend = [
    ['1', 'SigilPointer', 'diamond + warm dot at the top; stays fixed.'],
    ['2', 'BoilRing1–3', 'outer plum ink ring + inner gold hairline; three separate hand passes, 12 fps.'],
    ['3', 'Ray1–8', 'eight pin petals, 45° apart; parent rotates them; charge lights 1→8.'],
    ['4', 'SigilCore', 'bell-sun + pearl; SigilBase holds the base ring + pin dots; keep stable.'],
    ['5', 'SigilRelapse', 'cool blue overlay (#93C5FD / #BFDBFE); no wobble; must not read as damage.'],
  ];
  let yy = ly;
  for (const [n, name, desc] of legend) {
    s += badge(lx + 12, yy - 4, n, 11);
    s += text(lx + 32, yy, name, { size: 14.5, weight: 700 });
    // wrap desc manually to ~48 chars
    const words = desc.split(' ');
    let line = '', lineY = yy + 19;
    for (const w of words) {
      if ((line + ' ' + w).trim().length > 52) { s += text(lx + 32, lineY, line.trim(), { size: 12.4, fill: C.muted }); lineY += 16; line = w; }
      else line = (line + ' ' + w).trim();
    }
    if (line) s += text(lx + 32, lineY, line, { size: 12.4, fill: C.muted });
    yy = lineY + 26;
  }
  // binding note box
  s += rounded(lx - 4, p1.y + 430, 372, 74, 10, '#F4EBDA', '#E2D2B8', 1);
  s += text(lx + 10, p1.y + 449, 'KEEP NAMES & BINDINGS', { size: 11.5, weight: 700, spacing: 1.2 });
  s += text(lx + 10, p1.y + 467, 'SigilBase · Ray1–Ray8 · SigilCore', { size: 10.6, fill: C.muted, family: MONO });
  s += text(lx + 10, p1.y + 482, 'SigilReady · SigilActive · SigilRelapse', { size: 10.6, fill: C.muted, family: MONO });
  s += text(lx + 10, p1.y + 497, 'SigilPointer · BoilRing1–3 (artSigilBoil1–3)', { size: 10.6, fill: C.muted, family: MONO });

  // variant strip
  const sy = p1.y + 524;
  s += text(p1.x + 30, sy, 'THREE REAL RING VARIANTS', { size: 11.5, weight: 700, spacing: 1.3 });
  s += text(p1.x + 30, sy + 16, 'Draw 3 separate passes; hold ~83 ms.', { size: 11.4, fill: C.muted });
  const svy = sy + 80;
  for (let i = 0; i < 3; i++) {
    const vx = p1.x + 104 + i * 132, vy = svy;
    s += rounded(vx - 58, vy - 44, 116, 88, 10, '#FFFFFF', '#E5D6BF', 1);
    s += `<circle cx="${f(vx)}" cy="${f(vy)}" r="30" fill="${C.deep}"/>`;
    s += ring(vx, vy, 30, { width: 4.4, wobble: 1.25, seed: 3 + i * 5, color: C.ink });
    s += ring(vx, vy, 27, { width: 1.5, wobble: 0.8, seed: 8 + i * 4, color: C.gold, opacity: 0.95 });
    s += text(vx, vy + 56, `variant ${i + 1}`, { size: 11.5, anchor: 'middle', fill: C.muted });
  }
  // actual size previews
  s += text(lx + 2, sy, 'ACTUAL SIZE · 44 px', { size: 11.5, weight: 700, spacing: 1.3 });
  s += text(lx + 2, sy + 16, 'Check readability before adding detail.', { size: 11.4, fill: C.muted });
  const states = [['ready', 'READY'], ['active', 'ACTIVE'], ['relapse', 'RELAPSE']];
  for (let i = 0; i < 3; i++) {
    const mx = lx + 46 + i * 118, my = svy;
    s += miniSigil(mx, my, 22, states[i][0]);
    s += text(mx, my + 54, states[i][1], { size: 11, anchor: 'middle', fill: C.muted, weight: 700 });
  }

  // ---------- Panel 2: Boil + states ----------
  const p2 = { x: 964, y: 138, w: 592, h: 692 };
  s += panel(p2.x, p2.y, p2.w, p2.h, '2', 'BOIL + STATES — what the script drives', 'Bindings drive opacity, scale and boil — draw the art, not the data.');

  // boil strip
  let by = p2.y + 102;
  s += text(p2.x + 30, by, 'BOIL PATTERN · 12 fps · on twos at 24 fps', { size: 11.5, weight: 700, spacing: 1.2 });
  s += text(p2.x + 30, by + 17, 'artSigilBoil1–3 follow [A, B, C, B, C, A, C, A, B, A, C, B] — no 1-2-3 cycle.', { size: 11.2, fill: C.muted });
  const pattern = [0, 1, 2, 1, 2, 0, 2, 0, 1, 0, 2, 1];
  const cellW = 41, cellH = 58, gap = 4;
  const bx0 = p2.x + 30, by0 = by + 30;
  const variantBg = ['#EADBC8', '#F5D8A6', '#D8EAE5'];
  for (let i = 0; i < 12; i++) {
    const v = pattern[i];
    const cx = bx0 + i * (cellW + gap);
    s += rounded(cx, by0, cellW, cellH, 8, variantBg[v], '#D8C6AA', 1);
    s += ring(cx + cellW / 2, by0 + 22, 11, { width: 2.2, wobble: 0.6, seed: 3 + v * 5, color: C.ink });
    s += ring(cx + cellW / 2, by0 + 22, 9.7, { width: 0.9, wobble: 0.3, seed: 8 + v * 4, color: C.gold });
    s += text(cx + cellW / 2, by0 + 50, ['A', 'B', 'C'][v], { size: 11.5, weight: 700, anchor: 'middle' });
  }

  // states
  let stY = p2.y + 252;
  s += text(p2.x + 30, stY, 'STATE BEATS — draw the layers; the runtime springs them', { size: 11.5, weight: 700, spacing: 1.1 });
  const beats = [
    ['CHARGE', 'pins light in order 1→8; ring stays steady.'],
    ['READY', 'short tighten then 1.00→1.08→1.00 overshoot over 140–180 ms; keep bell-sun readable.'],
    ['ACTIVE', 'warm centre + pointer glow while casting; height of restrained glow, no extra symbols.'],
    ['RELAPSE', 'cool blue overlay eases in; dims warmth without shrinking or reading as damage.'],
  ];
  stY += 23;
  for (const [name, desc] of beats) {
    s += rounded(p2.x + 30, stY - 14, 82, 21, 6, name === 'RELAPSE' ? '#DCEBFA' : '#F0E2CC');
    s += text(p2.x + 71, stY + 1, name, { size: 10.5, weight: 700, anchor: 'middle', spacing: 0.8 });
    s += text(p2.x + 124, stY + 1, desc, { size: 11.8, fill: C.muted });
    stY += 27;
  }
  // ready curve
  const gx = p2.x + 30, gy = p2.y + 395, gw = 532, gh = 74;
  s += rounded(gx, gy, gw, gh, 10, '#F4EBDA', '#E2D2B8', 1);
  s += text(gx + 12, gy + 18, 'READY BEAT — demo/key reference only', { size: 10.5, weight: 700, spacing: 0.8 });
  const x0 = gx + 34, x1 = gx + gw - 28, yBase = gy + 52, yHigh = gy + 24;
  s += `<line x1="${x0}" y1="${yBase}" x2="${x1}" y2="${yBase}" stroke="${C.muted}" stroke-width="1" opacity="0.5"/>`;
  s += `<path d="M${f(x0)} ${f(yBase)} L${f(x0 + 100)} ${f(yBase - 3)} Q${f(x0 + 175)} ${f(yBase - 4)} ${f(x0 + 210)} ${f(yHigh)} Q${f(x0 + 250)} ${f(yBase + 2)} ${f(x0 + 300)} ${f(yBase - 1)} L${f(x0 + 410)} ${f(yBase - 1)}" fill="none" stroke="${C.ink}" stroke-width="2.6" stroke-linecap="round"/>`;
  s += `<circle cx="${f(x0 + 210)}" cy="${f(yHigh)}" r="4" fill="${C.warm}"/>`;
  s += text(x0, gy + 68, '0 ms', { size: 9.5, fill: C.muted });
  s += text(x0 + 176, gy + 68, '~80 ms', { size: 9.5, fill: C.muted });
  s += text(x0 + 318, gy + 68, '~160 ms', { size: 9.5, fill: C.muted });
  s += text(x0 + 342, gy + 26, '1.08 peak', { size: 9.5, fill: C.muted });

  // palette
  const py = p2.y + 498;
  s += text(p2.x + 30, py, 'PALETTE — plum object, gold dawn, cool relapse', { size: 11.5, weight: 700, spacing: 1.1 });
  const swatches = [['Ink', C.ink], ['Deep', C.deep], ['Gold', C.gold], ['Amber', C.amber], ['Warm', C.warm], ['Cream', C.cream], ['Water', C.teal], ['Relapse', C.blue]];
  for (let i = 0; i < swatches.length; i++) {
    const [name, col] = swatches[i];
    const sx = p2.x + 30 + i * 65;
    s += rounded(sx, py + 12, 54, 31, 6, col, '#D8C6AA', 0.8);
    s += text(sx + 27, py + 56, name, { size: 9.3, anchor: 'middle', fill: C.muted });
    s += text(sx + 27, py + 68, col, { size: 8.4, anchor: 'middle', fill: C.muted, family: MONO });
  }

  // Do / Don't
  const dy = p2.y + 598;
  s += text(p2.x + 30, dy, 'DO', { size: 12, weight: 700, fill: '#2F6B55', spacing: 1.2 });
  s += text(p2.x + 308, dy, "DON'T", { size: 12, weight: 700, fill: '#8A3A32', spacing: 1.2 });
  const dos = ['One brush weight; top-left light.', 'Heavier ink on the lower-right.', 'Three real ring passes, held on twos.', 'Check at 42–48 px before detail.'];
  const donts = ["Don't warp one ring three times.", "Don't boil pins, core or pointer.", "Don't fight the READY label.", "Don't rename groups or bindings."];
  for (let i = 0; i < 4; i++) {
    s += text(p2.x + 30, dy + 22 + i * 17, '✓', { size: 11.5, weight: 700, fill: '#2F6B55' });
    s += text(p2.x + 47, dy + 22 + i * 17, dos[i], { size: 10.8, fill: C.muted });
    s += text(p2.x + 308, dy + 22 + i * 17, '×', { size: 12.5, weight: 700, fill: '#8A3A32' });
    s += text(p2.x + 325, dy + 22 + i * 17, donts[i], { size: 10.8, fill: C.muted });
  }

  // ---------- Panel 3: Cards ----------
  const p3 = { x: 44, y: 850, w: 900, h: 386 };
  s += panel(p3.x, p3.y, p3.w, p3.h, '3', 'ROUTE 4–5 CARD MOTIFS — hand-ink one motif',
    'Card4 Highwater · Card5 First Sun. Keep the card frame/ticks and text safe area; redraw one motif in 20–30 min.');
  const c4 = { x: 96, y: 934, w: 330, h: 201 };
  const c5 = { x: 476, y: 934, w: 330, h: 201 };
  s += drawCard(c4.x, c4.y, c4.w, c4.h, 'highwater');
  s += drawCard(c5.x, c5.y, c5.w, c5.h, 'firstsun');
  s += text(c4.x, 1160, 'Highwater — reeds · heron · teal water · seed-lights', { size: 11.6, weight: 700 });
  s += text(c5.x, 1160, 'First Sun — bell-sun · stepped citadel · lantern glints', { size: 11.6, weight: 700 });
  s += text(c4.x, 1180, 'Keep the middle band quiet; mark low + edges.', { size: 10.8, fill: C.muted });
  s += text(c5.x, 1180, 'Match first 3 owner cards: uneven ticks, one ink hand.', { size: 10.8, fill: C.muted });
  s += text(c4.x, 1214, 'Redraw by hand; do not import this board or paste it into scene.rml.', { size: 11, fill: C.ink, weight: 700 });

  // ---------- Panel 4: Proof ----------
  const p4 = { x: 964, y: 850, w: 592, h: 386 };
  s += panel(p4.x, p4.y, p4.w, p4.h, '4', 'PROOF — record + claim', 'Collect evidence while you draw, not after.');
  let py4 = p4.y + 100;
  const checks = [
    'Record from minute zero; a 30–90 s trim is enough.',
    '3–5 stills: hierarchy, keyframes, Graph Editor.',
    'Write file id + workspace (or reuse art file 2821712 / dawn-chorus-playtest).',
    'Keep the claim to what you actually drew in the Rive Editor.',
  ];
  for (const c of checks) {
    s += `<rect x="${f(p4.x + 30)}" y="${f(py4 - 12)}" width="13" height="13" rx="2.5" fill="none" stroke="${C.ink}" stroke-width="1.6"/>`;
    s += text(p4.x + 52, py4, c, { size: 12.4, fill: C.muted });
    py4 += 22;
  }
  // claim box
  s += rounded(p4.x + 28, p4.y + 194, p4.w - 56, 102, 10, '#2A1830');
  s += text(p4.x + 44, p4.y + 214, 'CLAIM TEMPLATE — fill only what is true', { size: 10.5, weight: 700, fill: C.cream, spacing: 1.1 });
  s += text(p4.x + 44, p4.y + 236, '“I hand-drew the Dawn Sigil — [bell-sun core, etched ring,', { size: 12.2, fill: C.cream, family: SERIF });
  s += text(p4.x + 44, p4.y + 253, 'eight pin petals, relapse overlay] — in the Rive Editor, and', { size: 12.2, fill: C.cream, family: SERIF });
  s += text(p4.x + 44, p4.y + 270, 'inked the [Highwater / First Sun] card motif; charging, spring', { size: 12.2, fill: C.cream, family: SERIF });
  s += text(p4.x + 44, p4.y + 287, 'and boil motion is driven by the game scripts.”', { size: 12.2, fill: C.cream, family: SERIF });
  // honesty box
  s += rounded(p4.x + 28, p4.y + 306, p4.w - 56, 66, 10, '#F4EBDA', '#E2D2B8', 1);
  s += text(p4.x + 42, p4.y + 323, 'HONESTY / PROVENANCE', { size: 10.5, weight: 700, spacing: 1.1 });
  s += text(p4.x + 42, p4.y + 339, 'This board is agent-made reference art (Dev C, 2 Jan 2027), generated with deterministic', { size: 10.4, fill: C.muted });
  s += text(p4.x + 42, p4.y + 352, 'ink code. It is not hand-drawn and earns no human-touch credit. No third-party assets are', { size: 10.4, fill: C.muted });
  s += text(p4.x + 42, p4.y + 365, 'imported. Use as a hidden reference; your own editor strokes are the only claim.', { size: 10.4, fill: C.muted });

  // Footer
  s += text(48, 1250, 'Dawn Chorus · human-touch tracing board v1 · generated by docs/dawn-chorus/visual-development/hand-touch.mjs', { size: 10.2, fill: C.muted, family: MONO });
  s += text(1556, 1250, 'Not handwork · not game art', { size: 10.2, fill: C.ink, anchor: 'end', weight: 700 });

  s += '</svg>';
  return s;
}

const svg = drawBoard();
const out = path.join(__dirname, 'hand-touch-board.svg');
fs.writeFileSync(out, svg + '\n');
console.log(`wrote ${out} (${(svg.length / 1024).toFixed(1)} KB)`);
