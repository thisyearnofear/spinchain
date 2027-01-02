// Enchanted Garden prototype environment: one continuous sky, lagoon and
// atmosphere pass behind the dimensional geometry. The camera/projection
// constants match gardenmesh.wgsl, so the water is solved as a real plane
// instead of being a decorative screen-space stripe.

struct Env {
    // x time, y travel, z hit intensity, w dawn
    a: vec4f,
    // x width px, y height px, z aspect, w focalScale
    b: vec4f,
    // x beatPhase, y route, z finale, w whaleWake
    c: vec4f,
    d: vec4f,
    e: vec4f,
    f: vec4f,
};

@group(0) @binding(0) var<uniform> env: Env;

const PITCH: f32 = -0.20;
const WATER_Y: f32 = -5.03;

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

fn pigment(v: f32, steps: f32) -> f32 {
    let x = clamp(v, 0.0, 1.0) * steps;
    return (floor(x) + smoothstep(0.28, 0.72, fract(x))) / steps;
}

fn skyColor(uv: vec2f, aspect: f32, time: f32) -> vec3f {
    let x = (uv.x * 2.0 - 1.0) * aspect;
    let y = 1.0 - uv.y * 2.0;
    // Weathered teal overhead, ivory at the sunlit band, apricot at the horizon.
    var col = mix(vec3f(0.12, 0.34, 0.35), vec3f(0.93, 0.83, 0.59), smoothstep(-0.35, 0.28, y));
    col = mix(col, vec3f(1.0, 0.58, 0.32), smoothstep(0.08, 0.43, y) * 0.66);
    // Low warm sun to the right. Its halo is broad enough to light the whole scene.
    let sun = vec2f(0.58 * aspect, 0.05);
    let d = vec2f(x, y) - sun;
    let r = length(d * vec2f(0.82, 1.25));
    col += vec3f(1.0, 0.74, 0.36) * exp(-r * 3.2) * 0.42;
    col += vec3f(1.0, 0.90, 0.62) * exp(-r * 11.0) * 0.52;
    col = mix(col, vec3f(1.0, 0.94, 0.72), (1.0 - smoothstep(0.030, 0.047, r)) * 0.94);
    // Long directional cloud/gouache marks, warped but coherent.
    for (var j = 0; j < 3; j++) {
        let k = f32(j);
        let yy = y + 0.10 + k * 0.10;
        let pos = vec2f(x * (1.4 + k * 0.4) + time * (0.008 + k * 0.004), yy * (5.2 - k * 0.6));
        let warp = fbm(pos * 0.7 + vec2f(k * 9.1, 0.0));
        let cl = fbm(pos + vec2f(warp * 0.9, warp * 0.35));
        let band = smoothstep(-0.68 + k * 0.10, -0.26 + k * 0.08, y) * (1.0 - smoothstep(0.16, 0.42, y));
        let body = smoothstep(0.47, 0.56, cl) * band;
        var cc = mix(vec3f(0.18, 0.40, 0.42), vec3f(0.96, 0.75, 0.52), pigment(cl, 3.0) * 0.5 + exp(-r * 1.7) * 0.5);
        cc += vec3f(1.0, 0.86, 0.58) * smoothstep(0.52, 0.56, cl) * (1.0 - smoothstep(0.57, 0.62, cl)) * 0.32;
        col = mix(col, cc, body * 0.45);
    }
    // Three atmospheric ridge lines with seeded irregular profiles. The farthest
    // is almost sky; the nearest carries a blue forest edge.
    for (var j = 0; j < 3; j++) {
        let k = f32(j);
        let qx = x * (0.52 + k * 0.16) + k * 8.3;
        var ridge = -0.02 + k * 0.055;
        ridge += (noise(vec2f(qx * 2.1, k * 7.0)) - 0.5) * (0.11 - k * 0.022);
        ridge += (noise(vec2f(qx * 6.7, k * 13.0)) - 0.5) * (0.045 - k * 0.009);
        let m = 1.0 - smoothstep(ridge - 0.006, ridge + 0.006, y);
        var rc = mix(vec3f(0.54, 0.61, 0.68), vec3f(0.12, 0.28, 0.33), k / 2.0);
        rc = mix(rc, vec3f(1.0, 0.66, 0.43), exp(-r * 1.6) * (0.28 - k * 0.06));
        col = mix(col, rc, m * (0.30 + k * 0.20));
        // Tiny planted cypress texture on the nearest ridge.
        if (j == 2) {
            let cell = floor(vec2f(x * 34.0, y * 80.0));
            let h = hash(cell);
            if (h > 0.62) {
                let fy = fract(y * 80.0);
                let spike = (1.0 - smoothstep(0.0, 0.8, abs(fy - 0.52) * 2.0)) * m;
                col = mix(col, vec3f(0.035, 0.16, 0.17), spike * 0.16);
            }
        }
    }
    return col;
}

fn waterColor(uv: vec2f, aspect: f32, focal: f32, time: f32, travel: f32) -> vec4f {
    let sx = uv.x * 2.0 - 1.0;
    let sy = 1.0 - uv.y * 2.0;
    let denom = sy + PITCH;
    if (denom >= -0.0005) {
        return vec4f(0.0);
    }
    let z = WATER_Y * focal / denom;
    if (z <= 0.0 || z > 130.0) {
        return vec4f(0.0);
    }
    let x = sx * aspect * z / focal;
    // Real xz ripple field. Several low-frequency waves bend the reflection,
    // then fine chop breaks it into brush marks.
    let w1 = noise(vec2f(x * 0.32 + time * 0.05, z * 0.18 - time * 0.035));
    let w2 = noise(vec2f(x * 1.15 - time * 0.08, z * 0.65 + time * 0.04));
    let chop = noise(vec2f(x * 5.2 + w1 * 2.2, z * 2.8 - time * 0.11));
    let depthFade = smoothstep(3.0, 78.0, z);
    var col = mix(vec3f(0.055, 0.26, 0.24), vec3f(0.20, 0.55, 0.42), 0.30 + 0.34 * w1);
    col = mix(col, vec3f(0.025, 0.13, 0.15), depthFade * 0.48);
    // Broad reflected sky bands.
    col += vec3f(0.12, 0.34, 0.31) * pigment(w1 + chop * 0.14, 4.0) * 0.42;
    // Sunlight lane, bending with the ripples and narrowing into the distance.
    let laneX = 0.13 * z + (w1 - 0.5) * (1.2 + z * 0.025);
    let lane = exp(-abs(x - laneX) / (0.45 + z * 0.032));
    col += vec3f(1.0, 0.68, 0.28) * lane * (0.16 + 0.42 * chop) * (1.0 - depthFade * 0.35);
    // Broken horizontal strokes: a second lateral mask keeps them sparse,
    // so the lagoon no longer carries one continuous machined stripe texture.
    let strokeMask = smoothstep(0.38, 0.72, noise(vec2f(x * 0.74 - w1 * 1.8, z * 0.31)));
    let streak = smoothstep(0.60, 0.84, noise(vec2f(x * 2.4 + w2, z * 13.0))) * strokeMask;
    col += vec3f(0.48, 0.86, 0.67) * streak * 0.070 * (1.0 - depthFade * 0.35);
    // Broad, soft reflections of the overhanging garden. These are deliberately
    // large and slow-moving compared with the surface chop.
    let bankSide = smoothstep(1.25, 2.8, abs(x));
    let leafReflection = smoothstep(0.42, 0.78, noise(vec2f(x * 0.52 + w1 * 0.7, z * 0.24 - time * 0.018)));
    col = mix(col, vec3f(0.025, 0.18, 0.14), leafReflection * bankSide * 0.20 * (1.0 - depthFade * 0.25));
    // Dark vertical reflections beneath the near trunks, wobbling as vertical
    // smears rather than repeating horizontal lines.
    let trunkSmear = smoothstep(0.66, 0.92, noise(vec2f(x * 1.55 + w2 * 0.4, z * 0.18)));
    col = mix(col, vec3f(0.018, 0.075, 0.085), trunkSmear * bankSide * 0.15 * (1.0 - depthFade * 0.45));
    // Viaduct reflection: broken warm vertical stripes on the right.
    let side = smoothstep(2.0, 6.0, x) * smoothstep(24.0, 36.0, z) * (1.0 - smoothstep(54.0, 72.0, z));
    let stripe = smoothstep(0.72, 0.94, noise(vec2f(x * 3.8, z * 0.42 + w1)));
    col += vec3f(0.70, 0.55, 0.25) * stripe * side * 0.12;
    // Distance melts into the apricot atmosphere.
    let fog = 1.0 - exp(-z * 0.018);
    col = mix(col, vec3f(0.72, 0.49, 0.38), fog * 0.42);
    return vec4f(col, 1.0);
}

@fragment
fn fs_main(o: Out) -> @location(0) vec4f {
    let aspect = max(env.b.z, 0.2);
    let focal = 1.28 * max(env.b.w, 0.5);
    var col = skyColor(o.uv, aspect, env.a.x);
    let water = waterColor(o.uv, aspect, focal, env.a.x, env.a.y);
    if (water.a > 0.5) {
        col = water.rgb;
    }
    // Fireflies/motes suspended over the banks, sparse and warm.
    let p = vec2f(o.uv.x * aspect * 38.0, o.uv.y * 46.0);
    let cell = floor(p);
    let h = hash(cell);
    if (h > 0.988 && o.uv.y > 0.43 && o.uv.y < 0.90) {
        let f = fract(p) - vec2f(0.5);
        let glow = exp(-dot(f, f) * 42.0) * (0.5 + 0.5 * sin(env.a.x * 2.0 + h * 80.0));
        col += vec3f(1.0, 0.65, 0.22) * glow * 0.65;
    }
    return vec4f(col, 1.0);
}
