// Dawn Chorus "Tideglass": a midnight lagoon kingdom drawn behind the 2D
// board. Scalloped cloud banks and ridgelines ring a floating bell citadel
// in a warm halo; a wet music causeway skims the light to the wheel; night-
// blooming golden reeds and turquoise leaves fill the banks. The camera is
// centred (no yaw orbit, no road bend); the horizon sits at 0.40 of the
// viewport height. All scenery is procedural — original scripted materials.

struct Env {
    // x time, y travel, z hit intensity (decays 0.6 s), w dawn
    a: vec4f,
    // x width px, y height px, z aspect, w focalScale
    b: vec4f,
    // x beatPhase (0..1 inside the current beat), y route,
    // z finale (0 until the last eight bars, 1 at the finish), w whaleWake
    // (0 asleep, one bar of song ticks to 1 at the wake)
    c: vec4f,
    // chorus awake levels, eased over two beats by the script:
    // x flock, y whale, z moths, w ringers
    d: vec4f,
    // x road near half width (screen fraction), y rider screen x shift,
    // z quality level, w projected lane offset for the hit ripple
    e: vec4f,
    // x riderSpan, y riderFoot, z riderYaw, w portraitMix (2 = cover shot)
    f: vec4f,
    // x Dawnwave age seconds, y cast power, z persistent world-wake density,
    // w First Light active flag
    g: vec4f,
    // x dusk relapse (0..1, performance-caused desaturation), y camera zoom
    // (1 neutral, world-only subtle push-in), z flock formation variant
    // (0 shallow V, 1 arc, flips at clean phrase boundaries), w First Light
    // release glow (0..1, fades the extra layer into the earned arrangement)
    h: vec4f,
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

// Soft transitions between pigment loads. One value weight per stroke, not
// per RGB channel.
fn pigment(v: f32, steps: f32) -> f32 {
    let x = clamp(v, 0.0, 1.0) * steps;
    return (floor(x) + smoothstep(0.29, 0.71, fract(x))) / steps;
}

// ---------------------------------------------------------------------
// Sky: gradient, luminous bell-sun, brush clouds, stars, ridges.
// p is screen space: x centred and aspect-scaled, y 0 top .. 0.4 horizon.
// ---------------------------------------------------------------------
fn paintSky(p: vec2f, light: vec2f, radius: f32, heat: f32, paper: vec3f, time: f32, travel: f32) -> vec3f {
    // Per-route lagoon palette.
    var indigo = vec3f(0.028, 0.068, 0.193);
    var lake = vec3f(0.12, 0.315, 0.55);
    let route = env.c.y;
    if (route > 1.5 && route < 2.5) {
        indigo = vec3f(0.02, 0.115, 0.18);
        lake = vec3f(0.08, 0.52, 0.54);
    } else if (route > 2.5 && route < 3.5) {
        indigo = vec3f(0.06, 0.04, 0.17);
        lake = vec3f(0.30, 0.28, 0.52);
    } else if (route > 3.5 && route < 4.5) {
        indigo = vec3f(0.014, 0.105, 0.22);
        lake = vec3f(0.05, 0.42, 0.60);
    } else if (route >= 4.5) {
        indigo = vec3f(0.12, 0.06, 0.20);
        lake = vec3f(0.65, 0.32, 0.41);
    }

    let altitude = clamp(p.y / 0.4, 0.0, 1.0);
    var sky = mix(indigo + heat * vec3f(0.04, 0.12, 0.19),
                  lake + heat * vec3f(0.07, 0.16, 0.16), pow(altitude, 1.5));
    let d = p - light;
    let r = length(d);
    let horizon = smoothstep(0.22, 0.405, p.y);
    sky = mix(sky, mix(vec3f(0.89, 0.46, 0.49), paper, heat), horizon * horizon * 0.92);
    sky = mix(sky, paper, 0.62 * exp(-r * 7.0));
    // Warm shafts fanning under the sun: noise over the fan angle, no lines.
    let fan = d.x / (max(0.0, -d.y) + 0.07);
    let shafts = noise(vec2f(fan * 6.0, time * 0.031));
    sky += paper * (0.04 + 0.15 * heat) * shafts * exp(-r * 5.0) * smoothstep(0.01, 0.11, -d.y);

    // Starfire: sparse seeded grid, tiny cores + halo + a few diamond
    // spikes, fading under the cloud banks and into the horizon glow.
    let q = p * 35.0;
    let cell = floor(q);
    let hs = hash(cell + vec2f(3.1, 9.7));
    if (hs > 0.942) {
        let f = fract(q) - vec2f(0.28 + 0.44 * hash(cell + 1.7), 0.5);
        let core = exp(-dot(f, f) * 90.0);
        let halo = exp(-dot(f, f) * 18.0) * 0.35;
        let spike = exp(-(abs(f.x) * 60.0 + abs(f.y) * 8.0)) * step(0.994, hs);
        let keep = (1.0 - smoothstep(0.16, 0.38, p.y)) * smoothstep(radius * 1.8, radius * 5.0, r);
        sky += vec3f(1.0, 0.94, 0.78) * (core + halo + spike * 0.5) * (hs - 0.942) * 17.0 * keep;
    }

    // Two depths of directional gouache cloud banks: dark teal planes
    // overhead, buttery scalloped undersides toward the sun. Bands are
    // screen-height masked so the top of frame stays dark for the HUD.
    for (var j = 0; j < 2; j++) {
        if (env.e.z >= 2.0 && j == 1) { continue; }
        let k = f32(j);
        let drift = time * (0.010 + 0.006 * k) + travel * 0.0016 * (1.0 + k);
        let pos = vec2f(p.x * (4.1 + k * 2.0) + drift + k * 13.7,
                        p.y * (21.0 - k * 3.5) + k * 9.0);
        let warp = fbm3(pos * 0.48);
        let cloud = fbm(pos + vec2f(warp, fbm3(pos * 0.48 + vec2f(7.7, 1.3))) * 1.15);
        // Pigment load: one value weight per stroke, streak dragged with the
        // same advected position so the bands move with the bank.
        let streak = noise(pos * vec2f(4.0, 8.0) + vec2f(0.0, warp * 1.7));
        let band = smoothstep(0.13, 0.32, p.y + k * 0.026) *
                   (1.0 - smoothstep(0.29, 0.404, p.y + k * 0.028));
        let load = cloud + 0.085 * (streak - 0.5);
        let body = smoothstep(0.493, 0.519, load) * band;
        let dark = vec3f(0.045, 0.105, 0.20) + heat * vec3f(0.02, 0.04, 0.05);
        let mid = vec3f(0.30, 0.42, 0.60) + heat * vec3f(0.10, 0.09, 0.02);
        var cc = mix(dark, mid, pigment(smoothstep(0.45, 0.69, load), 3.0));
        // Scalloped pale rim on the sun-facing underside of each mass.
        let under = smoothstep(0.48, 0.51, load) * (1.0 - smoothstep(0.53, 0.574, load));
        cc += paper * under * (0.28 + 0.40 * heat) * exp(-r * 2.2);
        cc += paper * (pigment(streak, 3.0) - 0.5) * 0.135 * band;
        sky = mix(sky, cc, body * 0.82);
    }

    // The bell-sun: a distinct round ivory disc low on the right with warm
    // peach rays, fine orbital arcs and two drifting coral wisps.
    sky += paper * (0.21 * exp(-r * 12.0) + 0.32 * exp(-abs(r - radius) * 60.0));
    // Two fine orbital arcs, partial on the sun's left flank.
    let arcA = exp(-abs(r - radius * 1.42) * 240.0) * smoothstep(0.05, 0.55, -d.x + 0.2 * d.y);
    let arcB = exp(-abs(r - radius * 1.75) * 300.0) * smoothstep(0.15, 0.65, -d.x - 0.35 * d.y);
    sky += paper * (arcA * 0.20 + arcB * 0.12) * (0.5 + 0.5 * heat);
    // Coral wisps crossing low over the sun to anchor it in the scene.
    let wisp1 = noise(vec2f(p.x * 9.0 + time * 0.02, p.y * 60.0));
    let wispY = (p.y - light.y - 0.055 - 0.02 * sin(p.x * 7.0 + time * 0.05)) * 34.0;
    sky += vec3f(1.0, 0.55, 0.42) * exp(-wispY * wispY) * wisp1 * 0.10;
    // Ivory disc core — hot paper, not pink.
    sky = mix(sky, vec3f(1.0, 0.965, 0.79), 1.0 - smoothstep(radius - 0.001, radius + 0.001, r));

    // Three stepped ridges in front of the sun field: distant pale
    // peach/blue, shadow blue, near-black teal flanks that stay thin at
    // centre so the causeway mouth stays open.
    for (var j = 0; j < 3; j++) {
        let k = f32(j);
        let nearSide = smoothstep(0.02, 0.31, abs(p.x));
        let xx = p.x * (5.0 + k * 3.0) + k * 23.0 + travel * (0.00045 + 0.00042 * k);
        let m = fbm3(vec2f(xx, k + 2.0)) + 0.07 * noise(vec2f(xx * 13.0, 1.0));
        let top = 0.4 + 0.009 * k - (0.03 + 0.105 * nearSide) * m * (1.35 - 0.2 * k);
        let rock = mix(vec3f(0.38, 0.43, 0.60), vec3f(0.025, 0.105, 0.19), k * 0.49);
        let haze = exp(-abs(p.x - light.x) * 8.0) * (0.43 - 0.14 * k);
        // Broad brush planes following the crest, with a pale cut rim.
        let cut = smoothstep(0.34, 0.66, fract(xx * 1.9 + m * 1.45 + (p.y - top) * 18.0));
        let plane = rock + vec3f(0.08, 0.09, 0.10) * cut * (1.0 - smoothstep(0.0, 0.048, p.y - top));
        let rim = (1.0 - smoothstep(0.0, 0.004, p.y - top)) * cut;
        sky = mix(sky, mix(plane, paper, haze + heat * 0.12 + rim * 0.21),
                  smoothstep(top - 0.0007, top + 0.0009, p.y));
    }
    // A thin luminous haze at the waterline seats the citadel silhouette.
    let hazeY = (p.y - 0.399) * 90.0;
    sky += paper * exp(-hazeY * hazeY) * exp(-p.x * p.x * 22.0) * (0.10 + 0.14 * heat);
    return sky;
}

// Dawnwave shaping. The front starts at the rider's end of the projective
// causeway (z about 4) and reaches the horizon (z about 32) in a little over
// a second. Power scales width and luminance; the envelope never stops the
// song clock or the board, it only eases presentation.
fn waveEnvelope(age: f32) -> f32 {
    return smoothstep(0.0, 0.07, age) * (1.0 - smoothstep(1.34, 1.86, age));
}

fn waveFrontZ(age: f32) -> f32 {
    return 4.0 + min(age, 1.45) * 21.0;
}

// ---------------------------------------------------------------------
// Ground: a wet music causeway to the horizon flanked by night-blooming
// fields. Projective surface coords keep it stable in motion.
// ---------------------------------------------------------------------
fn causeway(st: vec2f, light: vec2f, heat: f32, paper: vec3f, time: f32, travel: f32) -> vec3f {
    let y = max(0.0, st.y - 0.4);
    let t = y / 0.6;
    let halfW = mix(0.118, env.e.x, clamp(y / 0.4, 0.0, 1.0)) *
                (1.0 + 0.18 * clamp((y - 0.4) / 0.2, 0.0, 1.0));
    let lane = (st.x - 0.5) / halfW;
    let bank = abs(lane);
    let px = (st.x - 0.5) * env.b.z;
    let z = 2.75 / (y + 0.085);
    let wx = px * z;
    let station = z + travel * 0.48;
    let surface = vec2f(wx, station);
    let waveAge = env.g.x;
    let wavePower = max(env.g.y, 0.0);
    let waveEnv = waveEnvelope(waveAge) * clamp(wavePower, 0.0, 2.8);
    let waveFront = waveFrontZ(waveAge);
    let waveBand = exp(-abs(z - waveFront) / (0.55 + 0.20 * wavePower)) * waveEnv;
    let wakeDensity = clamp(env.g.z, 0.0, 1.0);
    let firstLight = clamp(env.g.w, 0.0, 1.0);
    let scatter = noise(surface * vec2f(3.6, 2.3));
    let brush = mix(0.5, noise(surface * vec2f(4.0, 14.0)), smoothstep(0.06, 0.38, t));
    let sideWind = noise(vec2f(wx * 0.9, station * 2.0)) - 0.5;

    // --- the causeway stone: translucent terraced blue/cyan with a light
    // spine that follows the sun, broken glints and rare paving seams.
    let shift = (brush - 0.5) * 0.044 * t + sideWind * 0.043;
    let spine = light.x * (1.0 - 0.86 * t) + shift;
    let dist = abs(px - spine);
    let window = exp(-dist / (0.031 + 0.033 * t));
    var water = mix(vec3f(0.16, 0.32, 0.46), vec3f(0.018, 0.077, 0.16), smoothstep(0.0, 0.60, t));
    water += vec3f(0.09, 0.155, 0.17) * (scatter - 0.22) * 0.86;
    water += vec3f(0.12, 0.22, 0.23) * heat * (1.0 - t * 0.68);
    water += paper * window * (0.57 + 0.42 * brush) * (1.0 - t * 0.52);
    water += paper * exp(-dist * 7.0) * 0.12;
    let fleck = smoothstep(0.54, 0.75, brush + 0.22 * (scatter - 0.5));
    water += vec3f(1.0, 0.89, 0.57) * fleck * (0.06 + 0.4 * window) * smoothstep(0.07, 0.40, t);
    // Broken pigment accents anchored to the brush field, and deeper pools
    // where the load thins — replacing the old machined seam/joint lines.
    let strike = pigment(brush, 4.0);
    let dab = smoothstep(0.39, 0.63, scatter * 0.61 + brush * 0.39);
    let broken = (strike - 0.5) * smoothstep(0.055, 0.43, t);
    water += mix(vec3f(0.075, 0.149, 0.19), paper * 0.42, window) * broken;
    water = mix(water, water * vec3f(0.65, 0.78, 0.90), (0.88 - dab * 0.75) * smoothstep(0.055, 0.42, t) * (1.0 - window));
    water += paper * 0.17 * smoothstep(0.68, 0.72, brush) * smoothstep(0.20, 0.72, scatter) * smoothstep(0.13, 0.36, t);
    // Gold-lit side caps + a second soft inlay just inside the edge.
    let cap = smoothstep(0.86, 0.99, bank) * (1.0 - smoothstep(0.99, 1.04, bank));
    water += paper * cap * (0.30 + 0.25 * heat) * (0.4 + 0.6 * brush);
    let inlay = (1.0 - smoothstep(0.012, 0.05, abs(bank - 0.72))) * smoothstep(0.08, 0.35, t);
    water += vec3f(0.55, 0.85, 0.80) * inlay * 0.16;

    // Persistent luminous veins: the road keeps a record of clean phrases.
    // They are organic noise filaments rather than machined grid lines, and
    // their density follows the run's world-woken share.
    let veinNoise = fbm3(vec2f(wx * 0.88 + 3.7, station * 0.31));
    let veinThreads = smoothstep(0.555, 0.615, veinNoise) * (1.0 - smoothstep(0.68, 0.76, veinNoise));
    let veinMask = veinThreads * smoothstep(0.07, 0.34, t) * smoothstep(0.03, 0.72, wakeDensity);
    let releaseGlow = clamp(env.h.w, 0.0, 1.0);
    water += mix(vec3f(0.10, 0.72, 0.76), paper, 0.58) * veinMask
        * (0.09 + 0.24 * wakeDensity + 0.10 * firstLight + 0.05 * releaseGlow);

    // Travelling Dawnwave: a gold/cyan front races away from the rider and
    // briefly charges the wet spine, road edges and vein filaments it crosses.
    // The broad luminous charge alone disappeared into the already-bright wet
    // spine, so the cast also carries one crisp curved leading edge. This is
    // the freeze-frame cue: even a still thumbnail shows a transverse arc of
    // dawn moving up the causeway. It passes quickly and never covers the
    // board's 2D notes, which are drawn above the world.
    if (waveBand > 0.001) {
        let curvedZ = z + lane * lane * (0.65 + 0.18 * wavePower);
        let dz = curvedZ - waveFront;
        let leading = smoothstep(-0.8, 0.8, z - waveFront);
        let edgeLift = smoothstep(0.58, 0.98, bank) * 0.42;
        let veinLift = veinThreads * 0.52;
        water += mix(vec3f(0.16, 0.86, 1.0), paper, 0.70) * waveBand
            * (0.28 + 0.24 * window + edgeLift + veinLift) * (0.72 + 0.22 * leading);
        water += paper * exp(-abs(z - waveFront) / 1.6) * waveEnv * 0.055;

        // Crisp leading lip: gold at the centerline, cyan toward the banks.
        let lipWidth = 0.082 + 0.018 * wavePower;
        let lip = exp(-abs(dz) / lipWidth) * waveEnv;
        let lipColor = mix(paper * 1.08, vec3f(0.20, 0.92, 1.0), smoothstep(0.42, 0.96, bank) * 0.45);
        water += lipColor * lip * (0.64 + 0.13 * wavePower);
        // A short cool shadow immediately behind the lip gives it contrast;
        // the following warmth then reads as earned light rather than bloom.
        let trough = exp(-abs(dz + 0.42) / 0.24) * waveEnv * (1.0 - smoothstep(0.72, 1.0, bank));
        water = mix(water, water * vec3f(0.68, 0.78, 1.04), clamp(trough * 0.22, 0.0, 0.28));
    }
    // Rider contact shadow: a soft bed plus two tire spots that follow the
    // hero camera (span/foot/yaw in env.f, rider x in env.e.y).
    let span = max(0.005, env.f.x);
    let track = vec2f(px - env.e.y, st.y - env.f.y) / span;
    let wheelOff = vec2f(0.58 * sin(env.f.z), -0.58 * cos(env.f.z) * 0.112);
    let foot = min(
        length((track - wheelOff) * vec2f(3.0, 26.0)),
        length((track + wheelOff) * vec2f(3.0, 26.0)));
    let bed = length(vec2f(track.x * 1.45, (track.y + track.x * 0.14) * 7.0));
    // The bright spine would eat the grade words mid-run: roll the far
    // shimmer down so the board's feedback stays readable.
    water *= 1.0 - smoothstep(0.32, 0.62, t) * 0.31;
    // Hit ripple: warm ring under the lane of the last successful hit.
    // env.a.z is intensity 0..1 (0.6 s), env.e.w the lane's projected offset.
    let hitE = env.a.z;
    if (hitE > 0.002) {
        let rp = vec2f((px - env.e.w * env.b.z) * 10.0, (st.y - 0.80) * 14.0);
        let rr = length(rp);
        let ring = exp(-abs(rr - (1.0 - hitE) * 4.0) * 2.6);
        water += vec3f(1.0, 0.80, 0.45) * ring * hitE * 0.30;
    }

    // --- the night-blooming field beyond the banks.
    let fieldMask = smoothstep(0.998, 1.07, bank + sideWind * 0.09);
    if (fieldMask > 0.001) {
        var field = mix(vec3f(0.016, 0.067, 0.111), vec3f(0.08, 0.40, 0.365),
                        smoothstep(0.26, 0.80, scatter * 0.6 + noise(surface * 0.6) * 0.6));
        // Distance folds into soft layered bands toward the horizon.
        field = mix(mix(vec3f(0.05, 0.11, 0.17), vec3f(0.12, 0.30, 0.30), heat), field,
                    smoothstep(0.03, 0.30, t));
        // Broad organic swaths of gold between the petrol clumps, painted
        // in soft pigment bands rather than sprinkled confetti.
        let swath = fbm3(surface * vec2f(0.82, 0.48));
        let stroke = pigment(swath * 0.72 + scatter * 0.28, 5.0);
        field = mix(field, mix(vec3f(0.014, 0.074, 0.139), vec3f(0.046, 0.49, 0.425), stroke), 0.60);
        field += mix(vec3f(0.0, 0.16, 0.11), vec3f(0.96, 0.59, 0.15),
                     smoothstep(0.54, 0.70, stroke)) * (0.22 + 0.42 * heat) * (0.61 + 0.39 * scatter);
        // Two or three jittered clump layers of reeds + fireflowers, near
        // dense and overlapping, stable in motion, thinner far off.
        // Scored strokes send a golden flower wave up the bank on the struck
        // side: env.e.w carries the lane offset sign, env.a.z the envelope.
        let side = select(-1.0, 1.0, env.e.w > 0.0);
        let trail = abs(t - (0.75 - 0.57 * (1.0 - hitE)) - 0.08 * (bank - 1.0));
        let resonance = (1.0 - smoothstep(0.015, 0.13, trail)) * hitE * step(0.0, lane * side);
        var glow = 0.0;
        for (var layer = 0; layer < 3; layer++) {
            if (layer == 2 && env.e.z >= 2.0) { continue; }
            let lf = f32(layer);
            let lscale = 1.0 - lf * 0.24;
            let tile = surface * vec2f(3.0 * lscale, 1.85 * lscale) + vec2f(14.3, 4.7) * lf;
            let cell = floor(tile);
            let seed = hash(cell + vec2f(lf * 31.7, lf * 11.3));
            let b = fract(tile) - vec2f(0.36 + 0.28 * hash(cell + vec2f(13.0, 7.0)), 0.45);
            let hh = 0.22 + 0.37 * seed;
            // Reeds and flowers dissolve into the dense far patches.
            let detail = smoothstep(0.12 + 0.04 * lf, 0.41, t);
            let wiggle = 0.1 * sin(cell.x * 2.0 + cell.y + time * 1.6)
                         + resonance * 0.38 * sin(time * 6.0 + b.y * 3.0);
            let bend = wiggle * b.y * 2.0;
            let reed = abs(b.x + bend + 0.22 * b.y);
            let blade = (1.0 - smoothstep(0.014, 0.055 + max(0.0, -b.y) * 0.16, reed))
                        * smoothstep(-0.46, -0.3, b.y)
                        * (1.0 - smoothstep(hh - 0.30, hh - 0.22, b.y));
            let flowerQ = (b - vec2f(-(0.22 + 2.0 * wiggle) * (hh - 0.27), hh - 0.27)) * vec2f(1.0, 0.88);
            // A fatter five-lobed rosette — a brush mark, not a dot.
            let petal = (1.0 - smoothstep(0.116, 0.17,
                            length(flowerQ) + 0.031 * sin(atan2(flowerQ.y, flowerQ.x + 0.001) * 5.0)))
                        * smoothstep(0.37, 0.59, seed) * detail
                        * (1.0 - smoothstep(0.40, 0.50, abs(b.y)));
            // A pair of tapered leaves curving up from the clump base to
            // meet the flower head.
            let v = clamp((b.y + 0.38) / 0.47, 0.0, 1.0);
            let leaves = abs(abs(b.x + bend + 0.12 * b.y) - v * (0.10 + 0.20 * seed));
            let leaf = 1.0 - smoothstep(0.012, 0.072, leaves + 0.07 * abs(v * 2.0 - 1.0));
            let leafMask = leaf * (4.0 * v * (1.0 - v)) * detail;
            field = mix(field, mix(vec3f(0.035, 0.17, 0.225), vec3f(0.23, 0.61, 0.46), seed), 0.79 * leafMask);
            // Celadon blades deepening to petrol, pale tips; saffron→orange
            // fireflowers at the crown.
            let bladeCol = mix(vec3f(0.10, 0.34, 0.30), vec3f(0.35, 0.55, 0.42),
                               seed * 0.8 + heat * 0.2);
            field = mix(field, bladeCol * (0.5 + 0.5 * lf * 0.35), clamp(blade * (0.75 - lf * 0.15) * detail, 0.0, 1.0));
            // Petal pigment varies by swath — amber to pale buttery cream;
            // distant clumps dim into clustered patches, near ones stay warm.
            let petalCol = mix(vec3f(1.0, 0.60, 0.16), vec3f(1.0, 0.88, 0.62),
                               smoothstep(0.30, 0.68, swath) * 0.6 + 0.4 * hash(cell + vec2f(5.1, 2.9)));
            field += petalCol * petal * (0.55 + 0.45 * heat) * (1.0 - lf * 0.18)
                     * mix(0.25, 1.0, smoothstep(0.27, 0.58, swath));
            // Dark honey centre and a warm rim pick on each rosette.
            let centre = 1.0 - smoothstep(0.0, 0.05, length(flowerQ));
            field = mix(field, vec3f(0.30, 0.14, 0.03), centre * petal * 0.8);
            field += vec3f(1.0, 0.9, 0.6) * petal * centre * 0.35;
            glow += petal * 0.4;
        }
        // Golden tips catching the light near the causeway edge, the
        // scored-stroke wave of gold rolling up the struck bank, and the
        // larger Dawnwave bloom as its front crosses this depth slice.
        field += paper * glow * 0.18;
        field += paper * resonance * (0.11 + glow * 0.86 + 0.23 * stroke);
        field += mix(vec3f(0.08, 0.72, 0.70), paper, 0.64) * waveBand
            * (0.12 + glow * 0.62 + stroke * 0.18);
        field += paper * wakeDensity * glow * 0.16;
        // Stray drifting starfire motes just above the field.
        let moteQ = surface * vec2f(1.1, 0.7) + vec2f(time * 0.05, -travel * 0.10);
        let mcell = floor(moteQ);
        if (hash(mcell + vec2f(4.4, 8.8)) > 0.985) {
            let mf = fract(moteQ) - 0.5;
            field += vec3f(1.0, 0.85, 0.5) * exp(-dot(mf, mf) * 60.0) * 0.5 * smoothstep(0.1, 0.4, t);
        }
        if (env.c.y < 1.5) {
            // Cloud Kingdom: reuse the same stable clump/stroke structure as
            // moving vapour sculpture rather than Garden foliage. Remapping
            // by luminance keeps the painted depth cues while pulling the
            // banks into blue shadow, moonlit foam and warm sunlit edges.
            let lum = max(dot(field, vec3f(0.30, 0.58, 0.12)),
                          max(field.r, max(field.g, field.b)) * 0.55);
            var vapour = mix(vec3f(0.045, 0.105, 0.205), vec3f(0.54, 0.71, 0.88),
                             smoothstep(0.018, 0.32, lum));
            vapour = mix(vapour, vec3f(0.88, 0.94, 0.96),
                         smoothstep(0.25, 0.62, lum) * 0.48);
            vapour += paper * smoothstep(0.40, 0.82, lum) * (0.045 + 0.11 * heat);
            field = mix(field, vapour, 0.91);
        }
        water = mix(water, field, fieldMask);
    }
    // Horizon haze ties road and field into one band of air.
    water = mix(water, mix(vec3f(0.23, 0.32, 0.49), paper, 0.34 + 0.34 * heat), 0.66 * exp(-y * 35.0));
    water = mix(water, vec3f(0.022, 0.024, 0.082),
                clamp(0.67 * exp(-bed * bed) + 0.8 * exp(-foot * foot), 0.0, 0.94));
    return water;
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
    // The whale now lives in frame instead of migrating through: it swims
    // above the horizon, breaches once on its waking bar (whaleWake, on the
    // song clock), and rides into the sunrise at the finale.
    let wake = smoothstep(0.0, 1.0, env.c.w);
    let finalRise = smoothstep(0.45, 0.98, env.c.z) * env.d.y;
    let breach = sin(wake * 3.14159);
    var wx = mix(-0.47 + 0.055 * sin(time * 0.20) + 0.22 * wake, 0.30, finalRise);
    var wy = -0.452 - 0.070 * breach - 0.124 * wake - 0.040 * finalRise + 0.012 * sin(time * 1.4);
    if (env.f.w > 1.5) {
        // Dedicated cover: the whale hangs just left of centre above the
        // citadel (uv y is -1 top .. +1 bottom).
        wx = -0.345;
        wy = -0.484;
    }
    wx = clamp(wx, -0.55, 0.55);
    var scale = min(0.177, aspect * 0.38) * (0.74 + 0.22 * wake + 0.04 * breach);
    scale *= 1.0 + 0.20 * breach + 0.24 * finalRise;
    if (env.f.w > 1.5) {
        // Cover whale spans about a third of the square frame.
        scale = 0.272;
    }
    var p = (uv - vec2f(wx, wy)) * vec2f(aspect, 1.0) / scale;
    // The whole body pitches through the breach (anticipation + follow-
    // through on the one-bar wake) and the rear third swims on its own phase.
    // Sky y increases downward, so the belly is at positive p.y.
    let turn = -0.19 * sin(6.283185 * env.c.w) * breach;
    let rear = 1.0 - smoothstep(-0.93, 0.12, p.x);
    p.y -= turn * p.x + rear * (0.055 * sin(time * 1.6) - 0.22 * breach - 0.065);
    // Body tapers to the tail stock; flukes fork from a shared pivot; the
    // fin hangs ventral and the dorsal bump sits on the back.
    let flick = sin(time * 1.6) * (0.25 + 0.45 * env.d.y);
    let kick = 0.5 * breach;
    let body = ellipseMask(vec2f(p.x, p.y * (1.0 + 1.95 * rear * rear)),
        vec2f(0.06, 0.0), vec2f(0.98, 0.34), -0.035 - 0.10 * kick, 0.045);
    let nose = ellipseMask(p, vec2f(0.65, -0.015), vec2f(0.415, 0.30), -0.02 - 0.10 * kick, 0.045);
    let tailA = ellipseMask(p, vec2f(-1.015, 0.115), vec2f(0.245, 0.078), -0.55 + flick * 0.12 + kick * 0.4, 0.12);
    let tailB = ellipseMask(p, vec2f(-1.015, -0.115), vec2f(0.245, 0.078), 0.55 - flick * 0.12 - kick * 0.4, 0.12);
    let fin = ellipseMask(p, vec2f(0.07, 0.263), vec2f(0.28, 0.11), -0.52 - flick * 0.06, 0.12);
    let back = ellipseMask(p, vec2f(-0.12, -0.263), vec2f(0.20, 0.10), 0.20, 0.14);
    var mask = max(max(body, nose), max(max(tailA, tailB), max(fin, back * 0.55)));
    // Sleeping reads as a dark navy silhouette against the luminous sky;
    // awake is vivid. The sleep mask is stronger on Tideglass so the whale
    // is never lost in the bright horizon.
    mask *= 0.77 + 0.21 * max(env.d.y, wake);
    // Choir in the sky: a faint golden staff streams from the fluke on the
    // earned wake and the finale — applied before the body mask so the
    // rails trail out past the whale's silhouette.
    var sky = col0;
    if (p.x < -0.92 && wake > 0.01) {
        let l = -p.x - 0.92;
        let f = (p.y - 0.14 * sin(l * 4.0 - time * 1.2) * smoothstep(0.0, 0.7, l) + 0.10 * l)
                / (0.026 + 0.074 * smoothstep(0.0, 1.4, l));
        let rail = 1.0 - smoothstep(0.04, 0.16, abs(fract(f + 0.5) - 0.5));
        sky += vec3f(1.0, 0.67, 0.31) * rail * (1.0 - smoothstep(2.0, 2.3, abs(f)))
               * smoothstep(0.0, 0.24, l) * exp(-0.55 * l) * wake * (0.28 + 0.32 * finalRise);
    }
    if (mask <= 0.001) {
        return sky;
    }
    let belly = smoothstep(0.09, 0.155, p.y + p.x * 0.12 + 0.055 * p.x * p.x);
    var whaleCol = mix(vec3f(0.065, 0.085, 0.225), vec3f(1.0, 0.745, 0.49), belly * 0.81);
    whaleCol = mix(whaleCol, vec3f(0.16, 0.16, 0.34), fin * 0.9);
    // Painted skin: throat pleats under the belly, sky freckles on the back,
    // a dark tapered nose tip and a lit ridge along the upper curve.
    let pleats = 0.5 + 0.5 * sin(55.0 * (p.y + 0.062 * p.x * p.x + 0.13 * p.x));
    whaleCol *= 1.0 - 0.19 * belly * pleats;
    let skin = p * vec2f(15.0, 18.0);
    let fleck2 = 1.0 - smoothstep(0.052, 0.14, length(fract(skin) - vec2f(0.5)));
    whaleCol += vec3f(0.44, 0.71, 0.83) * fleck2 * step(0.76, hash(floor(skin))) * (1.0 - belly) * 0.58;
    whaleCol *= 1.0 - 0.35 * smoothstep(0.55, 0.95, p.x) * (1.0 - belly);
    let ridge = smoothstep(-0.30, -0.16, p.y) * (1.0 - smoothstep(-0.16, -0.02, p.y)) * (1.0 - belly);
    whaleCol += vec3f(0.30, 0.42, 0.62) * ridge * 0.35;
    whaleCol += vec3f(1.0, 0.80, 0.50) * ridge * dawn * 0.25;
    var col = mix(sky, whaleCol, clamp(mask, 0.0, 0.92));
    // Warm gold rim along the top contour, strongest at the breach and in
    // the finale light.
    let rim = clamp(-p.y * 1.2 + 0.10, 0.0, 1.0) * mask;
    col += vec3f(1.0, 0.62, 0.30) * rim * (0.06 + 0.30 * wake + 0.22 * finalRise * dawn);
    // The eye opens through the wake (the mask's height grows with it).
    let eye = ellipseMask(p, vec2f(0.65, -0.045),
        vec2f(0.040, 0.008 + 0.04 * smoothstep(0.14, 0.48, env.c.w)), 0.0, 0.35);
    col = mix(col, vec3f(1.0, 0.88, 0.62),
        clamp(eye * (0.25 + 0.70 * smoothstep(0.14, 0.48, env.c.w)), 0.0, 0.95));
    // Warm catch on the eyelid rim.
    let lid = ellipseMask(p, vec2f(0.65, -0.075), vec2f(0.055, 0.012), -0.15, 0.30);
    col += vec3f(1.0, 0.72, 0.40) * lid * mask * (0.25 + 0.35 * wake);
    return col;
}

fn birdFlock(col0: vec3f, uv: vec2f, aspect: f32, time: f32, travel: f32, dawn: f32) -> vec3f {
    var col = col0;
    // Seven birds: absent while the flock musician sleeps; as it wakes they
    // fade in from a loose cluster and burst into a shallow V in the upper
    // right. Through the finale the V tightens and swings to the right of the
    // sun, clear of the whale's path across the sky (env.c.z). Silence stays
    // empty sky.
    let arc = time * 0.09;
    let finale = smoothstep(0.1, 0.8, env.c.z);
    let baseX = 0.65 + 0.08 * sin(arc) + 0.14 * finale;
    let baseY = -0.56 - 0.04 * cos(arc * 0.7) - 0.05 * finale;
    let wake = clamp(env.d.x, 0.0, 1.0);
    let form = smoothstep(0.06, 0.78, wake);
    let burst = (1.0 + 0.22 * sin(3.14159 * wake)) * (1.0 - 0.55 * finale);
    // Formation flips at clean-phrase boundaries: shallow V <-> trailing arc.
    let variant = clamp(env.h.z, 0.0, 1.0);
    for (var bi = 0; bi < 7; bi++) {
        let fi = f32(bi);
        let h1 = hash(vec2f(fi * 3.7, 12.1));
        let h2 = hash(vec2f(fi * 5.1, 4.9));
        let looseX = (h1 - 0.5) * 0.34 - fi * 0.018;
        let looseY = (h2 - 0.5) * 0.17 + abs(fi - 3.0) * -0.018;
        let slot = floor((fi + 1.0) * 0.5);
        let side = select(-1.0, 1.0, (bi % 2) == 1);
        let vxV = slot * 0.070 * burst;
        let vyV = side * slot * 0.048 * burst;
        let vxArc = (slot * 0.084 - 0.020) * burst;
        let vyArc = -0.020 * slot * slot + side * 0.020 * (0.25 + 0.75 * slot);
        let vx = mix(vxV, vxArc, variant);
        let vy = mix(vyV, vyArc, variant) + 0.008 * sin(arc * 5.0 + fi * 1.7) * form;
        let px = baseX + mix(looseX, vx + (h1 - 0.5) * 0.024, form);
        let py = baseY + mix(looseY, vy + (h2 - 0.5) * 0.016, form);
        let size = 0.016 + h2 * 0.012;
        var q = (uv - vec2f(px, py)) * vec2f(aspect, 1.0) / size;
        // Wings alternate on the offbeat: odd birds answer on the beat, even
        // birds lift on the offbeat, so the flock reads as a percussion
        // section rather than one silhouette flapping in unison. Absent while
        // the musician sleeps.
        let odd = (bi % 2) == 1;
        let wingPhase = env.c.x * 6.28318 + select(3.14159, 0.0, odd) + fi * 0.35;
        let flap = sin(wingPhase) * (0.24 + 0.10 * (1.0 - form));
        // Two tapered wing strokes in a shallow V. The body is only a tiny
        // horizontal dash; at gameplay scale silhouette rhythm matters more.
        let wingLine = abs(q.y - (abs(q.x) * (0.48 + flap)));
        let wingMask = (1.0 - smoothstep(0.10, 0.32, wingLine)) * (1.0 - smoothstep(0.72, 1.15, abs(q.x)));
        let bodyMask = 1.0 - smoothstep(0.08, 0.20, length(q / vec2f(1.8, 0.45)));
        let alpha = clamp(wingMask * 0.72 + bodyMask * 0.42, 0.0, 0.82) * wake;
        // Silhouette dark; it warms with the dawn and brightens into the finale.
        var birdCol = mix(vec3f(0.08, 0.13, 0.27), vec3f(0.48, 0.31, 0.28), dawn * 0.32);
        birdCol = mix(birdCol, vec3f(1.0, 0.66, 0.40), finale * 0.45);
        col = mix(col, birdCol, alpha * (0.68 + 0.20 * finale));
    }
    return col;
}

// One bird separates from the formation once the flock is awake and perches
// by the rider's right handlebar. It is below the strike line (never in the
// note corridor), reacts to a big Dawnwave cast / First Light with a small
// hop and open wings, and fades out on the title/cover hero shot.
fn companionBird(col0: vec3f, p: vec2f, time: f32) -> vec3f {
    var col = col0;
    let dawn = clamp(env.a.w, 0.0, 1.0);
    let rideMix = 1.0 - smoothstep(0.25, 0.85, env.f.w);
    let wake = smoothstep(0.35, 0.95, clamp(env.d.x, 0.0, 1.0));
    let alpha = wake * rideMix;
    if (alpha <= 0.001) {
        return col;
    }
    let span = max(0.035, env.f.x);
    let waveAge = max(env.g.x, 0.0);
    let wavePower = clamp(env.g.y, 0.0, 2.5);
    let castKick = clamp(exp(-waveAge * 2.4) * wavePower * 0.65
        + clamp(env.g.w, 0.0, 1.0) * 0.45, 0.0, 1.0);
    // A clean phrase gets a small answering chirp/tilt in the gap it leaves;
    // First Light keeps the bigger hop and open wings.
    let reply = exp(-waveAge * 4.2) * smoothstep(0.52, 1.0, wavePower);
    let hop = castKick * (0.55 + 0.45 * sin(3.14159 * castKick)) + 0.22 * reply;
    // Perch on the right handlebar, clear of the rider's arm and below the
    // strike line; it hops and opens its wings on big casts, and nods/chirps
    // after a clean phrase.
    let bx = env.e.y + span * 0.86 + 0.012 * hop;
    let by = env.f.y - span * 0.98 - 0.030 * hop;
    let size = 0.0185 * (1.0 + 0.09 * castKick + 0.02 * reply + 0.03 * sin(time * 2.1));
    let q = (p - vec2f(bx, by)) / size;
    // Tilt the perched body up toward the rider; a clean reply tips the head.
    let tilt = -0.42 - 0.08 * reply;
    let ct = cos(tilt);
    let stlt = sin(tilt);
    let r = vec2f(q.x * ct - q.y * stlt, q.x * stlt + q.y * ct);
    // Round body and head; tail sweeps down-right; tiny beak left; crest up.
    let body = 1.0 - smoothstep(0.62, 0.94, length(r / vec2f(1.05, 0.68)));
    let head = 1.0 - smoothstep(0.26, 0.52, length(r - vec2f(-0.92, -0.62)));
    let crestTip = r - vec2f(-1.05, -1.18);
    let crest = (1.0 - smoothstep(0.08, 0.22, abs(crestTip.x + crestTip.y * 0.35)))
        * smoothstep(0.0, 0.10, -crestTip.y) * (1.0 - smoothstep(0.38, 0.62, length(crestTip)));
    let tailLine = abs(r.y + 0.18 - (r.x - 0.75) * 0.32);
    let tail = (1.0 - smoothstep(0.10, 0.26, tailLine))
        * smoothstep(0.60, 0.86, r.x) * (1.0 - smoothstep(1.55, 2.05, r.x));
    let beakLine = abs(r.y + 0.66 - (r.x + 1.35) * 0.08);
    let beak = (1.0 - smoothstep(0.05, 0.13, beakLine))
        * smoothstep(-1.82, -1.62, r.x) * (1.0 - smoothstep(-1.36, -1.18, r.x));
    // Folded wing crease; opens to a fluttering wing on a big cast or reply.
    let flap = 0.16 + 0.42 * castKick + 0.16 * reply + 0.12 * sin(time * 16.0) * castKick;
    let wingLine = abs((r.y + 0.05) + abs(r.x - 0.12) * flap);
    let openWing = (1.0 - smoothstep(0.08, 0.22, wingLine))
        * (1.0 - smoothstep(0.62, 1.08, abs(r.x - 0.12))) * smoothstep(0.02, 0.16, castKick) * 1.35;
    let crease = (1.0 - smoothstep(0.06, 0.14, abs(r.y + 0.02 - (r.x + 0.15) * 0.20)))
        * (1.0 - smoothstep(0.50, 0.88, abs(r.x + 0.15)));
    let feet = (1.0 - smoothstep(0.06, 0.15, abs(q.x + 0.02)))
        * smoothstep(0.45, 0.62, q.y) * (1.0 - smoothstep(0.92, 1.1, q.y));
    let silhouette = max(max(body, head), max(tail, max(beak, max(openWing, crease * 0.55))));
    let alphaShape = max(silhouette, feet * 0.75);
    // Contact shadow on the handlebar.
    let shadow = 1.0 - smoothstep(0.35, 0.98, length((q - vec2f(0.15, 1.22)) / vec2f(1.15, 0.34)));
    var birdCol = mix(vec3f(0.16, 0.23, 0.46), vec3f(0.74, 0.52, 0.42), dawn * 0.42);
    birdCol = mix(birdCol, vec3f(1.0, 0.76, 0.46), clamp(env.c.z, 0.0, 1.0) * 0.40 + castKick * 0.28 + reply * 0.14);
    // Warm light catches the upper back.
    let rim = (1.0 - smoothstep(-0.85, -0.2, r.y)) * smoothstep(-0.7, 0.5, r.x);
    birdCol = mix(birdCol, vec3f(1.0, 0.82, 0.56), rim * 0.55);
    col = mix(col, vec3f(0.01, 0.02, 0.06), shadow * 0.24 * alpha);
    col = mix(col, birdCol, alphaShape * alpha * 0.96);
    let eye = 1.0 - smoothstep(0.09, 0.20, length(r - vec2f(-0.98, -0.66)));
    col = mix(col, vec3f(1.0, 0.90, 0.52), eye * alpha * 1.0);
    return col;
}

@fragment
fn fs_main(o: Out) -> @location(0) vec4f {
    let aspect = env.b.z;
    let time = env.a.x;
    let travel = env.a.y;
    let dawn = clamp(env.a.w, 0.0, 1.0);
    let beat = clamp(env.c.x, 0.0, 1.0);

    // Screen space: st.y 0 at top, horizon at 0.40. p is the same frame
    // centred and aspect-scaled for the scenery helpers. The world-only
    // camera push (env.h.y, 1 neutral) zooms sky, road and meshes together
    // around screen centre; the 2D board and HUD are never touched.
    let zoom = clamp(env.h.y, 0.96, 1.08);
    let st = (o.uv - vec2f(0.5, 0.5)) / zoom + vec2f(0.5, 0.5);
    let p = vec2f((st.x - 0.5) * aspect, st.y);
    let uv = st * 2.0 - vec2f(1.0, 1.0); // NDC for whale/flock/moths

    let open = smoothstep(0.18, 0.98, env.c.z);
    let heat = clamp(0.64 * dawn + 0.36 * open + 0.10 * clamp(env.g.w, 0.0, 1.0), 0.0, 1.0);
    // The bell-sun hangs off-axis right so the left whale stays readable;
    // on the cover it slides further out to clear the wordmark. It wakes
    // higher as the earned world-woken density rises, then opens at the cadence.
    var light = vec2f(min(0.095, 0.235 * aspect),
                      0.362 - 0.026 * dawn - 0.139 * open - 0.010 * clamp(env.g.z, 0.0, 1.0));
    if (env.f.w > 1.5) {
        light = vec2f(0.295, 0.278);
    }
    let radius = min(0.066, 0.129 * aspect) * (1.0 + 0.14 * open);
    let isNeon = env.c.y > 1.5 && env.c.y < 3.5;
    let isGarden = env.c.y >= 3.5;
    let paper = select(
        mix(vec3f(1.0, 0.70, 0.47), vec3f(1.0, 0.91, 0.58), heat),
        mix(vec3f(0.18, 0.88, 1.0), vec3f(1.0, 0.68, 0.28), heat * 0.45),
        isNeon
    );

    var col = vec3f(0.0);
    if (st.y < 0.404) {
        col = paintSky(p, light, radius, heat, paper, time, travel);
        // The cast reads above the horizon too: a restrained warm pressure
        // ring around the bell-sun, never a board-covering flash.
        let waveEnvSky = waveEnvelope(env.g.x) * clamp(env.g.y, 0.0, 2.8);
        if (waveEnvSky > 0.001) {
            let rr = length((p - light) * vec2f(1.0, 1.7));
            let halo = exp(-abs(rr - (0.08 + env.g.x * 0.20)) * 24.0);
            col += paper * halo * waveEnvSky * 0.075;
        }
        if (isNeon) {
            // Deep midnight-indigo neon skyline mood with subtle cyan/magenta horizon glow.
            let skyGlow = exp(-pow((st.y - 0.39) * 8.5, 2.0));
            col = mix(col * vec3f(0.50, 0.56, 0.86), vec3f(0.09, 0.56, 0.78), skyGlow * 0.42);
            col += vec3f(0.58, 0.16, 0.44) * exp(-pow((st.y - 0.36) * 14.0, 2.0)) * 0.22;
        } else if (isGarden) {
            // Golden-hour botanical sanctuary glow along the low horizon.
            let goldBand = exp(-pow((st.y - 0.37) * 7.0, 2.0));
            col = mix(col, vec3f(0.98, 0.74, 0.44), goldBand * 0.28);
            col = mix(col, col * vec3f(0.92, 1.06, 0.96), 0.22);
        }
    }
    if (st.y >= 0.398) {
        var floorCol = causeway(st, light, heat, paper, time, travel);
        if (isNeon) {
            // Reflective obsidian synth-lagoon + crisp perspective cyan grid lines outside the road.
            let fy = max(0.0, st.y - 0.4);
            let ft = fy / 0.6;
            let fz = 2.75 / (fy + 0.085);
            let fwx = (st.x - 0.5) * aspect * fz;
            let fst = fz + travel * 0.48;
            let hw = mix(0.118, env.e.x, clamp(fy / 0.4, 0.0, 1.0)) * (1.0 + 0.18 * clamp((fy - 0.4) / 0.2, 0.0, 1.0));
            let fbank = abs((st.x - 0.5) / hw);
            let outside = smoothstep(0.98, 1.08, fbank);
            let gx = abs(fract(fwx * 0.65) - 0.5);
            let gz = abs(fract(fst * 0.65) - 0.5);
            let grid = (1.0 - smoothstep(0.0, 0.045, min(gx, gz))) * smoothstep(0.04, 0.32, ft);
            let storm = env.c.y > 2.5 && env.c.y < 3.5;
            var gridGlow = vec3f(0.08, 0.86, 1.0);
            var curbGlow = vec3f(0.10, 0.90, 1.0);
            var obs = mix(vec3f(0.014, 0.024, 0.068), vec3f(0.025, 0.075, 0.155), (1.0 - ft * 0.5));
            if (storm) {
                gridGlow = vec3f(1.0, 0.13, 0.56);
                curbGlow = vec3f(0.92, 0.16, 0.68);
                obs = mix(vec3f(0.022, 0.010, 0.060), vec3f(0.095, 0.025, 0.150), (1.0 - ft * 0.5));
            }
            obs += gridGlow * grid * (0.28 + 0.20 * heat);
            obs += vec3f(1.0, 0.52, 0.14) * exp(-abs(fwx) * 0.18) * (1.0 - ft) * 0.14;
            let curb = (1.0 - smoothstep(0.015, 0.055, abs(fbank - 1.0)));
            var road = floorCol * vec3f(0.55, 0.68, 0.92) + curbGlow * curb * 0.62;
            floorCol = mix(road, obs, outside);
        } else if (isGarden) {
            floorCol *= vec3f(0.88, 1.04, 0.92);
        }
        col = mix(col, floorCol, smoothstep(0.398, 0.403, st.y));
    }

    // 2D capsule shader whale replaced by sculpted 3D whale.cwm (mode 8) in sky3d.as.
    col = birdFlock(col, uv, aspect, time, travel, dawn);
    col = companionBird(col, p, time);

    // The moths musician: warm motes spiralling near the road edges down at
    // the lantern ring, additive and restrained.
    if (env.d.z > 0.003) {
        for (var mi = 0; mi < 6; mi++) {
            let fm = f32(mi);
            let side = select(-1.0, 1.0, mi % 2 == 0);
            let ang = time * (0.9 + fm * 0.13) + fm * 2.1;
            let edgeX = side * (0.34 + 0.05 * sin(fm * 3.3));
            let mx = edgeX + cos(ang) * 0.030;
            let my = 0.62 + sin(ang) * 0.020 + fm * 0.012;
            let q = (uv - vec2f(mx, my)) * vec2f(aspect, 1.0);
            let glow2 = exp(-dot(q, q) / (2.0 * 0.006 * 0.006));
            col += vec3f(1.0, 0.72, 0.34) * glow2 * 0.16 * env.d.z * (0.7 + 0.3 * sin(env.c.x * 6.28318 + fm));
        }
    }

    // Broken phrases pull the world back toward dusk. This is deliberately
    // a grade change rather than a flash: saturation and warmth fall away,
    // then the same painted scene returns as the player recovers.
    let relapse = clamp(env.h.x, 0.0, 1.0);
    if (relapse > 0.001) {
        let luma = dot(col, vec3f(0.30, 0.58, 0.12));
        col = mix(col, vec3f(luma) * vec3f(0.56, 0.68, 1.02), relapse * 0.48);
        col *= 1.0 - relapse * 0.16;
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}
