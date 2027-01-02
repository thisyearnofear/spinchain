// World-space mesh shading for the rider, bicycle and metaball clouds.
// Baked animation frames live in immutable GPU vertex streams; the shader
// blends the two nearest frames, transforms through the shared chase camera,
// and fogs by true camera depth.

struct MeshEnv {
    // xy resolution, z time, w effort
    a: vec4f,
    // xyz translation, w scaleX
    b: vec4f,
    // x scaleY, y scaleZ, z frameMix, w spare
    c: vec4f,
    // xyz camera position, w normalized focal length
    d: vec4f,
    // material color
    e: vec4f,
    // x ambient, y rim, z fog strength, w dawn
    f: vec4f,
    // x travel; remaining lanes reserved
    g: vec4f,
};

@group(0) @binding(0) var<uniform> meshEnv: MeshEnv;

struct VOut {
    @builtin(position) pos: vec4f,
    @location(0) n: vec3f,
    @location(1) depth: f32,
    @location(2) localY: f32,
    @location(3) local: vec3f,
    @location(4) vcolor: vec3f,
};

fn meshRoadCenter(z: f32) -> f32 {
    return sin(z * 0.035) * 2.2 + sin(z * 0.011 + 1.7) * 1.4;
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
    let p = mix(pa, pb, meshEnv.c.z);
    // Rider and bike are authored with z as their forward/travel axis and x
    // as lateral width. Keep forward on world z, then add a small rigid roll
    // from the coming road bend and pedal pressure. The lean is intentionally
    // shared by rider, bike and crank so the mechanism stays registered.
    var basePos = vec3f(p.z, p.y, p.x);
    var baseNormal = vec3f(n.z, n.y, n.x);
    if (meshEnv.c.w > 0.5 && meshEnv.c.w < 2.5) {
        basePos = vec3f(p.x, p.y, p.z);
        baseNormal = n;
        let bendAhead = meshRoadCenter(meshEnv.g.x + 9.0) - meshRoadCenter(meshEnv.g.x + 3.8);
        let lean = clamp(bendAhead * 0.075, -0.105, 0.105) * (0.45 + meshEnv.a.w * 0.55)
            + sin(meshEnv.a.z * 5.3) * 0.010 * meshEnv.a.w;
        let cl = cos(lean);
        let sl = sin(lean);
        let pivot = 0.12;
        let py = basePos.y - pivot;
        basePos = vec3f(basePos.x * cl - py * sl, basePos.x * sl + py * cl + pivot, basePos.z);
        baseNormal = vec3f(baseNormal.x * cl - baseNormal.y * sl, baseNormal.x * sl + baseNormal.y * cl, baseNormal.z);
    }
    var world = basePos * vec3f(meshEnv.b.w, meshEnv.c.x, meshEnv.c.y) + meshEnv.b.xyz;
    if (meshEnv.c.w < 0.5) {
        // Instanced cloud copy transform: instA = xyz translation + x scale,
        // instB = yz scale in its first two lanes. This replaces thirty separate
        // uniform/draw pairs with one draw per cloud mesh family.
        world = vec3f(p.z, p.y, p.x) * vec3f(instA.w, instB.x, instB.y) + instA.xyz;
    } else if (meshEnv.c.w > 2.5 && meshEnv.c.w < 3.5) {
        // Camera-relative ribbon mesh: x/y are the rounded cross-section and
        // z is distance ahead. The centerline is evaluated in the shader, so
        // travel never requires vertex buffer updates.
        world = vec3f(
            p.x + meshRoadCenter(meshEnv.g.x + p.z),
            -1.30 + p.y,
            p.z,
        );
    } else if (meshEnv.c.w > 3.5) {
        // Gameplay objects are authored directly in world axes rather than
        // the GLB axis order used by the rider/bike/cloud meshes. Wisps spin
        // around their vertical axis in the vertex shader, so a handful of
        // visible crystals costs no script-side matrix work.
        var q = p;
        if (meshEnv.c.w < 4.5) {
            let a = meshEnv.a.z * 1.7 + instB.z;
            let ca = cos(a);
            let sa = sin(a);
            q = vec3f(p.x * ca - p.z * sa, p.y, p.x * sa + p.z * ca);
        }
        world = q * vec3f(instA.w, instB.x, instB.y) + instA.xyz;
    }
    let rel0 = world - meshEnv.d.xyz;
    // g.w carries a small chase-camera orbit angle. This is a camera orbit,
    // not a cheat rotation of the rider: the bike remains tangent to the road
    // while the lens sees a cinematic three-quarter rear view.
    let yaw = meshEnv.g.w;
    let cy = cos(yaw);
    let sy = sin(yaw);
    let rel = vec3f(rel0.x * cy - rel0.z * sy, rel0.y, rel0.x * sy + rel0.z * cy);
    let z = max(rel.z, 0.08);
    let aspect = meshEnv.a.x / max(meshEnv.a.y, 1.0);
    let focal = meshEnv.d.w;
    let clipX = (rel.x / z) * focal / aspect;
    // Matches the environment ray construction: camera pitch is a small
    // downward offset of 0.10 in normalized screen space.
    let clipY = (rel.y / z) * focal - 0.10;
    let depth01 = clamp(1.0 - exp(-z * 0.018), 0.02, 0.98);
    // meshEnv.g.yz compress the design-space world into the centered
    // responsive playfield. The sky remains full-bleed while the rider, road
    // and gameplay objects align with the validated HUD/input coordinate
    // contract on wide and portrait screens.
    o.pos = vec4f(clipX * meshEnv.g.y, clipY * meshEnv.g.z, depth01, 1.0);
    var nn = baseNormal;
    if (meshEnv.c.w > 2.5) {
        nn = n;
    }
    o.n = normalize(nn);
    o.depth = z;
    o.localY = p.y;
    o.local = p;
    if (meshEnv.c.w > 3.5 && meshEnv.c.w < 4.5) {
        o.vcolor = vec3f(instB.w, 0.0, 0.0);
    } else {
        o.vcolor = vc;
    }
    return o;
}

@fragment
fn fs_mesh(i: VOut) -> @location(0) vec4f {
    let n = normalize(i.n + vec3f(0.0001, 0.0002, 0.0003));
    let key = normalize(vec3f(-0.45, 0.62, 0.64));
    let rimDir = normalize(vec3f(0.55, 0.18, -0.82));
    let diff = max(dot(n, key), 0.0);
    let wrap = max(dot(n, key) * 0.5 + 0.5, 0.0);
    let rim = pow(max(dot(n, rimDir), 0.0), 2.2);
    var base = meshEnv.e.rgb;
    let mode = meshEnv.c.w;
    if (mode > 2.5 && mode < 3.5) {
        // Sculpted ribbon material roles derived from the cross-section. The
        // cream bevel and plum underside are what make the road read as a
        // floating object rather than an infinitely flat shader plane.
        let edge = abs(i.local.x);
        let top = vec3f(0.56, 0.485, 0.655);
        let cream = vec3f(1.00, 0.941, 0.80);
        let under = vec3f(0.576, 0.459, 0.749);
        base = top;
        if (i.local.y < -0.18) {
            base = under;
        } else if (edge > 1.32) {
            base = cream;
        }
        let pipe = smoothstep(0.045, 0.0, abs(edge - 1.25));
        base = mix(base, vec3f(0.608, 0.910, 0.859), pipe * (0.34 + meshEnv.a.w * 0.24));
        let dash = smoothstep(0.095, 0.0, abs(i.local.x)) * step(0.52, fract((i.depth + meshEnv.g.x) * 0.60));
        base = mix(base, vec3f(0.98, 0.68, 0.38), dash * 0.58);
        // Microtonal wear breaks the plastic uniformity without turning the
        // ribbon into noisy shader texture.
        let wear = sin(i.local.z * 2.71 + sin(i.local.x * 5.3) * 0.7) * sin(i.local.z * 0.37 + 1.9);
        base *= 0.985 + wear * 0.018;
        // Broad moving cloud shadows make the deck part of the weather system
        // instead of a detached conveyor. Two low-frequency waves interfere
        // enough to read as soft cloud cover while staying cheap and stable.
        let topMask = smoothstep(-0.20, -0.04, i.local.y);
        let seamWave = min(fract((i.local.z + meshEnv.g.x) * 0.125), 1.0 - fract((i.local.z + meshEnv.g.x) * 0.125)) * 8.0;
        let seam = (1.0 - smoothstep(0.045, 0.18, seamWave)) * topMask * (1.0 - smoothstep(1.18, 1.42, edge));
        base = mix(base, vec3f(0.58, 0.52, 0.76), clamp(seam * 0.30, 0.0, 0.30));
        let waveA = 1.0 - abs(fract((i.local.z + meshEnv.g.x * 0.72) * 0.035) * 2.0 - 1.0);
        let waveB = 1.0 - abs(fract((i.local.z - meshEnv.g.x * 0.31) * 0.021 + i.local.x * 0.06) * 2.0 - 1.0);
        let cloudShade = smoothstep(1.18, 1.86, waveA + waveB) * topMask;
        base *= 1.0 - cloudShade * 0.105;
        // Small pearl edge studs give the near foreground a readable craft
        // scale and make acceleration visible even when the clouds are far away.
        let studPeriod = 5.5;
        let studZ = (fract((i.local.z + meshEnv.g.x) / studPeriod) - 0.5) * studPeriod;
        let studX = abs(abs(i.local.x) - 1.18);
        let stud = (1.0 - smoothstep(0.060, 0.135, studX)) * (1.0 - smoothstep(0.24, 0.40, abs(studZ))) * topMask;
        let studColor = mix(vec3f(0.55, 0.95, 0.84), vec3f(1.0, 0.66, 0.32), step(0.0, i.local.x));
        base = mix(base, studColor, clamp(stud * 0.60, 0.0, 0.60));
        // Contact shadows at the two tyre stations. The cyclist is a side-on
        // focal object, so the wheelbase is lateral across the ribbon while the
        // chase depth remains fixed at heroZ. This small occlusion cue is what
        // keeps the tyres physically planted on the deck.
        let dzs = i.local.z - 3.8;
        let nearZ = exp(-dzs * dzs * 1.7);
        let axleBand = abs(abs(i.local.x) - 0.72);
        let tyreShadow = exp(-axleBand * axleBand * 18.0) * nearZ;
        let centerShadow = exp(-i.local.x * i.local.x * 2.2) * nearZ * 0.22;
        base *= 1.0 - clamp(tyreShadow * 0.22 + centerShadow, 0.0, 0.28);
        // Stroke lighting: the game passes flowNow, seconds since the last
        // stroke and the last grade on the material colour lanes, which the
        // ribbon material itself never used.
        let flowNow = meshEnv.e.r;
        let strokeAge = min(meshEnv.e.g, 9.0);
        let strokeGrade = meshEnv.e.b;
        let litLen = 6.0 + flowNow * 70.0;
        let lit = flowNow * (1.0 - smoothstep(litLen - 8.0, litLen, dzs));
        base += vec3f(1.0, 0.80, 0.42) * lit * 1.4 * clamp(pipe + dash, 0.0, 1.0);
        base += vec3f(1.0, 0.74, 0.36) * lit * 0.3 * smoothstep(1.28, 1.36, edge) * topMask;
        base = mix(base, vec3f(1.0, 0.90, 0.72), lit * 0.16 * topMask);
        let crest = flowNow * smoothstep(litLen - 10.0, litLen - 2.0, dzs) * (1.0 - smoothstep(litLen - 2.0, litLen, dzs));
        base += vec3f(1.0, 0.82, 0.50) * crest * 0.3 * topMask;
        if (strokeAge < 0.6 && strokeGrade > 0.5) {
            let rd = length(vec2f(i.local.x, i.local.z - 3.8));
            let rr = strokeAge * 14.0;
            let ring = (1.0 - smoothstep(0.0, 0.60, abs(rd - rr))) * (1.0 - strokeAge / 0.6);
            let ringCol = select(vec3f(0.62, 0.96, 0.86), vec3f(1.0, 0.86, 0.52), strokeGrade > 1.5);
            base += ringCol * ring * 0.85 * topMask;
        }
    } else if (mode > 0.5 && mode < 1.5) {
        // The generated rider is a single untextured mesh. Vertical material
        // zoning restores the cyclist read without pretending it is texture
        // detail: dark indigo leggings, coral jersey, porcelain helmet cap.
        let helmet = smoothstep(0.43, 0.58, i.localY);
        let torso = smoothstep(-0.08, 0.10, i.localY) * (1.0 - smoothstep(0.42, 0.58, i.localY));
        let legs = 1.0 - smoothstep(-0.08, 0.10, i.localY);
        // Real sampled Meshy atlas colors carry skin, jersey, shorts and shoe
        // separation. Keep a subtle cool shadow floor so unlit creases do not
        // collapse to black, but do not overwrite the asset's authored design.
        base = max(i.vcolor, vec3f(0.055, 0.07, 0.12));
        // Bare legs read as skin under the rider's own palette; recolour
        // skin-toned lower-body vertices into dark indigo tights.
        if (i.localY < 0.16 && i.vcolor.r > i.vcolor.g * 1.12 && i.vcolor.g > i.vcolor.b * 1.05 && i.vcolor.r > 0.35) {
            base = vec3f(0.10, 0.12, 0.26);
        }
    } else if (mode > 3.5 && mode < 4.5) {
        // Flow wisp crystal: warm amber facets with a pale core. The crystal
        // is deliberately emissive-leaning even before bloom/post processing.
        let vertical = clamp(i.local.y * 0.5 + 0.5, 0.0, 1.0);
        let kind = i.vcolor.x;
        var warm = mix(vec3f(1.0, 0.48, 0.10), vec3f(1.0, 0.92, 0.48), vertical);
        if (kind > 2.5) {
            // Windborne seed motes: pearl-blue and deliberately dimmer than
            // collectible wisps, so they create depth without reading as rewards.
            warm = mix(vec3f(0.42, 0.68, 0.82), vec3f(0.92, 0.96, 0.90), vertical) * 0.72;
        } else if (kind > 0.5) {
            // Roadside guide lights are small emissive navigation furniture:
            // mint on one edge, warm pearl on the other, with a vertical hot
            // core intended to feed the bloom chain.
            let mint = mix(vec3f(0.12, 0.72, 0.58), vec3f(0.72, 1.0, 0.88), vertical);
            let pearl = mix(vec3f(0.92, 0.48, 0.20), vec3f(1.0, 0.88, 0.58), vertical);
            warm = mix(mint, pearl, step(1.5, kind));
        }
        base = warm;
        base += vec3f(0.24, 0.12, 0.02) * pow(max(dot(n, key), 0.0), 2.0);
    } else if (mode > 5.5) {
        // Floating citadel: baked per-vertex architectural colors. Gold window
        // texels receive a small authored emissive lift so the selective bloom
        // chain can pick out inhabited lights without brightening the rider.
        base = max(i.vcolor, vec3f(0.08, 0.10, 0.18));
        let windowGold = max(0.0, base.r * 0.9 + base.g * 0.35 - base.b * 0.75);
        base += vec3f(0.65, 0.28, 0.04) * windowGold * (0.28 + meshEnv.f.w * 0.42);
    } else if (mode > 4.5) {
        // Cadence gate: mint ceramic outside, dawn-gold interior heat when
        // the rider is holding the target band. Height bands keep the uprights
        // and crown legible at gameplay scale.
        let height01 = clamp(i.local.y / 2.1, 0.0, 1.0);
        base = mix(meshEnv.e.rgb, vec3f(1.0, 0.76, 0.34), smoothstep(0.52, 1.0, height01) * 0.42);
        base += vec3f(0.05, 0.32, 0.28) * pow(max(dot(n, rimDir), 0.0), 1.7) * 0.45;
    } else if (mode > 1.5 && mode < 2.5) {
        base = max(i.vcolor, vec3f(0.025, 0.035, 0.055));
        // Wheel tyres are geometry near circular rails in the bike's yz side
        // plane; keep spokes/frame mint but ground the silhouette with dark
        // cream-rimmed tyres.
        let zc = abs(i.local.z) - 0.58;
        let wheelR = length(vec2f(zc, i.local.y));
        let tyre = smoothstep(0.30, 0.34, wheelR) * (1.0 - smoothstep(0.43, 0.48, wheelR));
        base = mix(base, vec3f(0.055, 0.10, 0.16), clamp(tyre * 1.25, 0.0, 1.0));
        // The animated crank/pedal subset stays within a bottom-bracket-sized
        // radial volume. Give it dark metal/coral materiality so the mechanism
        // reads as machinery rather than extra mint frame tubing.
        let crankR = length(vec2f(i.local.z - 0.086, i.local.y + 0.098));
        let crankSide = smoothstep(0.025, 0.045, abs(i.local.x));
        let crankZone = (1.0 - smoothstep(0.20, 0.23, crankR)) * crankSide;
        base = mix(base, vec3f(0.035, 0.065, 0.11), clamp(crankZone * 1.15, 0.0, 0.90));
        let pedalZone = crankZone * smoothstep(0.10, 0.16, abs(i.local.x));
        base = mix(base, vec3f(0.86, 0.25, 0.18), clamp(pedalZone * 0.60, 0.0, 0.60));
    }
    var col = base * (meshEnv.f.x + diff * 0.58 + wrap * 0.24);
    col += vec3f(0.16, 0.78, 0.64) * rim * meshEnv.f.y * (0.45 + meshEnv.a.w * 0.55);
    col += vec3f(1.0, 0.66, 0.34) * pow(max(n.y, 0.0), 2.0) * (0.06 + meshEnv.f.w * 0.10);
    // Shared aerial perspective. Solid metaball clouds sitting far behind the
    // rider melt into the same lavender atmosphere as the shader sky.
    let nightFog = vec3f(0.16, 0.23, 0.42);
    let dawnFog = vec3f(0.96, 0.67, 0.50);
    let fogColor = mix(nightFog, dawnFog, meshEnv.f.w * 0.58);
    let fogAmount = (1.0 - exp(-i.depth * 0.018)) * meshEnv.f.z;
    col = mix(col, fogColor, clamp(fogAmount, 0.0, 0.82));
    return vec4f(col, meshEnv.e.a);
}
