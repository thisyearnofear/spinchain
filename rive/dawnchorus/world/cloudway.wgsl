// Dawn Chorus sky: procedural cloud kingdom drawn behind the 2D board.
// Ported from Flowstate's environment pass. The camera is centred (no yaw
// orbit, no road bend); the horizon sits at 0.40 of the viewport height.

struct Env {
    // x time, y travel, z effort (unused, kept 0), w dawn
    a: vec4f,
    // x width px, y height px, z aspect, w focalScale
    b: vec4f,
    // x beatPhase (0..1 inside the current beat), y route, zw reserved
    c: vec4f,
    // chorus awake levels, eased over two beats by the script:
    // x flock, y whale, z moths, w ringers
    d: vec4f,
};

@group(0) @binding(0) var<uniform> env: Env;

// Shared camera pitch, mirrored in mesh.wgsl: a -0.20 offset puts the
// horizon line at screen height 0.40 in both the rays and the mesh clip.
const PITCH: f32 = -0.20;

struct Out {
    @builtin(position) pos: vec4f,
    @location(0) uv: vec2f,
};

@vertex
fn vs_main(@builtin(vertex_index) vi: u32) -> Out {
    var o: Out;
    let x = f32((vi << 1u) & 2u);
    let y = f32(vi & 2u);
    o.pos = vec4f(x * 2.0 - 1.0, 1.0 - y * 2.0, 0.0, 1.0);
    o.uv = vec2f(x, y);
    return o;
}

fn hash(p: vec2f) -> f32 {
    return fract(sin(dot(p, vec2f(127.1, 311.7))) * 43758.5453123);
}

fn noise(p: vec2f) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2f(1.0, 0.0)), u.x),
               mix(hash(i + vec2f(0.0, 1.0)), hash(i + vec2f(1.0, 1.0)), u.x), u.y);
}

fn fbm(p0: vec2f) -> f32 {
    var p = p0;
    var v = 0.0;
    var a = 0.5;
    for (var i = 0; i < 5; i++) {
        v += a * noise(p);
        p = mat2x2<f32>(vec2f(1.6, 1.2), vec2f(-1.2, 1.6)) * p + vec2f(7.3, 2.1);
        a *= 0.52;
    }
    return v;
}

fn fbm3(p0: vec2f) -> f32 {
    var p = p0;
    var v = 0.0;
    var a = 0.5;
    for (var i = 0; i < 3; i++) {
        v += a * noise(p);
        p = mat2x2<f32>(vec2f(1.6, 1.2), vec2f(-1.2, 1.6)) * p + vec2f(7.3, 2.1);
        a *= 0.52;
    }
    return v;
}

fn smoothstep01(x: f32) -> f32 { return x * x * (3.0 - 2.0 * x); }

// Road corridor in screen space: the 2D board's trapezoid must keep clear
// sky underneath it. uv here is NDC-like (-1 top .. +1 bottom). Road half
// widths are the board's own constants (worst case 4-lane) plus margin.
fn corridorKeep(uv: vec2f) -> f32 {
    let s = (uv.y + 1.0) * 0.5;
    if (s <= 0.40) {
        return 1.0;
    }
    var halfFrac = 0.118 + (0.448 - 0.118) * clamp((s - 0.40) / 0.40, 0.0, 1.0);
    if (s > 0.80) {
        halfFrac = 0.448 + (0.5286 - 0.448) * clamp((s - 0.80) / 0.20, 0.0, 1.0);
    }
    let halfU = halfFrac * 2.0 + 0.04;
    return smoothstep(halfU - 0.06, halfU + 0.02, abs(uv.x));
}

fn skyColor(rd: vec3f, sunDir: vec3f, dawn: f32) -> vec3f {
    let h = clamp(rd.y * 0.5 + 0.5, 0.0, 1.0);
    // The palette follows the route, carried in env.c.y. First Light is the
    // plum-to-peach dawn; Tailwind a clear teal-to-gold morning; Stormbreak
    // slate and indigo that only warms as the dawn value rises.
    var nightTop = vec3f(0.125, 0.102, 0.239);
    var nightHor = vec3f(0.357, 0.227, 0.431);
    var dawnTop = vec3f(0.50, 0.33, 0.52);
    var dawnHor = vec3f(1.02, 0.66, 0.46);
    var sunTint = vec3f(1.0, 0.58, 0.24);
    let route = env.c.y;
    if (route > 1.5 && route < 2.5) {
        nightTop = vec3f(0.07, 0.14, 0.24);
        nightHor = vec3f(0.16, 0.38, 0.44);
        dawnTop = vec3f(0.45, 0.55, 0.62);
        dawnHor = vec3f(1.05, 0.78, 0.42);
        sunTint = vec3f(1.0, 0.72, 0.34);
    } else if (route >= 2.5) {
        nightTop = vec3f(0.09, 0.10, 0.16);
        nightHor = vec3f(0.24, 0.22, 0.36);
        dawnTop = vec3f(0.38, 0.32, 0.46);
        dawnHor = vec3f(0.85, 0.52, 0.36);
        sunTint = vec3f(0.98, 0.50, 0.22);
    }
    var top = mix(nightTop, dawnTop, dawn);
    var hor = mix(nightHor, dawnHor, dawn);
    var c = mix(hor, top, pow(h, 0.72));
    let sun = max(dot(rd, sunDir), 0.0);
    c += sunTint * pow(sun, 40.0) * (0.22 + dawn * 0.34);
    c += vec3f(0.55, 0.72, 1.0) * pow(sun, 3.0) * 0.08;
    return c;
}

fn cloudMass(uv: vec2f, cover: f32, soft: f32) -> f32 {
    let n = fbm(uv);
    return smoothstep(cover - soft, cover + soft, n);
}

fn cloudPuff(col0: vec3f, rd: vec3f, center: vec3f, radius: f32, seed: f32, dawn: f32, tall: f32) -> vec3f {
    if (center.z < 9.0) {
        return col0;
    }
    let slope = rd.xy / max(rd.z, 0.06);
    let proj = center.xy / center.z;
    let angularRadius = radius / center.z;
    var q = (slope - proj) / max(angularRadius, 0.0001);
    q = q / vec2f(1.78, tall);
    let rr = dot(q, q);
    if (rr > 1.45) {
        return col0;
    }
    let edge = smoothstep(1.18, 0.22, rr);
    // Analytic cauliflower ripples: enough irregularity to avoid ellipse-
    // sprite clouds, but dramatically cheaper than value-noise FBM per puff.
    let ripple =
        sin(q.x * 5.1 + seed * 3.7) * sin(q.y * 4.3 - seed * 2.1) * 0.28 +
        sin((q.x + q.y) * 9.4 + seed * 5.9) * 0.13 +
        sin(length(q) * 17.0 - seed * 4.2) * 0.09;
    let n = 0.5 + ripple;
    let cauliflower = smoothstep(0.18, 0.86, edge * (0.62 + n * 0.58));
    let nearFade = smoothstep(10.0, 30.0, center.z);
    let farFade = exp(-center.z * 0.0065);
    let alpha = clamp(cauliflower * nearFade * farFade * 0.58, 0.0, 0.86);
    let lit = clamp(0.60 - q.y * 0.28 + n * 0.22 + dawn * 0.24, 0.0, 1.0);
    var shade = mix(vec3f(0.16, 0.20, 0.38), vec3f(0.84, 0.88, 1.0), lit);
    shade = mix(shade, vec3f(1.08, 0.78, 0.56), dawn * (0.20 + lit * 0.30));
    var col = mix(col0, shade, alpha);
    // Warm silver lining: the sun catches the upper/right contour before the
    // whole kingdom reaches dawn.
    let rim = smoothstep(0.62, 1.02, rr) * smoothstep(1.20, 0.70, rr) * clamp(q.x * 0.45 - q.y * 0.55 + 0.45, 0.0, 1.0);
    col += vec3f(1.0, 0.58, 0.28) * rim * alpha * (0.16 + dawn * 0.55);
    return col;
}

fn ellipseMask(p: vec2f, c: vec2f, r: vec2f, rot: f32, soft: f32) -> f32 {
    let d = p - c;
    let cs = cos(rot);
    let sn = sin(rot);
    let q = vec2f(d.x * cs + d.y * sn, -d.x * sn + d.y * cs) / r;
    let v = length(q) - 1.0;
    return 1.0 - smoothstep(-soft, soft, v);
}

fn skyWhale(col0: vec3f, uv: vec2f, aspect: f32, time: f32, travel: f32, dawn: f32) -> vec3f {
    // A single distant migration silhouette. It is intentionally infrequent
    // and slow: a creature you notice as a reward, not a repeating sprite.
    let cycle = fract(time * 0.010 + travel * 0.00042 + 0.37);
    let wx = mix(-1.32, 1.32, cycle);
    let wy = -0.34 + sin(time * 0.19 + travel * 0.006) * 0.035;
    let scale = 0.205 + sin(time * 0.07) * 0.007;
    var p = (uv - vec2f(wx, wy)) * vec2f(aspect, 1.0) / scale;
    // Body, tail flukes, dorsal fin and ventral fin are soft layered ellipses.
    // At this distance the silhouette reads as creature life without needing
    // a heavy skinned mesh or another draw call.
    let body = ellipseMask(p, vec2f(0.0, 0.0), vec2f(1.00, 0.31), -0.035, 0.10);
    let nose = ellipseMask(p, vec2f(0.74, -0.01), vec2f(0.34, 0.25), -0.02, 0.10);
    let tailA = ellipseMask(p, vec2f(-0.91, 0.13), vec2f(0.36, 0.12), 0.56, 0.12);
    let tailB = ellipseMask(p, vec2f(-0.91, -0.13), vec2f(0.36, 0.12), -0.56, 0.12);
    let fin = ellipseMask(p, vec2f(0.10, -0.28), vec2f(0.28, 0.11), -0.52, 0.12);
    let back = ellipseMask(p, vec2f(-0.12, 0.25), vec2f(0.20, 0.10), 0.20, 0.14);
    var mask = max(max(body, nose), max(max(tailA, tailB), max(fin, back * 0.55)));
    let edgeFade = smoothstep(0.0, 0.08, cycle) * (1.0 - smoothstep(0.92, 1.0, cycle));
    // The whale is the bass musician: absent while it sleeps.
    mask *= edgeFade * 0.72 * env.d.y;
    if (mask <= 0.001) {
        return col0;
    }
    let belly = clamp(-p.y * 0.8 + 0.35, 0.0, 1.0);
    var whaleCol = mix(vec3f(0.035, 0.075, 0.17), vec3f(0.30, 0.40, 0.62), belly * 0.48);
    whaleCol = mix(whaleCol, vec3f(0.82, 0.52, 0.42), dawn * 0.18);
    return mix(col0, whaleCol, clamp(mask, 0.0, 0.54));
}

fn birdFlock(col0: vec3f, uv: vec2f, aspect: f32, time: f32, travel: f32, dawn: f32) -> vec3f {
    var col = col0;
    // One loose flock, not uniform rain. Birds share a migration vector but
    // carry small deterministic offsets and wingbeat phases.
    let flock = fract(time * 0.018 + travel * 0.0016 + 0.18);
    let baseX = mix(1.22, -1.22, flock);
    let baseY = -0.36 + sin(time * 0.24) * 0.025;
    for (var bi = 0; bi < 7; bi++) {
        let fi = f32(bi);
        let h1 = hash(vec2f(fi * 3.7, 12.1));
        let h2 = hash(vec2f(fi * 5.1, 4.9));
        let px = baseX + (h1 - 0.5) * 0.34 - fi * 0.018;
        let py = baseY + (h2 - 0.5) * 0.17 + abs(fi - 3.0) * -0.018;
        let size = 0.016 + h2 * 0.012;
        var q = (uv - vec2f(px, py)) * vec2f(aspect, 1.0) / size;
        // Wings flap on the song's beat; the flock is the percussion
        // musician and is absent while it sleeps.
        let flap = sin(env.c.x * 6.28318 + fi * 0.8) * 0.24;
        // Two tapered wing strokes in a shallow V. The body is only a tiny
        // horizontal dash; at gameplay scale silhouette rhythm matters more.
        let wingLine = abs(q.y - (abs(q.x) * (0.48 + flap)));
        let wingMask = (1.0 - smoothstep(0.10, 0.32, wingLine)) * (1.0 - smoothstep(0.72, 1.15, abs(q.x)));
        let bodyMask = 1.0 - smoothstep(0.08, 0.20, length(q / vec2f(1.8, 0.45)));
        let alpha = clamp(wingMask * 0.72 + bodyMask * 0.42, 0.0, 0.82) * smoothstep(0.0, 0.08, flock) * (1.0 - smoothstep(0.92, 1.0, flock)) * env.d.x;
        let birdCol = mix(vec3f(0.08, 0.13, 0.27), vec3f(0.48, 0.31, 0.28), dawn * 0.32);
        col = mix(col, birdCol, alpha * 0.68);
    }
    return col;
}

@fragment
fn fs_main(o: Out) -> @location(0) vec4f {
    let res = env.b.xy;
    let aspect = env.b.z;
    let time = env.a.x;
    let travel = env.a.y;
    let effort = clamp(env.a.z, 0.0, 1.0);
    let dawn = clamp(env.a.w, 0.0, 1.0);
    let beat = clamp(env.c.x, 0.0, 1.0);

    let uv = o.uv * 2.0 - vec2f(1.0, 1.0);
    // Centred camera: no chase orbit, no effort sway. PITCH puts the horizon
    // at screen height 0.40; focalScale widens the lens in portrait.
    let focal = 1.28 * env.b.w;
    var rd = normalize(vec3f(uv.x * aspect, -uv.y + PITCH, focal));
    let sunDir = normalize(vec3f(0.36, -0.03 + dawn * 0.45, 0.88));
    // Straight road, centred camera.
    let camX = 0.0;

    var col = skyColor(rd, sunDir, dawn);
    // The sun is a core + limb + corona that rises out of the horizon haze
    // with dawn; below the horizon only its atmosphere shows. The corona
    // breathes +-4% on the song's beat phase.
    let ang = acos(clamp(dot(rd, sunDir), -1.0, 1.0));
    let horizonMask = smoothstep(-0.01, 0.05, rd.y);
    let disc = smoothstep(0.050, 0.040, ang);
    let sunCore = exp(-ang * ang / (2.0 * 0.022 * 0.022));
    let beatPulse = (1.0 - beat) * (1.0 - beat);
    let sunGlow = exp(-ang / 0.11) * (1.0 + 0.04 * beatPulse);
    col += horizonMask * (vec3f(1.0, 0.70, 0.36) * disc * (0.55 + dawn * 0.35)
                        + vec3f(1.0, 0.90, 0.66) * sunCore * (0.45 + dawn * 0.30)
                        + vec3f(1.0, 0.56, 0.26) * sunGlow * (0.10 + dawn * 0.30));

    // Soft luminous absence beneath the road plane. Atmospheric spill only.
    if (rd.y < -0.02) {
        let glowT = (-1.30) / rd.y;
        if (glowT > 0.0 && glowT < 150.0) {
            let glowZ = rd.z * glowT + travel;
            let glowDx = rd.x * glowT;
            let spill = exp(-glowDx * glowDx * 0.35) * exp(-glowT * 0.018);
            col += vec3f(0.12, 0.72, 0.58) * spill * (0.05 + effort * 0.10) * corridorKeep(uv);
        }
    }

    // High stretched cirrus keeps the upper sky atmospheric instead of empty.
    // It stays subordinate to the solid cumulus meshes near the road.
    let cirrusN = fbm3(vec2f(uv.x * 1.35 + travel * 0.006, uv.y * 5.8 + time * 0.006));
    let highMask = smoothstep(0.02, 0.42, uv.y) * (1.0 - smoothstep(0.74, 1.0, uv.y));
    let cirrus = smoothstep(0.48, 0.78, cirrusN) * highMask;
    let cirrusCol = mix(vec3f(0.34, 0.44, 0.68), vec3f(0.95, 0.67, 0.48), dawn * 0.55);
    col = mix(col, cirrusCol, cirrus * 0.16);

    // Layered analytic cloud kingdom. The solid instanced meshes carry the
    // near/mid silhouettes; these inexpensive cauliflower puffs fill the deep
    // parallax field. Stations recycle through a bounded corridor.
    for (var ci = 0; ci < 10; ci++) {
        let fi = f32(ci);
        let span = 270.0;
        let u = fract((fi * 41.0 - travel * 0.42) / span);
        let cz = 82.0 + u * span;
        let h1 = hash(vec2f(fi * 13.1, 7.7));
        let h2 = hash(vec2f(fi * 5.3, 19.1));
        let side = select(-1.0, 1.0, h1 > 0.5);
        let lateral = side * (12.0 + h2 * 18.0) + (h1 - 0.5) * 5.0;
        let wx = lateral - camX;
        let wy = -0.8 + h1 * 4.2;
        let radius = 5.0 + h2 * 7.0;
        col = cloudPuff(col, rd, vec3f(wx, wy, cz), radius, fi * 1.73 + 2.0, dawn, 0.78 + h1 * 0.42);
    }

    col = skyWhale(col, uv, aspect, time, travel, dawn);
    col = birdFlock(col, uv, aspect, time, travel, dawn);

    // The moths musician: warm motes spiralling near the road edges down at
    // the lantern ring, additive and restrained. Ring height is uv.y 0.6;
    // the spiral radius breathes with the beat.
    if (env.d.z > 0.003) {
        for (var mi = 0; mi < 6; mi++) {
            let fm = f32(mi);
            let side = select(-1.0, 1.0, mi % 2 == 0);
            let ang = time * (0.9 + fm * 0.13) + fm * 2.1;
            let edgeX = side * (0.34 + 0.05 * sin(fm * 3.3)) ;
            let mx = edgeX + cos(ang) * 0.030;
            let my = 0.62 + sin(ang) * 0.020 + fm * 0.012;
            let q = (uv - vec2f(mx, my)) * vec2f(aspect, 1.0);
            let glow = exp(-dot(q, q) / (2.0 * 0.006 * 0.006));
            col += vec3f(1.0, 0.72, 0.34) * glow * 0.16 * env.d.z * (0.7 + 0.3 * sin(env.c.x * 6.28318 + fm));
        }
    }

    // Low luminous mist sits above the horizon line; it is screen soft rather
    // than perspective-streaked.
    let mistBand = exp(-abs(uv.y + 0.58) * 3.4);
    let mistN = fbm3(vec2f(uv.x * 2.4 + time * 0.025, uv.y * 3.0 - travel * 0.012));
    col = mix(col, vec3f(0.55, 0.66, 0.88), mistBand * (0.10 + mistN * 0.14));

    // Windborne seeds: procedural streaks in near-field camera space. They
    // stay out of the road corridor so nothing bright sits under the notes.
    let keep = corridorKeep(uv);
    let sp = uv * vec2f(aspect, 1.0) + vec2f(0.0, 0.05);
    for (var k = 0; k < 3; k++) {
        let fk = f32(k);
        let q = sp * (10.0 + fk * 5.0) + vec2f(travel * (0.22 + fk * 0.05), time * (0.5 + fk * 0.2));
        let cell = floor(q);
        let f = fract(q) - 0.5;
        let h = hash(cell + vec2f(fk * 17.0, fk * 3.0));
        if (h > 0.94) {
            let streak = exp(-dot(f * vec2f(0.82, 18.0), f * vec2f(0.82, 18.0)) * 4.2);
            let edgeWeight = 0.30 + smoothstep(0.12, 0.78, abs(uv.x)) * 0.70;
            col += vec3f(1.0, 0.82, 0.48) * streak * (h - 0.94) * (0.30 + effort * 1.45) * edgeWeight * keep;
        }
    }

    // Dawn cathedral bloom: a warm vertical core that opens only with dawn.
    // It is masked out of the road corridor like every other sky feature.
    let core = exp(-length((uv - vec2f(0.0, 0.18)) * vec2f(2.4, 1.25)) * 2.1);
    col += vec3f(1.0, 0.43, 0.16) * core * dawn * 0.22 * keep;

    // Gentle vignette and grain. The scene target is rgba8unorm, so a
    // hue-preserving soft shoulder above a 0.80 knee keeps the sun a warm
    // disc with a graded halo instead of a clipped white void.
    let r2 = dot(uv * vec2f(0.82, 1.0), uv * vec2f(0.82, 1.0));
    col *= 1.0 - r2 * 0.24;
    let knee = 0.80;
    let peak = max(col.r, max(col.g, col.b));
    if (peak > knee) {
        col *= (knee + (1.0 - knee) * (1.0 - exp(-(peak - knee) / (1.0 - knee)))) / peak;
    }
    let grain = hash(o.uv * res + vec2f(time * 37.0, time * 11.0)) - 0.5;
    col += grain * 0.012;
    return vec4f(max(col, vec3f(0.0)), 1.0);
}
