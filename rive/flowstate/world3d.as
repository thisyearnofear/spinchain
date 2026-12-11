import { Layout, Context } from "rive/host";
import { KeyboardEvent } from "rive/events";
import { Renderer } from "rive/renderer";
import { Mat2D } from "rive/mat2d";
import { BlendMode } from "rive/paint";
import { ImageSampler, ImageWrap, ImageFilter } from "rive/image";
import {
    GPUCanvas, GPUPipeline, GPUPipelineDesc, GPUColorTargetDesc, GPUPassDesc,
    GPUColorAttachment, GPUBindGroup, GPUBindGroupUBO, GPUBindGroupTexture,
    GPUBindGroupSampler, GPUBuffer, GPUTexture, GPUTextureDesc, GPUTextureView,
    GPUDepthStencilDesc, GPUVertexAttribute, GPUVertexBufferLayout,
    GPUShaderModule, GPURenderPass, GPUSampler,
} from "rive/gpu";
import {
    BufferUsage, CompareFunction, Filter, IndexFormat, LoadOp, StoreOp, TextureFormat,
    TextureType, VertexFormat, VertexStepMode, WrapMode,
} from "rive/gpu_enums";
import { Buffer } from "rive/buffer";
import { PropertyNumber, PropertyBoolean } from "rive/data";

const TRAVEL_PER_SCROLL: f64 = 0.13;
const CITADEL_STATION: f64 = 4300;
const GATE_STATIONS: f64[] = [849, 2335, 3609];
const WISP_FIRST: f64 = 240;
const WISP_STEP: f64 = 220;
const WISP_COUNT: i32 = 18;
const RIDE_LIFT: f64 = 0.12;

function clamp01(v: f64): f64 {
    return Math.max(0, Math.min(1, v));
}

function smoothstep(lo: f64, hi: f64, x: f64): f64 {
    let t = clamp01((x - lo) / (hi - lo));
    return t * t * (3 - 2 * t);
}

function roadCenter(z: f64): f64 {
    return Math.sin(z * 0.035) * 2.2 + Math.sin(z * 0.011 + 1.7) * 1.4;
}

function heroZ(): f64 {
    return 3.8;
}

function cameraX(travel: f64): f64 {
    // A small right-side chase offset. The shader rotates the view back onto
    // the rider, producing a three-quarter rear camera while the bicycle stays
    // aligned with the direction of travel.
    return roadCenter(travel + heroZ()) + 1.05;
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
    focalScale: f32 = 1;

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
        ndcX: f32 = 1,
        ndcY: f32 = 1,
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
        // Match the atmosphere lens: effort slightly widens the chase lens,
        // focalScale widens it further on tall (portrait) viewports.
        u[15] = <f32>((1.28 - clamp01(effort) * 0.18) * <f64>this.focalScale);
        u[16] = this.colorR;
        u[17] = this.colorG;
        u[18] = this.colorB;
        u[19] = this.colorA;
        u[20] = ambient;
        u[21] = rim;
        u[22] = fog;
        u[23] = dawn;
        u[24] = travel;
        // g.y/g.z carry the responsive playfield compression. They are part
        // of the final vec4 and cost no extra uniform storage.
        u[25] = ndcX;
        u[26] = ndcY;
        // Negative orbit reveals the drivetrain-side three-quarter rear view.
        // Effort adds a few degrees, making speed spatial rather than only a
        // HUD number.
        u[27] = <f32>(-0.31 - clamp01(effort) * 0.045);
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
    stageWidth: f64 = 640;
    stageHeight: f64 = 400;
    ndcScaleX: f64 = 1;
    ndcScaleY: f64 = 1;
    focalScale: f64 = 1;
    gpu: GPUCanvas? = null;
    envShader: GPUShaderModule? = null;
    meshShader: GPUShaderModule? = null;
    envPipeline: GPUPipeline? = null;
    meshPipeline: GPUPipeline? = null;
    postShader: GPUShaderModule? = null;
    brightPipeline: GPUPipeline? = null;
    blurPipeline: GPUPipeline? = null;
    postPipeline: GPUPipeline? = null;
    postSampler: GPUSampler? = null;
    envBindGroup: GPUBindGroup? = null;
    envUbo: GPUBuffer? = null;
    depthTex: GPUTexture? = null;
    depthView: GPUTextureView? = null;
    sceneTex: GPUTexture? = null;
    sceneView: GPUTextureView? = null;
    bloomATex: GPUTexture? = null;
    bloomAView: GPUTextureView? = null;
    bloomBTex: GPUTexture? = null;
    bloomBView: GPUTextureView? = null;
    brightBindGroup: GPUBindGroup? = null;
    blurBindGroup: GPUBindGroup? = null;
    postBindGroup: GPUBindGroup? = null;
    passDesc: GPUPassDesc = new GPUPassDesc();
    scenePassDesc: GPUPassDesc = new GPUPassDesc();
    bloomAPassDesc: GPUPassDesc = new GPUPassDesc();
    bloomBPassDesc: GPUPassDesc = new GPUPassDesc();
    finalPassDesc: GPUPassDesc = new GPUPassDesc();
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
    wisp: MeshModel = new MeshModel();
    gate: MeshModel = new MeshModel();
    citadel: MeshModel = new MeshModel();
    clouds: Array<CloudInstance> = [];
    wispInstanceCount: u32 = 0;
    gateInstanceCount: u32 = 0;
    lanternInstanceCount: u32 = 0;
    citadelInstanceCount: u32 = 0;
    seedInstanceCount: u32 = 0;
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
    booted: bool = false;
    scrollProp: PropertyNumber? = null;
    effortProp: PropertyNumber? = null;
    flowProp: PropertyNumber? = null;
    fatigueProp: PropertyNumber? = null;
    dawnProp: PropertyNumber? = null;
    crankProp: PropertyNumber? = null;
    nextWispProp: PropertyNumber? = null;
    nextGateProp: PropertyNumber? = null;
    streakProp: PropertyNumber? = null;
    strokeCountProp: PropertyNumber? = null;
    strokeGradeProp: PropertyNumber? = null;
    finishedProp: PropertyBoolean? = null;
    scroll: f64 = 0;
    nextWisp: i32 = 0;
    nextGate: i32 = 0;
    lastWispIndex: i32 = -1;
    lastGateIndex: i32 = -1;
    wispPulse: f64 = 0;
    gatePulse: f64 = 0;
    flowNow: f64 = 0;
    streak: i32 = 0;
    strokeGrade: i32 = 0;
    lastStrokeCount: i32 = -1;
    lastStrokeTime: f64 = 0;
    finished: bool = false;

    override init(context: Context): bool {
        // The layout runtime can re-enter init during startup/layout binding.
        // GPU canvases, pipelines and blob loading are expensive singletons for
        // this script instance, so only the first entry may allocate them.
        if (this.booted) {
            return true;
        }
        this.booted = true;
        this.context = context;
        this.sf = Float32Array.wrap(this.scratch);
        this.gpu = context.gpuCanvas(0, 0);

        // Art direction is data, not baked geometry: the shader receives the
        // normalized anchor and model scale for each mesh. The pack itself is
        // viewport-independent.
        this.rider.tx = 0.0;
        this.rider.ty = <f32>(-0.362 + RIDE_LIFT);
        this.rider.tz = <f32>heroZ();
        this.rider.sx = 1.62;
        this.rider.sy = 1.62;
        this.rider.sz = 1.62;
        this.rider.colorR = 0.88;
        this.rider.colorG = 0.93;
        this.rider.colorB = 1.0;
        this.rider.ambient = 0.46;
        this.rider.rim = 0.22;
        this.rider.fog = 0.20;
        this.rider.mode = 1;
        this.bike.tx = 0;
        this.bike.ty = <f32>(-0.750 + RIDE_LIFT);
        this.bike.tz = <f32>heroZ();
        this.bike.sx = 1.62;
        this.bike.sy = 1.62;
        this.bike.sz = 1.62;
        this.bike.colorR = 0.38;
        this.bike.colorG = 0.82;
        this.bike.colorB = 0.66;
        this.bike.ambient = 0.40;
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
        this.wisp.mode = 4;
        this.wisp.colorR = 1.0;
        this.wisp.colorG = 0.68;
        this.wisp.colorB = 0.20;
        this.wisp.ambient = 0.48;
        this.wisp.rim = 0.34;
        this.wisp.fog = 0.20;
        this.gate.mode = 5;
        this.gate.colorR = 0.52;
        this.gate.colorG = 0.91;
        this.gate.colorB = 0.82;
        this.gate.ambient = 0.34;
        this.gate.rim = 0.28;
        this.gate.fog = 0.30;
        this.citadel.mode = 6;
        this.citadel.ambient = 0.30;
        this.citadel.rim = 0.20;
        this.citadel.fog = 0.48;
        this.road.colorR = 0.72;
        this.road.colorG = 0.64;
        this.road.colorB = 0.86;
        this.road.ambient = 0.18;
        this.road.rim = 0.05;
        this.road.fog = 0.55;
        this.makeCloudLayout();
        let vm = context.viewModel();
        if (vm != null) {
            this.scrollProp = vm.getNumber("scroll");
            this.effortProp = vm.getNumber("effort");
            this.flowProp = vm.getNumber("flow");
            this.fatigueProp = vm.getNumber("fatigue");
            this.dawnProp = vm.getNumber("dawn");
            this.crankProp = vm.getNumber("crankAngle");
            this.nextWispProp = vm.getNumber("nextWisp");
            this.nextGateProp = vm.getNumber("nextGate");
            this.streakProp = vm.getNumber("streak");
            this.strokeCountProp = vm.getNumber("strokeCount");
            this.strokeGradeProp = vm.getNumber("strokeGrade");
            this.finishedProp = vm.getBoolean("finished");
        }
        context.log("cloudway adapter: booting");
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
        // The 3D world is full-bleed at every aspect; the HUD layer handles
        // orientation layout on its own.
        let w = width > 0 ? width : 640;
        let h = height > 0 ? height : 400;
        this.stageWidth = w;
        this.stageHeight = h;
        this.ndcScaleX = 1;
        this.ndcScaleY = 1;

        // A wider lens in portrait keeps the ribbon edges and cloud sea in
        // frame; shared with the HUD's rider anchor so they stay aligned.
        let aspect = h > 0 ? w / h : 1.6;
        this.focalScale = aspect >= 1 ? 1.0 : 0.72 + 0.28 * clamp01((aspect - 0.45) / 0.55);
        let fs = <f32>this.focalScale;
        this.rider.focalScale = fs;
        this.bike.focalScale = fs;
        this.crank.focalScale = fs;
        this.road.focalScale = fs;
        this.wisp.focalScale = fs;
        this.gate.focalScale = fs;
        this.citadel.focalScale = fs;
        this.cloudTower.focalScale = fs;
        this.cloudSea.focalScale = fs;
        this.cloudIsland.focalScale = fs;

        // Translation is derived from the validated 1.48 contact fit rather
        // than hand-tuned per experiment, so pedal alignment and tyre contact
        // move together.
        let modelScale = 1.62;
        let lift = 0.4225287735 * (modelScale - 1.48);
        this.rider.sx = <f32>modelScale;
        this.rider.sy = <f32>modelScale;
        this.rider.sz = <f32>modelScale;
        this.rider.ty = <f32>(-0.421 + lift + RIDE_LIFT);
        this.bike.sx = <f32>modelScale;
        this.bike.sy = <f32>modelScale;
        this.bike.sz = <f32>modelScale;
        this.bike.ty = <f32>(-0.809 + lift + RIDE_LIFT);
        this.crank.sx = this.bike.sx;
        this.crank.sy = this.bike.sy;
        this.crank.sz = this.bike.sz;
        this.crank.ty = this.bike.ty;
    }

    override keyboardEvent(event: KeyboardEvent): bool {
        // Input is owned by the validated Flowstate game script. The world
        // adapter only reads the shared view model, preventing double drive.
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
        // Cloud copies occupy the leading instances. Gameplay markers, guide
        // lights, citadels and depth-correct windborne seeds share appended lanes.
        let byteCount = <u32>((this.clouds.length + 78) * 32);
        this.cloudInstanceBytes = Buffer.create(byteCount);
        this.cloudInstanceFloats = Float32Array.wrap(this.cloudInstanceBytes!);
        this.cloudInstanceBuffer = new GPUBuffer(BufferUsage.vertex, byteCount);
    }

    makePostPipelines(): void {
        let shader = this.postShader;
        if (shader == null) {
            return;
        }
        let color = new GPUColorTargetDesc();
        color.format = TextureFormat.rgba8unorm;

        let brightDesc = new GPUPipelineDesc();
        brightDesc.vertexModule = shader;
        brightDesc.fragmentModule = shader;
        brightDesc.fragmentEntryPoint = "bright_h";
        brightDesc.colorTargets = [color];
        this.brightPipeline = new GPUPipeline(brightDesc);

        let blurDesc = new GPUPipelineDesc();
        blurDesc.vertexModule = shader;
        blurDesc.fragmentModule = shader;
        blurDesc.fragmentEntryPoint = "blur_v";
        blurDesc.colorTargets = [color];
        this.blurPipeline = new GPUPipeline(blurDesc);

        let postDesc = new GPUPipelineDesc();
        postDesc.vertexModule = shader;
        postDesc.fragmentModule = shader;
        postDesc.fragmentEntryPoint = "composite";
        postDesc.colorTargets = [color];
        this.postPipeline = new GPUPipeline(postDesc);
        this.postSampler = new GPUSampler(Filter.linear, Filter.linear, Filter.linear, WrapMode.clampToEdge, WrapMode.clampToEdge);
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

        let sceneAttachment = new GPUColorAttachment();
        sceneAttachment.loadOp = LoadOp.clear;
        sceneAttachment.storeOp = StoreOp.store;
        sceneAttachment.clearR = 0.01;
        sceneAttachment.clearG = 0.02;
        sceneAttachment.clearB = 0.07;
        sceneAttachment.clearA = 1;
        this.scenePassDesc.color = [sceneAttachment];
        this.scenePassDesc.depthLoadOp = LoadOp.clear;
        this.scenePassDesc.depthStoreOp = StoreOp.discard;
        this.scenePassDesc.depthClearValue = 1;
        this.scenePassDesc.label = "cloudway scene";

        let bloomAAttachment = new GPUColorAttachment();
        bloomAAttachment.loadOp = LoadOp.clear;
        bloomAAttachment.storeOp = StoreOp.store;
        bloomAAttachment.clearA = 1;
        this.bloomAPassDesc.color = [bloomAAttachment];
        this.bloomAPassDesc.label = "cloudway bloom horizontal";

        let bloomBAttachment = new GPUColorAttachment();
        bloomBAttachment.loadOp = LoadOp.clear;
        bloomBAttachment.storeOp = StoreOp.store;
        bloomBAttachment.clearA = 1;
        this.bloomBPassDesc.color = [bloomBAttachment];
        this.bloomBPassDesc.label = "cloudway bloom vertical";

        let finalAttachment = new GPUColorAttachment();
        finalAttachment.loadOp = LoadOp.clear;
        finalAttachment.storeOp = StoreOp.store;
        finalAttachment.clearA = 1;
        this.finalPassDesc.color = [finalAttachment];
        this.finalPassDesc.label = "cloudway post composite";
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
            this.postShader = c.shader("worldpost");
        } else if (this.bootStage == 2) {
            this.makeEnvPipeline();
        } else if (this.bootStage == 3) {
            this.makeMeshPipeline();
            this.makePostPipelines();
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
            this.wisp.load(c, "wisp");
            this.gate.load(c, "gate");
            this.citadel.load(c, "citadel");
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
                this.wisp.prepareStatic(p);
                this.gate.prepareStatic(p);
                this.citadel.prepareStatic(p);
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
            if (!this.wisp.framesComplete()) {
                this.wisp.uploadNextFrame();
                pending = true;
            }
            if (!this.gate.framesComplete()) {
                this.gate.uploadNextFrame();
                pending = true;
            }
            if (!this.citadel.framesComplete()) {
                this.citadel.uploadNextFrame();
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
        this.wispPulse = Math.max(0, this.wispPulse - seconds * 1.65);
        this.gatePulse = Math.max(0, this.gatePulse - seconds * 1.35);
        if (!this.meshesReady) {
            this.boot();
        }
        // Presentation adapter: the Luau game remains the source of truth for
        // speed, score, fatigue, objects and finish state. Cloudway consumes
        // those outputs rather than running a parallel game simulation.
        let scroll = 0.0;
        let sp = this.scrollProp;
        if (sp != null) {
            scroll = sp.value;
        }
        this.scroll = scroll;
        this.travel = scroll * TRAVEL_PER_SCROLL;
        let nw = this.nextWispProp;
        if (nw != null) {
            this.nextWisp = <i32>Math.floor(nw.value);
        }
        if (this.lastWispIndex < 0) {
            this.lastWispIndex = this.nextWisp;
        } else if (this.nextWisp != this.lastWispIndex) {
            this.wispPulse = 1;
            this.lastWispIndex = this.nextWisp;
        }
        let ng = this.nextGateProp;
        if (ng != null) {
            this.nextGate = <i32>Math.floor(ng.value);
        }
        if (this.lastGateIndex < 0) {
            this.lastGateIndex = this.nextGate;
        } else if (this.nextGate != this.lastGateIndex) {
            this.gatePulse = 1;
            this.lastGateIndex = this.nextGate;
        }
        let st = this.streakProp;
        if (st != null) {
            this.streak = <i32>Math.floor(st.value);
        }
        let sc = this.strokeCountProp;
        if (sc != null) {
            let count = <i32>Math.floor(sc.value);
            if (count != this.lastStrokeCount) {
                this.lastStrokeCount = count;
                this.lastStrokeTime = this.time;
            }
        }
        let sg = this.strokeGradeProp;
        if (sg != null) {
            this.strokeGrade = <i32>Math.floor(sg.value);
        }
        let fin = this.finishedProp;
        if (fin != null) {
            this.finished = fin.value;
        }
        let ep = this.effortProp;
        if (ep != null) {
            this.drive = clamp01(ep.value);
        }
        let fp = this.fatigueProp;
        if (fp != null) {
            this.fatigue = clamp01(fp.value);
        }
        // Momentary flow feeds the road's lit runway and wisp behaviour; it
        // is eased so single-frame writes don't strobe the emissive lanes.
        let fl = this.flowProp;
        let flowTarget = 0.0;
        if (fl != null) {
            flowTarget = clamp01(fl.value);
        }
        this.flowNow += (flowTarget - this.flowNow) * (1 - Math.exp(-5 * seconds));
        // The environment uses its fourth uniform as the dawn/reveal amount.
        // Eased toward the game's cumulative dawn so a restart fades instead
        // of snapping the sky back to night.
        let dp = this.dawnProp;
        let dawnTarget = 0.0;
        if (dp != null) {
            dawnTarget = clamp01(dp.value);
        }
        this.flow += (dawnTarget - this.flow) * (1 - Math.exp(-2.5 * seconds));
        // Road env lanes carry stroke state: flow, stroke age, last grade.
        this.road.colorR = <f32>this.flowNow;
        this.road.colorG = <f32>Math.min(this.time - this.lastStrokeTime, 9.0);
        this.road.colorB = <f32>this.strokeGrade;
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
        sf[7] = <f32>this.focalScale;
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

    ensurePostTargets(w: u32, h: u32): void {
        let existing = this.sceneTex;
        if (existing != null && existing.width == w && existing.height == h && this.brightBindGroup != null && this.blurBindGroup != null && this.postBindGroup != null) {
            return;
        }
        let envUbo = this.envUbo;
        let brightPipeline = this.brightPipeline;
        let blurPipeline = this.blurPipeline;
        let postPipeline = this.postPipeline;
        let sampler = this.postSampler;
        if (envUbo == null || brightPipeline == null || blurPipeline == null || postPipeline == null || sampler == null) {
            return;
        }

        let oldSceneView = this.sceneView;
        let oldScene = this.sceneTex;
        let oldAView = this.bloomAView;
        let oldA = this.bloomATex;
        let oldBView = this.bloomBView;
        let oldB = this.bloomBTex;
        if (oldSceneView != null) { oldSceneView.release(); }
        if (oldScene != null) { oldScene.release(); }
        if (oldAView != null) { oldAView.release(); }
        if (oldA != null) { oldA.release(); }
        if (oldBView != null) { oldBView.release(); }
        if (oldB != null) { oldB.release(); }

        let sceneDesc = new GPUTextureDesc();
        sceneDesc.width = w;
        sceneDesc.height = h;
        sceneDesc.format = TextureFormat.rgba8unorm;
        sceneDesc.textureType = TextureType.texture2D;
        sceneDesc.renderTarget = true;
        this.sceneTex = new GPUTexture(sceneDesc);
        this.sceneView = this.sceneTex!.view();

        let bw = <u32>Math.max(1, Math.floor(<f64>w * 0.5));
        let bh = <u32>Math.max(1, Math.floor(<f64>h * 0.5));
        let bloomDesc = new GPUTextureDesc();
        bloomDesc.width = bw;
        bloomDesc.height = bh;
        bloomDesc.format = TextureFormat.rgba8unorm;
        bloomDesc.textureType = TextureType.texture2D;
        bloomDesc.renderTarget = true;
        this.bloomATex = new GPUTexture(bloomDesc);
        this.bloomAView = this.bloomATex!.view();
        this.bloomBTex = new GPUTexture(bloomDesc);
        this.bloomBView = this.bloomBTex!.view();

        this.scenePassDesc.color[0].view = this.sceneView;
        this.scenePassDesc.depthView = this.depthView;
        this.bloomAPassDesc.color[0].view = this.bloomAView;
        this.bloomBPassDesc.color[0].view = this.bloomBView;

        this.brightBindGroup = new GPUBindGroup(
            brightPipeline.getBindGroupLayout(0),
            [new GPUBindGroupUBO(0, envUbo)],
            [new GPUBindGroupTexture(1, this.sceneView!)],
            [new GPUBindGroupSampler(2, sampler)],
        );
        this.blurBindGroup = new GPUBindGroup(
            blurPipeline.getBindGroupLayout(0),
            [new GPUBindGroupUBO(0, envUbo)],
            [new GPUBindGroupTexture(1, this.bloomAView!)],
            [new GPUBindGroupSampler(2, sampler)],
        );
        this.postBindGroup = new GPUBindGroup(
            postPipeline.getBindGroupLayout(0),
            [new GPUBindGroupUBO(0, envUbo)],
            [new GPUBindGroupTexture(1, this.sceneView!), new GPUBindGroupTexture(3, this.bloomBView!)],
            [new GPUBindGroupSampler(2, sampler)],
        );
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
        let camX = <f32>cameraX(this.travel);
        mesh.writeUniforms(
            this.stageWidth,
            this.stageHeight,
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
            <f32>this.ndcScaleX,
            <f32>this.ndcScaleY,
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
        for (let i = 0; i < this.clouds.length; i++) {
            let c = this.clouds[i];
            let u = positiveFract(c.zBase - (this.travel * c.rate) / span);
            let z = 8.0 + u * span;
            // Clouds are composed in camera-relative lateral/depth space and
            // then inverse-rotated into world coordinates. The orbit is strong
            // enough that naive world-space side offsets collapse back into the
            // road vanishing point; this keeps the cloud sea distributed across
            // the whole frame while preserving true perspective depth.
            let yaw = -0.31 - clamp01(this.drive) * 0.045;
            let cy = Math.cos(yaw);
            let sy = Math.sin(yaw);
            let bend = roadCenter(this.travel + z) - roadCenter(this.travel + heroZ());
            let desiredX = c.lateral + bend * 0.42;
            let invX = desiredX * cy + z * sy;
            let invZ = -desiredX * sy + z * cy;
            let x = cameraX(this.travel) + invX;
            let breathe = 1.0 + Math.sin((this.time / c.period) * Math.PI * 2 + c.phase) * 0.018;
            let bob = Math.sin((this.time / (c.period * 1.7)) * Math.PI * 2 + c.phase) * 0.08;
            let o = i * 8;
            data[o] = <f32>x;
            data[o + 1] = <f32>(c.y + bob);
            data[o + 2] = <f32>invZ;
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
            <f32>cameraX(this.travel),
            0,
            0,
            0.50,
            0.045,
            0.82,
            <f32>this.flow,
            0,
            <f32>this.travel,
            1,
            1,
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

    writeGameplayInstances(): void {
        let data = this.cloudInstanceFloats;
        let bytes = this.cloudInstanceBytes;
        let buffer = this.cloudInstanceBuffer;
        if (data == null || bytes == null || buffer == null) {
            return;
        }
        let base = this.clouds.length;
        this.wispInstanceCount = 0;
        this.gateInstanceCount = 0;

        // Wisps are sparse directional rewards, not generic collectible spam.
        // Four lookahead slots are enough because the player only reads the
        // next cluster while the far ones remain atmospheric glints.
        for (let slot = 0; slot < 4; slot++) {
            let index = this.nextWisp + slot;
            if (index >= WISP_COUNT) {
                continue;
            }
            let station = WISP_FIRST + <f64>index * WISP_STEP;
            let z = heroZ() + (station - this.scroll) * TRAVEL_PER_SCROLL;
            if (z <= heroZ() + 0.32 || z >= 125.0) {
                continue;
            }
            let seed = seeded01(31 + <f64>index * 7);
            let side = index % 2 == 0 ? -1.0 : 1.0;
            let inFlow = this.streak >= 4;
            // In flow the wisp bends onto the riding line and meets the
            // rider; otherwise it stays out at its edge and reads smaller.
            let lateral = side * 0.95;
            if (inFlow) {
                lateral *= smoothstep(2.0, 14.0, z - heroZ());
            }
            let bob = Math.sin(this.time * 2.0 + <f64>index * 0.73) * 0.075;
            let scale = (0.62 + seed * 0.10 + <f32>this.flowNow * 0.08) * <f32>(1.0 + this.wispPulse * 0.18);
            if (!inFlow) {
                scale *= 0.7;
            }
            let slotIndex = base + <i32>this.wispInstanceCount;
            let o = slotIndex * 8;
            data[o] = <f32>(roadCenter(this.travel + z) + lateral);
            data[o + 1] = <f32>(-0.58 + bob);
            data[o + 2] = <f32>z;
            data[o + 3] = <f32>scale;
            data[o + 4] = <f32>scale;
            data[o + 5] = <f32>scale;
            data[o + 6] = <f32>(<f64>index * 0.91 + seed * 3.0);
            data[o + 7] = 0;
            this.wispInstanceCount += 1;
        }

        // Gates are full-width ceremonial cloudway arches. They sit on the
        // ribbon rather than floating in front of it, so the rider physically
        // passes through the frame at the exact scroll station.
        let gateBase = base + 4;
        for (let slot = 0; slot < 3; slot++) {
            let index = this.nextGate + slot;
            if (index >= GATE_STATIONS.length) {
                continue;
            }
            let station = GATE_STATIONS[index];
            let z = heroZ() + (station - this.scroll) * TRAVEL_PER_SCROLL;
            if (z <= heroZ() + 0.34 || z >= 135.0) {
                continue;
            }
            let proximity = clamp01(1.0 - Math.abs(z - heroZ()) / 28.0);
            let scale = (1.22 + proximity * 0.12) * <f32>(1.0 + this.gatePulse * 0.10);
            let slotIndex = gateBase + <i32>this.gateInstanceCount;
            let o = slotIndex * 8;
            data[o] = <f32>roadCenter(this.travel + z);
            data[o + 1] = <f32>-1.27;
            data[o + 2] = <f32>z;
            data[o + 3] = <f32>scale;
            data[o + 4] = <f32>scale;
            data[o + 5] = <f32>scale;
            data[o + 6] = 0;
            data[o + 7] = 0;
            this.gateInstanceCount += 1;
        }
        // Guide lights are the structured density layer borrowed from the
        // best-in-class references: repeated, rhythmic, road-snapped furniture
        // rather than random particle scatter. Eight stations times two edges
        // recycle through a bounded depth corridor. They make acceleration
        // visible in the near field and give the floating ribbon a crafted
        // navigation system instead of an empty pink carpet.
        this.lanternInstanceCount = 0;
        let lanternBase = base + 7;
        let corridor = 112.0;
        for (let stationIndex = 0; stationIndex < 14; stationIndex++) {
            let stationSeed = seeded01(1200 + <f64>stationIndex * 19);
            let wrapped = positiveFract((<f64>stationIndex * 8.0 - this.travel) / corridor);
            let z = heroZ() + 3.2 + wrapped * corridor;
            let depth01 = clamp01((z - heroZ()) / corridor);
            let nearFade = clamp01((z - heroZ() - 2.2) / 3.2);
            let farFade = clamp01((corridor + heroZ() - z) / 16.0);
            let fade = Math.min(nearFade, farFade);
            for (let sideIndex = 0; sideIndex < 2; sideIndex++) {
                let side = sideIndex == 0 ? -1.0 : 1.0;
                let slotIndex = lanternBase + <i32>this.lanternInstanceCount;
                let o = slotIndex * 8;
                let pulse = 0.5 + 0.5 * Math.sin(this.time * 2.4 + <f64>stationIndex * 0.9 + side * 0.7);
                let scale = (0.38 + stationSeed * 0.05 + pulse * 0.035) * fade;
                data[o] = <f32>(roadCenter(this.travel + z) + side * 1.95);
                data[o + 1] = <f32>(-0.42 + stationSeed * 0.16 + pulse * 0.045);
                data[o + 2] = <f32>z;
                data[o + 3] = <f32>scale;
                data[o + 4] = <f32>(scale * 1.52);
                data[o + 5] = <f32>scale;
                data[o + 6] = <f32>(stationSeed * 4.0 + side);
                // vcolor.x variant: 1 mint edge, 2 warm pearl edge. Zero is
                // reserved for ordinary golden gameplay wisps.
                data[o + 7] = <f32>(side < 0 ? 1.0 : 2.0);
                this.lanternInstanceCount += 1;
            }
        }
        // Floating citadels are the distant destination layer: authored
        // architectural silhouettes, not random background noise. They move at
        // reduced parallax so they feel massive, while remaining bound to the
        // same curving cloudway coordinate system as the ribbon.
        this.citadelInstanceCount = 0;
        let citadelBase = base + 35;
        let citadelSpan = 220.0;
        for (let ci = 0; ci < 6; ci++) {
            let seed = seeded01(1700 + <f64>ci * 23);
            let seed2 = seeded01(1810 + <f64>ci * 29);
            let wrapped = positiveFract((<f64>ci * 43.0 - this.travel * 0.34) / citadelSpan);
            let z = 46.0 + wrapped * citadelSpan;
            let side = ci % 2 == 0 ? -1.0 : 1.0;
            let slotIndex = citadelBase + <i32>this.citadelInstanceCount;
            let o = slotIndex * 8;
            let scale = 2.55 + seed * 1.75;
            // Place landmarks in desired camera-relative composition space,
            // then inverse-rotate through the same chase yaw used by the mesh
            // shader. Without this inverse transform the orbit itself swings
            // far lateral objects back behind the ribbon, which is why simple
            // world-space side offsets were invisible.
            let yaw = -0.31 - clamp01(this.drive) * 0.045;
            let cy = Math.cos(yaw);
            let sy = Math.sin(yaw);
            let bend = roadCenter(this.travel + z) - roadCenter(this.travel + heroZ());
            let desiredX = side * (11.5 + seed2 * 9.0) + bend * 0.38;
            let invX = desiredX * cy + z * sy;
            let invZ = -desiredX * sy + z * cy;
            data[o] = <f32>(cameraX(this.travel) + invX);
            data[o + 1] = <f32>(-1.35 + seed * 1.1);
            data[o + 2] = <f32>invZ;
            data[o + 3] = <f32>(scale * (0.88 + seed2 * 0.24));
            data[o + 4] = <f32>scale;
            data[o + 5] = <f32>scale;
            data[o + 6] = 0;
            data[o + 7] = 0;
            this.citadelInstanceCount += 1;
        }

        // The repeating citadels establish that the kingdom is inhabited, but
        // the ride also needs a true destination. Anchor one monumental sunlit
        // citadel to the validated finish-distance station; it enters the far
        // clip only near the end instead of being a generic looping landmark.
        let finishZ = heroZ() + (CITADEL_STATION - this.scroll) * TRAVEL_PER_SCROLL;
        if (finishZ > heroZ() + 1.2 && finishZ < 155.0) {
            let slotIndex = citadelBase + <i32>this.citadelInstanceCount;
            let o = slotIndex * 8;
            let approach = clamp01(1.0 - (finishZ - heroZ()) / 150.0);
            let scale = 1.55 + approach * 0.35;
            data[o] = <f32>roadCenter(this.travel + finishZ);
            data[o + 1] = <f32>(-1.62 + approach * 0.16);
            data[o + 2] = <f32>finishZ;
            data[o + 3] = <f32>scale;
            data[o + 4] = <f32>scale;
            data[o + 5] = <f32>scale;
            data[o + 6] = 0;
            data[o + 7] = 0;
            this.citadelInstanceCount += 1;
        }
        // Windborne seed motes are real depth-tested mesh instances, not a
        // screenspace rain overlay. A fixed pool advances through a bounded
        // 34-unit corridor: some pass in front of the rider, some behind, and
        // both wrap points fade out before the population reseeds. This is the
        // small foreground/background occlusion cue that makes the chase camera
        // feel volumetric rather than like a flat moving backdrop.
        this.seedInstanceCount = 0;
        let seedBase = base + 42;
        for (let si = 0; si < 36; si++) {
            let fs = <f64>si;
            let h1 = seeded01(2300 + fs * 11);
            let h2 = seeded01(2400 + fs * 17);
            let h3 = seeded01(2500 + fs * 23);
            let corridorSeed = 34.0;
            let wrapped = positiveFract((h1 * corridorSeed + this.travel * (0.72 + h2 * 0.28) + this.time * (0.10 + h3 * 0.16)) / corridorSeed);
            let z = 0.85 + wrapped * corridorSeed;
            let nearFade = clamp01((z - 0.85) / 1.8);
            let farFade = clamp01((34.8 - z) / 8.0);
            let fade = Math.min(nearFade, farFade);
            let phase = h1 * Math.PI * 2;
            let scale = (0.026 + h2 * 0.031) * fade * (0.78 + clamp01(this.drive) * 0.34);
            if (scale <= 0.001) {
                continue;
            }
            let slotIndex = seedBase + <i32>this.seedInstanceCount;
            let o = slotIndex * 8;
            data[o] = <f32>(roadCenter(this.travel + z) + (h2 - 0.5) * 7.2 + Math.sin(this.time * 0.9 + phase) * 0.22);
            data[o + 1] = <f32>(-0.72 + h3 * 3.15 + Math.sin(this.time * (1.1 + h2) + phase) * 0.12);
            data[o + 2] = <f32>z;
            data[o + 3] = <f32>scale;
            data[o + 4] = <f32>(scale * 1.25);
            data[o + 5] = <f32>(scale * 0.78);
            data[o + 6] = <f32>(phase + h2 * 3.0);
            // Variant 3: pale seed mote; distinct from collectible gold wisps
            // and the mint/pearl roadside guide lights.
            data[o + 7] = 3;
            this.seedInstanceCount += 1;
        }
        buffer.update(<u32>(base * 32), bytes, 78 * 32, <u32>(base * 32));
    }

    drawObjectKind(pass: GPURenderPass, mesh: MeshModel, instanceOffset: u32, instanceCount: u32): void {
        if (instanceCount == 0 || !mesh.hasRenderableFrames() || mesh.normalBuffer == null || mesh.colorBuffer == null || mesh.indexBuffer == null || mesh.bindGroup == null || this.cloudInstanceBuffer == null) {
            return;
        }
        mesh.writeUniforms(
            this.stageWidth,
            this.stageHeight,
            this.time,
            this.drive,
            0,
            0,
            0,
            0,
            1,
            1,
            1,
            <f32>cameraX(this.travel),
            0,
            0,
            mesh.ambient,
            mesh.rim,
            mesh.fog,
            <f32>this.flow,
            mesh.mode,
            <f32>this.travel,
            <f32>this.ndcScaleX,
            <f32>this.ndcScaleY,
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

    drawGameplayObjects(pass: GPURenderPass): void {
        this.writeGameplayInstances();
        let base = <u32>(this.clouds.length * 32);
        // Gates warm up while the rider is in flow; wisps always carry the
        // golden reward color.
        let inFlow = this.streak >= 4;
        if (inFlow) {
            this.gate.colorR = 0.92;
            this.gate.colorG = 0.72;
            this.gate.colorB = 0.28;
        } else {
            this.gate.colorR = 0.52;
            this.gate.colorG = 0.91;
            this.gate.colorB = 0.82;
        }
        this.drawObjectKind(pass, this.citadel, base + 35 * 32, this.citadelInstanceCount);
        this.drawObjectKind(pass, this.gate, base + 4 * 32, this.gateInstanceCount);
        this.drawObjectKind(pass, this.wisp, base, this.wispInstanceCount);
        this.drawObjectKind(pass, this.wisp, base + 7 * 32, this.lanternInstanceCount);
        this.drawObjectKind(pass, this.wisp, base + 42 * 32, this.seedInstanceCount);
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
        // Cap internal raster cost at 1.5x. The final inverse composite still
        // maps exactly back into point space, while mobile DPR-3 devices avoid
        // shading nine pixels for every CSS pixel. This is the standard adaptive
        // quality tradeoff for a full-screen post chain; vector HUD remains native.
        let renderScale = Math.min(this.scale, this.scale > 2.0 ? 1.25 : 1.5);
        let w = <u32>Math.max(1, this.width * renderScale);
        let h = <u32>Math.max(1, this.height * renderScale);
        if (gpu.width != w || gpu.height != h) {
            gpu.resize(w, h);
        }
        this.ensureDepth(w, h);
        this.ensurePostTargets(w, h);
        this.writeEnvironmentUniforms();
        let pass = gpu.beginRenderPass(this.scenePassDesc);
        pass.setPipeline(envPipeline);
        pass.setBindGroup(0, envBg);
        pass.draw(3);
        if (this.ready) {
            // The world is full-bleed: no stage scissor anywhere.
            pass.setPipeline(meshPipeline);
            this.drawClouds(pass);
            this.drawModel(pass, this.road, 0);
            this.drawGameplayObjects(pass);
            let crankAngle = 0.0;
            let cp = this.crankProp;
            if (cp != null) {
                crankAngle = cp.value;
            }
            // The baked rider/crank clip advances at one pedal revolution per
            // animation second; the game exposes crankAngle in radians.
            let pedalTime = <f32>(crankAngle / (Math.PI * 2));
            this.drawModel(pass, this.bike, 0);
            this.drawModel(pass, this.crank, pedalTime);
            this.drawModel(pass, this.rider, pedalTime);
        }
        pass.finish();

        let brightPipeline = this.brightPipeline;
        let blurPipeline = this.blurPipeline;
        let postPipeline = this.postPipeline;
        let brightBg = this.brightBindGroup;
        let blurBg = this.blurBindGroup;
        let postBg = this.postBindGroup;
        if (brightPipeline != null && blurPipeline != null && postPipeline != null && brightBg != null && blurBg != null && postBg != null) {
            // Selective emission: horizontal extraction into half resolution,
            // vertical completion into a second half-resolution target, then a
            // single full-resolution cinematic composite. Keeping the vertical
            // blur out of the final pass avoids nine extra full-screen samples.
            let brightPass = gpu.beginRenderPass(this.bloomAPassDesc);
            brightPass.setPipeline(brightPipeline);
            brightPass.setBindGroup(0, brightBg);
            brightPass.draw(3);
            brightPass.finish();

            let blurPass = gpu.beginRenderPass(this.bloomBPassDesc);
            blurPass.setPipeline(blurPipeline);
            blurPass.setBindGroup(0, blurBg);
            blurPass.draw(3);
            blurPass.finish();

            let finalPass = gpu.beginRenderPass(this.finalPassDesc);
            finalPass.setPipeline(postPipeline);
            finalPass.setBindGroup(0, postBg);
            finalPass.draw(3);
            finalPass.finish();
        }
        // GPUCanvas is sized in device pixels while Renderer draws in points.
        // On a Retina surface the canvas image is therefore scale-times larger
        // than the layout unless the composite is inverse-scaled. At scale 1
        // this matrix is identity; at scale 2 it keeps the world centered in
        // the same viewport as the vector HUD instead of doubling it away.
        let invScale = renderScale > 0 ? 1.0 / renderScale : 1.0;
        renderer.save();
        renderer.transform(Mat2D.values(<f32>invScale, 0, 0, <f32>invScale, 0, 0));
        renderer.drawImage(gpu.image, this.sampler, BlendMode.srcOver, 1);
        renderer.restore();
    }
}
