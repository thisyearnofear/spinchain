// Flowstate unified post-process — samples the vector scene as a texture,
// extracts emissive color for a separable bloom pass, then composites the
// scene over a procedural lit sky. This is the architectural shift from flat
// layered vector art toward the modern Rive GPU Canvas pipeline.

struct VertexOutput {
    @builtin(position) position: vec4<f32>,
    @location(0) uv: vec2<f32>,
}

struct Uniforms {
    // x seconds, y dawn, z flow, w effort
    ride: vec4<f32>,
    // x travel, y aspect, z catalyst pulse, w offscreen resolution scale
    world: vec4<f32>,
}

@group(0) @binding(0)
var<uniform> uniforms: Uniforms;
@group(0) @binding(1)
var inputTex: texture_2d<f32>;
@group(0) @binding(2)
var inputSampler: sampler;
@group(0) @binding(3)
var bloomTex: texture_2d<f32>;

@vertex
fn vs_main(@builtin(vertex_index) vertexIndex: u32) -> VertexOutput {
    var pos = array<vec2<f32>, 3>(
        vec2<f32>(-1.0, -1.0),
        vec2<f32>(3.0, -1.0),
        vec2<f32>(-1.0, 3.0),
    );
    let p = pos[vertexIndex];
    var out: VertexOutput;
    out.position = vec4<f32>(p, 0.0, 1.0);
    out.uv = p * 0.5 + vec2<f32>(0.5, 0.5);
    return out;
}

fn hash21(p: vec2<f32>) -> f32 {
    var q = fract(p * vec2<f32>(234.34, 435.345));
    q += dot(q, q + vec2<f32>(34.23, 23.17));
    return fract(q.x * q.y);
}

fn noise(p: vec2<f32>) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (vec2<f32>(3.0, 3.0) - 2.0 * f);
    let a = hash21(i);
    let b = hash21(i + vec2<f32>(1.0, 0.0));
    let c = hash21(i + vec2<f32>(0.0, 1.0));
    let d = hash21(i + vec2<f32>(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

fn fbm(p0: vec2<f32>) -> f32 {
    var p = p0;
    var total = 0.0;
    var amp = 0.52;
    for (var i = 0; i < 5; i = i + 1) {
        total += noise(p) * amp;
        p = mat2x2<f32>(1.72, 1.09, -1.09, 1.72) * p + vec2<f32>(11.7, 4.3);
        amp *= 0.48;
    }
    return total;
}

fn cloudMass(p: vec2<f32>, scale: f32, drift: f32, stretch: f32) -> f32 {
    let q = vec2<f32>(p.x * scale + drift, p.y * scale * stretch);
    let warp = vec2<f32>(
        fbm(q * 0.72 + vec2<f32>(drift * 0.017, 3.1)),
        fbm(q * 0.72 + vec2<f32>(8.4, -drift * 0.011))
    );
    return fbm(q + (warp - vec2<f32>(0.5, 0.5)) * 1.15);
}

fn emissiveScene(c: vec4<f32>) -> vec3<f32> {
    let lum = dot(c.rgb, vec3<f32>(0.2126, 0.7152, 0.0722));
    let chroma = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
    // Gold wisps/lanterns and mint gates are favored over broad pastel cloud
    // brightness, so bloom reads as emitted light rather than milkiness.
    let warm = max(0.0, c.r * 0.9 + c.g * 0.35 - c.b * 0.28);
    let mint = max(0.0, c.g * 0.72 + c.b * 0.46 - c.r * 0.22);
    let spectral = clamp(warm * 1.15 + mint * 0.7, 0.0, 1.4);
    let threshold = smoothstep(0.34, 0.82, lum + chroma * 0.22 + spectral * 0.18);
    return c.rgb * threshold * spectral * c.a;
}

@fragment
fn blur_h(in: VertexOutput) -> @location(0) vec4<f32> {
    let dims = vec2<f32>(textureDimensions(inputTex));
    let px = 1.0 / max(dims.x, 1.0);
    let texUv = vec2<f32>(in.uv.x, 1.0 - in.uv.y);
    var total = vec3<f32>(0.0, 0.0, 0.0);
    var weightSum = 0.0;
    let resScale = max(uniforms.world.w, 0.5);
    for (var i = -5; i <= 5; i = i + 1) {
        let fi = f32(i);
        let w = 1.0 - abs(fi) / 6.0;
        let c = textureSample(inputTex, inputSampler, texUv + vec2<f32>(fi * px * 1.35 * resScale, 0.0));
        total += emissiveScene(c) * w;
        weightSum += w;
    }
    return vec4<f32>(total / max(weightSum, 0.001), 1.0);
}

@fragment
fn composite(in: VertexOutput) -> @location(0) vec4<f32> {
    let time = uniforms.ride.x;
    let dawn = clamp(uniforms.ride.y, 0.0, 1.0);
    let flow = clamp(uniforms.ride.z, 0.0, 1.0);
    let effort = clamp(uniforms.ride.w, 0.0, 1.0);
    let travel = uniforms.world.x;
    let aspect = max(uniforms.world.y, 0.5);
    let catalyst = clamp(uniforms.world.z, 0.0, 1.0);
    let uv = in.uv;
    let p = vec2<f32>((uv.x - 0.5) * aspect, uv.y);

    // Painterly atmosphere, adapted from the original overlay shader but now
    // truly behind the sampled vector scene rather than floating above it.
    let zenithNight = vec3<f32>(0.055, 0.12, 0.30);
    let zenithDay = vec3<f32>(0.38, 0.70, 0.96);
    let horizonNight = vec3<f32>(0.21, 0.29, 0.50);
    let horizonDay = vec3<f32>(1.0, 0.88, 0.76);
    let nadirNight = vec3<f32>(0.13, 0.13, 0.30);
    let nadirDay = vec3<f32>(0.77, 0.70, 0.92);
    let up = clamp(uv.y, 0.0, 1.0);
    let skyTop = mix(zenithNight, zenithDay, dawn * 0.9 + flow * 0.1);
    let skyHorizon = mix(horizonNight, horizonDay, dawn);
    let skyNadir = mix(nadirNight, nadirDay, dawn);
    var sky = mix(skyHorizon, skyTop, pow(clamp((up - 0.18) / 0.80, 0.0, 1.0), 0.64));
    sky = mix(skyNadir, sky, smoothstep(0.0, 0.27, up));

    let sunPos = vec2<f32>(0.72, 0.38 + dawn * 0.22);
    let sunDelta = vec2<f32>((uv.x - sunPos.x) * aspect, uv.y - sunPos.y);
    let sd = length(sunDelta);
    let disc = exp(-sd * sd * 900.0);
    let halo = exp(-sd * 4.2) * (0.16 + dawn * 0.44);
    let rayAngle = atan2(sunDelta.y, sunDelta.x);
    let rays = pow(max(0.0, cos(rayAngle * 10.0 + fbm(vec2<f32>(rayAngle * 2.0, time * 0.025)) * 2.0)), 3.0) * exp(-sd * 3.1);
    sky += vec3<f32>(1.0, 0.74, 0.46) * (disc * (0.18 + dawn * 0.75) + halo * 0.72 + rays * dawn * 0.12);

    let highNoise = cloudMass(p, 2.2, time * 0.018 + travel * 0.003, 0.34);
    let highBand = smoothstep(0.45, 0.62, uv.y) * (1.0 - smoothstep(0.93, 1.03, uv.y));
    let highDensity = smoothstep(0.50, 0.75, highNoise) * highBand;
    let highLit = mix(vec3<f32>(0.47, 0.53, 0.74), vec3<f32>(1.0, 0.965, 0.92), dawn);
    sky = mix(sky, highLit, highDensity * (0.28 + dawn * 0.34));

    let seaDrift = travel * 0.006 + time * 0.012;
    let seaNoise = cloudMass(p, 3.05, seaDrift, 1.08);
    let seaDetail = cloudMass(p + vec2<f32>(4.7, -1.3), 6.1, seaDrift * 1.7, 1.35);
    let seaBand = smoothstep(0.06, 0.18, uv.y) * (1.0 - smoothstep(0.38, 0.62, uv.y));
    let seaDensity = smoothstep(0.45, 0.69, seaNoise + seaDetail * 0.22) * seaBand;
    let seaShadow = smoothstep(0.42, 0.86, seaDetail) * seaDensity;
    let seaLightColor = mix(vec3<f32>(0.29, 0.34, 0.56), vec3<f32>(1.0, 0.975, 0.94), dawn);
    let seaShadeColor = mix(vec3<f32>(0.11, 0.15, 0.34), vec3<f32>(0.73, 0.60, 0.87), dawn);
    var seaColor = mix(seaLightColor, seaShadeColor, seaShadow * 0.58);
    let rim = seaDensity * (1.0 - smoothstep(0.52, 0.82, seaNoise)) * (0.25 + dawn * 0.55);
    seaColor += vec3<f32>(1.0, 0.84, 0.62) * rim * 0.32;
    sky = mix(sky, seaColor, seaDensity * (0.58 + dawn * 0.16));

    // Sampled vector scene is used only to derive light emission in the blur
    // chain. The base scene itself is drawn normally below this GPU overlay,
    // keeping HUD/finish vector art crisp and correctly ordered.
    let texUv = vec2<f32>(uv.x, 1.0 - uv.y);

    // Vertical bloom completion. The horizontal pass already extracted only
    // emissive color, so this can be generous without washing the whole scene.
    let dims = vec2<f32>(textureDimensions(bloomTex));
    let py = 1.0 / max(dims.y, 1.0);
    var bloom = vec3<f32>(0.0, 0.0, 0.0);
    var bloomWeight = 0.0;
    let resScale = max(uniforms.world.w, 0.5);
    for (var i = -5; i <= 5; i = i + 1) {
        let fi = f32(i);
        let w = 1.0 - abs(fi) / 6.0;
        bloom += textureSample(bloomTex, inputSampler, texUv + vec2<f32>(0.0, fi * py * 1.55 * resScale)).rgb * w;
        bloomWeight += w;
    }
    bloom /= max(bloomWeight, 0.001);

    // Transparent luminous overlay: bloom plus shared sun/weather light. It is
    // composited as a transparent light/shadow layer, so it unifies illumination
    // without hiding crisp vector UI or the finish reward.
    var effect = bloom * (0.62 + dawn * 0.35 + catalyst * 0.55);
    // Faint cyan-blue atmospheric grain/scatter gives the sky GPU texture
    // without becoming an opaque purple wash or hiding interface art.
    let skyTexture = fbm(vec2<f32>(p.x * 2.6 + travel * 0.002, uv.y * 3.4 + time * 0.015));
    effect += vec3<f32>(0.12, 0.28, 0.52) * skyTexture * smoothstep(0.25, 0.9, uv.y) * 0.10;
    effect += vec3<f32>(1.0, 0.68, 0.38) * (halo * 0.22 + rays * dawn * 0.08);
    let airBand = exp(-pow((uv.y - 0.34) * 4.3, 2.0));
    let shimmer = fbm(vec2<f32>(p.x * 4.0 - travel * 0.018, uv.y * 6.0 + time * 0.12));
    effect += vec3<f32>(0.26, 0.88, 0.76) * airBand * shimmer * effort * (0.025 + flow * 0.055);
    effect += vec3<f32>(1.0, 0.60, 0.30) * catalyst * exp(-sd * 2.7) * 0.22;
    let scene = textureSample(inputTex, inputSampler, texUv);
    let sceneLum = dot(scene.rgb, vec3<f32>(0.2126, 0.7152, 0.0722));
    effect += scene.rgb * sceneLum * 0.018;

    // Screen-space contact/drop shadows. The vector scene alpha acts as an
    // occlusion mask: sample a few short steps toward the sun and darken
    // existing vector surfaces when clouds, rider, gates or landmarks block
    // that direction. This is intentionally soft and inexpensive, but it
    // makes the flat vector layers share one light source.
    let sceneDims = vec2<f32>(textureDimensions(inputTex));
    let texel = vec2<f32>(1.0 / max(sceneDims.x, 1.0), 1.0 / max(sceneDims.y, 1.0));
    let sunTexPos = vec2<f32>(sunPos.x, 1.0 - sunPos.y);
    var toSun = sunTexPos - texUv;
    let toSunLen = max(length(toSun), 0.001);
    toSun /= toSunLen;
    var occlusion = 0.0;
    var occlusionWeight = 0.0;
    for (var i = 1; i <= 5; i = i + 1) {
        let fi = f32(i);
        let stepUv = texUv + toSun * texel * vec2<f32>(fi * 4.2 * resScale, fi * 3.4 * resScale);
        let occluder = textureSample(inputTex, inputSampler, stepUv).a;
        let w = 1.0 - fi / 6.0;
        occlusion += occluder * w;
        occlusionWeight += w;
    }
    occlusion = clamp(occlusion / max(occlusionWeight, 0.001), 0.0, 1.0);
    let surface = smoothstep(0.04, 0.45, scene.a);

    // Alpha-gradient rim lighting: compare opacity a few pixels toward and
    // away from the sun. At sun-facing silhouette edges the away sample is
    // inside the shape, producing a warm rim; opposite edges cool/shade.
    let rimStep = texel * vec2<f32>(2.7 * resScale, 2.25 * resScale);
    let alphaToward = textureSample(inputTex, inputSampler, texUv + toSun * rimStep).a;
    let alphaAway = textureSample(inputTex, inputSampler, texUv - toSun * rimStep).a;
    let rimMask = clamp((alphaAway - alphaToward) * 1.75, 0.0, 1.0) * surface;
    let shadeMask = clamp((alphaToward - alphaAway) * 1.45, 0.0, 1.0) * surface;
    effect += vec3<f32>(1.0, 0.70, 0.42) * rimMask * (0.055 + dawn * 0.30 + flow * 0.10 + catalyst * 0.10);
    let shadowAmount = occlusion * surface * (0.08 + dawn * 0.18 + flow * 0.04)
        + shadeMask * (0.10 + dawn * 0.13);

    // Pack light and shadow into one transparent overlay. Contributions are
    // weighted before averaging so bright emission and cool occlusion do not
    // cancel into mud; whichever is locally stronger dominates the overlay.
    let lightAmount = clamp(max(effect.r, max(effect.g, effect.b)) * 1.25, 0.0, 0.66);
    let lightColor = effect * (1.35 + dawn * 0.35 + catalyst * 0.25);
    let shadowColor = vec3<f32>(0.018, 0.035, 0.13);
    let outAlpha = clamp(lightAmount + shadowAmount, 0.0, 0.72);
    var outColor = vec3<f32>(0.0, 0.0, 0.0);
    if (outAlpha > 0.001) {
        outColor = (lightColor * lightAmount + shadowColor * shadowAmount) / outAlpha;
    }
    return vec4<f32>(outColor, outAlpha);
}
