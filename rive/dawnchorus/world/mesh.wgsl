// Dawn Chorus sky meshes: instanced metaball clouds, floating citadels and
// windborne seed motes. One vertex path remains: every drawable is an
// instanced mesh copy placed by the script. No rider, road or orbit camera.

struct MeshEnv {
    // xy resolution, z time, w effort (unused, kept 0)
    a: vec4f,
    // xyz translation, w scaleX
    b: vec4f,
    // x scaleY, y scaleZ, z frameMix, w mode
    c: vec4f,
    // xyz camera position, w normalized focal length
    d: vec4f,
    // material color
    e: vec4f,
    // x ambient, y rim, z fog strength, w dawn
    f: vec4f,
    // x travel; yz ndc scale (kept 1); w reserved
    g: vec4f,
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
    let p = mix(pa, pb, meshEnv.c.z);
    // Every drawable is an instanced copy: instA = xyz translation + x scale,
    // instB = yz scale in its first two lanes, a phase in z, a variant in w.
    var basePos = vec3f(p.z, p.y, p.x);
    var baseNormal = vec3f(n.z, n.y, n.x);
    var world = vec3f(0.0);
    if (meshEnv.c.w > 3.5) {
        // Motes and citadels are authored directly in world axes rather than
        // the GLB axis order used by the cloud meshes. Motes spin around
        // their vertical axis in the vertex shader.
        var q = p;
        if (meshEnv.c.w < 4.5) {
            let a = meshEnv.a.z * 1.7 + instB.z;
            let ca = cos(a);
            let sa = sin(a);
            q = vec3f(p.x * ca - p.z * sa, p.y, p.x * sa + p.z * ca);
        }
        world = q * vec3f(instA.w, instB.x, instB.y) + instA.xyz;
        baseNormal = n;
    } else {
        world = basePos * vec3f(instA.w, instB.x, instB.y) + instA.xyz;
    }
    let rel = world - meshEnv.d.xyz;
    let z = max(rel.z, 0.08);
    let aspect = meshEnv.a.x / max(meshEnv.a.y, 1.0);
    let focal = meshEnv.d.w;
    let clipX = (rel.x / z) * focal / aspect;
    // Matches the environment ray construction: PITCH puts the horizon at
    // screen height 0.40.
    let clipY = (rel.y / z) * focal - PITCH;
    let depth01 = clamp(1.0 - exp(-z * 0.018), 0.02, 0.98);
    o.pos = vec4f(clipX * meshEnv.g.y, clipY * meshEnv.g.z, depth01, 1.0);
    o.n = normalize(baseNormal);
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
    if (mode > 3.5 && mode < 4.5) {
        // Windborne seed motes: pearl-blue, deliberately dimmer than a
        // collectible, so they create depth without reading as rewards.
        let vertical = clamp(i.local.y * 0.5 + 0.5, 0.0, 1.0);
        var warm = mix(vec3f(1.0, 0.48, 0.10), vec3f(1.0, 0.92, 0.48), vertical);
        let kind = i.vcolor.x;
        if (kind > 2.5) {
            warm = mix(vec3f(0.42, 0.68, 0.82), vec3f(0.92, 0.96, 0.90), vertical) * 0.72;
        }
        base = warm;
        base += vec3f(0.24, 0.12, 0.02) * pow(max(dot(n, key), 0.0), 2.0);
    } else if (mode > 5.5) {
        // Floating citadel: baked per-vertex architectural colors. Gold window
        // texels receive a small authored emissive lift so the selective bloom
        // chain can pick out inhabited lights.
        base = max(i.vcolor, vec3f(0.08, 0.10, 0.18));
        let windowGold = max(0.0, base.r * 0.9 + base.g * 0.35 - base.b * 0.75);
        base += vec3f(0.65, 0.28, 0.04) * windowGold * (0.28 + meshEnv.f.w * 0.42);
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
