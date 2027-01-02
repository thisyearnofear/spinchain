// Standalone visual prototype for the Enchanted Garden direction. It is not
// the game: there is no input, scoring or publication path here. The purpose
// is to prove whether a dense dimensional world can reach the visual bar in
// Rive's own GPU renderer before anything is ported into Dawn Chorus.

import { Layout, Context } from "rive/host";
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

const ROAD_Y: f64 = -4.94;

function positiveFract(v: f64): f64 {
    return v - Math.floor(v);
}

function copyRange(source: ArrayBuffer, offset: f64, count: f64): ArrayBuffer {
    let out = Buffer.create(count);
    Buffer.copy(out, 0, source, offset, count);
    return out;
}

function roadCenterX(z: f64): f64 {
    return 1.55 * Math.sin((z - 8) * 0.072) + 0.45 * Math.sin(z * 0.19);
}

class MeshModel {
    name: string = "";
    vertexCount: i32 = 0;
    indexCount: u32 = 0;
    frameCount: i32 = 1;
    blob: ArrayBuffer? = null;
    frameBuffers: Array<GPUBuffer> = [];
    normalBuffer: GPUBuffer? = null;
    colorBuffer: GPUBuffer? = null;
    indexBuffer: GPUBuffer? = null;
    ubo: GPUBuffer? = null;
    bindGroup: GPUBindGroup? = null;
    uniformBytes: ArrayBuffer = new ArrayBuffer(112);
    uniforms: Float32Array = new Float32Array(0);
    ambient: f32 = 0.42;
    rim: f32 = 0.18;
    fog: f32 = 0.35;
    mode: f32 = 0;
    colorR: f32 = 1;
    colorG: f32 = 1;
    colorB: f32 = 1;
    colorA: f32 = 1;
    focalScale: f32 = 1;
    frameMix: f32 = 0;
    gx: f32 = 0;
    gw: f32 = 0;
    useGx: bool = false;
    yaw: f32 = 0;

    load(context: Context, blobName: string): bool {
        this.name = blobName;
        let asset = context.blob(blobName);
        if (asset == null || asset.byteLength < 48) {
            context.log("missing mesh pack " + blobName);
            return false;
        }
        let bytes = asset!.toArrayBuffer();
        if (Buffer.readu32(bytes, 0) != 0x324d5743) {
            context.log("bad mesh pack magic " + blobName);
            return false;
        }
        this.blob = bytes;
        this.vertexCount = <i32>Buffer.readu32(bytes, 4);
        this.indexCount = <u32>Buffer.readu32(bytes, 8);
        this.frameCount = <i32>Buffer.readu32(bytes, 12);
        this.uniforms = Float32Array.wrap(this.uniformBytes);
        context.log("loaded " + blobName + ": " + this.vertexCount.toString() + " verts");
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
        let frameOffset = 48 + ic * 4 + vc * 12;
        let colorOffset = frameOffset + <f64>this.frameCount * vc * 12;
        let colorBytes = normalBytes;
        if (<f64>bytes.byteLength >= colorOffset + vc * 12) {
            colorBytes = copyRange(bytes, colorOffset, vc * 12);
        }
        this.colorBuffer = new GPUBuffer(BufferUsage.vertex, <u32>(vc * 12), colorBytes, true);
        this.ubo = new GPUBuffer(BufferUsage.uniform, 112);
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
        let ic = <f64>this.indexCount;
        let vc = <f64>this.vertexCount;
        let frameOffset = 48 + ic * 4 + vc * 12;
        let size = vc * 12;
        let frameBytes = copyRange(bytes, frameOffset + <f64>frame * size, size);
        this.frameBuffers.push(new GPUBuffer(BufferUsage.vertex, <u32>size, frameBytes, true));
        return this.frameBuffers.length >= this.frameCount;
    }

    framesComplete(): bool {
        return this.frameBuffers.length >= this.frameCount;
    }

    hasRenderableFrames(): bool {
        return this.frameBuffers.length >= 1;
    }

    writeUniforms(width: f64, height: f64, time: f64, dawn: f32, travel: f32): void {
        let u = this.uniforms;
        u[0] = <f32>width;
        u[1] = <f32>height;
        u[2] = <f32>time;
        u[3] = this.yaw;
        // The prototype cloak keeps empty score slots; the painted bicycle
        // flag remains in b.x for compatibility with the mesh shader.
        u[4] = this.name == "bike" ? 1 : 0;
        u[5] = 0;
        u[6] = 0;
        u[7] = 0;
        u[8] = 1;
        u[9] = 1;
        u[10] = this.frameMix;
        u[11] = this.mode;
        u[12] = 0;
        u[13] = 0;
        u[14] = 0;
        u[15] = <f32>(1.28 * <f64>this.focalScale);
        u[16] = this.colorR;
        u[17] = this.colorG;
        u[18] = this.colorB;
        u[19] = this.colorA;
        u[20] = this.ambient;
        u[21] = this.rim;
        u[22] = this.fog;
        u[23] = dawn;
        u[24] = this.useGx ? this.gx : travel;
        u[25] = 1;
        u[26] = 1;
        u[27] = this.gw;
        let ubo = this.ubo;
        if (ubo != null) {
            ubo.update(0, this.uniformBytes, 0, 112);
        }
    }
}

export class Main extends Layout {
    context: Context? = null;
    width: f64 = 390;
    height: f64 = 844;
    scale: f64 = 1;
    gpu: GPUCanvas? = null;
    envShader: GPUShaderModule? = null;
    meshShader: GPUShaderModule? = null;
    postShader: GPUShaderModule? = null;
    envPipeline: GPUPipeline? = null;
    meshPipeline: GPUPipeline? = null;
    brightPipeline: GPUPipeline? = null;
    blurPipeline: GPUPipeline? = null;
    postPipeline: GPUPipeline? = null;
    postSampler: GPUSampler? = null;
    envUbo: GPUBuffer? = null;
    envBindGroup: GPUBindGroup? = null;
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
    scratch: ArrayBuffer = new ArrayBuffer(96);
    sf: Float32Array = new Float32Array(0);
    sampler: ImageSampler = ImageSampler(ImageWrap.clamp, ImageWrap.clamp, ImageFilter.bilinear);
    instanceBytes: ArrayBuffer? = null;
    instanceFloats: Float32Array? = null;
    instanceBuffer: GPUBuffer? = null;

    road: MeshModel = new MeshModel();
    bark: MeshModel = new MeshModel();
    architecture: MeshModel = new MeshModel();
    leaves: MeshModel = new MeshModel();
    stems: MeshModel = new MeshModel();
    flowers: MeshModel = new MeshModel();
    whale: MeshModel = new MeshModel();
    rider: MeshModel = new MeshModel();
    bike: MeshModel = new MeshModel();
    crank: MeshModel = new MeshModel();
    cloak: MeshModel = new MeshModel();
    meshes: Array<MeshModel> = [];
    bootStage: i32 = 0;
    ready: bool = false;
    meshesReady: bool = false;
    time: f64 = 0;
    travel: f64 = 0;
    pedalTicks: f64 = 0;
    dawn: f64 = 0.55;

    override init(context: Context): bool {
        this.context = context;
        this.gpu = context.gpuCanvas(0, 0);
        this.sf = Float32Array.wrap(this.scratch);
        this.road.mode = 10;
        this.bark.mode = 11;
        this.architecture.mode = 14;
        this.leaves.mode = 12;
        this.stems.mode = 11;
        this.flowers.mode = 13;
        this.whale.mode = 15;
        this.rider.mode = 1;
        this.bike.mode = 2;
        this.crank.mode = 2;
        this.cloak.mode = 7;
        this.cloak.useGx = true;
        this.rider.ambient = 0.46;
        this.bike.ambient = 0.42;
        this.crank.ambient = 0.42;
        this.cloak.ambient = 0.46;
        this.whale.ambient = 0.44;
        this.whale.rim = 0.26;
        this.meshes = [this.road, this.bark, this.architecture, this.leaves, this.stems, this.flowers, this.whale, this.rider, this.bike, this.crank, this.cloak];
        context.log("garden prototype init");
        return true;
    }

    override resize(width: f64, height: f64, scale: f64): void {
        this.width = width;
        this.height = height;
        this.scale = scale;
    }

    makeEnvPipeline(): void {
        let shader = this.envShader;
        if (shader == null) { return; }
        let color = new GPUColorTargetDesc();
        color.format = TextureFormat.rgba8unorm;
        let depth = new GPUDepthStencilDesc();
        depth.format = TextureFormat.depth32float;
        depth.compare = CompareFunction.lessEqual;
        depth.write = true;
        let desc = new GPUPipelineDesc();
        desc.vertexModule = shader;
        desc.fragmentModule = shader;
        desc.colorTargets = [color];
        desc.depthStencil = depth;
        this.envPipeline = new GPUPipeline(desc);
        this.envUbo = new GPUBuffer(BufferUsage.uniform, 96);
        this.envBindGroup = new GPUBindGroup(this.envPipeline!.getBindGroupLayout(0), [new GPUBindGroupUBO(0, this.envUbo!)]);
    }

    makeMeshPipeline(): void {
        let shader = this.meshShader;
        if (shader == null) { return; }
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
        depth.compare = CompareFunction.always;
        depth.write = false;
        let desc = new GPUPipelineDesc();
        desc.vertexModule = shader;
        desc.fragmentModule = shader;
        desc.colorTargets = [color];
        desc.vertexBuffers = [posA, posB, normals, colors, instances];
        desc.depthStencil = depth;
        desc.indexFormat = IndexFormat.uint32;
        this.meshPipeline = new GPUPipeline(desc);
        let byteCount = <u32>(12 * 32);
        this.instanceBytes = Buffer.create(byteCount);
        this.instanceFloats = Float32Array.wrap(this.instanceBytes!);
        this.instanceBuffer = new GPUBuffer(BufferUsage.vertex, byteCount);
    }

    makePostPipelines(): void {
        let shader = this.postShader;
        if (shader == null) { return; }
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
        sceneAttachment.clearR = 0.02;
        sceneAttachment.clearG = 0.05;
        sceneAttachment.clearB = 0.08;
        sceneAttachment.clearA = 1;
        this.scenePassDesc.color = [sceneAttachment];
        this.scenePassDesc.depthLoadOp = LoadOp.clear;
        this.scenePassDesc.depthStoreOp = StoreOp.discard;
        this.scenePassDesc.depthClearValue = 1;
        this.scenePassDesc.label = "garden scene";

        let bloomAAttachment = new GPUColorAttachment();
        bloomAAttachment.loadOp = LoadOp.clear;
        bloomAAttachment.storeOp = StoreOp.store;
        bloomAAttachment.clearA = 1;
        this.bloomAPassDesc.color = [bloomAAttachment];
        this.bloomAPassDesc.label = "garden bloom horizontal";
        let bloomBAttachment = new GPUColorAttachment();
        bloomBAttachment.loadOp = LoadOp.clear;
        bloomBAttachment.storeOp = StoreOp.store;
        bloomBAttachment.clearA = 1;
        this.bloomBPassDesc.color = [bloomBAttachment];
        this.bloomBPassDesc.label = "garden bloom vertical";
        let finalAttachment = new GPUColorAttachment();
        finalAttachment.loadOp = LoadOp.clear;
        finalAttachment.storeOp = StoreOp.store;
        finalAttachment.clearA = 1;
        this.finalPassDesc.color = [finalAttachment];
        this.finalPassDesc.label = "garden post composite";
    }

    boot(): void {
        let c = this.context;
        if (c == null) { return; }
        if (this.bootStage == 0) {
            this.envShader = c.shader("garden");
        } else if (this.bootStage == 1) {
            this.meshShader = c.shader("gardenmesh");
            this.postShader = c.shader("gardenpost");
        } else if (this.bootStage == 2) {
            this.makeEnvPipeline();
        } else if (this.bootStage == 3) {
            this.makeMeshPipeline();
            this.makePostPipelines();
        } else if (this.bootStage == 4) {
            this.makePassDesc();
            this.road.load(c, "garden-road");
            this.bark.load(c, "garden-bark");
            this.architecture.load(c, "garden-architecture");
        } else if (this.bootStage == 5) {
            this.leaves.load(c, "garden-leaves");
            this.stems.load(c, "garden-flowerstems");
            this.flowers.load(c, "garden-flowers");
        } else if (this.bootStage == 6) {
            this.whale.load(c, "garden-whale");
            this.rider.load(c, "rider");
            this.bike.load(c, "bike");
            this.crank.load(c, "crank");
            this.cloak.load(c, "cloak");
        } else if (this.bootStage == 7) {
            let p = this.meshPipeline;
            if (p != null) {
                for (let i = 0; i < this.meshes.length; i++) {
                    this.meshes[i].prepareStatic(p!);
                }
            }
            this.ready = true;
            c.log("garden prototype pipelines ready");
        } else {
            let pending = false;
            for (let i = 0; i < this.meshes.length; i++) {
                if (!this.meshes[i].framesComplete()) {
                    this.meshes[i].uploadNextFrame();
                    pending = true;
                }
            }
            if (!pending && !this.meshesReady) {
                this.meshesReady = true;
                c.log("garden prototype mesh frames uploaded");
            }
        }
        this.bootStage += 1;
    }

    override advance(seconds: f64): bool {
        this.time += seconds;
        this.travel += seconds * 2.0;
        this.pedalTicks += seconds * 6.0;
        if (!this.meshesReady) {
            this.boot();
        }
        return true;
    }

    ensureDepth(w: u32, h: u32): void {
        let existing = this.depthTex;
        if (existing != null && existing.width == w && existing.height == h) { return; }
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
        if (existing != null && existing.width == w && existing.height == h && this.brightBindGroup != null) { return; }
        let envUbo = this.envUbo;
        let sampler = this.postSampler;
        if (envUbo == null || sampler == null || this.brightPipeline == null || this.blurPipeline == null || this.postPipeline == null) { return; }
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
        this.finalPassDesc.color[0].view = null;
        this.brightBindGroup = new GPUBindGroup(
            this.brightPipeline!.getBindGroupLayout(0),
            [new GPUBindGroupUBO(0, envUbo!)],
            [new GPUBindGroupTexture(1, this.sceneView!)],
            [new GPUBindGroupSampler(2, sampler!)],
        );
        this.blurBindGroup = new GPUBindGroup(
            this.blurPipeline!.getBindGroupLayout(0),
            [new GPUBindGroupUBO(0, envUbo!)],
            [new GPUBindGroupTexture(1, this.bloomAView!)],
            [new GPUBindGroupSampler(2, sampler!)],
        );
        this.postBindGroup = new GPUBindGroup(
            this.postPipeline!.getBindGroupLayout(0),
            [new GPUBindGroupUBO(0, envUbo!)],
            [new GPUBindGroupTexture(1, this.sceneView!), new GPUBindGroupTexture(3, this.bloomBView!)],
            [new GPUBindGroupSampler(2, sampler!)],
        );
    }

    writeEnvironmentUniforms(): void {
        let sf = this.sf;
        sf[0] = <f32>this.time;
        sf[1] = <f32>this.travel;
        sf[2] = 0;
        sf[3] = <f32>this.dawn;
        sf[4] = <f32>this.width;
        sf[5] = <f32>this.height;
        sf[6] = <f32>(this.height > 0 ? this.width / this.height : 1);
        sf[7] = 1;
        for (let i = 8; i < 24; i++) { sf[i] = 0; }
        let ubo = this.envUbo;
        if (ubo != null) {
            ubo.update(0, this.scratch, 0, 96);
        }
    }

    writeInstances(): void {
        let data = this.instanceFloats;
        if (data == null) { return; }
        // 0..6: one identity instance for every baked world mesh except the whale.
        for (let i = 0; i < 7; i++) {
            let o = i * 8;
            data![o] = 0;
            data![o + 1] = 0;
            data![o + 2] = 0;
            data![o + 3] = 1;
            data![o + 4] = 1;
            data![o + 5] = 1;
            data![o + 6] = 0;
            data![o + 7] = 0;
        }
        // Whale swims slowly across the sunlit upper middle distance.
        let wo = 6 * 8;
        data![wo] = <f32>(-0.7 + Math.sin(this.time * 0.11) * 0.65);
        data![wo + 1] = <f32>(1.85 + Math.sin(this.time * 0.43) * 0.16);
        data![wo + 2] = 26.0;
        data![wo + 3] = 1.18;
        data![wo + 4] = 1.28;
        data![wo + 5] = 1.18;
        data![wo + 6] = 0;
        data![wo + 7] = 0;
        // Rider family: 8 bike, 9 crank, 10 rider, 11 cloak. The road centre
        // is evaluated at the wheel z so the bicycle follows the S bend.
        let z = 8.5;
        let s = 1.55;
        let x = roadCenterX(z);
        let wheelY = ROAD_Y + 0.423 * s + 0.02;
        for (let j = 0; j < 4; j++) {
            let o = (8 + j) * 8;
            data![o] = <f32>x;
            data![o + 1] = <f32>wheelY;
            data![o + 2] = <f32>z;
            data![o + 3] = <f32>s;
            data![o + 4] = <f32>s;
            data![o + 5] = <f32>s;
            data![o + 6] = j == 3 ? 0.65 : 0;
            data![o + 7] = 1;
        }
        let buffer = this.instanceBuffer;
        if (buffer != null && this.instanceBytes != null) {
            buffer.update(0, this.instanceBytes!, 0, 12 * 32);
        }
    }

    drawMesh(pass: GPURenderPass, mesh: MeshModel, instanceIndex: u32, framePos: f64 = 0): void {
        if (!mesh.hasRenderableFrames() || mesh.normalBuffer == null || mesh.colorBuffer == null || mesh.indexBuffer == null || mesh.bindGroup == null || this.instanceBuffer == null) {
            return;
        }
        let available = mesh.frameBuffers.length;
        let pos = positiveFract(framePos / <f64>available) * <f64>available;
        let f0 = <i32>Math.floor(pos) % available;
        let f1 = (f0 + 1) % available;
        mesh.frameMix = <f32>(pos - Math.floor(pos));
        mesh.writeUniforms(this.width, this.height, this.time, <f32>this.dawn, <f32>this.travel);
        pass.setBindGroup(0, mesh.bindGroup!);
        pass.setVertexBuffer(0, mesh.frameBuffers[f0]);
        pass.setVertexBuffer(1, mesh.frameBuffers[f1]);
        pass.setVertexBuffer(2, mesh.normalBuffer!);
        pass.setVertexBuffer(3, mesh.colorBuffer!);
        pass.setVertexBuffer(4, this.instanceBuffer!, instanceIndex * 32);
        pass.setIndexBuffer(mesh.indexBuffer!, <u32>IndexFormat.uint32);
        pass.drawIndexed(mesh.indexCount, 1);
    }

    drawWorld(pass: GPURenderPass): void {
        this.writeInstances();
        this.drawMesh(pass, this.road, 0);
        this.drawMesh(pass, this.bark, 1);
        this.drawMesh(pass, this.architecture, 2);
        this.drawMesh(pass, this.leaves, 3);
        this.drawMesh(pass, this.stems, 4);
        this.drawMesh(pass, this.flowers, 5);
        this.drawMesh(pass, this.whale, 6);
        // 32 baked frames are four pedal revolutions; reuse the cadence math
        // from Sunweaver, but the prototype has no song clock.
        let framePos = this.pedalTicks / 24.0 * 8.0;
        this.cloak.gx = <f32>(this.pedalTicks / 48.0);
        let yaw = 0.16 + Math.sin(this.time * 0.35) * 0.025;
        this.bike.yaw = <f32>yaw;
        this.crank.yaw = <f32>yaw;
        this.rider.yaw = <f32>yaw;
        this.cloak.yaw = <f32>yaw;
        this.drawMesh(pass, this.bike, 8, 0);
        this.drawMesh(pass, this.crank, 9, framePos);
        this.drawMesh(pass, this.rider, 10, framePos);
        this.drawMesh(pass, this.cloak, 11, 0);
    }

    override draw(renderer: Renderer): void {
        let gpu = this.gpu;
        if (!this.ready || gpu == null || this.envPipeline == null || this.meshPipeline == null || this.envBindGroup == null) {
            return;
        }
        let renderScale = 1.5;
        let w = <u32>Math.max(1, this.width * renderScale);
        let h = <u32>Math.max(1, this.height * renderScale);
        if (gpu.width != w || gpu.height != h) {
            gpu.resize(w, h);
        }
        this.ensureDepth(w, h);
        this.ensurePostTargets(w, h);
        this.writeEnvironmentUniforms();

        let pass = gpu.beginRenderPass(this.scenePassDesc);
        pass.setPipeline(this.envPipeline!);
        pass.setBindGroup(0, this.envBindGroup!);
        pass.draw(3);
        pass.setPipeline(this.meshPipeline!);
        this.drawWorld(pass);
        pass.finish();

        if (this.brightPipeline != null && this.blurPipeline != null && this.postPipeline != null && this.brightBindGroup != null && this.blurBindGroup != null && this.postBindGroup != null) {
            let brightPass = gpu.beginRenderPass(this.bloomAPassDesc);
            brightPass.setPipeline(this.brightPipeline!);
            brightPass.setBindGroup(0, this.brightBindGroup!);
            brightPass.draw(3);
            brightPass.finish();
            let blurPass = gpu.beginRenderPass(this.bloomBPassDesc);
            blurPass.setPipeline(this.blurPipeline!);
            blurPass.setBindGroup(0, this.blurBindGroup!);
            blurPass.draw(3);
            blurPass.finish();
            let finalPass = gpu.beginRenderPass(this.finalPassDesc);
            finalPass.setPipeline(this.postPipeline!);
            finalPass.setBindGroup(0, this.postBindGroup!);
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
