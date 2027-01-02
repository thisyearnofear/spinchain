import { Layout, Context } from "rive/host";
import { KeyboardEvent } from "rive/events";
import { Renderer } from "rive/renderer";
import { BlendMode } from "rive/paint";
import { ImageSampler, ImageWrap, ImageFilter } from "rive/image";
import {
    GPUCanvas, GPUPipeline, GPUPipelineDesc, GPUColorTargetDesc, GPUPassDesc,
    GPUColorAttachment, GPUBindGroup, GPUBindGroupUBO, GPUBuffer, GPUTexture,
    GPUTextureDesc, GPUTextureView, GPUDepthStencilDesc, GPUVertexAttribute,
    GPUVertexBufferLayout, GPUShaderModule, GPURenderPass,
} from "rive/gpu";
import {
    BufferUsage, CompareFunction, IndexFormat, LoadOp, StoreOp, TextureFormat,
    TextureType, VertexFormat, VertexStepMode,
} from "rive/gpu_enums";
import { Buffer } from "rive/buffer";

const KEY_A: u32 = 65;
const KEY_D: u32 = 68;

function clamp01(v: f64): f64 {
    return Math.max(0, Math.min(1, v));
}

function roadCenter(z: f64): f64 {
    return Math.sin(z * 0.035) * 2.2 + Math.sin(z * 0.011 + 1.7) * 1.4;
}

function heroZ(): f64 {
    return 3.8;
}

function positiveFract(v: f64): f64 {
    return v - Math.floor(v);
}

function seeded01(index: f64): f64 {
    let n = Math.sin(index * 127.1 + 311.7) * 43758.5453;
    return n - Math.floor(n);
}

class CloudInstance {
    kind: i32 = 0;
    zBase: f64 = 0;
    lateral: f64 = 0;
    y: f64 = 0;
    sx: f64 = 5;
    sy: f64 = 2;
    sz: f64 = 5;
    rate: f64 = 1;
    phase: f64 = 0;
    period: f64 = 8;
}

function copyRange(source: ArrayBuffer, offset: f64, count: f64): ArrayBuffer {
    let out = Buffer.create(count);
    Buffer.copy(out, 0, source, offset, count);
    return out;
}

class MeshModel {
    name: string = "";
    vertexCount: i32 = 0;
    indexCount: u32 = 0;
    frameCount: i32 = 1;
    fps: f32 = 1;
    frameOffset: f64 = 0;
    blob: ArrayBuffer? = null;
    frameBuffers: Array<GPUBuffer> = [];
    normalBuffer: GPUBuffer? = null;
    colorBuffer: GPUBuffer? = null;
    indexBuffer: GPUBuffer? = null;
    ubo: GPUBuffer? = null;
    bindGroup: GPUBindGroup? = null;
    uniformBytes: ArrayBuffer = new ArrayBuffer(112);
    uniforms: Float32Array = new Float32Array(0);
    tx: f32 = 0;
    ty: f32 = 0;
    tz: f32 = 7;
    sx: f32 = 1;
    sy: f32 = 1;
    sz: f32 = 1;
    ambient: f32 = 0.34;
    rim: f32 = 0.16;
    fog: f32 = 0.35;
    mode: f32 = 0;
    colorR: f32 = 1;
    colorG: f32 = 1;
    colorB: f32 = 1;
    colorA: f32 = 1;

    // CWM2 is deliberatelyGPU-food: after the compact header, indices,
    // normals and every baked animation frame already have the exact layout
    // the vertex shader consumes. No skinning, interpolation or vertex-format
    // conversion runs on the script lane.
    load(context: Context, blobName: string): bool {
        this.name = blobName;
        let bytes = context.blob(blobName);
        if (bytes == null || bytes.byteLength < 48) {
            context.log("missing mesh pack " + blobName);
            return false;
        }
        if (Buffer.readu32(bytes, 0) != 0x324d5743) { // CWM2 little-endian
            context.log("bad mesh pack magic " + blobName);
            return false;
        }
        this.blob = bytes;
        this.vertexCount = <i32>Buffer.readu32(bytes, 4);
        this.indexCount = <u32>Buffer.readu32(bytes, 8);
        this.frameCount = <i32>Buffer.readu32(bytes, 12);
        this.fps = <f32>Buffer.readf32(bytes, 16);
        this.frameOffset = 48 + <f64>this.indexCount * 4 + <f64>this.vertexCount * 12;
        this.uniforms = Float32Array.wrap(this.uniformBytes);
        context.log("loaded " + blobName + ": " + this.vertexCount.toString() + " verts, " + (<i32>this.indexCount / 3).toString() + " tris");
        return true;
    }

    prepareStatic(meshPipeline: GPUPipeline): void {
        let bytes = this.blob;
        if (bytes == null) {
            return;
        }
        let ic = <f64>this.indexCount;
        let vc = <f64>this.vertexCount;
        let indexBytes = copyRange(bytes, 48, ic * 4);
        this.indexBuffer = new GPUBuffer(BufferUsage.index, <u32>(ic * 4), indexBytes, true);
        let normalBytes = copyRange(bytes, 48 + ic * 4, vc * 12);
        this.normalBuffer = new GPUBuffer(BufferUsage.vertex, <u32>(vc * 12), normalBytes, true);
        // Optional baked vertex-color stream appended after all animation
        // frames. Textureless meshes bind their normals as a harmless dummy;
        // their shader modes never read the color lane.
        let colorOffset = this.frameOffset + <f64>this.frameCount * vc * 12;
        let colorBytes = normalBytes;
        if (<f64>bytes.byteLength >= colorOffset + vc * 12) {
            colorBytes = copyRange(bytes, colorOffset, vc * 12);
        }
        this.colorBuffer = new GPUBuffer(BufferUsage.vertex, <u32>(vc * 12), colorBytes, true);
        this.ubo = new GPUBuffer(BufferUsage.uniform, 112);
        this.bindGroup = new GPUBindGroup(meshPipeline.getBindGroupLayout(0), [new GPUBindGroupUBO(0, this.ubo!)]);
    }

    // Upload one immutable position frame per advance. The copies are host
    // memory moves, not per-vertex script math, and the work is spread across
    // frames so startup never monopolises the 200 ms lane budget.
    uploadNextFrame(): bool {
        if (this.frameBuffers.length >= this.frameCount) {
            return true;
        }
        let bytes = this.blob;
        if (bytes == null) {
            return false;
        }
        let frame = this.frameBuffers.length;
        let size = <f64>this.vertexCount * 12;
        let frameBytes = copyRange(bytes, this.frameOffset + <f64>frame * size, size);
        this.frameBuffers.push(new GPUBuffer(BufferUsage.vertex, <u32>size, frameBytes, true));
        return this.frameBuffers.length >= this.frameCount;
    }

    framesComplete(): bool {
        return this.frameBuffers.length >= this.frameCount;
    }

    hasRenderableFrames(): bool {
        return this.frameBuffers.length >= 1;
    }

    writeUniforms(
        width: f64,
        height: f64,
        time: f64,
        effort: f64,
        mixv: f32,
        tx: f32,
        ty: f32,
        tz: f32,
        sx: f32,
        sy: f32,
        sz: f32,
        camX: f32,
        camY: f32,
        camZ: f32,
        ambient: f32,
        rim: f32,
        fog: f32,
        dawn: f32,
        mode: f32,
        travel: f32,
    ): void {
        let u = this.uniforms;
        u[0] = <f32>width;
        u[1] = <f32>height;
        u[2] = <f32>time;
        u[3] = <f32>clamp01(effort);
        u[4] = tx;
        u[5] = ty;
        u[6] = tz;
        u[7] = sx;
        u[8] = sy;
        u[9] = sz;
        u[10] = mixv;
        u[11] = mode;
        u[12] = camX;
        u[13] = camY;
        u[14] = camZ;
        u[15] = 1.28;
        u[16] = this.colorR;
        u[17] = this.colorG;
        u[18] = this.colorB;
        u[19] = this.colorA;
        u[20] = ambient;
        u[21] = rim;
        u[22] = fog;
        u[23] = dawn;
        u[24] = travel;
        let ubo = this.ubo;
        if (ubo != null) {
            ubo.update(0, this.uniformBytes, 112, 0);
        }
    }
}

export class Main extends Layout {
    context: Context? = null;
    width: f64 = 960;
    height: f64 = 600;
    scale: f64 = 1;
    gpu: GPUCanvas? = null;
    envShader: GPUShaderModule? = null;
    meshShader: GPUShaderModule? = null;
    envPipeline: GPUPipeline? = null;
    meshPipeline: GPUPipeline? = null;
    envBindGroup: GPUBindGroup? = null;
    envUbo: GPUBuffer? = null;
    depthTex: GPUTexture? = null;
    depthView: GPUTextureView? = null;
    passDesc: GPUPassDesc = new GPUPassDesc();
    scratch: ArrayBuffer = new ArrayBuffer(32);
    sf: Float32Array = new Float32Array(0);
    sampler: ImageSampler = ImageSampler(ImageWrap.clamp, ImageWrap.clamp, ImageFilter.bilinear);
    rider: MeshModel = new MeshModel();
    bike: MeshModel = new MeshModel();
    crank: MeshModel = new MeshModel();
    cloudTower: MeshModel = new MeshModel();
    cloudSea: MeshModel = new MeshModel();
    cloudIsland: MeshModel = new MeshModel();
    road: MeshModel = new MeshModel();
    clouds: Array<CloudInstance> = [];
    cloudInstanceBytes: ArrayBuffer? = null;
    cloudInstanceFloats: Float32Array? = null;
    cloudInstanceBuffer: GPUBuffer? = null;
    meshesReady: bool = false;
    bootStage: i32 = 0;
    time: f64 = 0;
    travel: f64 = 0;
    drive: f64 = 0;
    cadence: f64 = 0;
    flow: f64 = 0;
    fatigue: f64 = 0;
    lastKey: u32 = 0;
    ready: bool = false;

    override init(context: Context): bool {
        this.context = context;
        this.sf = Float32Array.wrap(this.scratch);
        this.gpu = context.gpuCanvas(0, 0);

        // Art direction is data, not baked geometry: the shader receives the
        // normalized anchor and model scale for each mesh. The pack itself is
        // viewport-independent.
        this.rider.tx = 0.274;
        this.rider.ty = -0.421;
        this.rider.tz = <f32>heroZ();
        this.rider.sx = 1.25;
        this.rider.sy = 1.25;
        this.rider.sz = 1.25;
        this.rider.colorR = 0.88;
        this.rider.colorG = 0.93;
        this.rider.colorB = 1.0;
        this.rider.ambient = 0.34;
        this.rider.rim = 0.22;
        this.rider.fog = 0.20;
        this.rider.mode = 1;
        this.bike.tx = 0;
        this.bike.ty = -0.809;
        this.bike.tz = <f32>heroZ();
        this.bike.sx = 1.25;
        this.bike.sy = 1.25;
        this.bike.sz = 1.25;
        this.bike.colorR = 0.38;
        this.bike.colorG = 0.82;
        this.bike.colorB = 0.66;
        this.bike.ambient = 0.28;
        this.bike.rim = 0.24;
        this.bike.fog = 0.20;
        this.bike.mode = 2;
        this.crank.tx = this.bike.tx;
        this.crank.ty = this.bike.ty;
        this.crank.tz = this.bike.tz;
        this.crank.sx = this.bike.sx;
        this.crank.sy = this.bike.sy;
        this.crank.sz = this.bike.sz;
        this.crank.colorR = this.bike.colorR;
        this.crank.colorG = this.bike.colorG;
        this.crank.colorB = this.bike.colorB;
        this.crank.ambient = this.bike.ambient;
        this.crank.rim = this.bike.rim;
        this.crank.fog = this.bike.fog;
        this.crank.mode = 2;
        this.cloudTower.colorR = 0.82;
        this.cloudTower.colorG = 0.87;
        this.cloudTower.colorB = 1.0;
        this.cloudSea.colorR = 0.76;
        this.cloudSea.colorG = 0.83;
        this.cloudSea.colorB = 0.98;
        this.cloudIsland.colorR = 0.84;
        this.cloudIsland.colorG = 0.89;
        this.cloudIsland.colorB = 1.0;
        this.road.mode = 3;
        this.road.colorR = 0.72;
        this.road.colorG = 0.64;
        this.road.colorB = 0.86;
        this.road.ambient = 0.42;
        this.road.rim = 0.05;
        this.road.fog = 0.55;
        this.makeCloudLayout();
        context.log("cloudway: booting");
        return true;
    }

    makeCloudLayout(): void {
        // Connected cauliflower metaballs instanced like the production cloud
        // ride: a low sea, stacked cathedral towers and floating islands. The
        // finite placement set recycles in depth; the shader supplies true
        // aerial perspective rather than a flat parallax opacity trick.
        for (let i = 0; i < 14; i++) {
            let fi = <f64>i;
            let h1 = seeded01(100 + fi * 7);
            let h2 = seeded01(200 + fi * 11);
            let c = new CloudInstance();
            c.kind = 1;
            c.zBase = fi / 14.0;
            c.lateral = (i % 2 == 0 ? -1 : 1) * (8.0 + h1 * 18.0);
            c.y = -2.90 - h2 * 1.20;
            c.sx = 5.5 + h1 * 6.0;
            c.sy = 1.55 + h2 * 1.55;
            c.sz = 4.0 + seeded01(300 + i) * 4.5;
            c.rate = 0.96;
            c.phase = seeded01(400 + i) * Math.PI * 2;
            c.period = 7 + seeded01(500 + i) * 5;
            this.clouds.push(c);
        }
        for (let t = 0; t < 4; t++) {
            let ft = <f64>t;
            let side = t % 2 == 0 ? -1 : 1;
            let h = seeded01(700 + t * 13);
            let baseLat = side * (10.5 + h * 7.0);
            for (let level = 0; level < 3; level++) {
                let fl = <f64>level;
                let c = new CloudInstance();
                c.kind = 0;
                c.zBase = positiveFract(0.16 + ft * 0.19);
                c.lateral = baseLat + side * fl * 1.7;
                c.y = -0.95 + fl * 2.45;
                c.sx = 4.4 + h * 2.4 + fl * 0.8;
                c.sy = 3.7 + h * 1.5;
                c.sz = 4.3 + h * 2.2;
                c.rate = 0.90;
                c.phase = seeded01(760 + t * 5 + level) * Math.PI * 2;
                c.period = 8 + seeded01(790 + t * 5 + level) * 5;
                this.clouds.push(c);
            }
        }
        for (let i = 0; i < 4; i++) {
            let fi = <f64>i;
            let h = seeded01(900 + i * 17);
            let c = new CloudInstance();
            c.kind = 2;
            c.zBase = positiveFract(0.58 + fi * 0.11);
            c.lateral = (i % 2 == 0 ? -1 : 1) * (19.0 + h * 14.0);
            c.y = -1.75 - h * 0.9;
            c.sx = 7.0 + h * 5.0;
            c.sy = 4.2 + h * 1.8;
            c.sz = 5.0 + h * 4.0;
            c.rate = 0.93;
            c.phase = h * Math.PI * 2;
            c.period = 9 + h * 4;
            this.clouds.push(c);
        }
    }

    override resize(width: f64, height: f64, scale: f64): void {
        this.width = width;
        this.height = height;
        this.scale = scale;
    }

    override keyboardEvent(event: KeyboardEvent): bool {
        if (event.phase != "down") {
            return false;
        }
        let k = <u32>event.key;
        if ((k == KEY_A && this.lastKey != KEY_A) || (k == KEY_D && this.lastKey != KEY_D)) {
            this.lastKey = k;
            this.drive = Math.min(1.5, this.drive + 0.24);
            this.cadence += 1.45;
            return true;
        }
        if (k == KEY_A || k == KEY_D) {
            this.drive = Math.min(1.5, this.drive + 0.07);
            this.cadence += 0.35;
            return true;
        }
        return false;
    }

    makeEnvPipeline(): void {
        let shader = this.envShader;
        if (shader == null) {
            return;
        }
        let color = new GPUColorTargetDesc();
        color.format = TextureFormat.rgba8unorm;
        let depth = new GPUDepthStencilDesc();
        depth.format = TextureFormat.depth32float;
        depth.compare = CompareFunction.always;
        depth.write = false;
        let desc = new GPUPipelineDesc();
        desc.vertexModule = shader;
        desc.fragmentModule = shader;
        desc.colorTargets = [color];
        desc.depthStencil = depth;
        this.envPipeline = new GPUPipeline(desc);
        this.envUbo = new GPUBuffer(BufferUsage.uniform, 32);
        this.envBindGroup = new GPUBindGroup(this.envPipeline!.getBindGroupLayout(0), [new GPUBindGroupUBO(0, this.envUbo!)]);
    }

    makeMeshPipeline(): void {
        let shader = this.meshShader;
        if (shader == null) {
            return;
        }
        let color = new GPUColorTargetDesc();
        color.format = TextureFormat.rgba8unorm;

        // Three independent vertex streams: previous baked position frame,
        // next baked position frame, and static normals. The shader blends
        // positions, so animation costs zero script instructions per frame.
        let posA = new GPUVertexBufferLayout();
        posA.stride = 12;
        posA.attributes = [new GPUVertexAttribute(VertexFormat.float3, 0, 0)];
        let posB = new GPUVertexBufferLayout();
        posB.stride = 12;
        posB.attributes = [new GPUVertexAttribute(VertexFormat.float3, 1, 0)];
        let normals = new GPUVertexBufferLayout();
        normals.stride = 12;
        normals.attributes = [new GPUVertexAttribute(VertexFormat.float3, 2, 0)];
        let colors = new GPUVertexBufferLayout();
        colors.stride = 12;
        colors.attributes = [new GPUVertexAttribute(VertexFormat.float3, 3, 0)];
        // Cloud copies use one instanced transform stream rather than thirty
        // uniform-buffer/draw-call pairs. Regular meshes bind the same buffer
        // too, but their shader modes ignore it.
        let instances = new GPUVertexBufferLayout();
        instances.stride = 32;
        instances.stepMode = VertexStepMode.instance;
        instances.attributes = [
            new GPUVertexAttribute(VertexFormat.float4, 4, 0),
            new GPUVertexAttribute(VertexFormat.float4, 5, 16),
        ];

        let depth = new GPUDepthStencilDesc();
        depth.format = TextureFormat.depth32float;
        depth.compare = CompareFunction.lessEqual;
        depth.write = true;
        let desc = new GPUPipelineDesc();
        desc.vertexModule = shader;
        desc.fragmentModule = shader;
        desc.colorTargets = [color];
        desc.vertexBuffers = [posA, posB, normals, colors, instances];
        desc.depthStencil = depth;
        desc.indexFormat = IndexFormat.uint32;
        this.meshPipeline = new GPUPipeline(desc);
        let byteCount = <u32>(this.clouds.length * 32);
        this.cloudInstanceBytes = Buffer.create(byteCount);
        this.cloudInstanceFloats = Float32Array.wrap(this.cloudInstanceBytes!);
        this.cloudInstanceBuffer = new GPUBuffer(BufferUsage.vertex, byteCount);
    }

    makePassDesc(): void {
        let attachment = new GPUColorAttachment();
        attachment.loadOp = LoadOp.clear;
        attachment.storeOp = StoreOp.store;
        attachment.clearR = 0.01;
        attachment.clearG = 0.02;
        attachment.clearB = 0.07;
        attachment.clearA = 1;
        this.passDesc.color = [attachment];
        this.passDesc.depthLoadOp = LoadOp.clear;
        this.passDesc.depthStoreOp = StoreOp.discard;
        this.passDesc.depthClearValue = 1;
    }

    boot(): void {
        let c = this.context;
        if (c == null) {
            return;
        }
        if (this.bootStage == 0) {
            this.envShader = c.shader("cloudway");
        } else if (this.bootStage == 1) {
            this.meshShader = c.shader("mesh");
        } else if (this.bootStage == 2) {
            this.makeEnvPipeline();
        } else if (this.bootStage == 3) {
            this.makeMeshPipeline();
        } else if (this.bootStage == 4) {
            this.makePassDesc();
            this.rider.load(c, "rider");
        } else if (this.bootStage == 5) {
            this.bike.load(c, "bike");
            this.crank.load(c, "crank");
        } else if (this.bootStage == 6) {
            this.cloudTower.load(c, "cloud-tower");
        } else if (this.bootStage == 7) {
            this.cloudSea.load(c, "cloud-sea");
        } else if (this.bootStage == 8) {
            this.cloudIsland.load(c, "cloud-island");
        } else if (this.bootStage == 9) {
            this.road.load(c, "road");
        } else if (this.bootStage == 10) {
            let p = this.meshPipeline;
            if (p != null) {
                this.rider.prepareStatic(p);
            }
        } else if (this.bootStage == 11) {
            let p = this.meshPipeline;
            if (p != null) {
                this.bike.prepareStatic(p);
                this.crank.prepareStatic(p);
            }
        } else if (this.bootStage == 12) {
            let p = this.meshPipeline;
            if (p != null) {
                this.cloudTower.prepareStatic(p);
            }
        } else if (this.bootStage == 13) {
            let p = this.meshPipeline;
            if (p != null) {
                this.cloudSea.prepareStatic(p);
            }
        } else if (this.bootStage == 14) {
            let p = this.meshPipeline;
            if (p != null) {
                this.cloudIsland.prepareStatic(p);
                this.road.prepareStatic(p);
            }
            this.ready = true;
            c.log("cloudway: pipelines ready");
        } else {
            // Upload one frame for every mesh in the same advance. Rider and
            // bike become visible after their first frame lands, while the rest
            // of the animation streams in behind them.
            let pending = false;
            if (!this.rider.framesComplete()) {
                this.rider.uploadNextFrame();
                pending = true;
            }
            if (!this.bike.framesComplete()) {
                this.bike.uploadNextFrame();
                pending = true;
            }
            if (!this.crank.framesComplete()) {
                this.crank.uploadNextFrame();
                pending = true;
            }
            if (!this.cloudTower.framesComplete()) {
                this.cloudTower.uploadNextFrame();
                pending = true;
            }
            if (!this.cloudSea.framesComplete()) {
                this.cloudSea.uploadNextFrame();
                pending = true;
            }
            if (!this.cloudIsland.framesComplete()) {
                this.cloudIsland.uploadNextFrame();
                pending = true;
            }
            if (!this.road.framesComplete()) {
                this.road.uploadNextFrame();
                pending = true;
            }
            if (!pending && !this.meshesReady) {
                this.meshesReady = true;
                c.log("cloudway: mesh frames uploaded");
            }
        }
        this.bootStage += 1;
    }

    override advance(seconds: f64): bool {
        this.time += seconds;
        if (!this.meshesReady) {
            this.boot();
        }
        this.cadence = Math.max(0, this.cadence * Math.exp(-seconds * 1.45) - seconds * 0.08);
        let power = Math.max(0, Math.min(1.2, this.drive * (0.35 + this.cadence * 0.28)));
        this.drive = Math.max(0, this.drive * Math.exp(-seconds * 0.95));
        let speed = 5.0 + power * 30.0;
        this.travel += speed * seconds;
        let inBand = power > 0.25 && power < 0.92;
        this.flow = clamp01(this.flow + seconds * (inBand ? 0.028 : -0.018));
        this.fatigue = clamp01(this.fatigue + seconds * (power > 0.9 ? 0.08 : -0.035));
        return true;
    }

    writeEnvironmentUniforms(): void {
        let sf = this.sf;
        sf[0] = <f32>this.time;
        sf[1] = <f32>this.travel;
        sf[2] = <f32>clamp01(this.drive);
        sf[3] = <f32>this.flow;
        sf[4] = <f32>this.width;
        sf[5] = <f32>this.height;
        sf[6] = <f32>(this.height > 0 ? this.width / this.height : 1);
        sf[7] = <f32>this.fatigue;
        let envUbo = this.envUbo;
        if (envUbo != null) {
            envUbo.update(0, this.scratch, 32, 0);
        }
    }

    ensureDepth(w: u32, h: u32): void {
        let existing = this.depthTex;
        if (existing != null && existing.width == w && existing.height == h) {
            return;
        }
        let desc = new GPUTextureDesc();
        desc.width = w;
        desc.height = h;
        desc.format = TextureFormat.depth32float;
        desc.textureType = TextureType.texture2D;
        desc.renderTarget = true;
        this.depthTex = new GPUTexture(desc);
        this.depthView = this.depthTex.view();
        this.passDesc.depthView = this.depthView;
    }

    frameFor(mesh: MeshModel, animTime: f32): u32 {
        if (mesh.frameCount <= 1) {
            return 0;
        }
        let framePos = animTime * mesh.fps;
        let f0 = <i32>Math.floor(framePos);
        return <u32>(f0 % mesh.frameCount);
    }

    frameMix(mesh: MeshModel, animTime: f32): f32 {
        if (mesh.frameCount <= 1) {
            return 0;
        }
        let framePos = animTime * mesh.fps;
        return <f32>(framePos - Math.floor(framePos));
    }

    drawMesh(
        pass: GPURenderPass,
        mesh: MeshModel,
        animTime: f32,
        tx: f32,
        ty: f32,
        tz: f32,
        sx: f32,
        sy: f32,
        sz: f32,
        ambient: f32,
        rim: f32,
        fog: f32,
        mode: f32,
    ): void {
        if (!mesh.hasRenderableFrames() || mesh.normalBuffer == null || mesh.colorBuffer == null || mesh.indexBuffer == null || mesh.bindGroup == null || this.cloudInstanceBuffer == null) {
            return;
        }
        let available = <i32>mesh.frameBuffers.length;
        let f0 = <i32>this.frameFor(mesh, animTime) % available;
        let f1 = (f0 + 1) % available;
        let mixv = this.frameMix(mesh, animTime);
        let camX = <f32>roadCenter(this.travel + heroZ());
        mesh.writeUniforms(
            this.width,
            this.height,
            this.time,
            this.drive,
            mixv,
            tx,
            ty,
            tz,
            sx,
            sy,
            sz,
            camX,
            0,
            0,
            ambient,
            rim,
            fog,
            <f32>this.flow,
            mode,
            <f32>this.travel,
        );
        pass.setBindGroup(0, mesh.bindGroup!);
        pass.setVertexBuffer(0, mesh.frameBuffers[f0]);
        pass.setVertexBuffer(1, mesh.frameBuffers[f1]);
        pass.setVertexBuffer(2, mesh.normalBuffer!);
        pass.setVertexBuffer(3, mesh.colorBuffer!);
        pass.setVertexBuffer(4, this.cloudInstanceBuffer!);
        pass.setIndexBuffer(mesh.indexBuffer!, <u32>IndexFormat.uint32);
        pass.drawIndexed(mesh.indexCount);
    }

    drawModel(pass: GPURenderPass, mesh: MeshModel, animTime: f32): void {
        let centerTx = mesh.tx + <f32>roadCenter(this.travel + heroZ());
        this.drawMesh(
            pass,
            mesh,
            animTime,
            centerTx,
            mesh.ty,
            mesh.tz,
            mesh.sx,
            mesh.sy,
            mesh.sz,
            mesh.ambient,
            mesh.rim,
            mesh.fog,
            mesh.mode,
        );
    }

    writeCloudInstances(): void {
        let data = this.cloudInstanceFloats;
        let bytes = this.cloudInstanceBytes;
        let buffer = this.cloudInstanceBuffer;
        if (data == null || bytes == null || buffer == null) {
            return;
        }
        let span = 210.0;
        let camX = roadCenter(this.travel + heroZ());
        for (let i = 0; i < this.clouds.length; i++) {
            let c = this.clouds[i];
            let u = positiveFract(c.zBase - (this.travel * c.rate) / span);
            let z = 8.0 + u * span;
            let x = c.lateral + roadCenter(this.travel + z) - camX;
            let breathe = 1.0 + Math.sin((this.time / c.period) * Math.PI * 2 + c.phase) * 0.018;
            let bob = Math.sin((this.time / (c.period * 1.7)) * Math.PI * 2 + c.phase) * 0.08;
            let o = i * 8;
            data[o] = <f32>x;
            data[o + 1] = <f32>(c.y + bob);
            data[o + 2] = <f32>z;
            data[o + 3] = <f32>c.sx;
            data[o + 4] = <f32>(c.sy * breathe);
            data[o + 5] = <f32>c.sz;
            data[o + 6] = 0;
            data[o + 7] = 0;
        }
        buffer.update(0, bytes, <u32>(this.clouds.length * 32), 0);
    }

    drawCloudKind(pass: GPURenderPass, mesh: MeshModel, instanceOffset: u32, instanceCount: u32): void {
        if (instanceCount == 0 || !mesh.hasRenderableFrames() || mesh.normalBuffer == null || mesh.colorBuffer == null || mesh.indexBuffer == null || mesh.bindGroup == null || this.cloudInstanceBuffer == null) {
            return;
        }
        mesh.writeUniforms(
            this.width,
            this.height,
            this.time,
            this.drive,
            0,
            0,
            0,
            0,
            1,
            1,
            1,
            <f32>roadCenter(this.travel + heroZ()),
            0,
            0,
            0.50,
            0.045,
            0.82,
            <f32>this.flow,
            0,
            <f32>this.travel,
        );
        pass.setBindGroup(0, mesh.bindGroup!);
        pass.setVertexBuffer(0, mesh.frameBuffers[0]);
        pass.setVertexBuffer(1, mesh.frameBuffers[0]);
        pass.setVertexBuffer(2, mesh.normalBuffer!);
        pass.setVertexBuffer(3, mesh.colorBuffer!);
        pass.setVertexBuffer(4, this.cloudInstanceBuffer!, instanceOffset);
        pass.setIndexBuffer(mesh.indexBuffer!, <u32>IndexFormat.uint32);
        pass.drawIndexed(mesh.indexCount, instanceCount);
    }

    drawClouds(pass: GPURenderPass): void {
        this.writeCloudInstances();
        // makeCloudLayout intentionally emits contiguous groups: sea, towers,
        // then islands. Counts are derived here so adding a cloud does not
        // require hand-editing offsets.
        let seaCount: u32 = 0;
        let towerCount: u32 = 0;
        let islandCount: u32 = 0;
        for (let i = 0; i < this.clouds.length; i++) {
            let kind = this.clouds[i].kind;
            if (kind == 0) {
                towerCount += 1;
            } else if (kind == 2) {
                islandCount += 1;
            } else {
                seaCount += 1;
            }
        }
        this.drawCloudKind(pass, this.cloudSea, 0, seaCount);
        this.drawCloudKind(pass, this.cloudTower, seaCount * 32, towerCount);
        this.drawCloudKind(pass, this.cloudIsland, (seaCount + towerCount) * 32, islandCount);
    }

    override draw(renderer: Renderer): void {
        let gpu = this.gpu;
        let envPipeline = this.envPipeline;
        let meshPipeline = this.meshPipeline;
        let envBg = this.envBindGroup;
        if (!this.ready || gpu == null || envPipeline == null || meshPipeline == null || envBg == null) {
            return;
        }
        let w = <u32>Math.max(1, this.width * this.scale);
        let h = <u32>Math.max(1, this.height * this.scale);
        if (gpu.width != w || gpu.height != h) {
            gpu.resize(w, h);
        }
        this.ensureDepth(w, h);
        this.writeEnvironmentUniforms();
        let pass = gpu.beginRenderPass(this.passDesc);
        pass.setPipeline(envPipeline);
        pass.setBindGroup(0, envBg);
        pass.draw(3);
        if (this.ready) {
            pass.setPipeline(meshPipeline);
            this.drawModel(pass, this.road, 0);
            this.drawClouds(pass);
            let pedalTime = <f32>(this.time * (0.35 + Math.min(1.5, this.cadence) * 0.55));
            this.drawModel(pass, this.bike, 0);
            this.drawModel(pass, this.crank, pedalTime);
            this.drawModel(pass, this.rider, pedalTime);
        }
        pass.finish();
        renderer.drawImage(gpu.image, this.sampler, BlendMode.srcOver, 1);
    }
}
