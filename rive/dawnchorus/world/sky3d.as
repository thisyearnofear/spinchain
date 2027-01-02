// Dawn Chorus sky: the Flowstate cloud kingdom ported to sit behind the 2D
// rhythm board. Centred camera (no yaw orbit, no road bend), horizon at
// 0.40h, corridor kept clear under the road trapezoid. Draws nothing when
// no GPU canvas is available so the artboard gradient remains the fallback.

import { Layout, Context } from "rive/host";
import { Renderer } from "rive/renderer";
import { Mat2D } from "rive/mat2d";
import { BlendMode } from "rive/paint";
import { ImageSampler, ImageWrap, ImageFilter } from "rive/image";
import { clock } from "rive/os";
import { titleButtonY, titleButtonWidth } from "../ui/buttons";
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
import { PropertyNumber, PropertyBoolean, PropertyEnum } from "rive/data";
import { board } from "../core/notes";

// Shared camera pitch, mirrored as `PITCH` in cloudway.wgsl and mesh.wgsl:
// a -0.20 offset puts the horizon line at screen height 0.40 everywhere.
const PITCH: f64 = -0.20;
const IDLE_SPEED: f64 = 2.0;
const RIDE_SPEED: f64 = 9.0;
// Fixed instance-pool layout. The seed motes are numerous but tiny (a
// 24-vertex octahedron each); reserve slots once so quality scaling never
// reallocates the GPU buffer.
const MOTE_CAPACITY = 144;
const CITADEL_RESERVE = 7;
const RIDER_FAMILY_COUNT = 4;
const BIOME_OBJECT_RESERVE = 37;

function clamp01(v: f64): f64 {
    return Math.max(0, Math.min(1, v));
}

function positiveFract(v: f64): f64 {
    return v - Math.floor(v);
}

function seeded01(index: f64): f64 {
    let n = Math.sin(index * 127.1 + 311.7) * 43758.5453;
    return n - Math.floor(n);
}

// Frame-rate quality controller from the gpu-performance docs. Level 0 is
// full quality; the caller defines what each level means.
const kSlowFps: f64 = 45;
const kFastFps: f64 = 56;
const kMaxGap: f64 = 0.25;
const kGain: f64 = 1.12;
const kUpAfter: i32 = 4;
const kTrySteps: i32 = 2;
const kScript: f64 = 0.5;

class Quality {
    level: i32 = 0;
    private levels: i32;
    private frames: i32 = 0;
    private time: f64 = 0;
    private script: f64 = 0;
    private hold: i32 = 2;
    private fast: i32 = 0;
    private need: i32 = kUpAfter;
    private sinceUp: i32 = 100;
    private before: f64 = 0;
    private tried: i32 = 0;
    private gaps: i32 = 0;
    private stuck: f64 = 0;

    constructor(levels: i32) {
        this.levels = levels;
    }

    restart(): void {
        this.frames = 0;
        this.time = 0;
        this.script = 0;
        if (this.hold < 1) {
            this.hold = 1;
        }
    }

    tick(seconds: f64, scriptSeconds: f64): bool {
        if (seconds <= 0) {
            return false;
        }
        if (seconds <= kMaxGap) {
            this.gaps = 0;
        } else if (++this.gaps < 3) {
            return false;
        }
        this.frames++;
        this.time += seconds;
        this.script += scriptSeconds;
        if (this.time < 1) {
            return false;
        }
        let fps = <f64>this.frames / this.time;
        let busy = this.script >= this.time * kScript;
        this.frames = 0;
        this.time = 0;
        this.script = 0;
        this.sinceUp++;
        if (this.hold > 0) {
            this.hold--;
            return false;
        }
        if (fps >= kFastFps) {
            this.stuck = 0;
        }
        if (this.tried > 0) {
            if (fps < this.before * kGain) {
                this.hold = 1;
                if (this.tried < kTrySteps && this.level < this.levels - 1) {
                    this.level++;
                    this.tried++;
                    return true;
                }
                this.level -= this.tried;
                this.tried = 0;
                this.stuck = fps;
                return true;
            }
            this.tried = 0;
        }
        if (fps < kSlowFps && !busy && this.level < this.levels - 1
            && !(this.stuck > 0 && fps > this.stuck * 0.85)) {
            this.level++;
            this.before = fps;
            this.tried = 1;
            this.fast = 0;
            this.hold = 1;
            if (this.sinceUp <= 3) {
                this.need = this.need >= 32 ? 64 : this.need * 2;
            }
            return true;
        }
        this.fast = fps >= kFastFps ? this.fast + 1 : 0;
        if (this.fast >= this.need && this.level > 0) {
            this.level--;
            this.fast = 0;
            this.hold = 2;
            this.sinceUp = 0;
            this.need = kUpAfter;
            return true;
        }
        return false;
    }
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
    uniformBytes: ArrayBuffer = new ArrayBuffer(128);
    uniforms: Float32Array = new Float32Array(0);
    ambient: f32 = 0.34;
    rim: f32 = 0.16;
    fog: f32 = 0.35;
    mode: f32 = 0;
    colorR: f32 = 1;
    colorG: f32 = 1;
    colorB: f32 = 1;
    colorA: f32 = 1;
    focalScale: f32 = 1;
    frameMix: f32 = 0;
    // g.x rides the travel lane of the uniform; for the cloak it is the wave
    // phase in turns. g.w is the rider-family lean roll in radians.
    gx: f32 = 0;
    gw: f32 = 0;
    useGx: bool = false;
    // a.w slot: rider-family yaw (radians) for the title's three-quarter hero.
    yaw: f32 = 0;

    load(context: Context, blobName: string): bool {
        this.name = blobName;
        let asset = context.blob(blobName);
        if (asset == null || asset.byteLength < 48) {
            context.log("missing mesh pack " + blobName);
            return false;
        }
        // 1.14.1: BlobAsset no longer converts implicitly to ArrayBuffer.
        let bytes = asset!.toArrayBuffer();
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
        let colorOffset = this.frameOffset + <f64>this.frameCount * vc * 12;
        let colorBytes = normalBytes;
        if (<f64>bytes.byteLength >= colorOffset + vc * 12) {
            colorBytes = copyRange(bytes, colorOffset, vc * 12);
        }
        this.colorBuffer = new GPUBuffer(BufferUsage.vertex, <u32>(vc * 12), colorBytes, true);
        this.ubo = new GPUBuffer(BufferUsage.uniform, 128);
        this.bindGroup = new GPUBindGroup(meshPipeline.getBindGroupLayout(0), [new GPUBindGroupUBO(0, this.ubo!)]);
    }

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
        ambient: f32,
        rim: f32,
        fog: f32,
        dawn: f32,
        mode: f32,
        travel: f32,
        waveAge: f32 = 99,
        wavePower: f32 = 0,
        wakeDensity: f32 = 0,
        firstLight: f32 = 0,
        cameraZoom: f32 = 1,
    ): void {
        let u = this.uniforms;
        u[0] = <f32>width;
        u[1] = <f32>height;
        u[2] = <f32>time;
        u[3] = this.yaw;
        if (mode == 7) {
            // The staff notes come from the board so a chord judged in one
            // frame keeps both of its strikes.
            let thread = board().scoreThread;
            for (let j = 0; j < 4; j++) {
                u[4 + j] = thread[j];
            }
        } else {
            // b.x flags the painted Sunweaver bicycle; b.y flags the
            // Blender Keeper cyclist authored directly in bike coordinates.
            u[4] = this.name == "bike" ? 1 : 0;
            u[5] = this.name == "rider" ? 1 : 0;
            u[6] = 0;
            u[7] = 1;
        }
        u[8] = 1;
        u[9] = 1;
        u[10] = 0;
        u[11] = mode;
        // Centred camera: the world moves, the camera stays at the origin.
        u[12] = 0;
        u[13] = 0;
        u[14] = 0;
        u[15] = <f32>(1.28 * <f64>this.focalScale);
        u[16] = this.colorR;
        u[17] = this.colorG;
        u[18] = this.colorB;
        u[19] = this.colorA;
        u[20] = ambient;
        u[21] = rim;
        u[22] = fog;
        u[23] = dawn;
        u[24] = this.useGx ? this.gx : travel;
        u[25] = cameraZoom;
        u[26] = cameraZoom;
        u[27] = this.gw;
        // h: Dawnwave age/power, persistent wake density, First Light.
        u[28] = waveAge;
        u[29] = wavePower;
        u[30] = wakeDensity;
        u[31] = firstLight;
        u[10] = this.frameMix;
        let ubo = this.ubo;
        if (ubo != null) {
            ubo.update(0, this.uniformBytes, 0, 128);
        }
    }
}

export class Sky extends Layout {
    context: Context? = null;
    width: f64 = 390;
    height: f64 = 844;
    scale: f64 = 1;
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
    scenePassDesc: GPUPassDesc = new GPUPassDesc();
    bloomAPassDesc: GPUPassDesc = new GPUPassDesc();
    bloomBPassDesc: GPUPassDesc = new GPUPassDesc();
    finalPassDesc: GPUPassDesc = new GPUPassDesc();
    scratch: ArrayBuffer = new ArrayBuffer(128);
    sf: Float32Array = new Float32Array(0);
    sampler: ImageSampler = ImageSampler(ImageWrap.clamp, ImageWrap.clamp, ImageFilter.bilinear);
    cloudTower: MeshModel = new MeshModel();
    cloudSea: MeshModel = new MeshModel();
    cloudIsland: MeshModel = new MeshModel();
    wisp: MeshModel = new MeshModel();
    citadel: MeshModel = new MeshModel();
    cloudArch: MeshModel = new MeshModel();
    neonTower: MeshModel = new MeshModel();
    neonGate: MeshModel = new MeshModel();
    gardenArch: MeshModel = new MeshModel();
    gardenTree: MeshModel = new MeshModel();
    whale: MeshModel = new MeshModel();
    rider: MeshModel = new MeshModel();
    bike: MeshModel = new MeshModel();
    crank: MeshModel = new MeshModel();
    cloak: MeshModel = new MeshModel();
    clouds: Array<CloudInstance> = [];
    citadelInstanceCount: u32 = 0;
    moteInstanceCount: u32 = 0;
    cloudInstanceBytes: ArrayBuffer? = null;
    cloudInstanceFloats: Float32Array? = null;
    cloudInstanceBuffer: GPUBuffer? = null;
    meshesReady: bool = false;
    bootStage: i32 = 0;
    time: f64 = 0;
    travel: f64 = 0;
    speed: f64 = IDLE_SPEED;
    dawn: f64 = 0;
    progress: f64 = 0;
    beatPhase: f64 = 0;
    riding: bool = false;
    ready: bool = false;
    booted: bool = false;
    bloomOn: bool = true;
    clearBloom: bool = false;
    scriptSeconds: f64 = 0;
    quality: Quality = new Quality(3);
    progressProp: PropertyNumber? = null;
    dawnProp: PropertyNumber? = null;
    beatProp: PropertyNumber? = null;
    startedProp: PropertyBoolean? = null;
    speedProp: PropertyNumber? = null;
    nextLaneProp: PropertyNumber? = null;
    nextLane: f64 = 0;
    carveX: f64 = 0;
    routeProp: PropertyNumber? = null;
    route: f64 = 1;
    ticksProp: PropertyNumber? = null;
    songSecondsProp: PropertyNumber? = null;
    hitSeqProp: PropertyNumber? = null;
    hitLaneProp: PropertyNumber? = null;
    hitGradeProp: PropertyNumber? = null;
    finishedProp: PropertyBoolean? = null;
    levelProp: PropertyNumber? = null;
    skyOkProp: PropertyNumber? = null;
    forceFallbackProp: PropertyNumber? = null;
    forceFallback: bool = false;
    beatsPerBarProp: PropertyNumber? = null;
    awakeProps: Array<PropertyNumber?> = [];
    coverProp: PropertyNumber? = null;
    finaleProp: PropertyNumber? = null;
    whaleWakeProp: PropertyNumber? = null;
    waveSeqProp: PropertyNumber? = null;
    wavePowerProp: PropertyNumber? = null;
    waveAtProp: PropertyNumber? = null;
    worldWokenProp: PropertyNumber? = null;
    firstLightActiveProp: PropertyNumber? = null;
    firstLightReleaseProp: PropertyNumber? = null;
    duskRelapseProp: PropertyNumber? = null;
    screenProp: PropertyEnum? = null;
    finale: f64 = 0;
    whaleWake: f64 = 0;
    // Dawnwave render state. waveAge is measured on the song clock (waveAt
    // versus songSeconds), not wall/render time, so pauses freeze the front
    // with the chart exactly as the state contract requires.
    waveAge: f64 = 99;
    wavePower: f64 = 0;
    worldWoken: f64 = 0;
    firstLightActive: f64 = 0;
    // First Light presented to the shaders: the active four seconds plus the
    // musical release tail, so the extra visual layer resolves rather than
    // snapping off when the bonus ends.
    firstLightVisual: f64 = 0;
    releaseGlow: f64 = 0;
    duskRelapse: f64 = 0;
    // Flock formation flips at clean-phrase boundaries (0 shallow V, 1 arc).
    flockFormation: f64 = 0;
    flockFormationTarget: f64 = 0;
    lastFormationWave: i32 = -1;
    // Pedalling, lean and the shoulder drop. The crank turns half a
    // revolution per beat, phase-locked to the song clock; on menus it
    // idles. Lean eases out over 120 ms, the drop over 200 ms.
    pedalTicks: f64 = 0;
    // Sunweaver hero camera: 1 = title's three-quarter close shot, 0 = the
    // ride's rear chase view. Eased toward the goal each advance.
    portraitMix: f64 = 1;
    // Subtle world-only push-in (the 2D board never moves). Driven by earned
    // dawn, First Light and the finale; eased, never shaken.
    camZoom: f64 = 1;
    riderYaw: f64 = 0;
    riderSpan: f64 = 0.1;
    riderFoot: f64 = 0.96;
    riderX: f64 = 0;
    songTicks: f64 = 0;
    lastHitSeq: i32 = 0;
    lean: f64 = 0;
    leanAge: f64 = 9;
    // Stroke response: the upper body answers each judged hit (or dips on a
    // miss) through a weighted shoulder offset, so the feet and grips stay
    // locked. Times live on the song clock — pauses freeze the response.
    // strokeStrength: +drive for grades 0-2, -1 for a miss.
    strokeAt: f64 = 0;
    strokeStrength: f64 = 0;
    shoulderX: f64 = 0;
    shoulderY: f64 = 0;
    scarfKick: f64 = 0;
    finished: bool = false;
    ridingLevel: i32 = 0;
    awakeLevels: StaticArray<f64> = new StaticArray<f64>(4);

    override init(context: Context): bool {
        if (this.booted) {
            return true;
        }
        this.booted = true;
        this.context = context;
        this.sf = Float32Array.wrap(this.scratch);
        this.gpu = context.gpuCanvas(0, 0);

        this.cloudTower.colorR = 0.82;
        this.cloudTower.colorG = 0.87;
        this.cloudTower.colorB = 1.0;
        this.cloudSea.colorR = 0.76;
        this.cloudSea.colorG = 0.83;
        this.cloudSea.colorB = 0.98;
        this.cloudIsland.colorR = 0.84;
        this.cloudIsland.colorG = 0.89;
        this.cloudIsland.colorB = 1.0;
        this.wisp.mode = 4;
        this.wisp.colorR = 1.0;
        this.wisp.colorG = 0.68;
        this.wisp.colorB = 0.20;
        this.wisp.ambient = 0.48;
        this.wisp.rim = 0.34;
        this.wisp.fog = 0.20;
        this.citadel.mode = 6;
        this.citadel.useGx = true;
        this.citadel.ambient = 0.30;
        this.citadel.rim = 0.20;
        this.citadel.fog = 0.48;
        this.cloudArch.mode = 5;
        this.cloudArch.ambient = 0.34;
        this.cloudArch.rim = 0.55;
        this.cloudArch.fog = 0.42;
        this.neonTower.mode = 5;
        this.neonTower.ambient = 0.20;
        this.neonTower.rim = 0.78;
        this.neonTower.fog = 0.35;
        this.neonGate.mode = 5;
        this.neonGate.ambient = 0.18;
        this.neonGate.rim = 0.85;
        this.neonGate.fog = 0.28;
        this.gardenArch.mode = 5;
        this.gardenArch.ambient = 0.34;
        this.gardenArch.rim = 0.52;
        this.gardenArch.fog = 0.40;
        this.gardenTree.mode = 5;
        this.gardenTree.ambient = 0.38;
        this.gardenTree.rim = 0.62;
        this.gardenTree.fog = 0.40;
        this.whale.mode = 8;
        this.whale.useGx = true;
        this.whale.ambient = 0.48;
        this.whale.rim = 0.65;
        this.whale.fog = 0.28;
        this.rider.mode = 1;
        this.rider.ambient = 0.46;
        this.rider.rim = 0.22;
        this.rider.fog = 0.10;
        this.bike.mode = 2;
        this.bike.colorR = 0.38;
        this.bike.colorG = 0.82;
        this.bike.colorB = 0.66;
        this.bike.ambient = 0.40;
        this.bike.rim = 0.24;
        this.bike.fog = 0.10;
        this.crank.mode = 2;
        this.crank.colorR = 0.38;
        this.crank.colorG = 0.82;
        this.crank.colorB = 0.66;
        this.crank.ambient = 0.40;
        this.crank.rim = 0.24;
        this.crank.fog = 0.10;
        this.cloak.mode = 7;
        this.cloak.useGx = true;
        this.cloak.ambient = 0.46;
        this.cloak.rim = 0.18;
        this.cloak.fog = 0.10;
        this.makeCloudLayout();
        let vm = context.viewModel();
        if (vm != null) {
            this.progressProp = vm.getNumber("progress");
            this.dawnProp = vm.getNumber("dawn");
            this.beatProp = vm.getNumber("beatPhase");
            this.startedProp = vm.getBoolean("started");
            this.routeProp = vm.getNumber("routeId");
            this.ticksProp = vm.getNumber("songTicks");
            this.songSecondsProp = vm.getNumber("songSeconds");
            this.hitSeqProp = vm.getNumber("hitSeq");
            this.speedProp = vm.getNumber("speed");
            this.nextLaneProp = vm.getNumber("nextLane");
            this.hitLaneProp = vm.getNumber("hitLane");
            this.hitGradeProp = vm.getNumber("hitGrade");
            this.finishedProp = vm.getBoolean("finished");
            this.levelProp = vm.getNumber("level");
            this.skyOkProp = vm.getNumber("skyOk");
            this.forceFallbackProp = vm.getNumber("forceFallback");
            this.beatsPerBarProp = vm.getNumber("beatsPerBar");
            this.coverProp = vm.getNumber("coverShot");
            this.finaleProp = vm.getNumber("finale");
            this.whaleWakeProp = vm.getNumber("whaleWake");
            this.waveSeqProp = vm.getNumber("waveSeq");
            this.wavePowerProp = vm.getNumber("wavePower");
            this.waveAtProp = vm.getNumber("waveAt");
            this.worldWokenProp = vm.getNumber("worldWoken");
            this.firstLightActiveProp = vm.getNumber("firstLightActive");
            this.firstLightReleaseProp = vm.getNumber("firstLightRelease");
            this.duskRelapseProp = vm.getNumber("duskRelapse");
            this.screenProp = vm.getEnum("screen");
            let awakeNames = ["awake0", "awake1", "awake2", "awake3", "awake4", "awake5"];
            for (let i = 0; i < 6; i++) {
                this.awakeProps.push(vm.getNumber(awakeNames[i]));
            }
        }
        context.log("sky3d: booting");
        return true;
    }

    // Cloud tints follow the route: Tailwind's morning is brighter and
    // warmer, Stormbreak's bases darker and cooler (contract: no new
    // geometry, the palette carries the route).
    applyRoutePalette(): void {
        let r = this.route;
        if (r > 1.5 && r < 2.5) {
            this.cloudTower.colorR = 0.90;
            this.cloudTower.colorG = 0.94;
            this.cloudTower.colorB = 1.02;
            this.cloudSea.colorR = 0.84;
            this.cloudSea.colorG = 0.90;
            this.cloudSea.colorB = 1.0;
            this.cloudIsland.colorR = 0.92;
            this.cloudIsland.colorG = 0.96;
            this.cloudIsland.colorB = 1.02;
        } else if (r >= 2.5) {
            this.cloudTower.colorR = 0.62;
            this.cloudTower.colorG = 0.66;
            this.cloudTower.colorB = 0.84;
            this.cloudSea.colorR = 0.56;
            this.cloudSea.colorG = 0.62;
            this.cloudSea.colorB = 0.80;
            this.cloudIsland.colorR = 0.64;
            this.cloudIsland.colorG = 0.68;
            this.cloudIsland.colorB = 0.84;
        } else {
            this.cloudTower.colorR = 0.82;
            this.cloudTower.colorG = 0.87;
            this.cloudTower.colorB = 1.0;
            this.cloudSea.colorR = 0.76;
            this.cloudSea.colorG = 0.83;
            this.cloudSea.colorB = 0.98;
            this.cloudIsland.colorR = 0.84;
            this.cloudIsland.colorG = 0.89;
            this.cloudIsland.colorB = 1.0;
        }
    }

    makeCloudLayout(): void {
        // Connected cauliflower metaballs instanced like Flowstate's cloud
        // ride: a low sea, stacked towers and floating islands. The corridor
        // clamp keeps every copy outside the road trapezoid.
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
        this.width = width > 0 ? width : 390;
        this.height = height > 0 ? height : 844;
        this.scale = scale;
        // A wider lens in portrait keeps the cloud sea in frame; mirrors the
        // board's own portrait treatment.
        let aspect = this.height > 0 ? this.width / this.height : 1.6;
        this.focalScale = aspect >= 1 ? 1.0 : 0.72 + 0.28 * clamp01((aspect - 0.45) / 0.55);
        let fs = <f32>this.focalScale;
        this.wisp.focalScale = fs;
        this.citadel.focalScale = fs;
        this.cloudTower.focalScale = fs;
        this.cloudSea.focalScale = fs;
        this.cloudIsland.focalScale = fs;
        this.rider.focalScale = fs;
        this.bike.focalScale = fs;
        this.crank.focalScale = fs;
        this.cloak.focalScale = fs;
        this.quality.restart();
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
        this.envUbo = new GPUBuffer(BufferUsage.uniform, 128);
        this.envBindGroup = new GPUBindGroup(this.envPipeline!.getBindGroupLayout(0), [new GPUBindGroupUBO(0, this.envUbo!)]);
    }

    makeMeshPipeline(): void {
        let shader = this.meshShader;
        if (shader == null) {
            return;
        }
        let color = new GPUColorTargetDesc();
        color.format = TextureFormat.rgba8unorm;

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
        // Leading lanes: cloud copies. Appended lanes: the fixed mote pool,
        // reserved citadel slots, 4 rider-family instances, then the biome
        // props/gates/whale/tree tail.
        let byteCount = <u32>((this.clouds.length + MOTE_CAPACITY + CITADEL_RESERVE + RIDER_FAMILY_COUNT + BIOME_OBJECT_RESERVE) * 32);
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
        this.scenePassDesc.label = "sky scene";

        let bloomAAttachment = new GPUColorAttachment();
        bloomAAttachment.loadOp = LoadOp.clear;
        bloomAAttachment.storeOp = StoreOp.store;
        bloomAAttachment.clearA = 1;
        this.bloomAPassDesc.color = [bloomAAttachment];
        this.bloomAPassDesc.label = "sky bloom horizontal";

        let bloomBAttachment = new GPUColorAttachment();
        bloomBAttachment.loadOp = LoadOp.clear;
        bloomBAttachment.storeOp = StoreOp.store;
        bloomBAttachment.clearA = 1;
        this.bloomBPassDesc.color = [bloomBAttachment];
        this.bloomBPassDesc.label = "sky bloom vertical";

        let finalAttachment = new GPUColorAttachment();
        finalAttachment.loadOp = LoadOp.clear;
        finalAttachment.storeOp = StoreOp.store;
        finalAttachment.clearA = 1;
        this.finalPassDesc.color = [finalAttachment];
        this.finalPassDesc.label = "sky post composite";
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
            this.cloudTower.load(c, "cloud-tower");
        } else if (this.bootStage == 5) {
            this.cloudSea.load(c, "cloud-sea");
        } else if (this.bootStage == 6) {
            this.cloudIsland.load(c, "cloud-island");
            this.wisp.load(c, "wisp");
            this.citadel.load(c, "citadel");
            this.cloudArch.load(c, "cloud-arch");
            this.neonTower.load(c, "neon-tower");
            this.neonGate.load(c, "neon-gate");
            this.gardenArch.load(c, "garden-arch");
            this.gardenTree.load(c, "garden-tree");
            this.whale.load(c, "whale");
            this.rider.load(c, "rider");
            this.bike.load(c, "bike");
            this.crank.load(c, "crank");
            this.cloak.load(c, "cloak");
        } else if (this.bootStage == 7) {
            let p = this.meshPipeline;
            if (p != null) {
                this.cloudTower.prepareStatic(p);
                this.cloudSea.prepareStatic(p);
                this.cloudIsland.prepareStatic(p);
                this.wisp.prepareStatic(p);
                this.citadel.prepareStatic(p);
                this.cloudArch.prepareStatic(p);
                this.neonTower.prepareStatic(p);
                this.neonGate.prepareStatic(p);
                this.gardenArch.prepareStatic(p);
                this.gardenTree.prepareStatic(p);
                this.whale.prepareStatic(p);
                this.rider.prepareStatic(p);
                this.bike.prepareStatic(p);
                this.crank.prepareStatic(p);
                this.cloak.prepareStatic(p);
            }
            this.ready = true;
            c.log("sky3d: pipelines ready");
        } else {
            let pending = false;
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
            if (!this.wisp.framesComplete()) {
                this.wisp.uploadNextFrame();
                pending = true;
            }
            if (!this.citadel.framesComplete()) {
                this.citadel.uploadNextFrame();
                pending = true;
            }
            if (!this.cloudArch.framesComplete()) {
                this.cloudArch.uploadNextFrame();
                pending = true;
            }
            if (!this.neonTower.framesComplete()) {
                this.neonTower.uploadNextFrame();
                pending = true;
            }
            if (!this.neonGate.framesComplete()) {
                this.neonGate.uploadNextFrame();
                pending = true;
            }
            if (!this.gardenArch.framesComplete()) {
                this.gardenArch.uploadNextFrame();
                pending = true;
            }
            if (!this.gardenTree.framesComplete()) {
                this.gardenTree.uploadNextFrame();
                pending = true;
            }
            if (!this.whale.framesComplete()) {
                this.whale.uploadNextFrame();
                pending = true;
            }
            // The rider and crank carry the pedal cycle in 32 baked frames;
            // two uploads per advance keeps the boot under half a second.
            for (let u = 0; u < 2; u++) {
                if (!this.rider.framesComplete()) {
                    this.rider.uploadNextFrame();
                    pending = true;
                }
                if (!this.crank.framesComplete()) {
                    this.crank.uploadNextFrame();
                    pending = true;
                }
            }
            if (!this.bike.framesComplete()) {
                this.bike.uploadNextFrame();
                pending = true;
            }
            if (!this.cloak.framesComplete()) {
                this.cloak.uploadNextFrame();
                pending = true;
            }
            if (!pending && !this.meshesReady) {
                this.meshesReady = true;
                c.log("sky3d: mesh frames uploaded");
                if (this.skyOkProp != null) {
                    this.skyOkProp!.value = (this.forceFallbackProp != null && this.forceFallbackProp!.value > 0.5) ? 0 : 1;
                }
            }
        }
        this.bootStage += 1;
    }

    override advance(seconds: f64): bool {
        let t0 = clock();
        this.time += seconds;
        if (!this.meshesReady) {
            this.boot();
        }
        // Drivers come from the shared view model: the game writes progress
        // and the dawn target; the sky eases dawn and travel speed.
        let pp = this.progressProp;
        if (pp != null) {
            this.progress = clamp01(pp.value);
        }
        if (this.coverProp != null && this.coverProp!.value > 0.5) {
            // The cover composes the destination citadel part-way in.
            this.progress = Math.max(this.progress, 0.55);
        }
        let dp = this.dawnProp;
        let dawnTarget = 0.0;
        if (dp != null) {
            dawnTarget = clamp01(dp.value);
        }
        if (this.coverProp != null && this.coverProp!.value > 0.5) {
            dawnTarget = Math.max(dawnTarget, 0.8);
        }
        this.dawn += (dawnTarget - this.dawn) * (1 - Math.exp(-2.5 * seconds));
        let bp = this.beatProp;
        if (bp != null) {
            this.beatPhase = bp.value;
        }
        if (this.routeProp != null && this.routeProp!.value != this.route) {
            this.route = this.routeProp!.value;
            this.applyRoutePalette();
        }
        let sp = this.startedProp;
        if (sp != null) {
            this.riding = sp.value;
        }
        // Pre-play practice and the pause screen hold the world still: no
        // travel, no idle crank turn. Menus keep their slow drift.
        let prePlay = board().practice > 0;
        let pausedScreen = this.screenProp != null && this.screenProp!.value == "pause";
        let holdStill = prePlay || pausedScreen;
        let tp = this.ticksProp;
        if (tp != null) {
            this.songTicks = tp!.value;
        }
        if (this.riding) {
            // The crank turns half a revolution per beat, phase-locked to the
            // song clock; it freezes with the clock in a pause.
            this.pedalTicks = this.songTicks;
        } else if (!holdStill) {
            // A slow idle turn on the menus.
            this.pedalTicks += seconds * 6.0;
        }
        let fp = this.finishedProp;
        if (fp != null) {
            this.finished = fp!.value;
        }
        let lp = this.levelProp;
        if (lp != null) {
            this.ridingLevel = <i32>lp!.value;
        }
        if (this.nextLaneProp != null) {
            this.nextLane = this.nextLaneProp!.value;
        }
        if (this.finaleProp != null) {
            this.finale = clamp01(this.finaleProp!.value);
        }
        if (this.whaleWakeProp != null) {
            this.whaleWake = clamp01(this.whaleWakeProp!.value);
        }
        // Dawnwave age comes from the song-clock timestamps published by
        // core. Edge-detecting waveSeq here would make pause/resume stretch
        // the effect on wall time and could miss a cast across low-FPS gaps.
        let waveSeqNow = this.waveSeqProp != null ? <i32>this.waveSeqProp!.value : 0;
        let waveAtNow = this.waveAtProp != null ? this.waveAtProp!.value : 0;
        let songNow = this.songSecondsProp != null ? this.songSecondsProp!.value : 0;
        if (waveSeqNow <= 0 || waveAtNow <= 0) {
            this.waveAge = 99;
            this.wavePower = 0;
            this.lastFormationWave = 0;
            this.flockFormationTarget = 0;
            this.flockFormation = 0;
        } else {
            this.waveAge = Math.max(0, songNow - waveAtNow);
            this.wavePower = this.wavePowerProp != null
                ? Math.max(0, this.wavePowerProp!.value) : 1;
            // Clean phrases (power ~1, not First Light / active-layer 1.5+)
            // change the flock's formation at the phrase boundary they cast.
            if (waveSeqNow != this.lastFormationWave) {
                this.lastFormationWave = waveSeqNow;
                if (this.wavePower > 0.75 && this.wavePower < 1.4 && this.waveAge < 0.25) {
                    this.flockFormationTarget = 1.0 - this.flockFormationTarget;
                }
            }
            if (!holdStill) {
                this.flockFormation += (this.flockFormationTarget - this.flockFormation)
                    * Math.min(1, seconds * 3.0);
            }
        }
        if (this.worldWokenProp != null) {
            this.worldWoken = clamp01(this.worldWokenProp!.value / 100.0);
        }
        if (this.firstLightActiveProp != null) {
            this.firstLightActive = clamp01(this.firstLightActiveProp!.value);
        }
        let releaseLeft = this.firstLightReleaseProp != null
            ? Math.max(0, this.firstLightReleaseProp!.value) : 0;
        let releaseGlow = clamp01(releaseLeft / 0.27) * 0.65;
        this.releaseGlow = releaseGlow;
        this.firstLightVisual = Math.max(this.firstLightActive, releaseGlow);
        if (this.duskRelapseProp != null) {
            this.duskRelapse = clamp01(this.duskRelapseProp!.value);
        }
        let hs = this.hitSeqProp;
        if (hs != null) {
            let seq = <i32>hs!.value;
            if (seq == 0) {
                // A restarted run resets the counter so the next first hit
                // still registers instead of matching the old value.
                this.lastHitSeq = 0;
                this.strokeStrength = 0;
            }
            if (seq != 0 && seq != this.lastHitSeq) {
                this.lastHitSeq = seq;
                let grade = this.hitGradeProp != null ? <i32>this.hitGradeProp!.value : 3;
                this.strokeAt = Math.max(0, songNow);
                this.strokeStrength = grade == 0 ? 1.0
                    : grade == 1 ? 0.78
                    : grade == 2 ? 0.54 : -1.0;
                if (grade != 3) {
                    // Lean toward the struck side: low lanes sit left.
                    let lanes = this.ridingLevel == 2 ? 4 : 2;
                    let lane = this.hitLaneProp != null ? <i32>this.hitLaneProp!.value : 0;
                    let side = lane * 2 < lanes ? -1.0 : 1.0;
                    this.lean = 0.052 * side;
                    this.leanAge = 0;
                }
            }
        }
        // Carving: the rider leans only where a stroke just landed — the
        // bike never steers itself toward the next gate.
        let carveTarget = this.riding && this.leanAge < 0.55
            ? this.lean * 8.0 * (1.0 - this.leanAge / 0.55) : 0.0;
        this.carveX += (carveTarget - this.carveX) * Math.min(1, seconds * 3.2);
        this.leanAge += seconds;
        // Upper-body stroke response, measured on the song clock so pauses
        // (and the resume count-in) hold the pose frozen. Hits drive the
        // shoulders forward-down for 160 ms, a miss sags them for 200 ms —
        // never an upward stroke — and each Dawnwave breathes the chest.
        // Only while riding; menus and results keep the pose at rest.
        if (!this.riding) {
            this.strokeStrength = 0;
            this.shoulderX = 0;
            // The results card still shows the eased finish lift, now only
            // on the upper body; everywhere else the pose rests.
            this.shoulderY = this.finished ? 0.10 : 0;
            this.scarfKick = 0;
        } else if (!pausedScreen) {
            let strokeAge = Math.max(0, songNow - this.strokeAt);
            let drive = Math.max(0, this.strokeStrength)
                * Math.sin(Math.PI * Math.min(1, strokeAge / 0.16));
            let missSag = Math.max(0, -this.strokeStrength)
                * Math.sin(Math.PI * Math.min(1, strokeAge / 0.20));
            let bloom = Math.sin(Math.PI * Math.min(1, this.waveAge / 0.28))
                * Math.min(1, this.wavePower / 2);
            // Weight goes into the struck side; a cast opens the chest and
            // First Light holds it open with a slow breath until the release
            // resolves. Rests recover to the resting pose.
            this.shoulderX = this.lean * 0.90 * drive;
            let chestOpen = 0.080 * this.firstLightVisual
                + 0.010 * Math.sin(songNow * 2.4) * this.firstLightVisual;
            this.shoulderY = -0.052 * drive - 0.082 * missSag + 0.096 * bloom + chestOpen;
            this.scarfKick = 0.16 * drive + 0.40 * bloom + 0.16 * this.firstLightVisual;
        }
        // Subtle world-only camera push: the 2D board and HUD never move.
        // Slow push-in as the world wakes, an eased push on First Light, and
        // a gentle finale push; pauses and menus hold zoom at 1.
        let screenName = this.screenProp != null ? this.screenProp!.value : "";
        let finaleEase = this.finale * this.finale * (3.0 - 2.0 * this.finale);
        let zoomRaw = 1.0 + 0.005 * this.worldWoken
            + 0.009 * this.firstLightVisual
            + 0.014 * finaleEase
            + 0.0022 * Math.sin(songNow * 0.42);
        let zoomTarget = this.riding && screenName == "ride" && !holdStill
            ? Math.max(1.0, Math.min(1.035, zoomRaw)) : 1.0;
        if (!holdStill) {
            this.camZoom += (zoomTarget - this.camZoom) * Math.min(1, seconds * 2.4);
        }
        // Chorus creatures fade in over two beats when their musician wakes.
        let bpm = this.route > 2.5 ? 136.0 : (this.route > 1.5 ? 124.0 : 112.0);
        let fadeRate = seconds / (2.0 * 60.0 / bpm);
        for (let ai = 0; ai < 4; ai++) {
            var target = 0.0;
            if (this.awakeProps.length > ai && this.awakeProps[ai] != null && this.awakeProps[ai]!.value > 0.5) {
                target = 1.0;
            }
            let cur = this.awakeLevels[ai];
            if (cur < target) {
                this.awakeLevels[ai] = Math.min(target, cur + fadeRate);
            } else if (cur > target) {
                this.awakeLevels[ai] = Math.max(target, cur - fadeRate);
            }
        }
        // The ringers light the destination citadel's windows on the beat;
        // in the finale the windows come up with the dawn even if the
        // ringers never joined.
        let beatPulse = Math.exp(-this.beatPhase * 5.0);
        this.citadel.gx = <f32>Math.max(this.awakeLevels[3] * beatPulse,
            this.finale * this.dawn * (0.78 + 0.22 * beatPulse));
        // Momentum drives the world's streaming: the floor keeps the ride
        // gliding, perfect play pushes toward full cruise, a sprint beyond.
        let momentum = 0.0;
        if (this.speedProp != null) {
            momentum = this.speedProp!.value;
        }
        let speedTarget = this.riding
            ? IDLE_SPEED + momentum * (RIDE_SPEED - IDLE_SPEED)
            : IDLE_SPEED;
        // About a second to swing between the drift and the ride.
        this.speed += (speedTarget - this.speed) * Math.min(1, seconds * 4.0);
        if (!holdStill) {
            this.travel += this.speed * seconds;
        }
        if (this.quality.tick(seconds, this.scriptSeconds)) {
            this.applyQuality();
        }
        // Hero camera: a big three-quarter rider on the title/cover that
        // sweeps back to the compact rear chase view once play starts.
        let cover = this.coverProp != null && this.coverProp!.value > 0.5;
        let title = cover || (this.screenProp != null && this.screenProp!.value == "title");
        let goal = title ? 1.0 : 0.0;
        this.portraitMix += (goal - this.portraitMix) * Math.min(1, seconds * 7.5);
        let q = this.portraitMix;
        let t = q * q * (3 - 2 * q);
        let aspect = this.width / Math.max(this.height, 1);
        let wide = aspect > 1.15;
        // On wide titles the hero must stand clear of the CTA column: the
        // span is capped so half a rider never crosses the button edge.
        let sideSpan = Math.max(0.10, Math.min(0.235,
            (this.width * 0.5 - titleButtonWidth(this.width) * 0.5 - 12) / (2.42 * this.height)));
        let heroSize = cover ? 0.271 : (wide ? sideSpan : Math.min(0.193, aspect * 0.407));
        let playSize = this.ridingLevel == 2
            ? Math.min(0.092, aspect * 0.179)
            : Math.min(0.111, aspect * 0.25);
        this.riderSpan = playSize + (heroSize - playSize) * t;
        let heroFoot = cover ? 0.921
            : (wide ? 0.902 : Math.min(0.768, (titleButtonY(this.height) - 13) / Math.max(this.height, 1)));
        this.riderFoot = 0.965 + (heroFoot - 0.965) * t;
        this.riderYaw = (this.ridingLevel == 2 ? 0.20 : 0.34) * (1.0 - t)
            + (0.82 + 0.09 * Math.sin(this.time * 0.65)) * t;
        // On wide titles the hero stands left of the CTA column.
        this.riderX = this.carveX * 1.28 * this.focalScale / 10.4
            + (wide && !cover ? (-0.5 * aspect + 1.37 * sideSpan + 0.015) * t : 0);
        this.scriptSeconds = clock() - t0;
        return true;
    }

    applyQuality(): void {
        let wasOn = this.bloomOn;
        this.bloomOn = this.quality.level < 2;
        if (wasOn && !this.bloomOn) {
            this.clearBloom = true;
        }
    }

    // The road trapezoid in screen space, matching the board's own constants
    // (worst-case 4-lane width). Returns the half-width in clip units at
    // screen-height fraction s, or 0 above the horizon.
    roadHalfClip(s: f64): f64 {
        if (s <= 0.40) {
            return 0;
        }
        let halfFrac = 0.118 + (0.448 - 0.118) * clamp01((s - 0.40) / 0.40);
        if (s > 0.80) {
            halfFrac = 0.448 + (0.5286 - 0.448) * clamp01((s - 0.80) / 0.20);
        }
        return halfFrac * 2;
    }

    // Clamp a world-space lateral so the instance's projected footprint never
    // enters the road corridor between the horizon and the bottom.
    corridorClamp(x: f64, y: f64, z: f64, halfWorld: f64): f64 {
        if (z <= 0.3) {
            return x;
        }
        let aspect = this.height > 0 ? this.width / this.height : 1;
        let focal = 1.28 * this.focalScale;
        let clipX = (x / z) * focal / aspect;
        let clipY = (y / z) * focal - PITCH;
        let s = (1.0 - clipY) * 0.5;
        let roadHalf = this.roadHalfClip(s);
        if (roadHalf <= 0) {
            return x;
        }
        let objHalf = Math.abs((halfWorld / z) * focal / aspect);
        let need = roadHalf + objHalf + 0.02;
        if (Math.abs(clipX) >= need) {
            return x;
        }
        let side = x >= 0 ? 1.0 : -1.0;
        return side * need * z * aspect / focal;
    }

    writeEnvironmentUniforms(): void {
        let sf = this.sf;
        sf[0] = <f32>this.time;
        sf[1] = <f32>this.travel;
        // a.z is hit intensity 0..1 (decays over 0.6 s): the causeway draws
        // a warm ripple under the lane of the most recent successful hit.
        var age = 1.0;
        var index = 0;
        let hitLanes = this.ridingLevel == 2 ? 4 : 2;
        for (let j = 0; j < hitLanes; j++) {
            if (board().hitAge[j] < age) {
                age = board().hitAge[j];
                index = j;
            }
        }
        sf[2] = <f32>(this.riding && this.screenProp != null && this.screenProp!.value == "ride" && this.songTicks > 0
            ? Math.max(0.0, 1.0 - age / 0.60) : 0.0);
        sf[3] = <f32>this.dawn;
        sf[4] = <f32>this.width;
        sf[5] = <f32>this.height;
        sf[6] = <f32>(this.height > 0 ? this.width / this.height : 1);
        sf[7] = <f32>this.focalScale;
        sf[8] = <f32>this.beatPhase;
        sf[9] = <f32>this.route;
        sf[10] = <f32>this.finale;
        sf[11] = <f32>this.whaleWake;
        for (let ai = 0; ai < 4; ai++) {
            sf[12 + ai] = <f32>this.awakeLevels[ai];
        }
        let cover = this.coverProp != null && this.coverProp!.value > 0.5;
        if (cover) {
            // The cover composes a finished run: finale staged, the whale
            // leapt, flock and whale awake. Uniforms only — nothing in the
            // live game state is touched.
            sf[10] = 0.75;
            sf[11] = 1;
            sf[12] = 1;
            sf[13] = 1;
        }
        // e: road near half width, carve screen shift, quality, and the
        // hit lane projected to a signed road-fraction offset for the ripple.
        sf[16] = <f32>(this.ridingLevel == 2 ? 0.448 : 0.36);
        sf[17] = <f32>this.riderX;
        sf[18] = <f32>this.quality.level;
        sf[19] = <f32>((2.0 * (<f64>index + 0.5) / <f64>hitLanes - 1.0) * <f64>sf[16]);
        // f: hero camera in screen units (rider span/foot/yaw); f.w carries
        // the portrait mix or 2 on the dedicated cover composition.
        sf[20] = <f32>this.riderSpan;
        sf[21] = <f32>this.riderFoot;
        sf[22] = <f32>this.riderYaw;
        sf[23] = <f32>(cover ? 2.0 : this.portraitMix);
        // g: Dawnwave age/power, persistent world-wake density, First Light.
        sf[24] = <f32>Math.min(20, this.waveAge);
        sf[25] = <f32>this.wavePower;
        sf[26] = <f32>this.worldWoken;
        sf[27] = <f32>this.firstLightVisual;
        // h: x dusk relapse/desaturation pressure; y camera zoom (world only);
        // z flock formation variant (phrase boundary); w release tail (0..1).
        sf[28] = <f32>this.duskRelapse;
        sf[29] = <f32>this.camZoom;
        sf[30] = <f32>this.flockFormation;
        sf[31] = <f32>this.releaseGlow;
        let envUbo = this.envUbo;
        if (envUbo != null) {
            envUbo.update(0, this.scratch, 0, 128);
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
        this.depthView = this.depthTex!.view();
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

    writeCloudInstances(): void {
        let data = this.cloudInstanceFloats;
        let bytes = this.cloudInstanceBytes;
        let buffer = this.cloudInstanceBuffer;
        if (data == null || bytes == null || buffer == null) {
            return;
        }
        let span = 210.0;
        let dropFarSea = this.quality.level >= 1;
        // Tideglass: the mesh clouds are no longer a parallax field rushing
        // under the road — the shader paints the banks. These instances are
        // large gouache masses parked along the UPPER frame edges, drifting
        // slowly, fading in/out as they wrap so none creep down from the
        // horizon or cover the sun, whale or rider.
        let lens = 1.28 * this.focalScale;
        let aspect = this.width / Math.max(1, this.height);
        for (let i = 0; i < this.clouds.length; i++) {
            let c = this.clouds[i];
            let u = positiveFract(c.zBase - (this.travel * c.rate) / span);
            let z = 55.0 + u * span;
            let side = c.lateral < 0 ? -1.0 : 1.0;
            let x = side * (1.39 + 0.10 * Math.sin(c.phase) + this.finale * 0.32 + 0.26 * this.portraitMix) * z * aspect / lens;
            let bob = Math.sin((this.time / (c.period * 1.7)) * Math.PI * 2 + c.phase) * 0.08;
            let y = (0.10 + 0.21 * seeded01(100 + <f64>i)) * z / lens + bob;
            // The hero title needs a clean upper frame: the masses fade out
            // entirely as the portrait camera comes in.
            let fade = clamp01(Math.min(u, 1.0 - u) * 8.0) * (1.0 - this.portraitMix);
            // Quality step 1: drop the sea's far layer before anything else.
            let hidden = dropFarSea && c.kind == 1 && z > 140.0;
            let breathe = 1.0 + Math.sin((this.time / c.period) * Math.PI * 2 + c.phase) * 0.018;
            let o = i * 8;
            data[o] = <f32>x;
            data[o + 1] = <f32>y;
            data[o + 2] = <f32>z;
            data[o + 3] = <f32>(hidden ? 0.0001 : c.sx * fade * 1.35);
            data[o + 4] = <f32>(hidden ? 0.0001 : c.sy * breathe * fade * 1.35);
            data[o + 5] = <f32>(c.sz * fade);
            data[o + 6] = 0;
            data[o + 7] = 0;
        }
        buffer.update(0, bytes, 0, <u32>(this.clouds.length * 32));
    }

    writeObjectInstances(): void {
        let data = this.cloudInstanceFloats;
        let bytes = this.cloudInstanceBytes;
        let buffer = this.cloudInstanceBuffer;
        if (data == null || bytes == null || buffer == null) {
            return;
        }
        let base = this.clouds.length;

        // Windborne seed motes: a fixed pool advances toward the camera
        // through a bounded depth corridor. Most are tiny grains at the road
        // edges; a minority cross high in front of the rider so the world has
        // real near/far motion instead of a flat painted backdrop. The wrap
        // is hidden at both ends and the integer cycle reseeds lateral
        // placement only while the seed is invisible.
        this.moteInstanceCount = 0;
        let activeMotes = MOTE_CAPACITY;
        if (this.quality.level == 1) {
            activeMotes = 104;
        } else if (this.quality.level >= 2) {
            activeMotes = 72;
        }
        let moteBase = base;
        let corridorSeed = 34.0;
        for (let si = 0; si < MOTE_CAPACITY; si++) {
            if (si >= activeMotes) {
                continue;
            }
            let fs = <f64>si;
            let h1 = seeded01(2300 + fs * 11);
            let h2 = seeded01(2400 + fs * 17);
            let h3 = seeded01(2500 + fs * 23);
            let station = h1 * corridorSeed - this.travel * (0.72 + h2 * 0.28) + this.time * (0.10 + h3 * 0.16);
            let wrapped = positiveFract(station / corridorSeed);
            let cycle = Math.floor(station / corridorSeed);
            let z = 0.72 + wrapped * corridorSeed;
            let nearFade = clamp01((z - 0.72) / 1.65);
            let farFade = clamp01((34.7 - z) / 8.0);
            let fade = Math.min(nearFade, farFade);
            let phase = h1 * Math.PI * 2;
            // Mostly grains, with a few recognizable seeds. Distant instances
            // stay small in world units and perspective supplies the depth.
            // Perspective still supplies most of the depth cue, but the
            // large end of the distribution must be big enough to read as a
            // seed rather than sub-pixel noise on a phone.
            let baseScale = 0.022 + h2 * 0.033;
            if (h3 < 0.25) {
                baseScale = 0.070 + h2 * 0.052;
            }
            let scale = baseScale * fade;
            if (scale <= 0.001) {
                continue;
            }
            let lateralSeed = seeded01(2600 + fs * 29 + cycle * 17.0);
            let crossing = lateralSeed > 0.70;
            let x = 0.0;
            let y = 0.0;
            if (crossing) {
                // Small high seeds may cross the centre; their size and
                // altitude keep the rhythm lanes readable.
                x = (h2 - 0.5) * 2.25 + Math.sin(this.time * 0.9 + phase) * 0.24;
                y = 0.62 + h3 * 2.34 + Math.sin(this.time * (1.0 + h2) + phase) * 0.10;
            } else {
                // Edge pollen/seeds live outside the road trapezoid and race
                // past the rider as fixed world-space markers.
                let side = lateralSeed < 0.39 ? -1.0 : 1.0;
                x = side * (1.34 + h2 * 2.75 + lateralSeed * 0.55) + Math.sin(this.time * 0.72 + phase) * 0.24;
                y = -0.72 + h3 * 3.15 + Math.sin(this.time * (1.1 + h2) + phase) * 0.12;
                x = this.corridorClamp(x, y, z, scale);
            }
            let kind = h3 < 0.34 ? 1.0 : 3.0; // cloud: gold seeds among pearl-blue grains
            if (this.route > 1.5 && this.route < 3.5) {
                kind = h3 < 0.48 ? 1.0 : 3.0; // neon: warm/cool glints
            } else if (this.route >= 3.5) {
                kind = h3 < 0.76 ? 1.0 : 3.0; // garden: mostly golden pollen
            }
            let slotIndex = moteBase + <i32>this.moteInstanceCount;
            let o = slotIndex * 8;
            data[o] = <f32>x;
            data[o + 1] = <f32>y;
            data[o + 2] = <f32>z;
            data[o + 3] = <f32>scale;
            data[o + 4] = <f32>(scale * 1.25);
            data[o + 5] = <f32>(scale * 0.78);
            data[o + 6] = <f32>(phase + h2 * 3.0);
            data[o + 7] = <f32>kind;
            this.moteInstanceCount += 1;
        }

        // One destination bell citadel only — the satellite replicas read as
        // glitches. It grounds on the pool (the vertex shader flattens below
        // its seawall) and approaches slowly with the ride.
        this.citadelInstanceCount = 0;
        let citadelBase = base + MOTE_CAPACITY;
        let destZ = 75.0 - this.progress * 17.0;
        if (destZ > 30.0) {
            let o = citadelBase * 8;
            let scale = (2.95 + this.progress * 0.20) / this.focalScale;
            data[o] = 0;
            data[o + 1] = <f32>(scale * 0.02);
            data[o + 2] = <f32>destZ;
            data[o + 3] = <f32>(scale * 1.15);
            data[o + 4] = <f32>scale;
            data[o + 5] = <f32>scale;
            data[o + 6] = 0;
            data[o + 7] = 0;
            this.citadelInstanceCount += 1;
        }
        buffer.update(<u32>(base * 32), bytes, <u32>(base * 32), <u32>((MOTE_CAPACITY + CITADEL_RESERVE) * 32));
    }

    drawCloudKind(pass: GPURenderPass, mesh: MeshModel, instanceOffset: u32, instanceCount: u32): void {
        if (instanceCount == 0 || !mesh.hasRenderableFrames() || mesh.normalBuffer == null || mesh.colorBuffer == null || mesh.indexBuffer == null || mesh.bindGroup == null || this.cloudInstanceBuffer == null) {
            return;
        }
        mesh.writeUniforms(this.width, this.height, this.time, 0.50, 0.045, 0.82, <f32>this.dawn, 0, <f32>this.travel, <f32>this.waveAge, <f32>this.wavePower, <f32>this.worldWoken, <f32>this.firstLightVisual, <f32>this.camZoom);
        pass.setBindGroup(0, mesh.bindGroup!);
        pass.setVertexBuffer(0, mesh.frameBuffers[0]);
        pass.setVertexBuffer(1, mesh.frameBuffers[0]);
        pass.setVertexBuffer(2, mesh.normalBuffer!);
        pass.setVertexBuffer(3, mesh.colorBuffer!);
        pass.setVertexBuffer(4, this.cloudInstanceBuffer!, instanceOffset);
        pass.setIndexBuffer(mesh.indexBuffer!, <u32>IndexFormat.uint32);
        pass.drawIndexed(mesh.indexCount, instanceCount);
    }

    drawObjectKind(pass: GPURenderPass, mesh: MeshModel, instanceOffset: u32, instanceCount: u32): void {
        if (instanceCount == 0 || !mesh.hasRenderableFrames() || mesh.normalBuffer == null || mesh.colorBuffer == null || mesh.indexBuffer == null || mesh.bindGroup == null || this.cloudInstanceBuffer == null) {
            return;
        }
        mesh.writeUniforms(this.width, this.height, this.time, mesh.ambient, mesh.rim, mesh.fog, <f32>this.dawn, mesh.mode, <f32>this.travel, <f32>this.waveAge, <f32>this.wavePower, <f32>this.worldWoken, <f32>this.firstLightVisual, <f32>this.camZoom);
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
        // makeCloudLayout emits contiguous groups: sea (14), towers (12),
        // islands (4).
        this.drawCloudKind(pass, this.cloudSea, 0, 14);
        this.drawCloudKind(pass, this.cloudTower, 14 * 32, 12);
        this.drawCloudKind(pass, this.cloudIsland, 26 * 32, 4);
    }

    drawObjects(pass: GPURenderPass): void {
        this.writeObjectInstances();
        let base = <u32>(this.clouds.length * 32);
        this.drawObjectKind(pass, this.wisp, base, this.moteInstanceCount);
        this.drawObjectKind(pass, this.citadel, base + <u32>(MOTE_CAPACITY * 32), this.citadelInstanceCount);
        this.drawBiomeAndWhale(pass);
    }

    drawBiomeAndWhale(pass: GPURenderPass): void {
        let data = this.cloudInstanceFloats;
        let bytes = this.cloudInstanceBytes;
        let buffer = this.cloudInstanceBuffer;
        if (data == null || bytes == null || buffer == null) {
            return;
        }
        let propSlot = this.clouds.length + MOTE_CAPACITY + CITADEL_RESERVE + RIDER_FAMILY_COUNT;
        let gateSlot = propSlot + 20;
        let whaleSlot = propSlot + 24;
        let treeSlot = propSlot + 25;
        let r = this.route;
        let isNeon = r > 1.5 && r < 3.5;
        let isGarden = r >= 3.5;
        let cover = this.coverProp != null && this.coverProp!.value > 0.5;
        let span = 120.0;

        // Flanking instanced architecture (10 per side = 20 instances)
        let propCount: u32 = isNeon ? 16 : 10;
        for (let i = 0; i < <i32>propCount; i++) {
            let fi = <f64>i;
            let side = (i % 2 == 0) ? -1.0 : 1.0;
            let pairIdx = Math.floor(fi * 0.5);
            let pairTotal = <f64>propCount * 0.5;
            let u = positiveFract(pairIdx / pairTotal - (this.travel * 0.85) / span + (isNeon ? seeded01(310 + fi) * 0.08 : 0));
            let z = 11.0 + u * span;
            let fade = clamp01(Math.min(u * 10.0, (1.0 - u) * 5.0));
            let sc = isNeon
                ? (1.85 + seeded01(410 + fi) * 1.95) * (0.35 + 0.65 * fade)
                : (1.55 + seeded01(420 + fi) * 0.20) * (0.45 + 0.55 * fade);
            let lat = isNeon
                ? side * (11.5 + seeded01(510 + fi) * 9.5)
                : side * (10.2 + (i % 4 < 2 ? 0.0 : 2.6));
            let yBase = isNeon ? -4.75 : -4.45;
            let yaw = isNeon ? seeded01(610 + fi) * 0.4 - 0.2 : side * 0.28;
            let o = (propSlot + i) * 8;
            data[o] = <f32>lat;
            data[o + 1] = <f32>yBase;
            data[o + 2] = <f32>z;
            data[o + 3] = <f32>sc;
            data[o + 4] = <f32>(isNeon ? sc * (1.1 + seeded01(710 + fi) * 0.9) : sc);
            data[o + 5] = <f32>sc;
            data[o + 6] = <f32>yaw;
            data[o + 7] = <f32>r;
        }

        // Overhead Neon gates spanning the causeway (legs stay well outside the corridor)
        let gateCount: u32 = isNeon ? 4 : 0;
        for (let g = 0; g < <i32>gateCount; g++) {
            let fg = <f64>g;
            let u = positiveFract(fg / 4.0 - (this.travel * 0.85) / 100.0);
            let z = 20.0 + u * 100.0;
            let fade = clamp01(Math.min(u * 8.0, (1.0 - u) * 5.0));
            let sc = 2.18 * (0.58 + 0.42 * fade);
            let o = (gateSlot + g) * 8;
            data[o] = 0;
            data[o + 1] = -4.55;
            data[o + 2] = <f32>z;
            data[o + 3] = <f32>sc;
            data[o + 4] = <f32>(sc * 0.82);
            data[o + 5] = <f32>sc;
            data[o + 6] = 0;
            data[o + 7] = <f32>r;
        }

        // Sculpted 3D Sky Whale (mode 8): before the bass musician wakes it
        // is only a small distant sleeping silhouette at the left cloud edge.
        // whaleWake then eases it toward the riders over one bar, so the first
        // visible entrance is caused by the player's effort rather than looking
        // like a fish that happened to be flying there since the title screen.
        let wake = cover ? 1.0 : Math.max(this.awakeLevels[1], this.whaleWake);
        let swimX = (isNeon ? -2.0 : (-2.95 + Math.sin(this.time * 0.35) * 0.9 + this.finale * 1.8));
        let swimY = (isNeon ? 8.35 : 7.0) + Math.sin(this.time * 0.72) * 0.40 + this.whaleWake * 1.5 + this.finale * 1.3;
        let wz = cover ? 26.0 : (58.0 + (36.0 - this.finale * 4.5 - 58.0) * wake);
        let wx = cover ? -4.15 : (-8.4 + (swimX + 8.4) * wake);
        let wy = cover ? 6.5 : (10.2 + (swimY - 10.2) * wake);
        let ws = cover ? 1.42 : ((0.46 + ((isNeon ? 1.18 : 1.28) - 0.46) * wake) + 0.22 * wake + 0.18 * this.finale);
        // Slow breathing swell across several beats; the cast accent tail
        // stroke itself lives in the whale vertex shader (mesh.wgsl).
        let breath = 1.0 + 0.020 * Math.sin(this.time * 0.85 + 1.1) * wake;
        let wsB = ws * breath;
        let wo = whaleSlot * 8;
        data[wo] = <f32>wx;
        data[wo + 1] = <f32>wy;
        data[wo + 2] = <f32>wz;
        data[wo + 3] = <f32>wsB;
        data[wo + 4] = <f32>wsB;
        data[wo + 5] = <f32>wsB;
        data[wo + 6] = <f32>(cover ? -0.78 : (-0.62 + Math.sin(this.time * 0.4) * 0.18));
        data[wo + 7] = <f32>wake;

        // Instanced Garden canopy trees (12 instances framing the viaduct in r4/r5)
        let treeCount: u32 = isGarden ? 12 : 0;
        for (let ti = 0; ti < <i32>treeCount; ti++) {
            let fti = <f64>ti;
            let side = (ti % 2 == 0) ? -1.0 : 1.0;
            let pairIdx = Math.floor(fti * 0.5);
            let u = positiveFract(pairIdx / 6.0 - (this.travel * 0.88) / span + 0.08 + seeded01(810 + fti) * 0.06);
            let z = 9.0 + u * span;
            let fade = clamp01(Math.min(u * 9.0, (1.0 - u) * 5.0));
            let sc = (1.65 + seeded01(910 + fti) * 0.65) * (0.40 + 0.60 * fade);
            let lat = side * (12.6 + seeded01(1010 + fti) * 6.5);
            let yaw = (side < 0 ? 0.0 : Math.PI) + (seeded01(1110 + fti) - 0.5) * 0.9;
            let o = (treeSlot + ti) * 8;
            data[o] = <f32>lat;
            data[o + 1] = -4.65;
            data[o + 2] = <f32>z;
            data[o + 3] = <f32>sc;
            data[o + 4] = <f32>(sc * (0.95 + seeded01(1210 + fti) * 0.25));
            data[o + 5] = <f32>sc;
            data[o + 6] = <f32>yaw;
            data[o + 7] = <f32>r;
        }

        buffer.update(<u32>(propSlot * 32), bytes, <u32>(propSlot * 32), 37 * 32);

        if (isNeon) {
            this.drawObjectKind(pass, this.neonTower, <u32>(propSlot * 32), propCount);
            this.drawObjectKind(pass, this.neonGate, <u32>(gateSlot * 32), gateCount);
        } else if (isGarden) {
            this.drawObjectKind(pass, this.gardenArch, <u32>(propSlot * 32), propCount);
            this.drawObjectKind(pass, this.gardenTree, <u32>(treeSlot * 32), treeCount);
        } else {
            this.drawObjectKind(pass, this.cloudArch, <u32>(propSlot * 32), propCount);
        }
        this.whale.gx = <f32>this.time;
        this.drawObjectKind(pass, this.whale, <u32>(whaleSlot * 32), 1);
    }

    // The rider family: bike, crank, rider and cloak as single instances.
    // The hero camera (riderSpan/riderFoot/riderX) places the wheels under
    // the hero on the title and at the road's chase line once riding.
    // Vertical angles scale with the lens, so offsets are focal-neutral.
    riderPlacement(): void {
        let z = 5.2;
        // Weak perspective for the rider family: the span and foot come from
        // the hero camera, so the same math serves the title close-up and
        // the ride's chase view. Rider/cloak keep their body offset inside
        // the shader (0.424 up, 0.20 back); all four share bikeTy.
        let s = 2.0 * this.riderSpan * z / (1.28 * this.focalScale);
        let bikeTy = 2.0 * (0.40 - this.riderFoot) * z / (1.28 * this.focalScale) + 0.423 * s;
        // The whole family shares bikeTy — the stroke/miss/finish response
        // is a weighted upper-body offset inside the shader, never a
        // whole-rider translation, so the boots stay on the pedals.
        let data = this.cloudInstanceFloats;
        if (data == null) {
            return;
        }
        let base = this.clouds.length + MOTE_CAPACITY + CITADEL_RESERVE;
        let meshes = [this.bike, this.crank, this.rider, this.cloak];
        for (let i = 0; i < 4; i++) {
            let o = (base + i) * 8;
            data![o] = <f32>(2.0 * this.riderX * z / (1.28 * this.focalScale));
            data![o + 1] = <f32>bikeTy;
            data![o + 2] = <f32>z;
            data![o + 3] = <f32>s;
            data![o + 4] = <f32>s;
            data![o + 5] = <f32>s;
            if (i == 2) {
                // Keeper rider: unused instance lanes carry the shoulder
                // offset the vertex shader applies to the upper body only.
                data![o + 6] = <f32>this.shoulderX;
                data![o + 7] = <f32>this.shoulderY;
            } else if (i == 3) {
                // Cloak: lift in z (plus the stroke's scarf kick), route in
                // w. The wave phase rides g.x.
                let bpm01 = (this.route - 1.0) * 0.5;
                var awake = 0.0;
                for (let a = 0; a < 6; a++) {
                    if (this.awakeProps.length > a && this.awakeProps[a] != null && this.awakeProps[a]!.value > 0.5) {
                        awake += 1.0;
                    }
                }
                data![o + 6] = <f32>((this.riding ? clamp01(0.30 + bpm01 * 0.25 + awake * 0.09) : 0.12) + this.scarfKick);
                data![o + 7] = <f32>this.route;
            } else {
                data![o + 6] = 0;
                data![o + 7] = 0;
            }
        }
    }

    drawRiderMesh(pass: GPURenderPass, mesh: MeshModel, instanceOffset: u32, framePos: f64, lean: f32): void {
        if (!mesh.hasRenderableFrames() || mesh.normalBuffer == null || mesh.colorBuffer == null || mesh.indexBuffer == null || mesh.bindGroup == null || this.cloudInstanceBuffer == null) {
            return;
        }
        let available = mesh.frameBuffers.length;
        let pos = positiveFract(framePos / <f64>available) * <f64>available;
        let f0 = <i32>Math.floor(pos) % available;
        let f1 = (f0 + 1) % available;
        mesh.frameMix = <f32>(pos - Math.floor(pos));
        mesh.yaw = <f32>this.riderYaw;
        mesh.gw = -lean;
        mesh.writeUniforms(this.width, this.height, this.time, mesh.ambient, mesh.rim, mesh.fog, <f32>this.dawn, mesh.mode, <f32>this.travel, <f32>this.waveAge, <f32>this.wavePower, <f32>this.worldWoken, <f32>this.firstLightVisual, <f32>this.camZoom);
        pass.setBindGroup(0, mesh.bindGroup!);
        pass.setVertexBuffer(0, mesh.frameBuffers[f0]);
        pass.setVertexBuffer(1, mesh.frameBuffers[f1]);
        pass.setVertexBuffer(2, mesh.normalBuffer!);
        pass.setVertexBuffer(3, mesh.colorBuffer!);
        pass.setVertexBuffer(4, this.cloudInstanceBuffer!, instanceOffset);
        pass.setIndexBuffer(mesh.indexBuffer!, <u32>IndexFormat.uint32);
        pass.drawIndexed(mesh.indexCount, 1);
    }

    drawRider(pass: GPURenderPass): void {
        if (!this.meshesReady) {
            return;
        }
        this.riderPlacement();
        let bytes = this.cloudInstanceBytes;
        let buffer = this.cloudInstanceBuffer;
        if (bytes == null || buffer == null) {
            return;
        }
        let base = <u32>((this.clouds.length + MOTE_CAPACITY + CITADEL_RESERVE) * 32);
        buffer!.update(base, bytes!, base, 4 * 32);
        // Eased lean: 3 degrees toward the struck side, gone in 120 ms.
        var lean = 0.0;
        if (this.leanAge < 0.12) {
            lean = this.lean * Math.cos(this.leanAge / 0.12 * Math.PI * 0.5);
        }
        // The 32 baked frames are FOUR pedal revolutions: half a crank turn
        // per beat, 24 ticks per revolution, 8 frames per revolution.
        let framePos = this.pedalTicks / 24.0 * 8.0;
        // The cloak's wave phase: one long wave per bar.
        let bpb = this.beatsPerBarProp != null ? this.beatsPerBarProp!.value : 4;
        let waveTurns = this.pedalTicks / (12.0 * Math.max(bpb, 1));
        this.cloak.gx = <f32>waveTurns;
        this.drawRiderMesh(pass, this.bike, base, 0, <f32>lean);
        this.drawRiderMesh(pass, this.crank, base + 32, framePos, <f32>lean);
        this.drawRiderMesh(pass, this.rider, base + 64, framePos, <f32>lean);
        // The cloak's fragment uses only e.a, so e.xy carry the shoulder
        // offset — the collar rides the same stroke response as the torso.
        this.cloak.colorR = <f32>this.shoulderX;
        this.cloak.colorG = <f32>this.shoulderY;
        this.drawRiderMesh(pass, this.cloak, base + 96, 0, <f32>lean);
    }

    override draw(renderer: Renderer): void {
        let gpu = this.gpu;
        let envPipeline = this.envPipeline;
        let meshPipeline = this.meshPipeline;
        let envBg = this.envBindGroup;
        if (this.forceFallbackProp != null && this.forceFallbackProp!.value > 0.5) {
            this.forceFallback = true;
        }
        if (this.forceFallback || !this.ready || gpu == null || envPipeline == null || meshPipeline == null || envBg == null) {
            // No GPU canvas or no pipelines: the artboard gradient stays as
            // the documented fallback; nothing else draws here.
            return;
        }
        // Cap internal raster cost at 1.5x (1.25x on DPR-3 phones). Quality
        // levels step the scale down further before removing detail.
        let renderScale = Math.min(this.scale, this.scale > 2.0 ? 1.25 : 1.5);
        if (this.quality.level == 1) {
            renderScale *= 0.8;
        } else if (this.quality.level >= 2) {
            renderScale *= 0.65;
        }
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
        pass.setPipeline(meshPipeline);
        this.drawClouds(pass);
        this.drawObjects(pass);
        this.drawRider(pass);
        pass.finish();

        let brightPipeline = this.brightPipeline;
        let blurPipeline = this.blurPipeline;
        let postPipeline = this.postPipeline;
        let brightBg = this.brightBindGroup;
        let blurBg = this.blurBindGroup;
        let postBg = this.postBindGroup;
        if (brightPipeline != null && blurPipeline != null && postPipeline != null && brightBg != null && blurBg != null && postBg != null) {
            if (this.clearBloom) {
                // Entering the bloom-off level: one clear of each half-res
                // target so no stale glow bleeds into the composite.
                let clearA = gpu.beginRenderPass(this.bloomAPassDesc);
                clearA.finish();
                let clearB = gpu.beginRenderPass(this.bloomBPassDesc);
                clearB.finish();
                this.clearBloom = false;
            }
            if (this.bloomOn) {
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
            }

            let finalPass = gpu.beginRenderPass(this.finalPassDesc);
            finalPass.setPipeline(postPipeline);
            finalPass.setBindGroup(0, postBg);
            finalPass.draw(3);
            finalPass.finish();
        }
        let invScale = renderScale > 0 ? 1.0 / renderScale : 1.0;
        renderer.save();
        renderer.transform(Mat2D.values(<f32>invScale, 0, 0, <f32>invScale, 0, 0));
        renderer.drawImage(gpu.image, this.sampler, BlendMode.srcOver, 1);
        renderer.restore();
    }
}
