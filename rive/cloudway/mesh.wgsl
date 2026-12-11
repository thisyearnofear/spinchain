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
    // The baked cyclist uses GLB z as its screen/world lateral axis and x as
    // forward depth. Keep that mapping here; organic clouds are sufficiently
    // radially symmetric that the same swizzle is harmless.
    var world = vec3f(p.z, p.y, p.x) * vec3f(meshEnv.b.w, meshEnv.c.x, meshEnv.c.y) + meshEnv.b.xyz;
    if (meshEnv.c.w < 0.5) {
        // Instanced cloud copy transform: instA = xyz translation + x scale,
        // instB = yz scale in its first two lanes. This replaces thirty separate
        // uniform/draw pairs with one draw per cloud mesh family.
        world = vec3f(p.z, p.y, p.x) * vec3f(instA.w, instB.x, instB.y) + instA.xyz;
    } else if (meshEnv.c.w > 2.5) {
        // Camera-relative ribbon mesh: x/y are the rounded cross-section and
        // z is distance ahead. The centerline is evaluated in the shader, so
        // travel never requires vertex buffer updates.
        world = vec3f(
            p.x + meshRoadCenter(meshEnv.g.x + p.z),
            -1.30 + p.y,
            p.z,
        );
    }
    let rel = world - meshEnv.d.xyz;
    let z = max(rel.z, 0.08);
    let aspect = meshEnv.a.x / max(meshEnv.a.y, 1.0);
    let focal = meshEnv.d.w;
    let clipX = (rel.x / z) * focal / aspect;
    // Matches the environment ray construction: camera pitch is a small
    // downward offset of 0.10 in normalized screen space.
    let clipY = (rel.y / z) * focal - 0.10;
    let depth01 = clamp(1.0 - exp(-z * 0.018), 0.02, 0.98);
    o.pos = vec4f(clipX, clipY, depth01, 1.0);
    var nn = vec3f(n.z, n.y, n.x);
    if (meshEnv.c.w > 2.5) {
        nn = n;
    }
    o.n = normalize(nn);
    o.depth = z;
    o.localY = p.y;
    o.local = p;
    o.vcolor = vc;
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
    if (mode > 2.5) {
        // Sculpted ribbon material roles derived from the cross-section. The
        // cream bevel and plum underside are what make the road read as a
        // floating object rather than an infinitely flat shader plane.
        let edge = abs(i.local.x);
        let top = vec3f(0.86, 0.776, 0.949);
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
        let dash = smoothstep(0.045, 0.0, abs(i.local.x)) * step(0.58, fract((i.depth + meshEnv.g.x) * 0.60));
        base = mix(base, vec3f(0.96, 0.70, 0.43), dash * 0.28);
        // Microtonal wear breaks the plastic uniformity without turning the
        // ribbon into noisy shader texture.
        let wear = sin(i.local.z * 2.71 + sin(i.local.x * 5.3) * 0.7) * sin(i.local.z * 0.37 + 1.9);
        base *= 0.985 + wear * 0.018;
        // Broad moving cloud shadows make the deck part of the weather system
        // instead of a detached conveyor. Two low-frequency waves interfere
        // enough to read as soft cloud cover while staying cheap and stable.
        let topMask = smoothstep(-0.20, -0.04, i.local.y);
        let waveA = 1.0 - abs(fract((i.local.z + meshEnv.g.x * 0.72) * 0.035) * 2.0 - 1.0);
        let waveB = 1.0 - abs(fract((i.local.z - meshEnv.g.x * 0.31) * 0.021 + i.local.x * 0.06) * 2.0 - 1.0);
        let cloudShade = smoothstep(1.18, 1.86, waveA + waveB) * topMask;
        base *= 1.0 - cloudShade * 0.075;
        // Small pearl edge studs give the near foreground a readable craft
        // scale and make acceleration visible even when the clouds are far away.
        let studPeriod = 5.5;
        let studZ = (fract((i.local.z + meshEnv.g.x) / studPeriod) - 0.5) * studPeriod;
        let studX = abs(abs(i.local.x) - 1.18);
        let stud = (1.0 - smoothstep(0.045, 0.105, studX)) * (1.0 - smoothstep(0.20, 0.34, abs(studZ))) * topMask;
        let studColor = mix(vec3f(0.55, 0.95, 0.84), vec3f(1.0, 0.66, 0.32), step(0.0, i.local.x));
        base = mix(base, studColor, clamp(stud * 0.48, 0.0, 0.48));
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
    } else if (mode > 1.5) {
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
