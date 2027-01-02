// Dimensional meshes for the Enchanted Garden prototype. Modes 1/2/7 keep
// the Sunweaver cyclist assets; modes 10+ are the new garden world. Unlike
// the original cloud meshes, the garden packs are authored directly in x/y/z
// world coordinates, so there is no axis shuffle outside the cyclist family.

struct MeshEnv {
    // xy resolution, z time, w rider-family yaw
    a: vec4f,
    // cloak score-thread slots / bike paint flag
    b: vec4f,
    // x scaleY, y scaleZ, z frameMix, w mode
    c: vec4f,
    // xyz camera position, w normalized focal length
    d: vec4f,
    // material color
    e: vec4f,
    // x ambient, y rim, z fog strength, w dawn
    f: vec4f,
    // x travel/phase, yz ndc scale, w rider lean
    g: vec4f,
};

@group(0) @binding(0) var<uniform> meshEnv: MeshEnv;

const PITCH: f32 = -0.20;

struct VOut {
    @builtin(position) pos: vec4f,
    @location(0) n: vec3f,
    @location(1) depth: f32,
    @location(2) localY: f32,
    @location(3) local: vec3f,
    @location(4) vcolor: vec3f,
    @location(5) clipSide: f32,
    @location(6) world: vec3f,
};

fn hash1(p: f32) -> f32 {
    return fract(sin(p * 127.1) * 43758.5453);
}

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
    var basePos = p;
    var baseNormal = n;
    var waveCrest = 0.0;
    let mode = meshEnv.c.w;
    let cyclist = (mode > 0.5 && mode < 2.5) || (mode > 6.5 && mode < 7.5);
    let localP = p;

    if (cyclist) {
        // Sunweaver scarf/cloth motion, retained because it is one of the
        // strongest pieces of the existing game.
        if (mode > 6.5) {
            let u = vc.x;
            let v = vc.y;
            let phase = meshEnv.g.x * 6.2831853;
            let lift = clamp(instB.z, 0.0, 1.0);
            let hero = smoothstep(0.39, 0.89, meshEnv.a.w);
            let wind = sin(v * 7.0 - phase * 1.7) * 0.11 + sin(v * 13.0 - phase * 2.6) * 0.038;
            let band = (u - 0.5) * (0.27 + 0.19 * sin(v * 2.8));
            let tail = v - 0.11 * smoothstep(0.8, 1.0, v) * (1.0 - abs(2.0 * u - 1.0));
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
        if (mode < 1.5) {
            let tuck = smoothstep(-0.09, 0.28, p.y + 0.60 * p.z);
            p += vec3f(0.0, 0.121, -0.175) * tuck;
            p.y += 0.042 * smoothstep(0.30, 0.44, localP.z) * (1.0 - smoothstep(0.03, 0.12, localP.y));
        }
        if (mode > 6.5) {
            p += vec3f(0.0, 0.121, -0.175) * (1.0 - smoothstep(0.0, 0.65, vc.y));
        }
        if (mode < 1.5 || mode > 6.5) {
            p += vec3f(0.0, 0.424, 0.20);
        }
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
        let ca = cos(meshEnv.a.w);
        let sa = sin(meshEnv.a.w);
        basePos = vec3f(ca * basePos.x + sa * basePos.z, basePos.y, ca * basePos.z - sa * basePos.x);
        baseNormal = vec3f(ca * baseNormal.x + sa * baseNormal.z, baseNormal.y, ca * baseNormal.z - sa * baseNormal.x);
    } else if (mode > 14.5 && mode < 15.5) {
        // Whale: the body is authored along x. A slow travelling wave gives
        // the silhouette life without tearing the terrarium off the spine.
        let swim = sin(meshEnv.a.z * 0.82 + p.x * 0.58);
        let tailPower = 1.0 - smoothstep(-4.6, 1.0, p.x);
        basePos = p + vec3f(0.0, swim * (0.045 + tailPower * 0.18), sin(meshEnv.a.z * 0.57 + p.x * 0.4) * tailPower * 0.08);
        baseNormal = normalize(n + vec3f(0.0, swim * 0.08, 0.0));
        // A slow nose-up pitch makes the creature feel buoyant rather than
        // pinned on a horizontal track; the terrarium rotates with the body.
        let pitch = 0.065 + sin(meshEnv.a.z * 0.23) * 0.022;
        let cp = cos(pitch);
        let sp = sin(pitch);
        basePos = vec3f(cp * basePos.x - sp * basePos.y, sp * basePos.x + cp * basePos.y, basePos.z);
        baseNormal = vec3f(cp * baseNormal.x - sp * baseNormal.y, sp * baseNormal.x + cp * baseNormal.y, baseNormal.z);
    }

    var world = basePos * vec3f(instA.w, instB.x, instB.y) + instA.xyz;
    if (!cyclist) {
        if (mode > 11.5 && mode < 13.5) {
            // Grass, leaves and hanging flowers breathe together. The world
            // position is the seed, so neighbouring plants do not move in phase.
            let sway = sin(meshEnv.a.z * 0.95 + world.z * 0.71 + world.x * 1.37) * 0.028
                     + sin(meshEnv.a.z * 1.73 + world.z * 1.9) * 0.010;
            world.x += sway * smoothstep(-4.9, -2.0, world.y);
            world.z += sway * 0.35;
        }
    }

    let rel = world - meshEnv.d.xyz;
    let z = max(rel.z, 0.08);
    let aspect = meshEnv.a.x / max(meshEnv.a.y, 1.0);
    let focal = meshEnv.d.w;
    let projectionZ = select(z, instA.z, cyclist);
    let viewY = rel.y + select(0.0, (rel.z - instA.z) * 0.112, cyclist);
    let clipX = (rel.x / projectionZ) * focal / aspect;
    let clipY = (viewY / projectionZ) * focal - PITCH;
    let depth01 = clamp(1.0 - exp(-z * 0.018), 0.02, 0.98);
    o.clipSide = clipX;
    o.pos = vec4f(clipX * meshEnv.g.y, clipY * meshEnv.g.z, depth01, 1.0);


    o.n = normalize(baseNormal);
    o.depth = z;
    o.localY = localP.y;
    o.local = localP;
    o.world = world;
    if (mode > 6.5 && mode < 7.5) {
        o.localY = vc.x;
        o.vcolor = vec3f(waveCrest, vc.y, instB.w);
    } else {
        o.vcolor = vc;
    }
    return o;
}

fn pigment(v: f32, steps: f32) -> f32 {
    let x = clamp(v, 0.0, 1.0) * steps;
    return (floor(x) + smoothstep(0.25, 0.75, fract(x))) / steps;
}

fn vnoise(p: vec3f) -> f32 {
    return fract(sin(dot(p, vec3f(17.13, 91.7, 43.21))) * 43758.5453);
}

@fragment
fn fs_mesh(i: VOut) -> @location(0) vec4f {
    let n = normalize(i.n + vec3f(0.0001, 0.0002, 0.0003));
    let key = normalize(vec3f(0.50, 0.58, 0.64));
    let rimDir = normalize(vec3f(0.55, 0.18, -0.82));
    let diff = max(dot(n, key), 0.0);
    let wrap = max(dot(n, key) * 0.5 + 0.5, 0.0);
    let rim = pow(max(dot(n, rimDir), 0.0), 2.4);
    let mode = meshEnv.c.w;
    var alpha = meshEnv.e.a;

    // The baked vertex paint is the art direction. Lighting should reveal it,
    // not replace it with a uniform tint — the first prototype failed there.
    var base = max(i.vcolor, vec3f(0.018, 0.018, 0.018));

    if (mode > 6.5 && mode < 7.5) {
        // Vermilion musical scarf. Keep the authored cloth motion but make the
        // staff and hem readable instead of turning the cloth into plastic.
        var cloth = vec3f(0.93, 0.235, 0.13);
        var lining = vec3f(1.0, 0.83, 0.46);
        let crest = clamp(i.vcolor.x * 0.5 + 0.5, 0.0, 1.0);
        let u = i.localY;
        let v = i.vcolor.y;
        let hem = smoothstep(0.91, 0.95, v) * (1.0 - smoothstep(0.975, 1.0, v));
        let edge = 1.0 - smoothstep(0.012, 0.033, min(u, 1.0 - u));
        let fold = cos(21.99115 * u + i.vcolor.x * 0.65);
        var clothColor = cloth * (0.72 + 0.18 * crest + 0.08 * fold);
        let staffX = (u - 0.5) * 5.6;
        let staff = (1.0 - smoothstep(0.032, 0.078, abs(fract(staffX + 0.5) - 0.5)))
                    * smoothstep(0.14, 0.34, v) * (1.0 - smoothstep(0.85, 0.94, v));
        clothColor = mix(clothColor, lining * 0.92, staff * 0.50);
        clothColor = mix(clothColor, lining, max(hem, edge));
        return vec4f(clothColor, alpha);
    }

    if (mode > 0.5 && mode < 1.5) {
        // Rider material zoning from Sunweaver, slightly restrained for the
        // warmer garden light.
        base = max(i.vcolor, vec3f(0.055, 0.07, 0.12));
        if (i.localY < 0.16 && i.vcolor.r > i.vcolor.g * 1.12 && i.vcolor.g > i.vcolor.b * 1.05 && i.vcolor.r > 0.35) {
            base = vec3f(0.10, 0.12, 0.26);
        }
        let helmet = smoothstep(0.55, 0.60, i.localY);
        let stripe = 1.0 - smoothstep(0.018, 0.036, abs(i.local.x + 0.018));
        let gold = mix(vec3f(1.0, 0.66, 0.10), vec3f(1.0, 0.95, 0.72), stripe);
        base = mix(mix(base, vec3f(0.07, 0.09, 0.26), smoothstep(0.06, 0.18, i.localY)), gold * 1.25, helmet);
        let glove = smoothstep(0.32, 0.40, i.local.z) * (1.0 - smoothstep(0.03, 0.11, i.localY));
        base = mix(base, vec3f(1.0, 0.54, 0.12), glove);
        let visorBand = smoothstep(0.44, 0.47, i.localY) * (1.0 - smoothstep(0.49, 0.53, i.localY));
        base = mix(base, vec3f(0.11, 0.64, 0.71), visorBand * 0.82);
        let face = smoothstep(0.405, 0.444, i.localY) * (1.0 - smoothstep(0.536, 0.572, i.localY))
                   * smoothstep(0.045, 0.15, i.local.z);
        base = mix(base, vec3f(0.79, 0.35, 0.18), face * (1.0 - visorBand));
    } else if (mode > 1.5 && mode < 2.5) {
        base = max(i.vcolor, vec3f(0.025, 0.035, 0.055));
        base = select(base,
            select(vec3f(0.53, 0.72, 0.78), vec3f(1.0, 0.79, 0.27), i.vcolor.r < -1.5),
            i.vcolor.r < -0.5);
    } else if (mode > 9.5 && mode < 10.5) {
        // Piano-key stone: pigment variation and seam darkness, with only a
        // narrow warm glaze on upward facing stone.
        let grain = vnoise(floor(i.world * vec3f(7.0, 20.0, 8.0)));
        base *= 0.90 + grain * 0.16;
        let engr = sin(i.world.z * 28.0 + sin(i.world.x * 9.0) * 1.2) * sin(i.world.x * 24.0);
        base *= 1.0 - smoothstep(0.76, 0.98, engr) * 0.045;
    } else if (mode > 10.5 && mode < 11.5) {
        // Bark and stems: vertical ridging, held inside the existing hue.
        let ridge = sin(i.local.y * 9.0 + i.local.x * 3.0 + sin(i.local.z * 5.0));
        base *= 0.82 + 0.15 * ridge + 0.12 * vnoise(floor(i.world * 8.0));
    } else if (mode > 11.5 && mode < 12.5) {
        // Leaves: mottled pigment and a little green translucency. The added
        // light remains green so sunlit foliage does not collapse to yellow.
        let mottled = vnoise(floor(i.world * vec3f(11.0, 15.0, 11.0)));
        base *= 0.84 + mottled * 0.22;
        let translucent = pow(max(dot(-n, key), 0.0), 1.7);
        base += vec3f(0.08, 0.24, 0.07) * translucent;
    } else if (mode > 12.5 && mode < 13.5) {
        // Petals: stepped shade and a restrained warm rim.
        base *= 0.82 + 0.18 * pigment(diff, 3.0);
        base += vec3f(0.35, 0.12, 0.05) * rim * 0.16;
    } else if (mode > 13.5 && mode < 14.5) {
        // Mossy stone and terracotta: subtle courses, not extra saturation.
        let course = smoothstep(0.0, 0.12, fract(i.world.y * 2.8));
        base *= 0.88 + course * 0.12 + vnoise(floor(i.world * 6.0)) * 0.08;
    } else if (mode > 14.5 && mode < 15.5) {
        // Whale skin: clouded blue above and warm pleats underneath, with a
        // small golden constellation rather than an all-over red rim.
        let belly = 1.0 - smoothstep(-0.05, 0.22, n.y);
        let clouded = vnoise(floor(i.local * vec3f(4.0, 7.0, 7.0)));
        base *= 0.88 + clouded * 0.18;
        let fan = sin((i.local.x + 4.0) * 5.5 + i.local.y * 2.0);
        base = mix(base, vec3f(0.48, 0.22, 0.14), belly * smoothstep(0.35, 0.95, fan) * 0.14);
        let freck = step(0.986, vnoise(floor(i.local * 13.0)));
        base += vec3f(1.0, 0.74, 0.32) * freck * (1.0 - belly) * 0.25;
    }

    // Hue-preserving lighting. Shadows go cool and slightly darker; the sun
    // brightens the pigment itself instead of adding a yellow coat.
    var light = meshEnv.f.x + diff * 0.42 + wrap * 0.18;
    var col = base * light;
    let shadowed = 1.0 - diff;
    col = mix(col, col * vec3f(0.64, 0.86, 1.05) + vec3f(0.0, 0.018, 0.035), shadowed * 0.28);
    col += base * pow(diff, 2.0) * 0.24;
    col += vec3f(1.0, 0.58, 0.24) * rim * 0.075;

    // Warm distance haze, but leave the near theatre crisp enough to read at
    // phone size.
    let fogColor = mix(vec3f(0.22, 0.31, 0.34), vec3f(0.96, 0.63, 0.39), 0.46 + meshEnv.f.w * 0.22);
    let farDepth = max(i.depth - 10.0, 0.0);
    let fogAmount = (1.0 - exp(-farDepth * 0.020)) * meshEnv.f.z;
    col = mix(col, fogColor, clamp(fogAmount, 0.0, 0.62));
    return vec4f(col, alpha);
}
