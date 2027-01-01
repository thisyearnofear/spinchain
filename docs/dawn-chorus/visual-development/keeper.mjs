// The keeper: rear three-quarter music courier on a mint-and-gilt bicycle.
// Nominal local frame 230x300, wheels on baseline y=300, origin centred at
// the figure's middle (x -115..115). Facing right, slightly turned away.

import { P, clip, lin, rad, ellipseD, pt, hair, sliver, leaf, mulberry, TAU } from './paint.mjs';

const coat = 'M-36 87 Q-32 67 -9 59 Q11 50 31 67 Q43 83 28 108 Q22 135 38 148 Q-1 170 -65 144 Q-40 125 -36 87Z';
const scarf = 'M13 62 C-81 87 -72 7 -158 20 C-214 26 -214 64 -283 40 Q-242 72 -219 63 Q-235 84 -277 81 C-217 116 -204 53 -147 52 C-98 50 -76 108 8 76Z';

function wheel(c, x, y, rx, ry, tilt) {
  c.save(); c.translate(x, y); c.rotate(tilt);
  P(c, ellipseD(0, 0, rx, ry), 'none', '#10141f', 4.2);
  P(c, ellipseD(0, 0, rx * 0.9, ry * 0.9), 'none', '#c78f3a', 1.6);
  P(c, ellipseD(0, 0, rx * 0.84, ry * 0.84), 'none', '#f2e3c0', 0.8);
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * TAU;
    c.strokeStyle = 'rgba(200,150,70,0.75)'; c.lineWidth = 0.8;
    c.beginPath(); c.moveTo(0, 0);
    c.lineTo(Math.cos(a) * rx * 0.86, Math.sin(a) * ry * 0.86); c.stroke();
  }
  P(c, ellipseD(0, 0, rx * 0.16, ry * 0.16), '#2b2416', '#e0a94e', 1.2);
  c.restore();
}

export function drawKeeper(c, opts = {}) {
  const seed = opts.seed ?? 11;
  const rnd = mulberry(seed);

  // --- ground contact FIRST: one unified cast shadow at the real wheel
  // coords, so the bicycle never floats
  c.save(); c.translate(16, 285); c.rotate(-0.27);
  P(c, ellipseD(0, 0, 140, 19), '#18133540');
  P(c, ellipseD(0, 0, 93, 7), '#17143285');
  c.restore();

  // --- wheels: rear (-35,239) r(28,61), front (70,216) r(22,55), tilted .10
  wheel(c, -35, 239, 28, 61, 0.10);
  wheel(c, 70, 216, 22, 55, 0.10);

  // --- frame: diamond of tubes connecting the actual hubs, drawn twice —
  // dark ink underlay then mint enamel, so it reads as metal, not lines
  const frame = 'M-35 239 L-9 162 L52 150 L-2 232Z M-9 162 L-2 232 M52 150 Q53 197 70 216 M-10 162 L-12 149';
  P(c, frame, null, '#10141f', 6);
  P(c, frame, null, '#7fd8c8', 3.6);
  // head stem to the bars
  P(c, 'M52 150 L57 131', null, '#10141f', 5);
  P(c, 'M52 150 L57 131', null, '#e0a94e', 2.4);
  // gear ring + chain
  P(c, ellipseD(-2, 232, 9, 9), 'none', '#10141f', 2.6);
  P(c, ellipseD(-2, 232, 9, 9), 'none', '#e0a94e', 1.4);
  hair(c, -35, 239, -18, 236, -2, 232, 'rgba(230,190,120,0.8)', 1.2);
  // handlebar ends where the far hand rests, leather grip
  P(c, 'M57 131 L40 127', null, '#10141f', 4);
  P(c, 'M57 131 L40 127', null, '#e0a94e', 2);
  P(c, ellipseD(40, 127, 3.6, 2.6), '#7a4a22');

  // --- swinging lantern off the bar, honey light + radial halo
  hair(c, 50, 129, 50, 140, 50, 146, '#e0a94e', 0.9);
  P(c, ellipseD(50, 152, 26, 26), rad(c, 50, 152, 2, 26, [[0, 'rgba(255,220,140,0.85)'], [0.5, 'rgba(255,190,100,0.25)'], [1, 'rgba(255,190,100,0)']]));
  P(c, `M${pt(46, 146)} L${pt(46, 156)} Q${pt(50, 161)} ${pt(54, 156)} L${pt(54, 146)} Z`, '#3a2a14', '#e0a94e', 0.9);
  P(c, ellipseD(50, 151, 2.2, 3.2), '#ffe8a8');

  // --- legs: rear leg tucked back (far, darker); near leg bent forward at
  // the knee, boot on the forward pedal — both read as limbs, not sticks
  P(c, `M${pt(-28, 150)} Q${pt(-38, 190)} ${pt(-30, 224)} Q${pt(-24, 240)} ${pt(-16, 236)} Q${pt(-20, 200)} ${pt(-8, 162)} Z`, '#1a2a4a');
  P(c, `M${pt(-30, 224)} L${pt(-10, 234)} Q${pt(-4, 240)} ${pt(-14, 243)} L${pt(-32, 236)} Z`, '#241a10');
  // near leg with the bent knee and dimensional shading
  P(c, 'M-10 149 Q10 147 36 171 Q45 177 34 193 L24 222 L10 219 L17 185 Q0 182 -21 160Z', '#24406e');
  P(c, 'M-10 149 Q10 147 36 171 Q45 177 34 193 L24 222 L10 219 L17 185 Q0 182 -21 160Z', null, 'rgba(10,16,34,0.4)', 1);
  hair(c, 30, 178, 27, 196, 21, 216, 'rgba(140,190,235,0.55)', 1.4); // side piping
  P(c, `M${pt(18, 214)} L${pt(34, 222)} Q${pt(40, 226)} ${pt(30, 229)} L${pt(14, 226)} Z`, '#3a2812');
  // crank + pedal under the front boot
  c.strokeStyle = '#e0a94e'; c.lineWidth = 2;
  c.beginPath(); c.moveTo(-2, 232); c.lineTo(20, 226); c.stroke();

  // --- coat body, seamed and shaded
  P(c, coat, lin(c, 0, 55, 0, 170, [[0, '#24406e'], [0.5, '#16294e'], [1, '#0e1c38']]));
  // tailoring: lapel, side edging, cuffs, folds
  hair(c, -6, 62, 14, 80, 24, 110, 'rgba(240,200,120,0.65)', 1.4);
  hair(c, -34, 88, -28, 110, -20, 140, 'rgba(240,200,120,0.4)', 1);
  hair(c, 10, 74, 6, 110, 16, 142, 'rgba(10,16,34,0.6)', 1.1);
  hair(c, -8, 70, -16, 104, -12, 138, 'rgba(10,16,34,0.4)', 0.9);
  hair(c, 26, 70, 32, 96, 30, 130, 'rgba(10,16,34,0.5)', 0.9);
  // rising-sun embroidery on the back: gold fan with moth
  const ex = -8, ey = 108;
  for (let i = -2; i <= 2; i++) {
    hair(c, ex, ey + 18, ex + i * 7, ey - 4, ex + i * 10, ey - 12, 'rgba(255,205,110,0.8)', 1);
  }
  P(c, ellipseD(ex, ey, 7, 5), '#f4c35e');
  leaf(c, ex - 8, ey + 4, 12, -2.6, -3, 2, '#c89a44', true);
  leaf(c, ex + 8, ey + 4, 12, -0.55, 3, 2, '#c89a44', true);

  // --- one broad sleeve reaching to the far hand on the bar (the other
  // arm is hidden behind the torso in this rear view)
  P(c, `M${pt(16, 74)} Q${pt(36, 82)} ${pt(46, 110)} Q${pt(52, 122)} ${pt(46, 126)} Q${pt(30, 112)} ${pt(10, 96)} Z`,
    lin(c, 20, 80, 46, 124, [[0, '#2a4a7e'], [1, '#16294e']]));
  hair(c, 20, 82, 36, 96, 46, 118, 'rgba(240,200,120,0.5)', 1);
  P(c, ellipseD(47, 124, 5.4, 4.2), '#a96b30');
  hair(c, 44, 124, 50, 126, 52, 125, '#5a3010', 1);

  // --- satchel across the back + leather straps + tail lamp
  hair(c, -8, 66, -30, 100, -44, 128, '#4a2c12', 2.6);
  hair(c, -4, 62, -26, 96, -40, 126, '#6a4020', 1.2);
  P(c, `M${pt(-52, 128)} Q${pt(-58, 148)} ${pt(-48, 158)} L${pt(-24, 152)} Q${pt(-30, 132)} ${pt(-34, 124)} Z`, '#5a3418');
  hair(c, -48, 132, -40, 140, -32, 142, '#2a1608', 1);
  P(c, ellipseD(-40, 142, 2.4, 2), '#e0a94e');
  P(c, ellipseD(-56, 150, 14, 14), rad(c, -56, 150, 1, 14, [[0, 'rgba(255,120,80,0.8)'], [1, 'rgba(255,120,80,0)']]));
  P(c, ellipseD(-56, 150, 2.6, 3.4), '#ff6a4a');

  // --- helmet: bell shape at (9,35) r31, crescent, etched brass rims
  P(c, ellipseD(9, 35, 31, 31), lin(c, 9, 4, 9, 66, [[0, '#f7d264'], [0.5, '#e3a83e'], [1, '#a26a20']]));
  P(c, `M${pt(-20, 38)} Q${pt(9, 52)} ${pt(38, 38)} Q${pt(9, 60)} ${pt(-20, 38)}Z`, '#c78f3a');
  hair(c, -18, 24, 9, 12, 36, 24, 'rgba(120,70,20,0.5)', 1);
  hair(c, -16, 30, 9, 20, 34, 30, 'rgba(255,230,160,0.5)', 0.8);
  P(c, ellipseD(9, 8, 6, 3), '#f7d264');
  P(c, `M${pt(2, 14)} A10 10 0 1 0 ${pt(16, 14)} A12 12 0 1 1 ${pt(2, 14)}Z`, '#ffe9a8');
  // goggle strap + lens glint
  hair(c, -20, 44, 9, 52, 38, 44, '#5a3418', 2.4);
  P(c, ellipseD(30, 46, 5, 4), 'none', '#e0a94e', 1.4);
  P(c, ellipseD(30, 46, 2.4, 1.8), '#bfe8ff');
  // feather ornaments off the helmet
  leaf(c, 34, 22, 22, -0.5, -5, 2.4, '#e8b23a', true);
  leaf(c, 30, 18, 17, -0.9, 4, 2, '#c8602a', true);

  // --- wavy dark hair at the nape
  for (let i = 0; i < 6; i++) {
    sliver(c, -8 + i * 5, 58 + (i % 2) * 3, -6 + i * 5, 66, -10 + i * 6, 72 + (i % 3) * 2,
      2.4, 0.6, '#201410');
  }
  // neck link
  P(c, ellipseD(4, 62, 7, 6), '#b87a4a');

  // --- THE SCARF: vermilion calligraphic stream to the left; inner seams
  // clipped to the scarf so shadows never float free of the cloth
  P(c, scarf, lin(c, -140, 30, 20, 80, [[0, '#ff5a2a'], [0.55, '#e8381a'], [1, '#a31c0e']]));
  clip(c, scarf, () => {
    hair(c, -20, 70, -110, 60, -200, 60, 'rgba(120,10,10,0.55)', 3.2);
    hair(c, -60, 84, -140, 90, -220, 78, 'rgba(120,10,10,0.35)', 2);
    // gold embroidery along the lower edge
    hair(c, 8, 72, -80, 88, -160, 54, 'rgba(255,200,100,0.75)', 1.1);
    hair(c, -30, 78, -120, 74, -230, 60, 'rgba(255,180,90,0.4)', 0.8);
  });
  // escaping threads at the tail + petals / golden notes chasing it
  for (let i = 0; i < 5; i++) {
    hair(c, -270 - i * 3, 60 + i * 4, -286 - i * 6, 62 + i * 5, -300 - i * 8, 64 + i * 5,
      'rgba(255,180,90,0.6)', 0.7);
  }
  for (let i = 0; i < 5; i++) {
    P(c, ellipseD(-250 - rnd() * 60, 70 + rnd() * 50, 2.4, 1.4), i % 2 ? '#ffcf6a' : '#ff8a5c');
  }

  // collar highlight
  hair(c, -10, 60, 8, 56, 24, 66, 'rgba(255,180,120,0.5)', 1);
}
