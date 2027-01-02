// Dawn Chorus sky meshes: instanced metaball clouds, floating citadels and
// windborne seed motes. One vertex path remains: every drawable is an
// instanced mesh copy placed by the script. No rider, road or orbit camera.

struct MeshEnv {
    // xy resolution, z time, w rider-family yaw (0 for everything else)
    a: vec4f,
    // cloak only: the last four scored lane strikes (0 = empty staff slots)
    b: vec4f,
    // x scaleY, y scaleZ, z frameMix, w mode
    c: vec4f,
    // xyz camera position, w normalized focal length
    d: vec4f,
    // material color
    e: vec4f,
    // x ambient, y rim, z fog strength, w dawn
    f: vec4f,
    // x travel; yz ndc scale (kept 1); w rider-family lean roll
    g: vec4f,
    // x Dawnwave age seconds, y cast power, z persistent world-wake density,
    // w First Light active flag
    h: vec4f,
};

@group(0) @binding(0) var<uniform> meshEnv: MeshEnv;

// Shared camera pitch, mirrored in cloudway.wgsl: -0.20 puts the horizon
// line at screen height 0.40.
const PITCH: f32 = -0.20;

struct VOut {
    @builtin(position) pos: vec4f,
    @location(0) n: vec3f,
    @location(1) depth: f32,
    @location(2) localY: f32,
    @location(3) local: vec3f,
    @location(4) vcolor: vec3f,
    @location(5) clipSide: f32,
    @location(6) variant: f32,
};

@vertex
fn vs_mesh(
    @location(0) pa: vec3f,
    @location(1) pb: vec3f,
    @location(2) n: vec3f,
    @location(3) vc: vec3f,
    @location(4) instA: vec4f,
    @location(5) instB: vec4f,
) -> VOut {
    var o: VOut;
    var p = mix(pa, pb, meshEnv.c.z);
    // Every drawable is an instanced copy: instA = xyz translation + x scale,
    // instB = yz scale in its first two lanes, a phase in z, a variant in w.
    var basePos = vec3f(p.z, p.y, p.x);
    var baseNormal = vec3f(n.z, n.y, n.x);
    var waveCrest = 0.0;
    let mode = meshEnv.c.w;
    let cyclist = (mode > 0.5 && mode < 2.5) || (mode > 6.5 && mode < 7.5);
    let localP = p;
    if (cyclist) {
        // Rider, bike, crank and cloak are authored with z as the forward
        // axis; the camera sits directly behind, so forward stays world z
        // and there is no axis shuffle. meshEnv.g.w carries the lean roll
        // (radians, pivot at the wheel contact line) shared by all four so
        // the mechanism stays registered.
        if (mode > 6.5 && mode < 7.5) {
            // The pennant: a long asymmetric scarf streaming left off the
            // upper back — the score the rider wears. u across, v collar ->
            // tail live in the vertex colour lanes. g.x is the wave phase
            // in turns (one per bar); lift arrives in instB.z; meshEnv.a.w
            // (the rider yaw) doubles as the title/ride hero blend.
            let u = vc.x;
            let v = vc.y;
            let phase = meshEnv.g.x * 6.2831853;
            let lift = clamp(instB.z, 0.0, 1.0);
            let hero = smoothstep(0.39, 0.89, meshEnv.a.w);
            let wind = sin(v * 7.0 - phase * 1.7) * 0.11 + sin(v * 13.0 - phase * 2.6) * 0.038;
            let band = (u - 0.5) * (0.27 + 0.19 * sin(v * 2.8));
            let tail = v - 0.11 * smoothstep(0.8, 1.0, v) * (1.0 - abs(2.0 * u - 1.0));
            // Play calms the cloth (crumple was unreadable in the chase
            // view); a pinned neck keeps the band sewn to the collar.
            let flap = wind * v * (0.8 + 0.65 * lift) * (0.49 + 0.51 * hero);
            let fan = smoothstep(0.0, 0.42, v);
            let neck = 0.32 + 0.68 * fan;
            p = vec3f(
                (u - 0.5) * 0.37 * (1.0 - fan) - tail * (0.31 - 0.12 * hero) + band * 0.27 * neck,
                0.382 - 0.23 * v + band * neck + flap + lift * v * 0.16,
                -0.21 - tail * (0.64 + 0.48 * hero) + 0.052 * sin(u * 13.0 + v * 3.0 - phase) * v,
            );
            waveCrest = flap * 5.0 + 0.30 * cos(13.0 * u - 3.0 * v + phase);
        }
        // Upper torso tucks up and back onto the handlebar (old Meshy rider
        // only — keeper.cwm is authored directly in bike coordinates with
        // 2-bone analytical IK locked to crank.cwm pedals and grips).
        let isKeeper = mode > 0.5 && mode < 1.5 && meshEnv.b.y > 0.5;
        if (mode < 1.5 && !isKeeper) {
            let tuck = smoothstep(-0.09, 0.28, p.y + 0.60 * p.z);
            p += vec3f(0.0, 0.121, -0.175) * tuck;
            // Hands rise just clear of the tyre to meet the grips — the
            // shoulder does not move.
            p.y += 0.042 * smoothstep(0.30, 0.44, localP.z) * (1.0 - smoothstep(0.03, 0.12, localP.y));
        }
        if (mode > 6.5 && mode < 7.5) {
            p += vec3f(0.0, 0.121, -0.175) * (1.0 - smoothstep(0.0, 0.65, vc.y));
            // Anchor scarf collar squarely behind the Keeper cyclist's teal scarf ring.
            p += vec3f(0.0, -0.04, 0.24) * (1.0 - smoothstep(0.0, 0.85, vc.y));
        }
        // Body offset moved into the shader: old Meshy rider and cloak ride
        // 0.424 up and 0.20 back from the bike; keeper.cwm already lives in
        // bike space.
        if ((mode < 1.5 && !isKeeper) || (mode > 6.5 && mode < 7.5)) {
            p += vec3f(0.0, 0.424, 0.20);
        }
        // Stroke response: the script writes a small bike-space shoulder
        // offset per hit/miss/cast. The Keeper takes it weighted toward the
        // upper body (boots and grips stay locked); the cloak takes the same
        // offset through meshEnv.e.xy, fading collar -> hem.
        if (isKeeper) {
            let upper = smoothstep(0.565, 0.865, p.y);
            p += vec3f(instB.z, instB.w, -0.66 * instB.w) * upper;
        } else if (mode > 6.5 && mode < 7.5) {
            p += vec3f(meshEnv.e.x, meshEnv.e.y, -0.66 * meshEnv.e.y) * (1.0 - 0.72 * vc.y);
        }
        // Spokes spin with cumulative travel: paint marks them (r = -1
        // silver, -2 gold accent); g.x accumulates distance so the wheel
        // never looks parked. 0.48 rad per 0.423 radius unit.
        if (mode > 1.5 && mode < 2.5 && vc.r < -0.5) {
            let spin = meshEnv.g.x * 0.48 / 0.423;
            let sc = cos(spin);
            let ss = sin(spin);
            let z0 = select(-0.58, 0.58, p.z > 0.0);
            let q = vec2f(p.y, p.z - z0);
            p.y = sc * q.x - ss * q.y;
            p.z = z0 + ss * q.x + sc * q.y;
        }
        basePos = vec3f(p.x, p.y, p.z);
        baseNormal = n;
        let lean = meshEnv.g.w;
        if (abs(lean) > 0.0001) {
            let cl = cos(lean);
            let sl = sin(lean);
            let pivot = -0.423;
            let py = basePos.y - pivot;
            basePos = vec3f(basePos.x * cl - py * sl, basePos.x * sl + py * cl + pivot, basePos.z);
            baseNormal = vec3f(baseNormal.x * cl - baseNormal.y * sl, baseNormal.x * sl + baseNormal.y * cl, baseNormal.z);
        }
        // Hero yaw: the title turns the whole rider family three-quarter
        // (a.w, applied after the roll so both stay registered).
        let ca = cos(meshEnv.a.w);
        let sa = sin(meshEnv.a.w);
        basePos = vec3f(ca * basePos.x + sa * basePos.z, basePos.y, ca * basePos.z - sa * basePos.x);
        baseNormal = vec3f(ca * baseNormal.x + sa * baseNormal.z, baseNormal.y, ca * baseNormal.z - sa * baseNormal.x);
    }
    var world = vec3f(0.0);
    if (meshEnv.c.w > 3.5 && meshEnv.c.w < 6.5) {
        // Motes, biome props (mode 5) and citadels (mode 6) are authored
        // directly in world axes. Motes spin around Y; biome props honour
        // instB.z as yaw around Y.
        var q = p;
        if (meshEnv.c.w > 5.5 && q.y < 0.0) {
            // Citadel seawall: the hull below the waterline flattens into a
            // dark plinth so the castle grounds on the pool instead of
            // floating as an upside-down pyramid.
            q.y *= 0.10;
        }
        var rn = n;
        if (meshEnv.c.w < 4.5) {
            let a = meshEnv.a.z * 1.7 + instB.z;
            let ca = cos(a);
            let sa = sin(a);
            q = vec3f(p.x * ca - p.z * sa, p.y, p.x * sa + p.z * ca);
            rn = vec3f(n.x * ca - n.z * sa, n.y, n.x * sa + n.z * ca);
        } else if (meshEnv.c.w > 4.5 && meshEnv.c.w < 5.5 && abs(instB.z) > 0.001) {
            let ca = cos(instB.z);
            let sa = sin(instB.z);
            q = vec3f(p.x * ca - p.z * sa, p.y, p.x * sa + p.z * ca);
            rn = vec3f(n.x * ca - n.z * sa, n.y, n.x * sa + n.z * ca);
        }
        world = q * vec3f(instA.w, instB.x, instB.y) + instA.xyz;
        baseNormal = rn;
    } else if (meshEnv.c.w > 7.5) {
        // Sculpted 3D sky whale (mode 8): nose faces +X, gentle swimming wave
        // propagates toward -X tail; instB.z carries yaw around Y. A Dawnwave
        // or First Light accent runs a tail stroke out to the flukes: the
        // whale breathes across several beats, then answers on the accent.
        var q = p;
        let tailWeight = smoothstep(-0.3, -3.2, q.x);
        let swimPhase = meshEnv.g.x * 1.9;
        let castPulse = exp(-meshEnv.h.x * 3.2) * clamp(meshEnv.h.y, 0.0, 2.2) * 0.55;
        let lightTail = clamp(meshEnv.h.w, 0.0, 1.0);
        let tailStroke = (castPulse + 0.16 * lightTail) * smoothstep(-1.3, -3.4, q.x);
        q.y += sin(swimPhase + q.x * 1.35) * 0.24 * tailWeight + tailStroke * 0.58;
        q.z += cos(swimPhase * 0.5 + q.x * 1.1) * 0.08 * tailWeight
            + tailStroke * 0.16 * sin(swimPhase * 1.7);
        let yaw = instB.z;
        let cy = cos(yaw);
        let sy = sin(yaw);
        let rq = vec3f(q.x * cy - q.z * sy, q.y, q.x * sy + q.z * cy);
        let rn = vec3f(n.x * cy - n.z * sy, n.y, n.x * sy + n.z * cy);
        world = rq * vec3f(instA.w, instB.x, instB.y) + instA.xyz;
        baseNormal = rn;
    } else {
        world = basePos * vec3f(instA.w, instB.x, instB.y) + instA.xyz;
    }
    let rel = world - meshEnv.d.xyz;
    let z = max(rel.z, 0.08);
    let aspect = meshEnv.a.x / max(meshEnv.a.y, 1.0);
    let focal = meshEnv.d.w;
    // The rider family projects in weak perspective (its own depth range
    // would smear the wheels at title scale); every other drawable keeps
    // true perspective. A touch of top-down reads the crank circle.
    let projectionZ = select(z, instA.z, cyclist);
    let viewY = rel.y + select(0.0, (rel.z - instA.z) * 0.112, cyclist);
    let clipX = (rel.x / projectionZ) * focal / aspect;
    // Matches the environment ray construction: PITCH puts the horizon at
    // screen height 0.40.
    let clipY = (viewY / projectionZ) * focal - PITCH;
    let depth01 = clamp(1.0 - exp(-z * 0.018), 0.02, 0.98);
    o.clipSide = clipX;
    o.variant = instB.w;
    o.pos = vec4f(clipX * meshEnv.g.y, clipY * meshEnv.g.z, depth01, 1.0);
    o.n = normalize(baseNormal);
    o.depth = z;
    o.localY = localP.y;
    o.local = localP;
    if (meshEnv.c.w > 3.5 && meshEnv.c.w < 4.5) {
        o.vcolor = vec3f(instB.w, 0.0, 0.0);
    } else if (meshEnv.c.w > 6.5 && meshEnv.c.w < 7.5) {
        // Cloak: r = wave crest factor, g = v (collar -> hem), b = route;
        // localY carries u (across the shoulders) for the fragment trims.
        o.localY = vc.x;
        o.vcolor = vec3f(waveCrest, vc.y, instB.w);
    } else {
        o.vcolor = vc;
    }
    return o;
}

// Mesh-side Dawnwave propagation. The road shader owns the visible front on
// the causeway; meshes use the same song-clock age but allow the light to
// continue beyond the compressed horizon so arches, gates, the whale and the
// destination citadel answer in depth order rather than all flashing at once.
fn meshWaveEnvelope(age: f32) -> f32 {
    return smoothstep(0.0, 0.07, age) * (1.0 - smoothstep(2.05, 2.65, age));
}

fn meshWaveFrontZ(age: f32) -> f32 {
    return 4.0 + min(age, 1.1) * 26.0 + max(age - 1.1, 0.0) * 48.0;
}

fn meshWaveBand(depth: f32) -> f32 {
    let age = meshEnv.h.x;
    let power = clamp(meshEnv.h.y, 0.0, 2.8);
    let front = meshWaveFrontZ(age);
    return exp(-abs(depth - front) / (1.35 + 0.45 * power)) * meshWaveEnvelope(age) * power;
}

@fragment
fn fs_mesh(i: VOut) -> @location(0) vec4f {
    let n = normalize(i.n + vec3f(0.0001, 0.0002, 0.0003));
    // Tideglass keys the meshes from the upper right — toward the bell-sun.
    let key = normalize(vec3f(0.50, 0.58, 0.64));
    let rimDir = normalize(vec3f(0.55, 0.18, -0.82));
    let diff = max(dot(n, key), 0.0);
    let wrap = max(dot(n, key) * 0.5 + 0.5, 0.0);
    let rim = pow(max(dot(n, rimDir), 0.0), 2.2);
    var base = meshEnv.e.rgb;
    let mode = meshEnv.c.w;
    if (mode < 0.5) {
        // Gouache cloud masses: stepped values instead of smooth plastic
        // shading — deep teal night shadow, periwinkle midtone, peach rim
        // on the sun side, and normal noise so the surfaces read brushed,
        // not balled. Fog folds them toward the horizon peach.
        let wob = sin(i.local.x * 5.1 + i.local.y * 3.7) * sin(i.local.y * 6.3 - i.local.z * 4.1);
        let wob2 = sin(i.local.z * 4.6 + i.local.x * 5.9);
        let cn = normalize(n + vec3f(wob * 0.38, wob2 * 0.30, wob * 0.22));
        let cd = max(dot(cn, key), 0.0);
        let lit = smoothstep(0.15, 0.4, cd) * 0.45 + smoothstep(0.48, 0.73, cd) * 0.55;
        var cc = mix(vec3f(0.045, 0.10, 0.19), vec3f(0.45, 0.55, 0.78), lit);
        let sunSide = pow(max(dot(cn, normalize(vec3f(0.55, 0.35, 0.5))), 0.0), 3.0);
        cc = mix(cc, vec3f(1.0, 0.72, 0.50), sunSide * (0.30 + meshEnv.f.w * 0.45));
        let cf = 1.0 - exp(-i.depth * 0.02);
        let fogSide = mix(vec3f(0.34, 0.40, 0.62), vec3f(0.98, 0.72, 0.55),
                          clamp(smoothstep(-0.2, 0.5, i.clipSide) + meshEnv.f.w * 0.25, 0.0, 1.0));
        cc = mix(cc, fogSide, clamp(cf * 0.7, 0.0, 0.8));
        return vec4f(cc, meshEnv.e.a);
    }
    if (mode > 6.5 && mode < 7.5) {
        // The route in i.vcolor.z picks the cloth and its gold or cream trim.
        var cloth = vec3f(0.93, 0.235, 0.13); // r1 vermilion
        var lining = vec3f(1.0, 0.83, 0.46); // warm gold
        let route = i.vcolor.z;
        if (route > 1.5 && route < 2.5) {
            cloth = vec3f(0.13, 0.55, 0.52); // r2 teal
            lining = vec3f(0.98, 0.80, 0.38); // gold
        } else if (route >= 2.5 && route < 3.5) {
            cloth = vec3f(0.24, 0.26, 0.52); // r3 storm indigo
            lining = vec3f(0.95, 0.52, 0.22); // ember
        } else if (route >= 3.5 && route < 4.5) {
            cloth = vec3f(0.05, 0.47, 0.61); // r4 highwater cyan
            lining = vec3f(1.0, 0.83, 0.46); // warm gold
        } else if (route >= 4.5) {
            cloth = vec3f(0.98, 0.46, 0.09); // r5 first-sun orange
            lining = vec3f(0.96, 0.90, 0.76); // cream
        }
        let crest = clamp(i.vcolor.x * 0.5 + 0.5, 0.0, 1.0);
        // The score you wear: linen pennant carrying a fine gold staff along
        // its length, a small sunrise crest near the collar, and the last
        // four scored lane strikes as coloured note heads (meshEnv.b).
        let u = i.localY;
        let v = i.vcolor.y;
        let hem = smoothstep(0.91, 0.95, v) * (1.0 - smoothstep(0.975, 1.0, v));
        let edge = 1.0 - smoothstep(0.012, 0.033, min(u, 1.0 - u));
        let fold = cos(21.99115 * u + i.vcolor.x * 0.65);
        var clothColor = cloth * (0.67 + 0.23 * crest + 0.105 * fold);
        let staffX = (u - 0.5) * 5.6;
        let staff = (1.0 - smoothstep(0.032, 0.078, abs(fract(staffX + 0.5) - 0.5)))
                    * smoothstep(0.14, 0.34, v) * (1.0 - smoothstep(0.85, 0.94, v));
        clothColor = mix(clothColor, lining * 0.92, staff * 0.55);
        let d = vec2f((u - 0.5) * 1.20, v - 0.21);
        let sun = (1.0 - smoothstep(0.114, 0.134, length(d))) * (1.0 - smoothstep(-0.015, 0.005, d.y));
        let horizon = (1.0 - smoothstep(0.15, 0.17, abs(d.x))) * (1.0 - smoothstep(0.012, 0.028, abs(d.y - 0.049)));
        let trim = max(max(hem, edge), max(sun, horizon));
        clothColor = mix(clothColor, lining * (0.88 + 0.12 * meshEnv.f.w), trim);
        for (var j = 0; j < 4; j++) {
            let slot = meshEnv.b[j];
            if (slot > 0.5) {
                let rel = vec2f((v - 0.38 - f32(j) * 0.145) * 2.0, u - 0.5 - (slot - 2.5) * 0.14);
                let dotM = 1.0 - smoothstep(0.062, 0.087, length(rel));
                var color = vec3f(1.0, 0.45, 0.38);            // 4 coral
                if (slot < 3.5) { color = vec3f(1.0, 0.90, 0.43); } // 3 gold
                if (slot < 2.5) { color = vec3f(0.42, 0.92, 0.66); } // 2 mint
                if (slot < 1.5) { color = vec3f(0.40, 0.92, 1.0); }  // 1 blue
                clothColor = mix(clothColor, color * 1.24, dotM);
            }
        }
        return vec4f(clothColor, meshEnv.e.a);
    } else if (mode > 0.5 && mode < 1.5 && meshEnv.b.y > 0.5) {
        // Stylized Blender Keeper cyclist: authored linear vertex colours
        // (navy jacket, gold chevron, saffron aero helmet, cream stripe,
        // dark visor, teal scarf, warm gloves, gold-soled cycling boots).
        base = max(i.vcolor, vec3f(0.02, 0.03, 0.065));
        let helmGlow = smoothstep(0.85, 0.99, base.r) * smoothstep(0.55, 0.78, base.g) * (1.0 - smoothstep(0.28, 0.55, base.b));
        base += vec3f(0.28, 0.16, 0.02) * helmGlow * (0.45 + 0.35 * meshEnv.f.w);
        // The Keeper is numerically locked to the pedals; make the gold
        // boot soles bright enough for that contact to read at phone size.
        let soleGlow = smoothstep(0.82, 0.93, base.r) * smoothstep(0.64, 0.75, base.g) * smoothstep(0.23, 0.32, base.b) * (1.0 - smoothstep(0.42, 0.55, base.b));
        base += vec3f(0.34, 0.22, 0.035) * soleGlow;
        // Lift the indigo tights just enough for knee/shin silhouettes to
        // separate from the mint frame in the title close-up.
        let tightness = (1.0 - smoothstep(0.055, 0.09, base.r)) * (1.0 - smoothstep(0.15, 0.21, base.b));
        base += vec3f(0.026, 0.038, 0.082) * tightness;
    } else if (mode > 0.5 && mode < 1.5) {
        // Rider material zoning, carried over from the Flowstate mesh: the
        // baked vertex colours do the design work, skin-toned lower-body
        // vertices become dark indigo tights.
        base = max(i.vcolor, vec3f(0.055, 0.07, 0.12));
        if (i.localY < 0.16 && i.vcolor.r > i.vcolor.g * 1.12 && i.vcolor.g > i.vcolor.b * 1.05 && i.vcolor.r > 0.35) {
            base = vec3f(0.10, 0.12, 0.26);
        }
        // Upper-body navy wind jacket under a true saffron helmet (with its
        // fine centre stripe), warm cuffs at the wrists, a cream shoulder
        // seam and bright shoe tips — larger-than-life at title scale.
        let helmet = smoothstep(0.55, 0.60, i.localY);
        let stripe = 1.0 - smoothstep(0.018, 0.036, abs(i.local.x + 0.018));
        let gold = mix(vec3f(1.0, 0.66, 0.10), vec3f(1.0, 0.95, 0.72), stripe);
        base = mix(mix(base, vec3f(0.07, 0.09, 0.26), smoothstep(0.06, 0.18, i.localY)), gold * 1.45, helmet);
        // Reaching gloves read on the bars, a cyan visor band sits under the
        // helmet rim, a gold seam runs the shoulders — nothing keys on leg
        // height, so feet never flash gold mid-pedal.
        let glove = smoothstep(0.32, 0.40, i.local.z) * (1.0 - smoothstep(0.03, 0.11, i.localY));
        base = mix(base, vec3f(1.0, 0.54, 0.12), glove);
        let visorBand = smoothstep(0.44, 0.47, i.localY) * (1.0 - smoothstep(0.49, 0.53, i.localY));
        base = mix(base, vec3f(0.11, 0.64, 0.71), visorBand * 0.82);
        // A human face under the helmet edge, warm ochre, never where the
        // visor band already sits.
        let face = smoothstep(0.405, 0.444, i.localY) * (1.0 - smoothstep(0.536, 0.572, i.localY))
                   * smoothstep(0.045, 0.15, i.local.z);
        base = mix(base, vec3f(0.79, 0.35, 0.18), face * (1.0 - visorBand));
        let seam = 1.0 - smoothstep(0.018, 0.034, abs(i.localY - 0.30 - 0.38 * abs(i.local.x)));
        base += vec3f(1.0, 0.75, 0.36) * seam;
    } else if (mode > 1.5 && mode < 2.5 && meshEnv.b.x > 0.5) {
        // The Sunweaver bicycle is authored paint: vertex colors carry ink,
        // mint, gold, cream and red directly; spokes are marked r<-.5
        // (-1 warm silver, -2 gold accent every fifth).
        base = max(i.vcolor, vec3f(0.025, 0.035, 0.055));
        base = select(base,
            select(vec3f(0.53, 0.72, 0.78), vec3f(1.0, 0.79, 0.27), i.vcolor.r < -1.5),
            i.vcolor.r < -0.5);
    } else if (mode > 1.5 && mode < 2.5) {
        // Crank: dark metal/coral mechanism inside the bottom-bracket volume.
        base = max(i.vcolor, vec3f(0.025, 0.035, 0.055));
        let zc = abs(i.local.z) - 0.58;
        let wheelR = length(vec2f(zc, i.local.y));
        let tyre = smoothstep(0.30, 0.34, wheelR) * (1.0 - smoothstep(0.43, 0.48, wheelR));
        base = mix(base, vec3f(0.055, 0.10, 0.16), clamp(tyre * 1.25, 0.0, 1.0));
        let crankR = length(vec2f(i.local.z - 0.086, i.local.y + 0.098));
        let crankSide = smoothstep(0.025, 0.045, abs(i.local.x));
        let crankZone = (1.0 - smoothstep(0.20, 0.23, crankR)) * crankSide;
        base = mix(base, vec3f(0.035, 0.065, 0.11), clamp(crankZone * 1.15, 0.0, 0.90));
        let pedalZone = crankZone * smoothstep(0.10, 0.16, abs(i.local.x));
        // Crank arms catch a brass edge and the pedal bodies stay ember-bright:
        // the pedal stroke must be legible beneath the Keeper's gold soles.
        let armZone = crankZone * (1.0 - smoothstep(0.10, 0.16, abs(i.local.x)));
        base = mix(base, vec3f(0.58, 0.42, 0.20), clamp(armZone * 0.62, 0.0, 0.62));
        base = mix(base, vec3f(1.0, 0.34, 0.12), clamp(pedalZone * 1.15, 0.0, 0.95));
        base += vec3f(1.0, 0.72, 0.24) * pedalZone * (0.16 + 0.20 * wrap);
        // Mint enamel hubs and thin luminous brass/ivory rims — the wheels
        // read as wheels at any size.
        let hub = 1.0 - smoothstep(0.05, 0.10, wheelR);
        base = mix(base, vec3f(0.42, 0.82, 0.62), hub * 0.8);
        let goldEdge = 1.0 - smoothstep(0.010, 0.024, abs(wheelR - 0.381));
        base += vec3f(1.0, 0.72, 0.31) * goldEdge * 1.3;
    } else if (mode > 3.5 && mode < 4.5) {
        // Windborne seed motes: pearl-blue, deliberately dimmer than a
        // collectible, so they create depth without reading as rewards.
        let vertical = clamp(i.local.y * 0.5 + 0.5, 0.0, 1.0);
        var warm = mix(vec3f(1.0, 0.48, 0.10), vec3f(1.0, 0.92, 0.48), vertical);
        let kind = i.vcolor.x;
        if (kind > 2.5) {
            warm = mix(vec3f(0.48, 0.76, 0.94), vec3f(1.0, 1.0, 0.96), vertical) * 0.95;
        }
        base = warm;
        base += vec3f(0.24, 0.12, 0.02) * pow(max(dot(n, key), 0.0), 2.0);
    } else if (mode > 4.5 && mode < 5.5) {
        // Instanced Blender biome prop kits (cloud-arch, neon-tower,
        // neon-gate, garden-arch): moody dark-to-lit height AO so bases
        // ground cleanly into water/road, subtle stone courses, and selective
        // emissive bloom on cyan neon / gold / amber accents.
        base = max(i.vcolor, vec3f(0.012, 0.018, 0.044));
        let cyanGlow = smoothstep(0.55, 0.88, base.b) * smoothstep(0.50, 0.85, base.g) * (1.0 - smoothstep(0.25, 0.55, base.r));
        let goldGlow = smoothstep(0.72, 0.96, base.r) * smoothstep(0.48, 0.82, base.g) * (1.0 - smoothstep(0.38, 0.72, base.b));
        let storm = i.variant > 2.5 && i.variant < 3.5;
        var cyanEmission = vec3f(0.14, 0.86, 1.0);
        var goldEmission = vec3f(1.0, 0.66, 0.16);
        var rimEmission = mix(vec3f(0.14, 0.86, 1.0), vec3f(1.0, 0.72, 0.36), meshEnv.f.w);
        if (storm) {
            // Stormbreak is the violet half of Neon City: cyan signage is
            // electrically re-hued magenta while amber windows stay hot.
            base = mix(base, vec3f(max(base.r, base.b) * 0.95, base.g * 0.16, max(base.b, base.g)), cyanGlow);
            cyanEmission = vec3f(1.0, 0.16, 0.62);
            goldEmission = vec3f(1.0, 0.43, 0.10);
            rimEmission = mix(vec3f(1.0, 0.16, 0.62), vec3f(1.0, 0.48, 0.16), meshEnv.f.w * 0.55);
        }
        let pulse = 0.84 + 0.16 * sin(meshEnv.a.z * 2.8 + i.depth * 0.09);
        let baseAO = mix(0.40, 1.04, smoothstep(-0.2, 2.2, i.local.y));
        let course = 0.94 + 0.06 * smoothstep(0.0, 0.18, fract(i.local.y * 3.8));
        var propCol = base * (meshEnv.f.x * 0.65 + diff * 0.78 + wrap * 0.18) * baseAO * course;
        // Sleeping props keep only embers of their signage/lamplight. Earned
        // world-wake restores the rest, so the first minutes and the finale
        // are structurally different rather than the same lit set getting a
        // global brightness lift. First Light temporarily pushes the emission
        // toward its finale intensity without moving the board.
        let propWake = clamp(meshEnv.h.z, 0.0, 1.0);
        let firstLight = clamp(meshEnv.h.w, 0.0, 1.0);
        // The painted gold/cyan accent material itself wakes up too, not just
        // its additive bloom: while asleep it is cold metal/glass, then the
        // earned hue returns as the persistent world-wake density rises.
        let accentWake = clamp(0.24 + propWake * 0.90 + firstLight * 0.32, 0.0, 1.0);
        let accentMask = max(cyanGlow, goldGlow);
        let coldAccent = base * vec3f(0.24, 0.32, 0.54);
        base = mix(base, mix(coldAccent, base, accentWake), accentMask);
        let earnedPropLight = 0.30 + propWake * 1.20 + meshEnv.f.w * 0.20 + firstLight * 0.25;
        propCol += (cyanEmission * cyanGlow + goldEmission * goldGlow) * (earnedPropLight * pulse);
        propCol += rimEmission * rim * meshEnv.f.y * 0.48;
        // The Dawnwave physically passes the prop depth: emissive accents flare
        // as the front crosses, then a smaller persistent share remains with
        // the world-woken density. This is the mesh-side cause-and-effect cue.
        let propWave = meshWaveBand(i.depth);
        propCol += (cyanEmission * cyanGlow + goldEmission * goldGlow)
            * propWave * (0.85 + 0.25 * clamp(meshEnv.h.w, 0.0, 1.0));
        propCol += goldEmission * goldGlow * propWake * 0.20;
        var pFog = mix(vec3f(0.07, 0.10, 0.24), vec3f(0.92, 0.66, 0.50), meshEnv.f.w * 0.50);
        if (storm) {
            pFog = mix(vec3f(0.12, 0.045, 0.20), vec3f(0.72, 0.28, 0.48), meshEnv.f.w * 0.42);
        }
        let pFogAmt = (1.0 - exp(-i.depth * 0.013)) * meshEnv.f.z * 0.78;
        return vec4f(mix(propCol, pFog, clamp(pFogAmt, 0.0, 0.72)), meshEnv.e.a);
    } else if (mode > 7.5) {
        // Sculpted 3D sky whale (mode 8): starry indigo back, warm pleated
        // cream belly, glowing gold eyes and sunrise wake rim.
        base = max(i.vcolor, vec3f(0.025, 0.038, 0.10));
        let eyeGlow = smoothstep(0.85, 0.98, base.r) * smoothstep(0.72, 0.92, base.g) * (1.0 - smoothstep(0.55, 0.85, base.b));
        let isBack = smoothstep(-0.02, 0.35, i.local.y) * (1.0 - eyeGlow);
        let starCell = floor(i.local.xz * 8.2 + vec2f(i.local.y * 4.5, 1.3));
        let sHash = fract(sin(dot(starCell, vec2f(127.1, 311.7))) * 43758.5453);
        let starDot = step(0.84, sHash) * isBack;
        // instB.w is the musician wake amount for this one instance. Before
        // it rises the whale is a dim sleeping silhouette: the gold eye is
        // almost closed, stars are muted, and the warm answer rim arrives with
        // the wake rather than being part of the starting scenery.
        let instanceWake = clamp(i.variant, 0.0, 1.0);
        let wake = clamp(instanceWake + meshEnv.f.w * 0.22, 0.0, 1.0);
        var wCol = base * (0.45 + diff * 0.55 + wrap * 0.32) * (0.42 + 0.58 * instanceWake);
        wCol += vec3f(0.62, 0.88, 1.0) * starDot
            * (0.75 + 0.35 * sin(meshEnv.a.z * 3.0 + sHash * 30.0)) * (0.22 + 0.78 * instanceWake);
        wCol += vec3f(1.0, 0.80, 0.30) * eyeGlow * (0.10 + 2.30 * smoothstep(0.04, 0.48, instanceWake));
        wCol += mix(vec3f(0.32, 0.72, 1.0), vec3f(1.0, 0.76, 0.36), wake) * rim * (0.12 + 1.28 * wake);
        wCol += vec3f(1.0, 0.76, 0.32) * rim * meshWaveBand(i.depth) * 0.62;
        let wFog = mix(vec3f(0.14, 0.16, 0.34), vec3f(0.95, 0.70, 0.52), meshEnv.f.w * 0.52);
        let wFogAmt = (1.0 - exp(-i.depth * 0.010)) * meshEnv.f.z * 0.45;
        return vec4f(mix(wCol, wFog, clamp(wFogAmt, 0.0, 0.38)), meshEnv.e.a);
    } else if (mode > 5.5 && mode < 6.5) {
        // Floating citadel: baked per-vertex architectural colors. Gold window
        // texels receive a small authored emissive lift so the selective bloom
        // chain can pick out inhabited lights.
        base = max(i.vcolor, vec3f(0.08, 0.10, 0.18));
        // Deep slate architecture: cool the baked stone, step subtle courses
        // of wall and roof banding, darken the seawall plinth.
        base *= vec3f(0.70, 0.74, 0.88);
        base += vec3f(0.35, 0.21, 0.08) * diff * (0.42 + meshEnv.f.w * 0.45);
        let wall = 1.0 - smoothstep(0.18, 0.98, i.local.y);
        base = mix(base, vec3f(0.055, 0.125, 0.185), wall * 0.72);
        base *= 0.93 + 0.07 * smoothstep(0.0, 0.14, fract(i.local.y * 8.0));
        let windowGold = max(0.0, base.r * 0.9 + base.g * 0.35 - base.b * 0.75);
        // True gold windows — inhabited light, not white fill. Only a few
        // embers are lit before the performance earns them; world-wake and
        // dawn restore the citadel instead of travel simply warming it up.
        let citadelWake = clamp(meshEnv.h.z, 0.0, 1.0);
        base += vec3f(0.85, 0.42, 0.05) * windowGold * (0.20 + citadelWake * 1.05 + meshEnv.f.w * 0.28);
        let citadelWave = meshWaveBand(i.depth);
        // Windows light in pitch order up the towers rather than all at once:
        // a cast sweeps low to high over ~0.9 s of song-clock age, and First
        // Light keeps a slower upward pass so the citadel answers like a bell
        // line. Rank comes from the tower's local height, so the lowest
        // windows sound first and the top of the spire answers last.
        let pitchRank = clamp(i.local.y, 0.0, 1.0);
        let waveSweep = clamp(meshEnv.h.x / 0.9, 0.0, 1.0);
        let pitchWave = 1.0 - smoothstep(waveSweep - 0.08, waveSweep + 0.02, pitchRank);
        let firstLight = clamp(meshEnv.h.w, 0.0, 1.0);
        let bellLine = smoothstep(0.62, 0.92, fract(pitchRank * 0.9 - meshEnv.a.z * 0.35));
        base += vec3f(1.0, 0.68, 0.20) * windowGold * citadelWave * (0.25 + 0.75 * pitchWave) * 1.35;
        base += vec3f(1.0, 0.74, 0.30) * windowGold * bellLine * firstLight * 0.85;
        base += vec3f(0.90, 0.48, 0.10) * windowGold * citadelWake * 0.35;
        // Thin warm rim on the sun side only.
        base += vec3f(1.0, 0.72, 0.38) * rim * (0.06 + meshEnv.f.w * 0.20);
    }
    var col = base * (meshEnv.f.x + diff * 0.58 + wrap * 0.24);
    col += vec3f(0.16, 0.78, 0.64) * rim * meshEnv.f.y * 0.45;
    col += vec3f(1.0, 0.66, 0.34) * pow(max(n.y, 0.0), 2.0) * (0.06 + meshEnv.f.w * 0.10);
    // Shared aerial perspective. Solid clouds sitting far ahead melt into
    // the same dusk atmosphere as the shader sky.
    let nightFog = vec3f(0.20, 0.16, 0.33);
    let dawnFog = vec3f(0.96, 0.67, 0.50);
    let fogColor = mix(nightFog, dawnFog, meshEnv.f.w * 0.58);
    let fogAmount = (1.0 - exp(-i.depth * 0.018)) * meshEnv.f.z;
    col = mix(col, fogColor, clamp(fogAmount, 0.0, 0.82));
    return vec4f(col, meshEnv.e.a);
}
