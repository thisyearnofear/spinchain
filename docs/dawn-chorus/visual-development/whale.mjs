// The signature sky whale: one living animal with a face, drawn in a
// nominal 810-wide local frame anchored at the left flukes. Layered
// flippers, engraved throat fan, amber eye, freckle streams, constellation
// threads, a back terrarium and trailing chime strands.

import { P, clip, glaze, lin, rad, ellipseD, pt, hair, sliver, star4, leaf, mulberry, TAU } from './paint.mjs';

// Single non-self-crossing outline: tail rises at the left and rolls into
// the arched back.
export const body = 'M116 114 C219 236 302 77 517 59 C665 46 780 96 796 166 Q807 217 759 247 C706 294 594 325 477 303 C316 273 263 203 128 179 Q82 166 69 110 C47 83 3 78 -18 7 C20 42 72 8 102 89 C126 28 199 50 244 -3 C232 67 190 95 116 114 Z';
const throat = 'M128 175 C304 196 439 279 584 241 C670 219 745 229 797 182 C789 300 579 369 407 326 Z';
const wing = 'M532 229 C471 261 466 355 327 409 C419 417 540 355 583 262 Q573 239 532 229 Z';
const farFin = 'M604 260 Q628 350 737 356 Q669 318 684 267 Z';

// Exact point on the spine: two cubics covering the arched back.
const spine = (t) => {
  const p = t <= 0.5
    ? [[116, 114], [219, 236], [302, 77], [517, 59]]
    : [[517, 59], [665, 46], [780, 96], [796, 166]];
  const v = t <= 0.5 ? t * 2 : (t - 0.5) * 2, u = 1 - v;
  return [0, 1].map((j) =>
    p[0][j] * u ** 3 + 3 * p[1][j] * u * u * v + 3 * p[2][j] * u * v * v + p[3][j] * v ** 3);
};

export function drawWhale(c, opts = {}) {
  const seed = opts.seed ?? 7;
  const rnd = mulberry(seed);
  const warm = opts.warm ?? 0; // 0 cool dawn, 1 rose-lit (morning plate)

  // --- far-side flipper visible behind the throat
  P(c, farFin, lin(c, 640, 260, 700, 360, [
    [0, '#16335f'], [0.6, '#0e2348'], [1, '#0a1834'],
  ]));
  for (let i = 0; i < 4; i++) {
    hair(c, 610 + i * 18, 262 + i * 2, 660 + i * 16, 310 + i * 10, 720 - i * 8, 350,
      'rgba(90,140,190,0.4)', 1);
  }

  // --- body: turquoise/ultramarine spine rolling to midnight belly
  clip(c, body, () => {
    glaze(c, lin(c, 380, -20, 380, 330, [
      [0, '#5fd9d4'], [0.28, '#2b7fb8'], [0.55, '#1a3f86'], [0.85, '#101f4a'], [1, '#0a1430'],
    ]));
    if (warm > 0) {
      glaze(c, lin(c, 300, 320, 700, 60, [
        [0, `rgba(255,150,120,${0.55 * warm})`], [0.6, `rgba(255,120,110,${0.18 * warm})`], [1, 'rgba(255,120,110,0)'],
      ]));
    }
    // back catches the edge of sunlight
    glaze(c, rad(c, 430, 20, 20, 430, [
      [0, 'rgba(255,236,190,0.30)'], [0.5, 'rgba(255,236,190,0.10)'], [1, 'rgba(255,236,190,0)'],
    ]));
    // irregular clouded skin patches: layered translucent blue streaks
    for (let i = 0; i < 26; i++) {
      const t = rnd();
      const x = 120 + t * 640, y = 60 + rnd() * 200;
      const len = 24 + rnd() * 70;
      sliver(c, x, y, x + len * 0.5, y - 4 + rnd() * 10, x + len, y + (rnd() - 0.5) * 14,
        3 + rnd() * 7, 0.5, `rgba(${110 + Math.floor(rnd() * 60)},${190 + Math.floor(rnd() * 50)},${225 + Math.floor(rnd() * 30)},${0.10 + rnd() * 0.16})`);
    }
    // deeper mottled shadows along the belly line
    for (let i = 0; i < 14; i++) {
      const t = rnd();
      const x = 150 + t * 560, y = 200 + rnd() * 90;
      sliver(c, x, y, x + 20 + rnd() * 30, y + 4, x + 40 + rnd() * 50, y + 8,
        4 + rnd() * 6, 0.5, `rgba(8,16,44,${0.15 + rnd() * 0.2})`);
    }
    // spine light ridge
    hair(c, 150, 140, 420, 30, 780, 150, 'rgba(190,255,240,0.55)', 2.2);
    hair(c, 200, 128, 430, 45, 720, 140, 'rgba(140,220,255,0.30)', 1.1);
    // pearl-peach throat
    clip(c, throat, () => {
      glaze(c, lin(c, 300, 170, 480, 340, [
        [0, '#ffd9ae'], [0.45, '#f2b98d'], [0.8, '#c98a6a'], [1, '#8a5248'],
      ]));
      // engraved throat fan: curved bands sweeping toward the chin
      for (let i = 0; i < 10; i++) {
        const v = i / 10;
        P(c, `M253 202 Q535 ${293 + v * 107} 785 ${188 + v * 43}`, null, '#945e46aa', 1.8);
      }
      for (let i = 0; i < 4; i++) {
        const v = i / 4;
        P(c, `M253 ${196 + v * 30} Q470 ${300 + v * 60} 690 ${235 + v * 30}`, null, 'rgba(148,94,70,0.5)', 1);
      }
    });
    // freckle streams: broken pale-blue curves down the flank
    for (let s = 0; s < 5; s++) {
      const y0 = 90 + s * 26;
      for (let i = 0; i < 26; i++) {
        const t = i / 25;
        const x = 140 + t * 560;
        const y = y0 + Math.sin(t * 5 + s * 1.7) * 16 + t * 60;
        const r = (i % 5 === 0 ? 2.6 : 1.3) * (0.7 + rnd() * 0.7);
        P(c, ellipseD(x, y, r, r * 0.7), `rgba(150,215,235,${0.5 + rnd() * 0.3})`);
      }
    }
    // constellation seeds on the flank + faint gold threads
    const seeds = [];
    for (let i = 0; i < 8; i++) {
      const x = 260 + rnd() * 380, y = 120 + rnd() * 120;
      seeds.push([x, y]);
      star4(c, x, y, 4.5 + rnd() * 4, `rgba(255,222,150,${0.65 + rnd() * 0.3})`);
    }
    for (let i = 0; i < seeds.length - 1; i++) {
      const [ax, ay] = seeds[i], [bx, by] = seeds[i + 1];
      hair(c, ax, ay, (ax + bx) / 2 + (rnd() - 0.5) * 30, (ay + by) / 2 + (rnd() - 0.5) * 30, bx, by,
        'rgba(240,196,110,0.30)', 0.6);
    }
  });

  // --- near flipper: layered, long luminous fringe
  clip(c, wing, () => {
    glaze(c, lin(c, 470, 220, 430, 400, [
      [0, '#2a6fae'], [0.5, '#173c80'], [1, '#0c1c44'],
    ]));
    for (let i = 0; i < 7; i++) {
      const t = i / 6;
      hair(c, 540 - t * 40, 235 + t * 14, 480 - t * 60, 300 + t * 30, 350 - t * 20, 398 - t * 8,
        `rgba(120,190,225,${0.5 - t * 0.25})`, 1.4 - t * 0.8);
    }
  });
  // trailing cream ribbons off the flipper tip
  for (let i = 0; i < 4; i++) {
    const y0 = 380 + i * 8;
    sliver(c, 335 - i * 6, y0, 270 - i * 14, y0 + 40 + i * 10, 190 - i * 22, y0 + 70 + i * 18,
      2.4 - i * 0.4, 0.4, `rgba(255,238,200,${0.75 - i * 0.15})`);
  }

  // --- face: sparkling amber eye, lid sweep, blush
  const ex = 683, ey = 181;
  P(c, ellipseD(ex, ey, 26, 26), rad(c, ex, ey, 1, 26, [[0, 'rgba(255,220,160,0.9)'], [0.6, 'rgba(255,190,120,0.25)'], [1, 'rgba(255,190,120,0)']]));
  P(c, ellipseD(ex, ey, 11, 8.5), '#ffe9c8');
  P(c, ellipseD(ex + 2, ey + 1, 7, 6.5), '#120d20');
  P(c, ellipseD(ex + 4.5, ey - 1.5, 2.2, 2), '#ffedb8');
  hair(c, ex - 14, ey - 9, ex + 2, ey - 15, ex + 18, ey - 8, 'rgba(10,18,40,0.85)', 2.6);
  hair(c, ex - 18, ey - 14, ex + 0, ey - 20, ex + 20, ey - 13, 'rgba(200,150,80,0.5)', 1.1);
  // smile
  hair(c, 700, 224, 742, 218, 784, 196, 'rgba(16,24,52,0.8)', 2.4);
  hair(c, 702, 229, 744, 222, 780, 202, 'rgba(255,205,150,0.35)', 0.9);
  P(c, ellipseD(ex - 30, ey + 26, 34, 30), rad(c, ex - 30, ey + 26, 2, 34, [[0, 'rgba(255,170,130,0.30)'], [1, 'rgba(255,170,130,0)']]));

  // --- terrarium rising from the back: drawn ABOVE the body outline,
  // anchored on the true spine curve, head side left clear.
  // undulating moss ridge from t=.32 to .72
  {
    let d = '';
    const N = 26;
    for (let i = 0; i <= N; i++) {
      const t = 0.32 + (i / N) * 0.40;
      const [sx, sy] = spine(t);
      const lift = 6 + Math.sin(i * 1.9) * 3 + Math.sin(i * 0.7) * 4;
      d += (i === 0 ? 'M' : 'L') + pt(sx, sy - lift) + ' ';
    }
    for (let i = N; i >= 0; i--) {
      const t = 0.32 + (i / N) * 0.40;
      const [sx, sy] = spine(t);
      d += 'L' + pt(sx, sy + 6) + ' ';
    }
    P(c, d + 'Z', lin(c, 450, 30, 450, 90, [[0, '#4fbf8c'], [0.55, '#1d6b54'], [1, '#0c3a32']]));
  }
  // 3 garden terraces nestled across the back
  for (const [t0, t1] of [[0.36, 0.46], [0.48, 0.58], [0.60, 0.70]]) {
    let d = '';
    for (let i = 0; i <= 8; i++) {
      const t = t0 + (i / 8) * (t1 - t0);
      const [sx, sy] = spine(t);
      d += (i === 0 ? 'M' : 'L') + pt(sx, sy - 10) + ' ';
    }
    for (let i = 8; i >= 0; i--) {
      const t = t0 + (i / 8) * (t1 - t0);
      const [sx, sy] = spine(t);
      d += 'L' + pt(sx, sy - 3) + ' ';
    }
    P(c, d + 'Z', 'rgba(63,174,124,0.8)');
  }
  // 40+ cypress silhouettes swaying along the ridge
  for (let i = 0; i < 44; i++) {
    const t = 0.33 + rnd() * 0.38;
    const [sx, sy] = spine(t);
    const hgt = 40 + rnd() * 50;
    const lean = (rnd() - 0.5) * 14;
    const shade = ['#0c3a32', '#0f4a3c', '#14524a'][i % 3];
    leaf(c, sx, sy - 6, hgt, -Math.PI / 2 + lean * 0.01, lean, 2.8 + rnd() * 2.4, shade, true);
    // edge picks + little flags
    if (rnd() > 0.5) sliver(c, sx + lean, sy - hgt - 4, sx + lean + 4, sy - hgt - 8, sx + lean + 9 + rnd() * 8, sy - hgt - 6 - rnd() * 6, 1.6, 0.3, '#ffb45e');
    if (rnd() > 0.6) leaf(c, sx + (rnd() - 0.5) * 6, sy - hgt * (0.4 + rnd() * 0.3), 8 + rnd() * 8, lean > 0 ? 0.2 : Math.PI - 0.2, 3, 1.2, '#1d7a5a', false);
  }
  // leafy trees with coral/pink blooms interspersed near x~400 and x~610
  for (const tx of [400, 610]) {
    // nearest spine anchor
    let best = 0.5, bd = 1e9;
    for (let t = 0.32; t <= 0.72; t += 0.01) {
      const [sx] = spine(t);
      if (Math.abs(sx - tx) < bd) { bd = Math.abs(sx - tx); best = t; }
    }
    const [bx, by] = spine(best);
    sliver(c, bx, by - 6, bx + 2, by - 26, bx + 4, by - 44, 4, 1.2, '#3a2410');
    for (let i = 0; i < 12; i++) {
      const a = rnd() * TAU, rr = Math.sqrt(rnd()) * 16;
      const dx = bx + 4 + Math.cos(a) * rr, dy = by - 48 + Math.sin(a) * rr * 0.7;
      sliver(c, dx, dy, dx + 4, dy - 2, dx + 7 + rnd() * 5, dy - 3, 2.4, 0.4, ['#1d6b54', '#3fae7c', '#2a7a5a'][i % 3]);
    }
    for (let i = 0; i < 6; i++) {
      const a = rnd() * TAU, rr = Math.sqrt(rnd()) * 14;
      P(c, ellipseD(bx + 4 + Math.cos(a) * rr, by - 48 + Math.sin(a) * rr * 0.7, 2.6, 2), i % 2 ? '#ff8a5c' : '#ffb8c8');
    }
  }
  // tilted golden bell temple on spine(.50): domed brass top, red finial
  // pennant, dark window with a lit bell — height ~88
  {
    const [tx, ty] = spine(0.50);
    c.save(); c.translate(tx, ty - 6); c.rotate(-0.09);
    // terraces under the shrine
    P(c, 'M-26 0 L26 0 L20 -8 L-20 -8 Z', '#2a4a3a');
    // body
    P(c, 'M-13 -8 L-13 -62 Q-13 -70 -5 -70 L7 -70 Q15 -70 15 -62 L15 -8 Z',
      lin(c, 0, -70, 0, -8, [[0, '#f4c35e'], [0.6, '#d89a30'], [1, '#9a5e14']]));
    // domed brass top + finial + pennant
    P(c, 'M-15 -68 Q1 -92 17 -68 Z', '#e8b23a');
    hair(c, 1, -90, 1, -96, 1, -100, '#8a5a1a', 1.6);
    P(c, 'M1 -100 L16 -95 L1 -90 Z', '#e0381a');
    // dark window with lit bell
    P(c, 'M-6 -46 L-6 -28 Q1 -22 8 -28 L8 -46 Z', '#1a1030');
    hair(c, 1, -46, 1, -40, 1, -36, '#c78f3a', 0.8);
    P(c, ellipseD(1, -33, 3, 3.8), '#ffcf7a');
    // gold openings along the walls
    for (let i = 0; i < 3; i++) P(c, ellipseD(-7 + i * 7, -14, 1.8, 2.6), '#ffe9a8');
    c.restore();
  }
  // coral lantern flowers on the slope
  for (let i = 0; i < 7; i++) {
    const t = 0.34 + rnd() * 0.36;
    const [sx, sy] = spine(t);
    P(c, ellipseD(sx + (rnd() - 0.5) * 10, sy - 12 - rnd() * 8, 3.2, 4.4), '#ff8a5c');
    hair(c, sx, sy - 8, sx + 2, sy - 4, sx + 1, sy - 2, 'rgba(255,220,150,0.6)', 0.8);
  }
  // miniature cascade threads dripping like stars into the near fin
  for (let i = 0; i < 3; i++) {
    const [sx, sy] = spine(0.39 + i * 0.035);
    hair(c, sx, sy + 4, sx + 8 + i * 4, sy + 60 + i * 14, sx + 14 + i * 8, sy + 120 + i * 20,
      'rgba(190,240,255,0.6)', 1);
    for (let j = 0; j < 4; j++) {
      P(c, ellipseD(sx + 4 + i * 6 + rnd() * 6, sy + 30 + j * 28 + i * 10, 1.2, 1.8), 'rgba(220,250,255,0.75)');
    }
  }

  // --- trailing golden strands + hanging chime bells off the tail
  for (let i = 0; i < 5; i++) {
    const y0 = 30 + i * 34;
    sliver(c, 20 + i * 8, y0, -60 - rnd() * 60, y0 + 30 + rnd() * 40, -150 - rnd() * 80, y0 + 90 + rnd() * 60,
      1.6, 0.3, `rgba(255,214,130,${0.7 - i * 0.09})`);
  }
  for (const [tx, ty] of [[-90, 150], [-140, 60]]) {
    hair(c, tx, ty - 30, tx + 4, ty - 12, tx + 2, ty, 'rgba(255,214,130,0.6)', 0.7);
    P(c, `M${pt(tx - 4, ty)} Q${pt(tx - 5, ty + 9)} ${pt(tx, ty + 10)} Q${pt(tx + 5, ty + 9)} ${pt(tx + 4, ty)} Z`, '#ffb45e');
    P(c, ellipseD(tx, ty + 9, 1.4, 1.4), '#ffedb0');
  }
}
