// Cloudway selective-emission post process.
// The scene renders once into an offscreen color texture. A half-resolution
// horizontal bright pass and vertical blur feed a final cinematic composite:
// bloom, speed-reactive lensing, split-tone grading, vignette and grain.

struct PostEnv {
    // x time, y travel, z effort, w dawn
    a: vec4f,
    // x width px, y height px, z aspect, w focalScale
    b: vec4f,
};

@group(0) @binding(0) var<uniform> postEnv: PostEnv;
@group(0) @binding(1) var inputTex: texture_2d<f32>;
@group(0) @binding(2) var inputSampler: sampler;
@group(0) @binding(3) var bloomTex: texture_2d<f32>;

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

fn hash12(p: vec2f) -> f32 {
    var q = fract(p * vec2f(123.34, 345.45));
    q += dot(q, q + vec2f(34.345, 23.17));
    return fract(q.x * q.y);
}

fn texUv(uv: vec2f) -> vec2f {
    // GPUCanvas backing textures already use framebuffer orientation here;
    // unlike the legacy vector overlay, sampling must not flip the world.
    return uv;
}

fn emissiveScene(c: vec4f) -> vec3f {
    let lum = dot(c.rgb, vec3f(0.2126, 0.7152, 0.0722));
    // Chromatic opponent masks are the selective emission channel. Gold needs
    // red+green dominance over blue; mint needs green+blue dominance over red.
    // The lilac ribbon and white-blue clouds fail both tests, so only authored
    // lights, sun heat and gate/wisp cores feed bloom.
    let gold = max(0.0, c.r * 0.78 + c.g * 0.48 - c.b * 0.88 - 0.10);
    let mint = max(0.0, c.g * 0.72 + c.b * 0.58 - c.r * 0.82 - 0.09);
    let spectral = clamp(gold * 1.15 + mint * 0.88, 0.0, 1.35);
    let core = smoothstep(0.16, 0.48, spectral) * smoothstep(0.24, 0.56, lum + spectral * 0.20);
    return c.rgb * spectral * core * 1.25;
}

@fragment
fn bright_h(o: Out) -> @location(0) vec4f {
    let uv = texUv(o.uv);
    let dims = vec2f(textureDimensions(inputTex));
    let px = 1.0 / max(dims.x, 1.0);
    var total = vec3f(0.0);
    var weightSum = 0.0;
    for (var i = -2; i <= 2; i++) {
        let fi = f32(i);
        let w = 1.0 - abs(fi) / 3.0;
        let c = textureSample(inputTex, inputSampler, uv + vec2f(fi * px * 2.05, 0.0));
        total += emissiveScene(c) * w;
        weightSum += w;
    }
    let gain = 0.90 + clamp(postEnv.a.z, 0.0, 1.0) * 0.10 + clamp(postEnv.a.w, 0.0, 1.0) * 0.12;
    return vec4f((total / max(weightSum, 0.001)) * gain, 1.0);
}

@fragment
fn blur_v(o: Out) -> @location(0) vec4f {
    let uv = texUv(o.uv);
    let dims = vec2f(textureDimensions(inputTex));
    let py = 1.0 / max(dims.y, 1.0);
    var total = vec3f(0.0);
    var weightSum = 0.0;
    for (var i = -2; i <= 2; i++) {
        let fi = f32(i);
        let w = 1.0 - abs(fi) / 3.0;
        total += textureSample(inputTex, inputSampler, uv + vec2f(0.0, fi * py * 2.15)).rgb * w;
        weightSum += w;
    }
    let gain = 1.0 + clamp(postEnv.a.w, 0.0, 1.0) * 0.05;
    return vec4f((total / max(weightSum, 0.001)) * gain, 1.0);
}

@fragment
fn composite(o: Out) -> @location(0) vec4f {
    let time = postEnv.a.x;
    let travel = postEnv.a.y;
    let effort = clamp(postEnv.a.z, 0.0, 1.0);
    let dawn = clamp(postEnv.a.w, 0.0, 1.0);
    // postEnv.b.w now carries focalScale, not fatigue; fatigue is gone.
    let fatigue = 0.0;
    let aspect = max(postEnv.b.z, 0.5);
    let uv0 = texUv(o.uv);

    // A restrained rider-locked speed lens. The distortion center sits near
    // the rider rather than the screen center; edges widen with effort while
    // the focal figure stays stable. This is the post-pass analogue of the
    // scroll/dolly-zoom research: a few percent only, never a novelty warp.
    let center = vec2f(0.50, 0.57);
    let delta = uv0 - center;
    let arDelta = delta * vec2f(aspect, 1.0);
    let r2 = dot(arDelta, arDelta);
    let lens = effort * effort * 0.022 + dawn * 0.006;
    let sceneUv = center + delta * (1.0 + lens * r2);

    let scene = textureSample(inputTex, inputSampler, sceneUv).rgb;
    let bloom = textureSample(bloomTex, inputSampler, sceneUv).rgb;
    var col = scene + bloom * (0.26 + effort * 0.12 + dawn * 0.14);

    // Hue-preserving soft shoulder above a 0.82 knee: bloom-added highlights
    // roll off instead of clipping to a white void on the rgba8unorm target.
    let knee = 0.82;
    let peak = max(col.r, max(col.g, col.b));
    if (peak > knee) {
        col *= (knee + (1.0 - knee) * (1.0 - exp(-(peak - knee) / (1.0 - knee)))) / peak;
    }

    // Compact filmic curve: compress highlights without crushing the pastel
    // cloud separation, then split-tone cool night shadows toward warm dawn.
    col = col / (vec3f(1.0) + col * 0.115);
    let lum = dot(col, vec3f(0.2126, 0.7152, 0.0722));
    let shadow = 1.0 - smoothstep(0.12, 0.62, lum);
    col *= mix(vec3f(0.91, 0.97, 1.08), vec3f(1.06, 0.995, 0.90), dawn * 0.62);
    col += vec3f(0.018, 0.035, 0.075) * shadow * (1.0 - dawn) * 0.16;

    // Directional fatigue vignette and a very small animated grain. Grain is
    // luminance-only so it breaks banding without introducing color noise.
    let edge = uv0 - vec2f(0.5, 0.53);
    let rr = dot(edge * vec2f(aspect * 0.82, 1.05), edge * vec2f(aspect * 0.82, 1.05));
    col *= 1.0 - smoothstep(0.34, 1.08, rr) * (0.19 + fatigue * 0.12);
    let grain = hash12(o.uv * postEnv.b.xy + vec2f(time * 31.0 + travel, -time * 17.0)) - 0.5;
    col += vec3f(grain * 0.010);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}
