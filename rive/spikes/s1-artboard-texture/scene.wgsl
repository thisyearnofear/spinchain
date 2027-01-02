struct UBO {
    mvp : mat4x4f,
    misc : vec4f, // x: light mix / unused
};

@group(0) @binding(0) var<uniform> u : UBO;

struct VOut {
    @builtin(position) pos : vec4f,
    @location(0) nrm : vec3f,
    @location(1) col : vec3f,
    @location(2) uv : vec2f,
};

@vertex
fn vs_solid(@location(0) p : vec3f, @location(1) n : vec3f, @location(2) c : vec3f) -> VOut {
    var o : VOut;
    o.pos = u.mvp * vec4f(p, 1.0);
    o.nrm = n;
    o.col = c;
    o.uv = vec2f(0.0);
    return o;
}

@vertex
fn vs_billboard(@location(0) p : vec3f, @location(1) uv : vec2f) -> VOut {
    var o : VOut;
    o.pos = u.mvp * vec4f(p, 1.0);
    o.nrm = vec3f(0.0, 0.0, 1.0);
    o.col = vec3f(1.0);
    // misc.xy = atlas u range (full texture when 0..1)
    o.uv = vec2f(u.misc.x + uv.x * (u.misc.y - u.misc.x), uv.y);
    return o;
}

@fragment
fn fs_solid(i : VOut) -> @location(0) vec4f {
    let l = normalize(vec3f(0.4, 0.8, 0.45));
    let d = max(dot(normalize(i.nrm), l), 0.0);
    let c = i.col * (0.25 + 0.75 * d);
    return vec4f(c, 1.0);
}

@group(1) @binding(0) var tex : texture_2d<f32>;
@group(1) @binding(1) var smp : sampler;

@fragment
fn fs_billboard(i : VOut) -> @location(0) vec4f {
    let c = textureSample(tex, smp, i.uv);
    // Canvas output is premultiplied alpha: return as-is for premult blend.
    return c;
}
