// Cloudway environment: a procedural forward-moving cloud kingdom.
// The camera stays fixed; travel moves the world sample coordinates.

struct Env {
    // x time, y travel, z effort, w dawn
    a: vec4f,
    // x width px, y height px, z aspect, w focalScale
    b: vec4f,
};

@group(0) @binding(0) var<uniform> env: Env;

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

fn roadCenter(z: f32) -> f32 {
    return sin(z * 0.035) * 2.2 + sin(z * 0.011 + 1.7) * 1.4;
}

fn skyColor(rd: vec3f, sunDir: vec3f, dawn: f32) -> vec3f {
    let h = clamp(rd.y * 0.5 + 0.5, 0.0, 1.0);
    let nightTop = vec3f(0.045, 0.105, 0.22);
    let nightHor = vec3f(0.22, 0.33, 0.55);
    let dawnTop = vec3f(0.12, 0.27, 0.53);
    let dawnHor = vec3f(1.05, 0.52, 0.25);
    var top = mix(nightTop, dawnTop, dawn);
    var hor = mix(nightHor, dawnHor, dawn);
    var c = mix(hor, top, pow(h, 0.72));
    let sun = max(dot(rd, sunDir), 0.0);
    c += vec3f(1.0, 0.58, 0.24) * pow(sun, 40.0) * (0.22 + dawn * 0.34);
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
    var shade = mix(vec3f(0.18, 0.25, 0.44), vec3f(0.86, 0.91, 1.0), lit);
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
    mask *= edgeFade * 0.72;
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
        let flap = sin(time * (5.0 + h1 * 2.0) + fi * 1.7) * 0.24;
        // Two tapered wing strokes in a shallow V. The body is only a tiny
        // horizontal dash; at gameplay scale silhouette rhythm matters more.
        let wingLine = abs(q.y - (abs(q.x) * (0.48 + flap)));
        let wingMask = (1.0 - smoothstep(0.10, 0.32, wingLine)) * (1.0 - smoothstep(0.72, 1.15, abs(q.x)));
        let bodyMask = 1.0 - smoothstep(0.08, 0.20, length(q / vec2f(1.8, 0.45)));
        let alpha = clamp(wingMask * 0.72 + bodyMask * 0.42, 0.0, 0.82) * smoothstep(0.0, 0.08, flock) * (1.0 - smoothstep(0.92, 1.0, flock));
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
    // b.w now carries focalScale (a wider portrait lens); fatigue is gone.
    let fatigue = 0.0;

    let uv = o.uv * 2.0 - vec2f(1.0, 1.0);
    // Camera: low chase lens, slightly above the ribbon. Tiny effort sway is
    // deliberately small; the rider remains the stable focal point.
    let focal = (1.28 - effort * 0.18) * env.b.w;
    var rd = normalize(vec3f(uv.x * aspect, -uv.y + 0.10, focal));
    let sway = sin(time * 1.7) * 0.006 * (0.2 + effort);
    rd = normalize(vec3f(rd.x + sway, rd.y, rd.z));
    let sunDir = normalize(vec3f(0.36, -0.03 + dawn * 0.45, 0.88));
    // The chase camera rides the ribbon's centerline at the rider station.
    // This keeps the cyclist on the road while distant bends still sweep
    // cinematically across the frame.
    let camX = roadCenter(travel + 3.8);

    var col = skyColor(rd, sunDir, dawn);
    // The sun is a core + limb + corona that rises out of the horizon haze
    // with dawn; below the horizon only its atmosphere shows.
    let ang = acos(clamp(dot(rd, sunDir), -1.0, 1.0));
    let horizonMask = smoothstep(-0.01, 0.05, rd.y);
    let disc = smoothstep(0.050, 0.040, ang);
    let sunCore = exp(-ang * ang / (2.0 * 0.022 * 0.022));
    let sunGlow = exp(-ang / 0.11);
    col += horizonMask * (vec3f(1.0, 0.70, 0.36) * disc * (0.55 + dawn * 0.35)
                        + vec3f(1.0, 0.90, 0.66) * sunCore * (0.45 + dawn * 0.30)
                        + vec3f(1.0, 0.56, 0.26) * sunGlow * (0.10 + dawn * 0.30));

    // Distant luminous gates: repeated halo beacons positioned in perspective.
    // They give the eye a destination before the physical gate arrives.
    for (var gi = 0; gi < 4; gi++) {
        let gz = f32(gi) * 90.0 + 110.0 - fract(travel / 360.0) * 360.0;
        if (gz > 12.0) {
            let gx = roadCenter(gz + travel) - camX;
            let proj = vec2f(gx / gz, (2.2 + sin(gz * 0.04) * 0.35) / gz);
            let d = length((rd.xy / max(rd.z, 0.05) - proj) * vec2f(1.0, 1.35));
            let halo = exp(-d * gz * 2.3);
            col += vec3f(1.0, 0.54, 0.19) * halo * (0.22 + dawn * 0.75);
        }
    }

    // Soft luminous absence beneath the geometric ribbon. The mesh owns the
    // road surface/bevel/underside; this is only atmospheric spill.
    if (rd.y < -0.02) {
        let glowT = (-1.30) / rd.y;
        if (glowT > 0.0 && glowT < 150.0) {
            let glowZ = rd.z * glowT + travel;
            let glowX = rd.x * glowT + camX;
            let glowDx = glowX - roadCenter(glowZ);
            let spill = exp(-glowDx * glowDx * 0.35) * exp(-glowT * 0.018);
            col += vec3f(0.12, 0.72, 0.58) * spill * (0.05 + effort * 0.10);
        }
    }

    // High stretched cirrus keeps the upper sky atmospheric instead of empty.
    // It stays subordinate to the solid cumulus meshes near the rider.
    let cirrusN = fbm3(vec2f(uv.x * 1.35 + travel * 0.006, uv.y * 5.8 + time * 0.006));
    let highMask = smoothstep(0.02, 0.42, uv.y) * (1.0 - smoothstep(0.74, 1.0, uv.y));
    let cirrus = smoothstep(0.48, 0.78, cirrusN) * highMask;
    let cirrusCol = mix(vec3f(0.34, 0.44, 0.68), vec3f(0.95, 0.67, 0.48), dawn * 0.55);
    col = mix(col, cirrusCol, cirrus * 0.16);

    // Layered analytic cloud kingdom. The solid instanced meshes carry the
    // near/mid silhouettes; these inexpensive cauliflower puffs fill the deep
    // parallax field so the world no longer depends on a handful of repeated
    // cloud islands. Stations recycle through a bounded corridor and use the
    // same road-center coordinate system as the ribbon, preserving the feeling
    // that every layer belongs to one continuous journey.
    for (var ci = 0; ci < 10; ci++) {
        let fi = f32(ci);
        let span = 270.0;
        let u = fract((fi * 41.0 - travel * 0.42) / span);
        let cz = 82.0 + u * span;
        let h1 = hash(vec2f(fi * 13.1, 7.7));
        let h2 = hash(vec2f(fi * 5.3, 19.1));
        let side = select(-1.0, 1.0, h1 > 0.5);
        let lateral = side * (12.0 + h2 * 18.0) + (h1 - 0.5) * 5.0;
        let wx = roadCenter(cz + travel) + lateral - camX;
        let wy = -0.8 + h1 * 4.2;
        let radius = 5.0 + h2 * 7.0;
        col = cloudPuff(col, rd, vec3f(wx, wy, cz), radius, fi * 1.73 + 2.0, dawn, 0.78 + h1 * 0.42);
    }

    col = skyWhale(col, uv, aspect, time, travel, dawn);
    col = birdFlock(col, uv, aspect, time, travel, dawn);

    // Low luminous mist replaces the old noisy ground planes. It is screen
    // soft rather than perspective-streaked, so the road reads as floating.
    let mistBand = exp(-abs(uv.y + 0.58) * 3.4);
    let mistN = fbm3(vec2f(uv.x * 2.4 + time * 0.025, uv.y * 3.0 - travel * 0.012));
    col = mix(col, vec3f(0.55, 0.66, 0.88), mistBand * (0.10 + mistN * 0.14));

    // Windborne seeds: procedural streaks in near-field camera space. These
    // are intentionally sparse; they speed the frame without visual noise.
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
            col += vec3f(1.0, 0.82, 0.48) * streak * (h - 0.94) * (0.30 + effort * 1.45) * edgeWeight;
        }
    }

    // Dawn cathedral bloom: a warm vertical core that opens only with flow.
    let core = exp(-length((uv - vec2f(0.0, 0.18)) * vec2f(2.4, 1.25)) * 2.1);
    col += vec3f(1.0, 0.43, 0.16) * core * dawn * 0.22;

    // Fatigue cools and darkens the edges, but never turns the frame muddy.
    let r2 = dot(uv * vec2f(0.82, 1.0), uv * vec2f(0.82, 1.0));
    col *= 1.0 - r2 * (0.24 + fatigue * 0.16);
    // Gentle filmic lift and grain. The scene target is rgba8unorm, so a
    // hue-preserving soft shoulder above a 0.80 knee keeps the sun a warm
    // disc with a graded halo instead of a clipped white void.
    let knee = 0.80;
    let peak = max(col.r, max(col.g, col.b));
    if (peak > knee) {
        col *= (knee + (1.0 - knee) * (1.0 - exp(-(peak - knee) / (1.0 - knee)))) / peak;
    }
    let grain = hash(o.uv * res + vec2f(time * 37.0, time * 11.0)) - 0.5;
    col += grain * 0.012;
    return vec4f(max(col, vec3f(0.0)), 1.0);
}
