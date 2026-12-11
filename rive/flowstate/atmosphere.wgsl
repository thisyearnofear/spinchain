// Flowstate atmosphere — a procedural Cloud Kingdom sky rendered through
// GPU Canvas. The fragment shader is intentionally painterly rather than
// noise-demo dense: broad luminous masses, warm sun scattering, drifting
// high cloud and a pearlescent lower sea, all keyed to ride data.

struct VertexOutput {
    @builtin(position) position: vec4<f32>,
    @location(0) uv: vec2<f32>,
}

struct Uniforms {
    // x seconds, y dawn reveal, z flow, w pedalling effort
    ride: vec4<f32>,
    // x road travel, y aspect ratio, z catalyst pulse, w unused
    world: vec4<f32>,
}

@group(0) @binding(0)
var<uniform> uniforms: Uniforms;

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

@fragment
fn fs_main(in: VertexOutput) -> @location(0) vec4<f32> {
    let time = uniforms.ride.x;
    let dawn = clamp(uniforms.ride.y, 0.0, 1.0);
    let flow = clamp(uniforms.ride.z, 0.0, 1.0);
    let effort = clamp(uniforms.ride.w, 0.0, 1.0);
    let travel = uniforms.world.x;
    let aspect = max(uniforms.world.y, 0.5);

    // uv.y remains bottom-up here. Center and aspect-correct for light forms.
    let uv = in.uv;
    let p = vec2<f32>((uv.x - 0.5) * aspect, uv.y);

    // Cloud Kingdom palette translated from the production scene: clear cyan
    // zenith, warm cream horizon, lilac lower air. Dawn warms the entire sky
    // rather than simply overlaying orange.
    let zenithNight = vec3<f32>(0.075, 0.15, 0.34);
    let zenithDay = vec3<f32>(0.41, 0.72, 0.95);
    let horizonNight = vec3<f32>(0.23, 0.31, 0.51);
    let horizonDay = vec3<f32>(1.0, 0.91, 0.81);
    let nadirNight = vec3<f32>(0.16, 0.15, 0.32);
    let nadirDay = vec3<f32>(0.79, 0.73, 0.93);

    let up = clamp(uv.y, 0.0, 1.0);
    var skyTop = mix(zenithNight, zenithDay, dawn * 0.9 + flow * 0.1);
    var skyHorizon = mix(horizonNight, horizonDay, dawn);
    var skyNadir = mix(nadirNight, nadirDay, dawn);
    var sky = mix(skyHorizon, skyTop, pow(clamp((up - 0.20) / 0.78, 0.0, 1.0), 0.62));
    sky = mix(skyNadir, sky, smoothstep(0.0, 0.27, up));

    // Sun and atmospheric scattering. The disc is intentionally soft; the
    // shader carries light, not a cartoon sun sticker.
    let sun = vec2<f32>(0.52 * aspect, 0.34 + dawn * 0.23);
    let sunDelta = vec2<f32>((uv.x - 0.5) * aspect, uv.y) - vec2<f32>(sun.x - 0.5 * aspect, sun.y);
    let sd = length(sunDelta);
    let disc = exp(-sd * sd * 980.0);
    let halo = exp(-sd * 4.6) * (0.12 + dawn * 0.38);
    let rayAngle = atan2(sunDelta.y, sunDelta.x);
    let rays = pow(max(0.0, cos(rayAngle * 9.0 + fbm(vec2<f32>(rayAngle * 2.0, time * 0.025)) * 2.2)), 3.0) * exp(-sd * 3.2);
    sky += vec3<f32>(1.0, 0.79, 0.52) * (disc * (0.22 + dawn * 0.72) + halo * 0.72 + rays * dawn * 0.10);

    // High drifting cloud: long horizontal wisps, broken by domain-warped
    // noise. Movement continues even when the rider pauses, but travel adds a
    // subtle shared drift.
    let highP = vec2<f32>(p.x, uv.y);
    let highNoise = cloudMass(highP, 2.25, time * 0.018 + travel * 0.003, 0.34);
    let highBand = smoothstep(0.46, 0.63, uv.y) * (1.0 - smoothstep(0.93, 1.03, uv.y));
    let highDensity = smoothstep(0.52, 0.76, highNoise) * highBand;
    let highLit = mix(vec3<f32>(0.56, 0.61, 0.79), vec3<f32>(1.0, 0.975, 0.94), dawn);
    sky = mix(sky, highLit, highDensity * (0.25 + dawn * 0.34));

    // Low cumulus sea: broad rolling brightness rather than isolated cotton
    // blobs. Two scales create cauliflower silhouettes and internal shadow.
    let seaDrift = travel * 0.006 + time * 0.012;
    let seaNoise = cloudMass(vec2<f32>(p.x, uv.y), 3.15, seaDrift, 1.08);
    let seaDetail = cloudMass(vec2<f32>(p.x + 4.7, uv.y - 1.3), 6.2, seaDrift * 1.7, 1.35);
    let seaBand = smoothstep(0.08, 0.20, uv.y) * (1.0 - smoothstep(0.38, 0.62, uv.y));
    let seaDensity = smoothstep(0.46, 0.69, seaNoise + seaDetail * 0.22) * seaBand;
    let seaShadow = smoothstep(0.42, 0.86, seaDetail) * seaDensity;
    let seaLightColor = mix(vec3<f32>(0.34, 0.39, 0.60), vec3<f32>(1.0, 0.985, 0.955), dawn);
    let seaShadeColor = mix(vec3<f32>(0.14, 0.18, 0.38), vec3<f32>(0.76, 0.63, 0.88), dawn);
    var seaColor = mix(seaLightColor, seaShadeColor, seaShadow * 0.52);
    // Silver/pearl lining near the upper contour.
    let rim = seaDensity * (1.0 - smoothstep(0.52, 0.82, seaNoise)) * (0.25 + dawn * 0.55);
    seaColor += vec3<f32>(1.0, 0.88, 0.68) * rim * 0.28;
    sky = mix(sky, seaColor, seaDensity * (0.52 + dawn * 0.18));

    // Effort energises the air itself: a faint mint/cream iridescence around
    // the rider's horizontal band, restrained enough to read as atmosphere.
    let airBand = exp(-pow((uv.y - 0.34) * 4.0, 2.0));
    let shimmer = fbm(vec2<f32>(p.x * 4.0 - travel * 0.018, uv.y * 6.0 + time * 0.12));
    sky += vec3<f32>(0.38, 0.91, 0.82) * airBand * shimmer * effort * (0.025 + flow * 0.05);

    // Dawn catalyst bloom at breakthrough; game writes a short decaying pulse
    // into world.z so the exact gameplay moment is visible in the sky.
    let catalyst = clamp(uniforms.world.z, 0.0, 1.0);
    sky += vec3<f32>(1.0, 0.72, 0.46) * catalyst * exp(-sd * 3.0) * 0.42;

    // Gentle grain and vignette. Grain breaks banding; vignette keeps the
    // composition centered without dimming the horizon into mud.
    let grain = (hash21(uv * vec2<f32>(719.0, 431.0) + vec2<f32>(time, -time * 0.37)) - 0.5) * 0.018;
    let vignette = smoothstep(1.18, 0.34, length(vec2<f32>((uv.x - 0.5) * aspect, (uv.y - 0.47) * 1.15)));
    sky = sky * (0.89 + vignette * 0.11) + vec3<f32>(grain, grain, grain);

    // GPU canvases composite as a deferred overlay in the current runtime, so
    // the shader is treated as atmospheric grading rather than an opaque
    // backdrop: strong in the upper sky, deliberately gentle across the rider
    // and road plane where vector art must remain crisp.
    let alpha = clamp(0.16 + smoothstep(0.34, 0.92, uv.y) * 0.28 + dawn * 0.04, 0.0, 0.52);
    return vec4<f32>(sky, alpha);
}
