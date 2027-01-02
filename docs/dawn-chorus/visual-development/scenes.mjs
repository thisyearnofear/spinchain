// Dawn Chorus visual development — three illustrated key-art plates plus a
// gameplay-layout study. `node scenes.mjs` renders garden.jpg,
// orchestra.jpg, morning.jpg, garden-play.jpg and the directions.jpg
// triptych at 2000x3200 logical 1000x1600, JPEG q95.

import canvasPkg from '@napi-rs/canvas';
const { createCanvas, Path2D, loadImage } = canvasPkg;
import { writeFileSync, readFileSync } from 'node:fs';
import { mulberry, TAU, P, at, clip, glaze, lin, rad, ellipseD, pt, hair, sliver, leaf, flower, canopy, bough, star4, grain, setup } from './paint.mjs';
import { drawWhale } from './whale.mjs';
import { drawKeeper } from './keeper.mjs';

async function saveJpg(canvas, name) {
  writeFileSync(name, await canvas.encode('jpeg', 95));
  console.log('wrote', name);
}

const SUN = [685, 551];

// A coral poppy: six rotated copies of one curved petal silhouette, radial
// red-to-coral fill, veins, dark core, bright stamens.
function poppy(c, x, y, r, seed, facing = -Math.PI / 2) {
  const rnd = mulberry(seed);
  const petal = 'M0 0 C-16 -8 -32 -28 -19 -38 Q-16 -46 -8 -42 Q2 -50 8 -44 Q24 -49 26 -34 Q24 -18 0 0';
  const n = 6;
  for (let i = 0; i < n; i++) {
    const a = facing + (i / n) * TAU + (rnd() - 0.5) * 0.4;
    const s = r * (0.8 + rnd() * 0.45) / 46;
    at(c, x, y, s, a + Math.PI / 2, () => {
      P(c, petal, rad(c, 0, -24, 3, 46, [[0, '#7a1408'], [0.5, '#e0381a'], [1, '#ff8a5c']]));
      for (let v = -1; v <= 1; v++) {
        hair(c, 0, -4, v * 9, -22, v * 14, -38, 'rgba(90,16,8,0.5)', 0.7);
      }
    });
  }
  P(c, ellipseD(x, y, r * 0.16, r * 0.14), '#2a0d04');
  c.strokeStyle = '#f4d06a'; c.lineWidth = 1.2;
  for (let i = 0; i < 9; i++) {
    const a = rnd() * TAU;
    const sx = x + Math.cos(a) * r * 0.10, sy = y + Math.sin(a) * r * 0.09;
    hair(c, sx, sy, sx + Math.cos(a) * 4, sy + Math.sin(a) * 4, sx + Math.cos(a) * r * 0.24, sy + Math.sin(a) * r * 0.24, '#f4d06a', 1);
    P(c, ellipseD(sx + Math.cos(a) * r * 0.24, sy + Math.sin(a) * r * 0.24, 1.6, 1.6), '#ffe98a');
  }
}

// A small glazed-glass harp with gold filigree (play-study ornament):
// solid framed body, seven graduated cream strings, gold tuners.
function glassHarp(c, x, y, s, seed) {
  const rnd = mulberry(seed);
  at(c, x, y, s, 0, () => {
    const body = 'M-19 -3 Q-20 -56 -24 -86 Q-25 -100 -13 -95 Q31 -78 75 -95 Q88 -100 86 -86 L80 -4 Q31 16 -19 -3Z';
    P(c, body, '#0c1a2e', '#0a1225', 12);
    P(c, body, lin(c, 0, -95, 0, 7, [[0, seed === 71 ? '#48b7f0' : '#e99c35'], [0.75, '#152944'], [1, '#0b152f']]), '#f9ce74', 3.5);
    for (let i = 0; i < 7; i++) {
      const sx = -4 + 11.7 * i;
      const top = -84 + 8 * Math.sin(i * Math.PI / 6);
      const end = -17 + 6 * Math.sin(i * Math.PI / 6);
      hair(c, sx + 0.6, top + 0.6, sx + 2, (top + end) / 2, sx + 3, end, 'rgba(10,18,37,0.6)', 3);
      hair(c, sx, top, sx + 2, (top + end) / 2, sx + 3, end, `rgba(255,244,214,${0.75 + rnd() * 0.2})`, 2.5);
      P(c, ellipseD(sx + 3, end + 3, 3, 3), '#e8b23a', '#0b142a', 0.8);
    }
    star4(c, -12, -88, 4, '#fff3cf');
    star4(c, 74, -90, 3, '#fff3cf');
    P(c, ellipseD(31, 4, 8, 4), '#f4ecd8', '#8a5a1a', 1); // pearl foot
    hair(c, -10, -2, 30, 6, 78, -3, '#e8b23a', 3); // brass bridge
  });
}

// One glossy lane target ring (play-study overlay, not UI chrome).
function laneRing(c, x, y, r, core, rim) {
  P(c, ellipseD(x, y, r, r * 0.5), '#0d1230');
  P(c, ellipseD(x, y, r, r * 0.5), rad(c, x, y - r * 0.1, 2, r, [[0, core], [0.7, rim], [1, '#0d1230']]));
  P(c, ellipseD(x, y, r, r * 0.5), 'none', '#0d1230', 3);
  P(c, ellipseD(x, y, r * 0.82, r * 0.38), 'none', rim, 1.6);
  P(c, `M${pt(x - r * 0.7, y - r * 0.12)} A${r * 0.8} ${r * 0.4} 0 0 1 ${pt(x + r * 0.2, y - r * 0.3)}`, 'none', 'rgba(255,255,255,0.55)', 2.2);
}

// A colour-matched jewel note still: dark outer bezel, bright enamel
// face, inset head and stem — readable at phone size, no lettering.
function noteStill(c, x, y, s, col) {
  const blue = col === '#5aa8ff';
  at(c, x, y, s, 0, () => {
    P(c, ellipseD(0, 0, 30, 26), '#101d35', '#fff3cf', 2.8);
    P(c, ellipseD(0, 0, 24, 20), blue ? '#6bcaff' : '#ffbd3b', '#0b142a', 2.5);
    P(c, ellipseD(-4, 5, 6.6, 5), '#111a2e');
    P(c, 'M2 5 L2 -12 Q11 -12 13 -4 Q9 -7 2 -6Z', '#111a2e', '#111a2e', 2.3);
  });
}

// ------------------------------------------------------------ shared road
// The causeway guide: mid x and half-width at logical y.
function roadAt(y) {
  const t = Math.min(1, Math.max(0, (y - 790) / 810));
  const mid = 496 + 126 * Math.exp(-t * 12) - 128 * Math.sin(10 * t) * Math.exp(-t * 3.9);
  return [mid, 10 + 360 * Math.pow(t, 0.93)];
}

function roadPath() {
  const ys = [];
  let y = 790;
  while (y < 1640) { ys.push(y); const t = (y - 790) / 810; y += 5 + 65 * t * t; }
  ys.push(1640);
  let d = '';
  let first = true;
  for (const yy of ys) { const [m, h] = roadAt(yy); d += (first ? 'M' : 'L') + pt(m - h, yy) + ' '; first = false; }
  for (let i = ys.length - 1; i >= 0; i--) { const [m, h] = roadAt(ys[i]); d += 'L' + pt(m + h, ys[i]) + ' '; }
  return { d: d + 'Z', ys };
}

// ------------------------------------------------------------ garden scene
// Painted once; used for garden.jpg and (with play options) garden-play.jpg.
function gardenScene(c, opts = {}) {
  const play = !!opts.play;
  const rnd = mulberry(play ? 555 : 101);

  // sky: weathered teal -> pale ivory -> apricot at the horizon
  glaze(c, lin(c, 0, 0, 0, 1000, [
    [0, '#539da2'], [0.34, '#fff1bb'], [0.62, '#ffc07a'], [1, '#ffa773'],
  ]));

  // sun shaft of light off-centre right + warm ivory disc at (685,551)
  glaze(c, rad(c, SUN[0], SUN[1], 30, 560, [
    [0, 'rgba(255,250,220,0.9)'], [0.25, 'rgba(255,238,190,0.45)'], [0.6, 'rgba(255,220,150,0.14)'], [1, 'rgba(255,220,150,0)'],
  ]));
  P(c, ellipseD(SUN[0], SUN[1], 106, 106), rad(c, SUN[0], SUN[1], 10, 106, [[0, '#fffbe8'], [0.75, '#ffe9ac'], [1, 'rgba(255,224,150,0.55)']]));
  c.save(); c.globalAlpha = 0.4;
  P(c, ellipseD(SUN[0], SUN[1], 136, 136), 'none', '#fff2c8', 2);
  c.restore();
  for (let i = 0; i < 5; i++) star4(c, 200 + rnd() * 260, 120 + rnd() * 240, 2 + rnd() * 2.5, 'rgba(255,255,255,0.7)');

  // distant pale cloud plumes: scalloped directional strokes
  for (const [cx0, cy0, w0] of [[140, 300, 300], [520, 210, 360], [700, 560, 240], [180, 560, 200]]) {
    for (let i = 0; i < 24; i++) {
      const t = rnd();
      const x = cx0 + (rnd() - 0.5) * w0;
      const y = cy0 + Math.sin(t * 3.1) * 16 + (rnd() - 0.5) * 22;
      const len = 20 + rnd() * 46;
      sliver(c, x, y, x + len * 0.5, y - 4 - rnd() * 5, x + len, y - rnd() * 8,
        4 + rnd() * 5, 0.5, `rgba(255,240,214,${0.25 + rnd() * 0.4})`);
    }
  }

  // THE WHALE — high and clear of every branch
  const wpos = play ? [300, 300, 0.60, -0.12] : [164, 303, 0.82, -0.142];
  at(c, wpos[0], wpos[1], wpos[2], wpos[3], () => drawWhale(c, { seed: 42 }));

  for (let i = 0; i < 9; i++) {
    const x = 620 + rnd() * 330, y = 300 + rnd() * 260;
    hair(c, x - 6, y, x, y - 3 - rnd() * 3, x + 6, y, 'rgba(60,70,110,0.8)', 1.1);
  }

  // brushy ridge lines: irregular seeded profiles, tiny forest on ledges
  for (let i = 0; i < 3; i++) {
    const y0 = 600 + i * 66;
    const r = mulberry(300 + i * 17);
    let d = `M-40 ${y0 + 130}`;
    let prof = 0;
    for (let x = -40; x <= 1060; x += 26) {
      prof += (r() - 0.5) * (30 - i * 6);
      prof *= 0.86;
      const yv = y0 + 66 - Math.abs(prof) - Math.abs(Math.sin(x * 0.006 + i)) * (40 - i * 8);
      d += ` L${pt(x, yv)}`;
    }
    d += ` L1060 ${y0 + 200} L-40 ${y0 + 200}Z`;
    P(c, d, lin(c, 0, y0, 0, y0 + 160, [
      [0, `rgba(${150 - i * 30},${170 - i * 20},${215 - i * 20},${0.6 - i * 0.1})`],
      [1, `rgba(${110 - i * 20},${135 - i * 15},${185 - i * 18},${0.75 - i * 0.08})`],
    ]));
    // tiny blue forest planted on the ledges
    for (let j = 0; j < 60; j++) {
      const x = r() * 1000;
      const yv = y0 + 40 + r() * 60;
      leaf(c, x, yv, 5 + r() * 9, -Math.PI / 2 + (r() - 0.5) * 0.2, (r() - 0.5) * 3, 1.1,
        `rgba(${60 + i * 10},${110 + i * 10},${160 + i * 10},${0.6 - i * 0.08})`, false);
    }
  }

  // --- CONNECTED bell viaduct x493→1000, deck 716→600, feet on water 800
  {
    // wall band: deck curve on top, y=804 on the bottom
    let d = 'M493 716';
    for (let x = 493; x <= 1000; x += 20) {
      const t = (x - 493) / 507;
      d += ` L${pt(x, 716 - t * 116)}`;
    }
    d += ' L1000 804 L493 804 Z';
    // six piers at x_i; bays between with opening widths 43+10*i
    const piers = [];
    for (let i = 0; i < 6; i++) piers.push(493 + i * (507 / 5));
    const arches = [];
    for (let i = 0; i < 5; i++) {
      const w = 43 + 10 * i;
      const xc = (piers[i] + piers[i + 1]) / 2;
      const topT = (xc - 493) / 507;
      const deckY = 716 - topT * 116;
      const crown = deckY + 20;
      arches.push([xc - w / 2, 804, xc, crown, xc + w / 2, 804]);
      d += ` M${pt(xc - w / 2, 804)} L${pt(xc - w / 2, crown + 30)} Q${pt(xc, crown - 14)} ${pt(xc + w / 2, crown + 30)} L${pt(xc + w / 2, 804)} Z`;
    }
    const wallPath = new Path2D(d);
    c.fillStyle = lin(c, 500, 600, 500, 804, [[0, '#5a7a68'], [0.5, '#3f5f50'], [1, '#223c34']]);
    c.fill(wallPath, 'evenodd');
    // stone courses, confined to the wall
    c.save(); c.clip(wallPath, 'evenodd');
    for (let y = 640; y < 800; y += 16) {
      hair(c, 496, y, 740, y - 10, 998, y - 34, 'rgba(20,36,30,0.35)', 0.8);
    }
    c.restore();
    // gold rim around each arch + inner shade
    for (const [x0, y0, xc, crown, x1] of arches) {
      P(c, `M${pt(x0, 804)} L${pt(x0, crown + 30)} Q${pt(xc, crown - 14)} ${pt(x1, crown + 30)} L${pt(x1, 804)}`,
        'none', '#e0a94e', 1.8);
      P(c, `M${pt(x0 + 4, 804)} L${pt(x0 + 4, crown + 34)} Q${pt(xc, crown - 6)} ${pt(x1 - 4, crown + 34)} L${pt(x1 - 4, 804)}`,
        'rgba(10,24,20,0.35)');
    }
    // ornate parapet along the deck + cypress grove on the walk
    for (let x = 496; x <= 996; x += 14) {
      const t = (x - 493) / 507, dy = 716 - t * 116;
      P(c, `M${pt(x, dy)} L${pt(x, dy - 8)} L${pt(x + 3, dy - 8)} L${pt(x + 3, dy)} Z`, '#2a4a3c');
    }
    for (let x = 500; x <= 990; x += 42) {
      const t = (x - 493) / 507, dy = 716 - t * 116;
      leaf(c, x, dy - 8, 14 + rnd() * 12, -Math.PI / 2 + (rnd() - 0.5) * 0.14, (rnd() - 0.5) * 4, 1.6, '#0f4a3c', true);
    }
    // terracotta domed belltower at x815 with arched arcade
    {
      const bx = 815, by = 640;
      P(c, `M${pt(bx - 20, by)} L${pt(bx - 20, by - 74)} L${pt(bx + 20, by - 74)} L${pt(bx + 20, by)} Z`, '#b8542e');
      P(c, `M${pt(bx - 24, by - 74)} Q${pt(bx, by - 108)} ${pt(bx + 24, by - 74)} Z`, '#d8724a');
      P(c, ellipseD(bx, by - 110, 3, 5), '#f4c35e');
      for (let j = -1; j <= 1; j++) {
        P(c, `M${pt(bx + j * 12 - 4, by)} L${pt(bx + j * 12 - 4, by - 30)} Q${pt(bx + j * 12, by - 40)} ${pt(bx + j * 12 + 4, by - 30)} L${pt(bx + j * 12 + 4, by)} Z`, '#4a2015');
        P(c, ellipseD(bx + j * 12, by - 24, 1.8, 2.6), '#ffcf7a');
      }
      P(c, `M${pt(bx - 24, by - 74)} L${pt(bx + 24, by - 74)}`, null, '#8a3a1e', 2);
    }
    // climbing vegetation hanging off the deck edge
    for (let x = 510; x <= 980; x += 30) {
      const t = (x - 493) / 507, dy = 716 - t * 116;
      const len = 12 + rnd() * 30;
      for (let j = 0; j < 8; j++) {
        const tt = j / 7;
        sliver(c, x + Math.sin(tt * 5 + x) * 3, dy + tt * len, x + Math.sin(tt * 5 + x) * 3 + 1, dy + tt * len + 3,
          x + Math.sin(tt * 5 + x) * 3 + 2, dy + tt * len + 5, 1.4 * (1 - tt * 0.5), 0.3,
          ['#1d6b54', '#3fae7c', '#8fd8a0'][j % 3]);
      }
    }
  }

  // --- the luminous jade lake y790→1600, with a REAL reflection: copy the
  // finished landscape above y790, flip it down with sine wobble + jitter
  {
    const snap = createCanvas(2000, 3200);
    snap.getContext('2d').drawImage(c.canvas, 0, 0);
    c.fillStyle = lin(c, 0, 790, 0, 1600, [
      [0, '#9fe0c0'], [0.25, '#4faf8e'], [0.6, '#1d6b5e'], [1, '#0b3f3a'],
    ]);
    c.fillRect(0, 790, 1000, 810);
    for (let y = 790; y < 1160; y += 2) {
      const sy = 790 - (y - 790); // mirror line at the water level
      if (sy < 4) break;
      const shift = Math.sin(y * 0.045) * 7 + (rnd() - 0.5) * 9;
      c.drawImage(snap, 0, sy * 2 - 4, 2000, 4, shift, y, 1000, 2);
    }
    // fade the reflection into teal depth — clipped to the lake only,
    // so the wash cannot reach the sun or the sky
    c.save(); c.beginPath(); c.rect(0, 790, 1000, 810); c.clip();
    glaze(c, lin(c, 0, 790, 0, 1180, [
      [0, 'rgba(60,160,140,0.25)'], [0.4, 'rgba(30,110,100,0.55)'], [0.8, 'rgba(11,63,58,0.85)'], [1, 'rgba(11,63,58,0.95)'],
    ]));
    c.restore();
    // hundreds of thin broken brushstrokes over the reflection
    for (let i = 0; i < 340; i++) {
      const y = 792 + rnd() * 360;
      const t = (y - 790) / 370;
      const x = rnd() * 1000;
      const len = 8 + rnd() * (26 + t * 60);
      sliver(c, x, y, x + len * 0.5, y + 0.5, x + len, y + 1,
        1 + t * 2, 0.3, `rgba(${140 + Math.floor(rnd() * 80)},${210 + Math.floor(rnd() * 30)},${190 + Math.floor(rnd() * 40)},${0.10 + rnd() * 0.22})`);
    }
    // light lane toward the sun at x~660
    for (let i = 0; i < 60; i++) {
      const y = 792 + rnd() * 330;
      const t = (y - 790) / 370;
      const x = 660 + (rnd() - 0.5) * (30 + t * 160);
      sliver(c, x, y, x + 6 + rnd() * 14, y + 0.5, x + 12 + rnd() * 30, y + 1,
        1.4 + t * 1.6, 0.3, `rgba(255,${215 + Math.floor(rnd() * 30)},150,${0.25 + rnd() * 0.3})`);
    }
    // edge-lit lily clusters + celadon ripples + lotus
    for (let i = 0; i < 8; i++) {
      const x = 80 + rnd() * 840, y = 860 + rnd() * 220;
      for (let j = 0; j < 6; j++) {
        const a = rnd() * TAU, rr = 6 + rnd() * 14;
        P(c, ellipseD(x + Math.cos(a) * rr, y + Math.sin(a) * rr * 0.45, rr * 0.8, rr * 0.36),
          `rgba(${26 + rnd() * 26},${110 + rnd() * 60},${80 + rnd() * 30},0.85)`);
        hair(c, x + Math.cos(a) * rr * 0.4, y + Math.sin(a) * rr * 0.18 - 1,
          x + Math.cos(a) * rr * 0.8, y + Math.sin(a) * rr * 0.36 - 2,
          x + Math.cos(a) * rr * 1.1, y + Math.sin(a) * rr * 0.5 - 2, 'rgba(255,220,150,0.4)', 0.7);
      }
      hair(c, x - 16, y + 8, x, y + 11, x + 18, y + 8, 'rgba(160,240,210,0.5)', 0.8);
      if (rnd() > 0.4) flower(c, x, y - 6, 8 + rnd() * 5, 6, '#fff8ea', '#ffe8c8', 300 + i, { centre: '#e8a838' });
    }
    for (let i = 0; i < 7; i++) {
      const x = 40 + rnd() * 920, y = 860 + rnd() * 240;
      P(c, ellipseD(x, y, 14 + rnd() * 22, 8 + rnd() * 10), lin(c, x, y - 10, x, y + 12, [[0, '#4a7a58'], [1, '#1d3a30']]));
      canopy(c, x, y - 4, 24, 8, ['#3fae7c', '#8fd8a0'], 400 + i, 16, -0.4);
    }
  }

  // --- the causeway: S-bend limestone with real thickness
  {
    const { d, ys } = roadPath();
    // deep sea-green side face hanging below both edges
    for (let i = 0; i < ys.length - 1; i++) {
      const y = ys[i], y2 = ys[i + 1];
      const t = (y - 790) / 810;
      const [m, h] = roadAt(y), [m2, h2] = roadAt(y2);
      const dep = 4 + 60 * t;
      P(c, `M${pt(m - h, y)} L${pt(m2 - h2, y2)} L${pt(m2 - h2 - 6, y2 + dep)} L${pt(m - h - 6, y + dep)} Z`, '#0e3833');
      P(c, `M${pt(m + h, y)} L${pt(m2 + h2, y2)} L${pt(m2 + h2 + 6, y2 + dep)} L${pt(m + h + 6, y + dep)} Z`, '#0e3833');
    }
    // solid substrate under the walk
    P(c, d, lin(c, 400, 790, 500, 1600, [[0, '#5a4a40'], [0.4, '#3a3450'], [1, '#241e38']]));
    clip(c, d, () => {
      // full-width piano keys: luminous honey-ivory rows banding down the
      // causeway, rose-slate near the cyclist's position
      const seams = [];
      for (let i = 0; i < ys.length - 1; i++) {
        const y = ys[i], hRow = ys[i + 1] - y;
        const t = Math.min(1, (y - 790) / 810);
        const [m, hf] = roadAt(y);
        const [m2, h2] = roadAt(y + hRow);
        const left = m - hf, right = m + hf;
        const step = Math.min(0.21 * hRow, 1.3 + t * 2);
        P(c, `M${left} ${y} L${right} ${y} L${m2 + h2} ${y + hRow - step} L${m2 - h2} ${y + hRow - step} Z`,
          lin(c, left, y, right, y, [[0, '#514456'], [0.19, '#9b7c78'], [0.55, '#ffdea5'], [0.85, '#c98f64'], [1, '#544158']]));
        // irregular engraved stone marks on each key
        const r = mulberry(900 + i);
        for (let k = 0; k < 3; k++) {
          const mx = left + r() * (right - left);
          hair(c, mx, y + hRow * 0.3, mx + 6 + r() * 14, y + hRow * 0.5, mx + 10 + r() * 20, y + hRow * 0.4,
            'rgba(60,44,60,0.35)', 0.8 + t * 1.2);
        }
        seams.push([y + hRow, i, m2, h2]);
        // ambient occlusion at the seam
        hair(c, m2 - h2, y + hRow - 1, m2, y + hRow + 1, m2 + h2, y + hRow - 1, 'rgba(16,14,34,0.4)', 1 + t * 2);
      }
      // navy accidentals inset from the left kerb on qualifying seams
      for (const [sy, i, m2, h2] of seams) {
        if (![0, 1, 3, 4, 5].includes(i % 7)) continue;
        const t = Math.min(1, (sy - 790) / 810);
        const left = m2 - h2;
        const kw = h2 * (0.28 + 0.04 * Math.sin(i));
        const kh = Math.min(0.6, 0.18 + t * 0.5) * (4 + 60 * t) + 6;
        P(c, `M${pt(left + 2, sy)} L${pt(left + 2 + kw, sy)} L${pt(left + 4 + kw * 0.9, sy + kh)} L${pt(left + 4, sy + kh)} Z`, '#141a3a');
        hair(c, left + 4, sy + kh, left + 4 + kw * 0.9, sy + kh, left + 6 + kw, sy + kh, '#c78f3a', 1 + t);
      }
      // quiet the instrument gloss inside the play mock
      if (play) {
        glaze(c, lin(c, 0, 800, 0, 1600, [[0, '#492f4240'], [0.53, '#28234292'], [1, '#151632da']]));
      } else {
        glaze(c, lin(c, 0, 800, 0, 1600, [[0, '#492f422e'], [0.53, '#28234266'], [1, '#1516329a']]));
      }
      // dappled pools of light, denser behind the rider
      const rk = mulberry(1200);
      for (let i = 0; i < 26; i++) {
        const t = rk();
        const y = 830 + t * t * 720;
        const [m, hf] = roadAt(y);
        const x = m + (rk() - 0.5) * hf * 1.5;
        const rr = (8 + rk() * 26) * (0.4 + t);
        P(c, ellipseD(x, y, rr, rr * 0.45), rad(c, x, y, 2, rr, [
          [0, `rgba(255,235,170,${0.4 + 0.25 * (y > 1200 && y < 1420 ? 1 : 0)})`], [1, 'rgba(255,235,170,0)'],
        ]));
      }
      // scattered petals on the pavement
      const rp = mulberry(1300);
      for (let i = 0; i < 40; i++) {
        const t = rp();
        const y = 830 + t * t * 700;
        const [m, hf] = roadAt(y);
        P(c, ellipseD(m + (rp() - 0.5) * hf * 1.7, y, 1.6 + t * 2, 1 + t), `rgba(255,${140 + rp() * 80 | 0},${110 + rp() * 60 | 0},0.8)`);
      }
    });
    // raised curved kerb stones + moss at both real edges
    for (const side of [-1, 1]) {
      for (let i = 0; i < ys.length - 1; i += 1) {
        const y = ys[i];
        const t = (y - 790) / 810;
        const [m, hf] = roadAt(y + 2);
        const x = m + side * (hf + 2);
        P(c, ellipseD(x, y + 3, 3 + t * 9, 2 + t * 5), t > 0.3 ? '#4a4258' : '#6a5a48');
        if (rnd() > 0.6) canopy(c, x + side * 4, y + 2, 8 + t * 10, 5, ['#3fae7c', '#8fd8a0'], 500 + i * 7 + side, 6, -0.5);
      }
    }
  }

  // --- the keeper riding the causeway toward the light
  const kp = play ? [504, 1324, 0.74] : [512, 1050, 1.19];
  at(c, kp[0], kp[1], kp[2], 0, () => drawKeeper(c, { seed: 11 }));

  // --- interlocking tree arch: two real trunks with bark ribbons
  P(c, 'M-40 1234 Q149 1080 89 910 C24 721 164 628 74 422 Q18 226 380 93 Q494 16 691 -32 L-42 -40 Z', '#102835');
  P(c, 'M1060 1270 Q869 1151 924 984 C1019 743 835 692 917 506 C1030 219 852 89 610 -20 L1060 -50 Z', '#112538');
  // bark ribbons + lit grain, confined to the trunk masses
  clip(c, 'M-40 1234 Q149 1080 89 910 C24 721 164 628 74 422 Q18 226 380 93 Q494 16 691 -32 L-42 -40 Z', () => {
    for (let i = 0; i < 8; i++) {
      const t = i / 7;
      hair(c, -30 + t * 90, 1180 - t * 700, 30 + t * 70, 800 - t * 500, 60 + t * 260, 300 - t * 200,
        `rgba(${60 + i * 12},${90 + i * 8},${90 + i * 4},0.5)`, 3 - t * 1.6);
    }
  });
  clip(c, 'M1060 1270 Q869 1151 924 984 C1019 743 835 692 917 506 C1030 219 852 89 610 -20 L1060 -50 Z', () => {
    for (let i = 0; i < 8; i++) {
      const t = i / 7;
      hair(c, 1030 - t * 80, 1200 - t * 700, 950 - t * 60, 800 - t * 460, 920 - t * 200, 320 - t * 190,
        `rgba(${60 + i * 12},${90 + i * 8},${90 + i * 4},0.45)`, 3 - t * 1.6);
    }
  });
  // root boulders at the shores
  for (const bx of [10, 46, 986, 950]) {
    P(c, ellipseD(bx, 1180 + (bx % 3) * 30, 18 + (bx % 5) * 4, 10 + (bx % 4) * 3), '#1d2f33');
  }
  // distinct dark leafy masses placed around the frame
  const groups = play
    ? [[140, 122, 190, 112], [300, 20, 220, 91], [520, -14, 165, 94], [760, 64, 200, 99], [870, 210, 120, 140], [130, 276, 90, 128], [120, 556, 110, 110], [860, 620, 100, 120], [180, 906, 110, 76], [840, 906, 140, 104]]
    : [[25, 122, 200, 112], [217, 32, 230, 91], [492, -14, 165, 94], [870, 64, 240, 99], [977, 210, 144, 140], [21, 276, 101, 128], [0, 556, 137, 122], [980, 625, 104, 123], [101, 906, 114, 76], [924, 912, 158, 104]];
  groups.forEach(([x, y, w, h], i) => bough(c, x, y, w, h, 1600 + i * 13, SUN));
  // thicken the clusters around the framing trees, keeping mass below the
  // top edge and behind the bottom flowers — clear of whale and the notes
  for (const [x, y, w, h] of [[142, 105, 232, 119], [306, 46, 236, 117], [780, 73, 188, 156], [985, 406, 182, 216], [4, 732, 238, 258], [69, 789, 235, 102], [19, 1048, 296, 189], [926, 1072, 242, 185], [81, 1142, 301, 206], [931, 1226, 345, 237], [77, 1290, 335, 210], [990, 1376, 305, 199]]) {
    bough(c, play ? x * 0.81 + 95 : x, y, w, h, 1800 + x, [500, 820]);
  }
  // small warm middle-ground flowers embedded in the foliage
  {
    const rf = mulberry(2400);
    for (const [x, y, w, h] of groups) {
      for (let i = 0; i < 3; i++) {
        flower(c, x + (rf() - 0.5) * w * 0.7, y + (rf() - 0.5) * h * 0.6, 4 + rf() * 5, 5,
          '#ff9a5c', '#e0602a', 2500 + i * 11 + x, { centre: '#4a1a08' });
      }
    }
  }

  // massive tapered wisteria sprays anchored on the branches, three
  // adjacent chains per spray, petals thickening toward the tips
  for (const [side, xs] of [[1, 40], [-1, 940]]) {
    const r = mulberry(1700 + side);
    for (let i = 0; i < 17; i++) {
      const x = xs + side * (10 + r() * 110);
      const y0 = 32 + r() * 65;
      const len = 90 + r() * 190;
      // thin curved dark-green stem from the canopy into the cluster
      hair(c, x + side * 10, y0 - 24, x + side * 5, y0 - 8, x, y0, '#1d4a38', 1.8);
      for (const off of [-6, 0, 6]) {
        for (let j = 0; j < 30; j++) {
          const t = j / 29;
          const dx = x + off + Math.sin(t * 6 + i + off) * 7 * (1 - t * 0.6);
          const col = t < 0.4 ? (i % 2 ? '#8a68c8' : '#6a58a8') : t < 0.75 ? (i % 2 ? '#b898e8' : '#9a88d8') : (i % 3 ? '#e8dcf8' : '#f4eefc');
          sliver(c, dx, y0 + t * len, dx + (r() - 0.5) * 3, y0 + t * len + 4, dx + (r() - 0.5) * 4, y0 + t * len + 7,
            5 * (1 - t * 0.55), 0.4, col);
          if (r() > 0.82) sliver(c, dx + 6, y0 + t * len, dx + 8, y0 + t * len + 3, dx + 10, y0 + t * len + 5, 1.4, 0.2, '#fff8ea');
        }
      }
      if (r() > 0.4) P(c, ellipseD(x + side * 3, y0 + len + 5, 3.4, 4.4), '#f4eefc');
    }
  }
  // glowing motes in the shaded air
  for (let i = 0; i < 26; i++) {
    const x = rnd() * 1000, y = 200 + rnd() * 900;
    P(c, ellipseD(x, y, 1.4 + rnd() * 1.8, 1.4 + rnd() * 1.8), `rgba(255,${220 + Math.floor(rnd() * 30)},150,${0.3 + rnd() * 0.4})`);
  }

  // --- foreground cornucopia banks at both bottom edges
  const bankX = play ? [60, 940] : [-10, 1030];
  for (const [si, xs] of [[0, bankX[0]], [1, bankX[1]]]) {
    const side = si === 0 ? 1 : -1;
    const r = mulberry(si * 991 + 7);
    // thick curved stalks rising from the bottom edge
    for (let i = 0; i < 26; i++) {
      const x = xs + side * (10 + r() * 150);
      const len = 120 + r() * 320;
      const a = -Math.PI / 2 + side * (0.12 + r() * 0.5);
      sliver(c, x, 1610, x + Math.cos(a) * len * 0.4 - side * 12, 1610 + Math.sin(a) * len * 0.4,
        x + Math.cos(a) * len - side * (16 + r() * 26), 1610 + Math.sin(a) * len,
        3.5 + r() * 4, 0.4, ['#0e2a28', '#1d4a38', '#14524a'][i % 3]);
    }
    // broad banana leaves with vein detail
    for (let i = 0; i < 10; i++) {
      const x = xs + side * (30 + r() * 160), y = 1600;
      const len = 100 + r() * 160;
      const a = -Math.PI / 2 + side * (0.3 + r() * 0.5);
      const tx = x + Math.cos(a) * len, ty = y + Math.sin(a) * len;
      sliver(c, x, y, x + Math.cos(a) * len * 0.5 + side * 14, y + Math.sin(a) * len * 0.5, tx, ty,
        16 + r() * 12, 1.2, ['#1d5a48', '#2a7a5a', '#3fae7c'][i % 3]);
      hair(c, x, y - 4, x + Math.cos(a) * len * 0.5 + side * 10, y + Math.sin(a) * len * 0.5, tx, ty,
        'rgba(200,255,210,0.4)', 0.9);
      for (let v = 0; v < 4; v++) {
        const tt = 0.2 + v * 0.18;
        hair(c, x + (tx - x) * tt, y + (ty - y) * tt, x + (tx - x) * tt + side * 10, y + (ty - y) * tt - 8,
          x + (tx - x) * tt + side * 18, y + (ty - y) * tt - 16, 'rgba(200,255,210,0.25)', 0.6);
      }
    }
    // ferns + nodding branch flowers
    for (let i = 0; i < 14; i++) {
      const x = xs + side * (40 + r() * 150), y = 1560 - r() * 260;
      const stemA = -Math.PI / 2 + side * (0.1 + r() * 0.4);
      const bx2 = x + Math.cos(stemA) * (40 + r() * 80), by2 = y + Math.sin(stemA) * (40 + r() * 80);
      sliver(c, x, y + 60, (x + bx2) / 2, (y + by2) / 2 + 12, bx2, by2, 2, 0.6, '#1d4a38');
      flower(c, bx2, by2, 7 + r() * 9, 6, i % 2 ? '#ff8a4a' : '#ffe8c8', i % 2 ? '#e8602a' : '#f8d9a0', 700 + i * 13 + side,
        { veins: 'rgba(120,40,10,0.4)', centre: '#3a1f08' });
    }
    // big coral poppies at varied angles + ivory daisies
    poppy(c, xs + side * (80 + r() * 30), 1500 - r() * 60, 60 + r() * 26, 913 + si, -Math.PI / 2 + side * 0.5);
    poppy(c, xs + side * (150 + r() * 40), 1440 - r() * 60, 42 + r() * 16, 933 + si, -Math.PI / 2 - side * 0.3);
    poppy(c, xs + side * (40 + r() * 30), 1420 - r() * 40, 34 + r() * 12, 949 + si, -Math.PI / 2 + side * 0.9);
    for (let i = 0; i < 5; i++) {
      flower(c, xs + side * (60 + r() * 170), 1380 + r() * 160, 8 + r() * 8, 7, '#fff8ea', '#f4ecd8', 960 + i * 7 + si, { centre: '#e8a838' });
    }
  }
  // thin dark occluding layer at the very corners + soft bokeh
  for (const [side, xs] of [[1, -30], [-1, 1030]]) {
    const r = mulberry(1900 + side);
    for (let i = 0; i < 8; i++) {
      const x = xs + side * r() * 60;
      sliver(c, x, 1600, x + side * 10, 1440 - r() * 200, x + side * 24, 1300 - r() * 240,
        8 + r() * 10, 1, 'rgba(10,20,22,0.9)');
    }
    for (let i = 0; i < 4; i++) {
      const x = xs + side * (60 + r() * 120), y = 1350 + r() * 200;
      P(c, ellipseD(x, y, 10 + r() * 18, 8 + r() * 12), rad(c, x, y, 2, 20, [[0, 'rgba(255,230,190,0.35)'], [1, 'rgba(255,230,190,0)']]));
    }
  }

  // vignette + paper tooth
  glaze(c, rad(c, 500, 760, 500, 1050, [[0, 'rgba(0,0,0,0)'], [1, 'rgba(10,16,40,0.34)']]));
  grain(c, 1000, 1600, play ? 17 : 7, 0.05);
}

async function garden() {
  const { canvas, c } = setup();
  gardenScene(c);
  return saveJpg(canvas, 'garden.jpg');
}

// ------------------------------------------------------------- Orchestra
function orchestra() {
  const { canvas, c } = setup();
  const rnd = mulberry(202);

  glaze(c, lin(c, 0, 0, 0, 1600, [
    [0, '#060a1e'], [0.4, '#0d1b4a'], [0.72, '#164a7a'], [1, '#1d8a8a'],
  ]));
  for (let i = 0; i < 260; i++) {
    const x = rnd() * 1000, y = rnd() * 1100;
    const r = rnd() * 1.4 + 0.4;
    P(c, ellipseD(x, y, r, r), `rgba(255,255,255,${0.3 + rnd() * 0.6})`);
    if (i % 37 === 0) star4(c, x, y, 3 + rnd() * 3, 'rgba(255,230,170,0.8)');
  }
  for (let i = 0; i < 3; i++) {
    c.strokeStyle = `rgba(120,220,220,${0.25 - i * 0.06})`;
    c.lineWidth = 1.2;
    c.beginPath(); c.ellipse(500, 700, 480 + i * 90, 190 + i * 40, -0.35, 0, TAU); c.stroke();
  }
  for (let i = 0; i < 40; i++) {
    const a = rnd() * TAU;
    const x = 500 + Math.cos(a) * 480, y = 700 + Math.sin(a) * 190 * Math.cos(-0.35) - Math.sin(a) * 60;
    if (rnd() > 0.6) star4(c, x, y, 1.4 + rnd() * 1.6, 'rgba(230,190,110,0.7)');
    else P(c, ellipseD(x, y, 1.1, 1.1), 'rgba(230,190,110,0.6)');
  }

  // ivory crescent above-left, framing the terrarium without intersecting
  P(c, `M${pt(300, 120)} A150 150 0 1 0 ${pt(470, 190)} A185 185 0 1 1 ${pt(300, 120)}Z`,
    rad(c, 360, 130, 20, 200, [[0, '#fff6da'], [0.8, '#f2e3b0'], [1, 'rgba(240,220,170,0.5)']]));

  // THE WHALE: enormous, ascending diagonally left->right
  at(c, 45, 590, 1.06, -0.45, () => drawWhale(c, { seed: 64 }));

  for (let i = 0; i < 5; i++) {
    sliver(c, 60 + i * 10, 660 + i * 30, 20 + i * 4, 760 + i * 30, -60, 900 + i * 40,
      4 - i * 0.5, 0.5, `rgba(140,230,230,${0.5 - i * 0.07})`);
  }
  for (let i = 0; i < 4; i++) {
    const x = 120 + rnd() * 200, y = 700 + rnd() * 140;
    P(c, ellipseD(x, y, 6 + rnd() * 8, 2.5 + rnd() * 2), '#e0a94e');
    canopy(c, x, y - 4, 12, 6, ['#3fae7c', '#8fd8a0'], 800 + i, 8, -0.9);
  }

  // --- suspended island cathedrals, moved down and to the edges
  function cathedral(x, y, s, seed) {
    const r = mulberry(seed);
    at(c, x, y, s, 0, () => {
      P(c, `M-90 0 Q-30 -26 40 -12 Q110 -20 130 10 Q100 60 30 74 Q-50 84 -90 40 Z`,
        lin(c, 0, -30, 0, 80, [[0, '#2a3a66'], [1, '#101c3a']]));
      for (let i = 0; i < 9; i++) {
        const px = -50 + i * 12, ph = 60 + Math.sin(i * 1.7) * 24 + r() * 16;
        P(c, `M${pt(px, -10)} L${pt(px, -10 - ph)} L${pt(px + 7, -10 - ph)} L${pt(px + 7, -10)} Z`,
          lin(c, px, -10 - ph, px, -10, [[0, '#e8b23a'], [1, '#8a5a1a']]));
        P(c, ellipseD(px + 3.5, -12 - ph, 3.4, 3), '#ffe9a8');
      }
      for (const sx of [-70, 100]) {
        P(c, `M${pt(sx, 10)} L${pt(sx, -70)} Q${pt(sx + 20, -90)} ${pt(sx + 40, -70)} L${pt(sx + 40, 10)} Z`, '#1b2f55');
        for (let j = 0; j < 3; j++) P(c, ellipseD(sx + 20, -60 + j * 20, 3, 5), '#ffb45e');
      }
      P(c, `M${pt(60, 40)} Q${pt(140, -60)} ${pt(150, -140)} Q${pt(120, -80)} ${pt(70, -30)}`,
        'none', '#e8b23a', 5);
      P(c, `M${pt(60, 40)} L${pt(150, 30)}`, 'none', '#8a5a1a', 4);
      for (let i = 0; i < 12; i++) {
        const t = i / 11;
        const x0 = 64 + t * 84;
        hair(c, x0, 36 - t * 6, x0 + 6, -20 - t * 90, x0 + 16, -60 - t * 70,
          `rgba(255,240,200,${0.5 + t * 0.3})`, 0.8 + t * 0.4);
      }
      for (let i = 0; i < 4; i++) {
        const bx2 = -60 + r() * 180, by2 = 60 + r() * 20;
        hair(c, bx2, 40, bx2 + 2, by2, bx2 + 1, by2 + 10, 'rgba(230,190,110,0.6)', 0.6);
        P(c, ellipseD(bx2 + 1, by2 + 12, 2.4, 3.2), '#ffb45e');
      }
    });
  }
  cathedral(81, 854, 0.9, 900);
  cathedral(839, 837, 1.25, 950);

  // rolling textured cloudsea obscuring island bases
  for (let i = 0; i < 300; i++) {
    const x = rnd() * 1000, y = 820 + rnd() * 300;
    const len = 14 + rnd() * 44;
    sliver(c, x, y, x + len * 0.5, y - 4, x + len, y,
      3 + rnd() * 7, 0.5, `rgba(${60 + rnd() * 60},${160 + rnd() * 60},${180 + rnd() * 40},${0.15 + rnd() * 0.25})`);
  }
  for (const x of [81, 839]) {
    for (let i = 0; i < 3; i++) {
      sliver(c, x - 30 + i * 30, 920, x - 28 + i * 30, 990, x - 30 + i * 30, 1060, 2.4, 0.8, 'rgba(180,240,255,0.45)');
    }
  }

  // --- thick sweeping bridge deck: top edge is the exact tangent the
  // keeper's tyres ride, y = 1252 - .276x; gothic arches open to the
  // turquoise cloudsea below
  {
    let d = 'M-40 ' + (1252 + 0.276 * 40).toFixed(1);
    for (let x = -40; x <= 1040; x += 20) d += ` L${pt(x, 1252 - 0.276 * x)}`;
    for (let x = 1040; x >= -40; x -= 20) {
      const top = 1252 - 0.276 * x;
      d += ` L${pt(x, top + 74 - 14 * Math.sin(x * 0.004))}`;
    }
    d += 'Z ';
    // pointed-arch cutouts (evenodd) — the sea shows through
    for (let x = 20; x < 1000; x += 92) {
      const top = 1252 - 0.276 * x;
      const w = 34, crown = top + 16, foot = top + 70;
      d += `M${pt(x - w / 2, foot)} L${pt(x - w / 2, crown + 16)} Q${pt(x, crown - 10)} ${pt(x + w / 2, crown + 16)} L${pt(x + w / 2, foot)} Z `;
    }
    const deck = new Path2D(d);
    c.fillStyle = lin(c, 0, 980, 0, 1250, [[0, '#241c4e'], [0.6, '#161040'], [1, '#0c0a26']]);
    c.fill(deck, 'evenodd');
    // gold lip along the top edge
    c.strokeStyle = '#e8b23a'; c.lineWidth = 2.4;
    c.beginPath(); c.moveTo(-40, 1252 + 0.276 * 40);
    for (let x = -40; x <= 1040; x += 20) c.lineTo(x, 1252 - 0.276 * x);
    c.stroke();
    c.strokeStyle = 'rgba(255,230,160,0.5)'; c.lineWidth = 1;
    c.beginPath(); c.moveTo(-40, 1254 + 0.276 * 40);
    for (let x = -40; x <= 1040; x += 20) c.lineTo(x, 1254 - 0.276 * x);
    c.stroke();
    // brass scroll marks registered along the band
    for (let i = 0; i < 240; i++) {
      const x = rnd() * 1040 - 30;
      const top = 1252 - 0.276 * x;
      const y = top + 58 + rnd() * 18;
      hair(c, x, y, x + 4, y - 3, x + 8, y, 'rgba(230,180,100,0.5)', 0.7);
      if (i % 11 === 0) star4(c, x + 4, y - 8, 1.8, 'rgba(255,214,130,0.7)');
    }
    // winding musical staff + filigree pendants hanging off the arc
    for (let i = 0; i < 5; i++) {
      hair(c, 60, 1186 - i * 9, 500, 1090 - i * 7, 940, 1016 - i * 5, `rgba(230,200,120,${0.4 - i * 0.05})`, 0.9);
    }
    for (let i = 0; i < 12; i++) {
      const t = rnd();
      P(c, ellipseD(60 + t * 880, 1180 - t * 168 + (rnd() - 0.5) * 16, 2.2, 2.2), '#ffcf7a');
    }
    for (let x = 60; x < 980; x += 84) {
      const top = 1252 - 0.276 * x;
      const len = 26 + rnd() * 60;
      hair(c, x, top + 70, x + 3, top + 70 + len * 0.6, x + 1, top + 70 + len, 'rgba(230,190,110,0.5)', 0.7);
      P(c, ellipseD(x + 1, top + 72 + len, 2.6, 3.6), '#ffb45e');
    }
  }
  // indigo clouds under the bridge + teal light behind the rider
  for (let i = 0; i < 90; i++) {
    const x = rnd() * 1000, y = 1290 + rnd() * 260;
    sliver(c, x, y, x + 16 + rnd() * 40, y - 4, x + 30 + rnd() * 80, y,
      4 + rnd() * 8, 0.5, `rgba(${40 + rnd() * 40},${50 + rnd() * 40},${110 + rnd() * 60},${0.2 + rnd() * 0.3})`);
  }
  glaze(c, rad(c, 560, 1090, 30, 320, [[0, 'rgba(90,220,210,0.4)'], [1, 'rgba(90,220,210,0)']]));

  // --- keeper on the bridge tangent: rear tyre bottom at (526,1107)
  at(c, 560, 813, 0.98, 0, () => drawKeeper(c, { seed: 23 }));

  // --- extreme foreground: huge harp strings at the right edge
  for (let i = 0; i < 8; i++) {
    const x = 960 + i * 16;
    hair(c, x, -40, x + 20 + i * 8, 800, x + 60 + i * 14, 1660, `rgba(255,244,210,${0.5 - i * 0.04})`, 2.2 - i * 0.15);
    if (i % 3 === 0) {
      hair(c, x + 30, 300 + i * 90, x + 34, 330 + i * 90, x + 32, 350 + i * 90, 'rgba(255,214,130,0.5)', 0.8);
      P(c, ellipseD(x + 32, 356 + i * 90, 3.4, 5), '#e0a94e');
    }
  }
  for (let i = 0; i < 3; i++) {
    c.save(); c.globalAlpha = 0.5 - i * 0.12;
    P(c, ellipseD(-30 - i * 40, 140 + i * 60, 120 - i * 20, 300 - i * 40), '#060a1e');
    c.restore();
  }

  glaze(c, rad(c, 500, 800, 500, 1100, [[0, 'rgba(0,0,0,0)'], [1, 'rgba(4,6,20,0.4)']]));
  grain(c, 1000, 1600, 13, 0.045);
  return canvas;
}

// --------------------------------------------------------------- Morning
function morning() {
  const { canvas, c } = setup();
  const rnd = mulberry(303);

  glaze(c, lin(c, 0, 0, 0, 1100, [
    [0, '#2a3f78'], [0.34, '#5a4a78'], [0.62, '#b06a6a'], [0.85, '#e8a05c'], [1, '#ffc46a'],
  ]));

  // huge low sun, ~30% of the disc drowned in the horizon
  glaze(c, rad(c, 628, 833, 40, 400, [
    [0, 'rgba(255,244,200,0.95)'], [0.4, 'rgba(255,210,140,0.5)'], [1, 'rgba(255,190,110,0)'],
  ]));
  P(c, ellipseD(628, 833, 235, 235), rad(c, 628, 760, 30, 235, [[0, '#fff6d0'], [0.8, '#ffe9a8'], [1, '#f4b860']]));

  for (let i = 0; i < 90; i++) {
    const x = rnd() * 1000, y = 200 + rnd() * 420;
    const len = 40 + rnd() * 160;
    sliver(c, x, y, x + len * 0.5, y - 3 - rnd() * 6, x + len, y + (rnd() - 0.5) * 10,
      4 + rnd() * 8, 0.5, `rgba(${230 - rnd() * 60},${150 - rnd() * 40},${140 - rnd() * 30},${0.15 + rnd() * 0.3})`);
  }
  for (let i = 0; i < 12; i++) {
    const x = 480 + rnd() * 340, y = 680 + rnd() * 240;
    hair(c, x - 7, y, x, y - 4, x + 7, y, 'rgba(40,30,50,0.85)', 1.3);
  }

  at(c, 146, 424, 0.60, -0.09, () => drawWhale(c, { seed: 87, warm: 1 }));

  // haze mountains drowning the sun's lower third + 4 receding plum hills
  for (let i = 0; i < 4; i++) {
    const y0 = 880 + i * 60;
    const r = mulberry(400 + i * 11);
    let d = `M-40 ${y0 + 140}`;
    let prof = 0;
    for (let x = -40; x <= 1060; x += 30) {
      prof += (r() - 0.5) * (26 - i * 3);
      prof *= 0.85;
      d += ` L${pt(x, y0 + 40 - Math.abs(prof) - Math.abs(Math.sin(x * 0.005 + i * 1.3)) * (50 - i * 6))}`;
    }
    d += ` L1060 ${y0 + 200} L-40 ${y0 + 200}Z`;
    P(c, d, `rgba(${96 - i * 8},${60 - i * 4},${96 - i * 6},${0.75 - i * 0.1})`);
    // lit ruins + cypress planted on the hills
    for (let j = 0; j < 16 - i * 2; j++) {
      const x = r() * 1000, y = y0 + 20 + r() * 60;
      leaf(c, x, y, 8 + r() * (20 - i * 2), -Math.PI / 2 + (r() - 0.5) * 0.2, (r() - 0.5) * 3, 1.4,
        `rgba(${70 - i * 8},${50 - i * 4},${80 - i * 6},0.8)`, false);
      if (r() > 0.75) {
        P(c, `M${pt(x, y)} L${pt(x + 9, y)} L${pt(x + 9, y - 16)} L${pt(x, y - 16)} Z`, `rgba(${150 - i * 10},${100 - i * 6},${90 - i * 4},0.8)`);
        P(c, ellipseD(x + 4, y - 8, 1.6, 2.4), '#ffcf7a');
      }
    }
  }
  // winding sunlit river in front of the hills
  let d = 'M620 900';
  for (let i = 1; i <= 14; i++) {
    d += ` C${pt(620 - i * 30 + Math.sin(i * 2.2) * 60, 900 + i * 46)} ${pt(620 - i * 28 + Math.cos(i * 1.7) * 50, 906 + i * 46)} ${pt(600 - i * 32 + Math.sin(i * 1.3) * 70, 910 + i * 46)}`;
  }
  P(c, d, null, 'rgba(255,220,150,0.55)', 12);
  P(c, d, null, 'rgba(255,244,200,0.4)', 4);
  for (let i = 0; i < 4; i++) {
    const x = 200 + i * 150;
    hair(c, x, 950 + i * 8, x + 60, 948 + i * 8, x + 120, 952 + i * 8, 'rgba(80,60,80,0.5)', 2);
    for (let j = 0; j < 3; j++) hair(c, x + 20 + j * 40, 950 + i * 8, x + 20 + j * 40, 960 + i * 8, x + 20 + j * 40, 966 + i * 8, 'rgba(80,60,80,0.5)', 1.4);
  }

  // --- monumental broken ruin arch rooted in the left rock, no floating
  // pieces: one continuous mass from y1320 rock to past the top of frame
  P(c, 'M-20 1320 L-20 0 L629 -10 L574 160 C231 170 129 357 126 615 L172 1102 L228 1220 Z',
    lin(c, 0, 0, 200, 1320, [[0, '#4a2a52'], [0.4, '#33203e'], [1, '#1c1228']]));
  // highlight cut faces piercing the sky + gold inner trim
  P(c, 'M574 160 C231 170 129 357 126 615 L172 1102 L228 1220 L140 700 C150 420 300 200 560 190 Z', '#3a2450');
  for (let i = 0; i < 26; i++) {
    const t = i / 25;
    const x = 574 - t * 446, y = 160 + t * t * 470 + Math.sin(t * 9) * 18;
    sliver(c, x, y, x + 4, y + 8, x + 3, y + 15, 1.8, 0.4, 'rgba(255,200,110,0.55)');
  }
  // inner arch joints: coursed stone lines following the curve
  for (let i = 0; i < 18; i++) {
    const t = i / 17;
    const x = 540 - t * 400, y = 150 + t * t * 500;
    hair(c, x - 14, y, x, y + 10, x + 12, y + 4, 'rgba(20,12,30,0.5)', 1.4);
  }
  // cracked blocks confined to the ruin mass — none floating in the sky
  clip(c, 'M-20 1320 L-20 0 L629 -10 L574 160 C231 170 129 357 126 615 L172 1102 L228 1220 Z', () => {
    for (let i = 0; i < 40; i++) {
      const x = rnd() * 620, y = 40 + rnd() * 1160;
      P(c, `M${pt(x, y)} L${pt(x + 16 + rnd() * 20, y + 3)} L${pt(x + 14 + rnd() * 18, y + 14 + rnd() * 10)} L${pt(x - 2, y + 12)} Z`,
        `rgba(${40 + rnd() * 26},${24 + rnd() * 14},${56 + rnd() * 18},0.5)`);
    }
  });
  // hanging ivy + the abandoned lamp at (310,220)->362
  for (let i = 0; i < 12; i++) {
    const x = 60 + rnd() * 480, y = 140 + rnd() * 300;
    const len = 40 + rnd() * 160;
    for (let j = 0; j < 14; j++) {
      const t = j / 13;
      sliver(c, x + Math.sin(t * 5 + i) * 6, y + t * len, x + Math.sin(t * 5 + i) * 6 + 2, y + t * len + 4,
        x + Math.sin(t * 5 + i) * 6 + 3, y + t * len + 7, 2 * (1 - t * 0.5), 0.3, ['#3f6b3a', '#5a8a4a', '#8fae6a'][j % 3]);
    }
  }
  hair(c, 310, 220, 311, 290, 310, 340, 'rgba(230,190,110,0.8)', 1.4);
  P(c, `M${pt(302, 340)} L${pt(302, 356)} Q${pt(310, 364)} ${pt(318, 356)} L${pt(318, 340)} Z`, '#3a2a14', '#e0a94e', 1.2);
  P(c, ellipseD(310, 348, 3.4, 4.4), '#ffe8a8');
  glaze(c, rad(c, 310, 348, 4, 60, [[0, 'rgba(255,210,120,0.5)'], [1, 'rgba(255,210,120,0)']]));

  // --- valley floor + cresting hill with a curved horizon
  P(c, `M0 1600 L0 1140 C260 1060 520 1076 720 1100 C860 1116 940 1130 1000 1120 L1000 1600 Z`,
    lin(c, 0, 1080, 0, 1600, [[0, '#b87840'], [0.4, '#7a4830'], [1, '#241828']]));
  P(c, `M0 1600 C180 1350 420 1280 620 1240 C760 1214 900 1230 1000 1260 L1000 1600 Z`,
    lin(c, 0, 1240, 0, 1600, [[0, '#5a3a2a'], [0.6, '#38222a'], [1, '#1c1220']]));

  // lamp-lit stone road curving over the crest
  const road = 'M560 1236 C540 1290 500 1330 470 1390 C430 1470 400 1530 380 1600 L700 1600 C640 1500 610 1420 620 1350 C626 1300 640 1260 700 1240 Q640 1220 560 1236 Z';
  clip(c, road, () => {
    glaze(c, lin(c, 600, 1230, 500, 1600, [[0, '#e8c070'], [0.5, '#a87840'], [1, '#48302a']]));
    for (let i = 0; i < 120; i++) {
      const t = rnd();
      const y = 1240 + t * 350, x = 560 + t * -80 + (rnd() - 0.5) * (20 + t * 120);
      sliver(c, x, y, x + 5, y + 2, x + 10, y + 4, 1.4 + t * 2, 0.3, `rgba(60,40,30,${0.3 + rnd() * 0.3})`);
    }
    for (let i = 0; i < 8; i++) {
      const t = rnd(); const x = 560 - t * 100 + (rnd() - 0.5) * (30 + t * 100), y = 1250 + t * 330;
      P(c, ellipseD(x, y, 20 + t * 24, 14 + t * 16), rad(c, x, y, 3, 20 + t * 20, [[0, 'rgba(255,220,140,0.55)'], [1, 'rgba(255,220,140,0)']]));
    }
  });

  // coherent wheat silhouette field massed along both sides of the road —
  // calligraphic ears attached to stalks, vermilion poppy groups inside
  for (const [side, xr] of [[-1, [0, 380]], [1, [700, 1000]]]) {
    const r = mulberry(500 + side);
    for (let i = 0; i < 320; i++) {
      const depth = r();
      const x = xr[0] + r() * (xr[1] - xr[0]);
      const y = 1260 + depth * 340;
      const len = 30 + depth * 90 + r() * 40;
      const a = -Math.PI / 2 - 0.35 - r() * 0.3;
      const tx = x + Math.cos(a) * len + 16, ty = y + Math.sin(a) * len;
      const col = ['#8a5a28', '#b87840', '#d89850', '#e8b060'][Math.floor(r() * 4)];
      sliver(c, x, y, x + Math.cos(a) * len * 0.5 + 8, y + Math.sin(a) * len * 0.5, tx, ty,
        1.2 + depth * 2.4, 0.2, col);
      if (r() > 0.55) { // curling wheat ear attached to the tip
        for (let k = 0; k < 5; k++) {
          sliver(c, tx - k * 1.4, ty - k * 3, tx - k * 1.4 + 4, ty - k * 3 - 3, tx - k * 1.4 + 7, ty - k * 3 - 6,
            1.6, 0.3, '#e8b060');
        }
      }
    }
    // vermilion poppy groups among the wheat
    for (let i = 0; i < 7; i++) {
      const x = xr[0] + 30 + r() * (xr[1] - xr[0] - 60), y = 1320 + r() * 240;
      poppy(c, x, y, 14 + r() * 18, 700 + i * 3 + side, -Math.PI / 2 + (r() - 0.5));
      sliver(c, x, y + 2, x - 3, y + 40, x - 6, y + 80, 1.6, 0.4, '#3a4a20');
    }
    // heavy dark foreground silhouettes at the bottom edge
    for (let i = 0; i < 14; i++) {
      const x = xr[0] + r() * (xr[1] - xr[0]);
      sliver(c, x, 1600, x + 6, 1440 - r() * 120, x + 14, 1300 - r() * 140, 5 + r() * 5, 0.6, '#241828');
    }
  }

  // small lonely keeper cresting the path, outlined in light
  P(c, ellipseD(570, 1160, 90, 90), rad(c, 570, 1160, 10, 90, [[0, 'rgba(255,200,120,0.5)'], [1, 'rgba(255,200,120,0)']]));
  at(c, 570, 1031, 0.71, 0, () => drawKeeper(c, { seed: 31 }));
  glaze(c, rad(c, 604, 1140, 2, 40, [[0, 'rgba(255,190,90,0.9)'], [1, 'rgba(255,190,90,0)']]));

  glaze(c, rad(c, 500, 800, 500, 1100, [[0, 'rgba(0,0,0,0)'], [1, 'rgba(20,10,20,0.4)']]));
  grain(c, 1000, 1600, 21, 0.045);
  return canvas;
}

// ------------------------------------------------------- garden-play study
// Same garden re-composed for a 390x844 portrait viewport: whale resized
// into the safe width, keeper smaller at (500,1258) feet 1501, and the
// two instrument lane targets + approaching notes + glass harps drawn
// over the clean art. Layout study only — not a game screen.
async function gardenPlay() {
  const { canvas, c } = setup();
  gardenScene(c, { play: true });

  // lane targets on the causeway at y1280
  laneRing(c, 370, 1280, 46, 'rgba(60,120,255,0.9)', '#7ab8ff');
  laneRing(c, 630, 1280, 46, 'rgba(255,190,80,0.9)', '#ffd27a');
  // gilded guides from each approaching note down to its own ring
  hair(c, 392, 1180, 380, 1230, 370, 1262, 'rgba(240,196,110,0.5)', 1.4);
  hair(c, 562, 1026, 610, 1140, 630, 1246, 'rgba(240,196,110,0.4)', 1.4);
  // jewel note stills: blue due at the left ring, gold approaching mid
  noteStill(c, 392, 1180, 1.16, '#5aa8ff');
  noteStill(c, 562, 1026, 0.90, '#ffbd3b');
  // gold-filigree glass harps flanking the rider near the bottom edge
  glassHarp(c, 211, 1495, 1, 71);
  glassHarp(c, 727, 1495, 1, 73);

  // crop the centre 739 logical px to the 390x844 viewport @3x
  const out = createCanvas(1170, 2532);
  const oc = out.getContext('2d');
  oc.drawImage(canvas, 261, 0, 1478, 3200, 0, 0, 1170, 2532);
  return saveJpg(out, 'garden-play.jpg');
}

// ------------------------------------------------------------- Triptych
async function directions() {
  const canvas = createCanvas(1548, 824);
  const c = canvas.getContext('2d');
  c.fillStyle = '#0a0e1e';
  c.fillRect(0, 0, 1548, 824);
  const files = ['garden.jpg', 'orchestra.jpg', 'morning.jpg'];
  for (let i = 0; i < 3; i++) {
    const img = await loadImage(readFileSync(files[i]));
    c.drawImage(img, 12 + i * 512, 12, 500, 800);
  }
  writeFileSync('directions.jpg', await canvas.encode('jpeg', 95));
  console.log('wrote directions.jpg');
}

await garden();
await saveJpg(orchestra(), 'orchestra.jpg');
await saveJpg(morning(), 'morning.jpg');
await gardenPlay();
await directions();
