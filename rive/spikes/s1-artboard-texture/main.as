// S1 spike: live Rive artboards as depth-tested textures in a GPU-canvas 3D scene.
// Each billboard's texture is a 2D Canvas that an Artboard instance draws into
// every frame; its image.view() is sampled by the billboard pipeline.
import { Layout, Context } from "rive/host";
import { Renderer } from "rive/renderer";
import { Mat2D } from "rive/mat2d";
import { Mat4 } from "rive/mat4";
import { BlendMode } from "rive/paint";
import { ImageSampler, ImageWrap, ImageFilter } from "rive/image";
import { Canvas } from "rive/canvas";
import { Artboard } from "rive/artboard";
import { ViewModel, PropertyNumber } from "rive/data";
import {
    GPUCanvas, GPUPipeline, GPUPipelineDesc, GPUColorTargetDesc, GPUPassDesc,
    GPUColorAttachment, GPUBindGroup, GPUBindGroupUBO, GPUBindGroupTexture,
    GPUBindGroupSampler, GPUBlendState, GPUBuffer, GPUTexture, GPUTextureDesc,
    GPUTextureView, GPUDepthStencilDesc, GPUVertexAttribute,
    GPUVertexBufferLayout, GPUShaderModule, GPUSampler,
} from "rive/gpu";
import {
    BufferUsage, CompareFunction, Filter, IndexFormat, LoadOp, StoreOp,
    TextureFormat, TextureType, VertexFormat, WrapMode,
    BlendFactor,
} from "rive/gpu_enums";
import { Buffer } from "rive/buffer";

const ARTBOARD_SIZE: f64 = 160.0;

class Billboard {
    inst: Artboard? = null;
    canvas: Canvas? = null;
    texView: GPUTextureView? = null;
    ubo: GPUBuffer? = null;
    bindGroup: GPUBindGroup? = null;
    texBindGroup: GPUBindGroup? = null;
    x: f32 = 0;
    y: f32 = 0.55;
    z: f32 = 5.2;
    w: f32 = 2.2;
    h: f32 = 2.2;
    u0: f32 = 0;
    u1: f32 = 1;
    depth: f32 = 0;
}

export class World extends Layout {
    @input rider: Artboard? = null;
    @input orbitSpeed: f64 = 20.0;

    gpu: GPUCanvas? = null;
    shader: GPUShaderModule? = null;
    solidPipeline: GPUPipeline? = null;
    boardPipeline: GPUPipeline? = null;
    passDesc: GPUPassDesc = new GPUPassDesc();
    depthTex: GPUTexture? = null;
    depthView: GPUTextureView? = null;
    sampler: GPUSampler? = null;
    blitSampler: ImageSampler = ImageSampler(ImageWrap.clamp, ImageWrap.clamp, ImageFilter.bilinear);

    solidVerts: GPUBuffer? = null;
    solidIndices: GPUBuffer? = null;
    boardVerts: GPUBuffer? = null;
    boardIndices: GPUBuffer? = null;

    solidUbo: GPUBuffer? = null;
    solidBindGroup: GPUBindGroup? = null;

    atlasCanvas: Canvas? = null;
    atlasView: GPUTextureView? = null;
    atlasTexBindGroup: GPUBindGroup? = null;

    boards: Billboard[] = [];
    width: f64 = 960;
    height: f64 = 600;
    scale: f64 = 1;
    t: f64 = 0;
    ready: bool = false;
    booted: bool = false;

    // VM props (set via `data` commands for captures/bench variants)
    pOrbitDeg: PropertyNumber? = null;
    pBillboards: PropertyNumber? = null;
    pTexSize: PropertyNumber? = null;
    pAtlas: PropertyNumber? = null;
    pCadence: PropertyNumber? = null;
    pTexOk: PropertyNumber? = null;
    pBoardsMade: PropertyNumber? = null;

    uniformBytes: ArrayBuffer = Buffer.create(80);
    uniforms: Float32Array = Float32Array.wrap(Buffer.create(80));

    override init(context: Context): bool {
        if (this.booted) {
            return true;
        }
        this.booted = true;
        this.uniforms = Float32Array.wrap(this.uniformBytes);
        this.gpu = context.gpuCanvas(0, 0);
        this.shader = context.shader("scene");
        this.sampler = new GPUSampler(Filter.linear, Filter.linear, Filter.nearest, WrapMode.clampToEdge, WrapMode.clampToEdge);
        this.makeGeometry();
        this.makePipelines();
        this.makePassDesc();
        let vm = context.viewModel();
        if (vm != null) {
            this.pOrbitDeg = vm.getNumber("orbitDeg");
            this.pBillboards = vm.getNumber("billboards");
            this.pTexSize = vm.getNumber("texSize");
            this.pAtlas = vm.getNumber("atlas");
            this.pCadence = vm.getNumber("cadence");
            this.pTexOk = vm.getNumber("texOk");
            this.pBoardsMade = vm.getNumber("boardsMade");
        }
        this.ready = this.solidPipeline != null && this.boardPipeline != null;
        return true;
    }

    makeGeometry(): void {
        // Opaque geometry: ground quad + two unit-ish boxes, one vertex/index
        // buffer, stride 36B (pos3, nrm3, col3).
        let verts: Array<f32> = [];
        let idx: Array<u16> = [];
        // ground quad at y=-1
        let gc: f32[] = [0.16, 0.20, 0.28];
        let base = <u16>(verts.length / 9);
        verts.push(-22); verts.push(-1); verts.push(-10); verts.push(0); verts.push(1); verts.push(0); verts.push(gc[0]); verts.push(gc[1]); verts.push(gc[2]);
        verts.push(22); verts.push(-1); verts.push(-10); verts.push(0); verts.push(1); verts.push(0); verts.push(gc[0]); verts.push(gc[1]); verts.push(gc[2]);
        verts.push(22); verts.push(-1); verts.push(22); verts.push(0); verts.push(1); verts.push(0); verts.push(gc[0]); verts.push(gc[1]); verts.push(gc[2]);
        verts.push(-22); verts.push(-1); verts.push(22); verts.push(0); verts.push(1); verts.push(0); verts.push(gc[0]); verts.push(gc[1]); verts.push(gc[2]);
        idx.push(base); idx.push(<u16>(base + 1)); idx.push(<u16>(base + 2));
        idx.push(base); idx.push(<u16>(base + 2)); idx.push(<u16>(base + 3));
        this.pushBox(verts, idx, 0.55, 0.15, 3.4, 1.6, 2.3, 1.6, 0.95, 0.45, 0.15); // near orange box
        this.pushBox(verts, idx, -0.6, 0.5, 8.0, 2.0, 3.0, 2.0, 0.15, 0.55, 0.62); // far teal box

        let vbytes = Buffer.create(verts.length * 4);
        let vf = Float32Array.wrap(vbytes);
        for (let i = 0; i < verts.length; i++) {
            vf[i] = verts[i];
        }
        let ibytes = Buffer.create(idx.length * 2);
        let ii = Uint16Array.wrap(ibytes);
        for (let i = 0; i < idx.length; i++) {
            ii[i] = idx[i];
        }
        this.solidVerts = new GPUBuffer(BufferUsage.vertex, <u32>vbytes.byteLength, vbytes, true);
        this.solidIndices = new GPUBuffer(BufferUsage.index, <u32>ibytes.byteLength, ibytes, true);
        this.solidIndexCount = <u32>idx.length;

        // Billboard quad: pos3 + uv2, stride 20B, uv corners patched per draw
        // via a second stream? Simpler: uv baked; atlas handled by uv uniform.
        let bverts: f32[] = [
            -1.1, -1.1, 0, 0, 1,
            1.1, -1.1, 0, 1, 1,
            1.1, 1.1, 0, 1, 0,
            -1.1, 1.1, 0, 0, 0,
        ];
        let bv = Buffer.create(bverts.length * 4);
        let bvf = Float32Array.wrap(bv);
        for (let i = 0; i < bverts.length; i++) {
            bvf[i] = bverts[i];
        }
        this.boardVerts = new GPUBuffer(BufferUsage.vertex, <u32>bv.byteLength, bv, true);
        let bidx: u16[] = [0, 1, 2, 0, 2, 3];
        let bb = Buffer.create(bidx.length * 2);
        let bbi = Uint16Array.wrap(bb);
        for (let i = 0; i < bidx.length; i++) {
            bbi[i] = bidx[i];
        }
        this.boardIndices = new GPUBuffer(BufferUsage.index, <u32>bb.byteLength, bb, true);
    }

    solidIndexCount: u32 = 0;

    pushBox(verts: Array<f32>, idx: Array<u16>, cx: f32, cy: f32, cz: f32, sx: f32, sy: f32, sz: f32, r: f32, g: f32, b: f32): void {
        let hx = sx / 2, hy = sy / 2, hz = sz / 2;
        // 6 faces * 4 verts; normals per face
        let faces: f32[][] = [
            // nx,ny,nz, and 4 corner offsets
            [0, 0, 1, -hx, -hy, hz, hx, -hy, hz, hx, hy, hz, -hx, hy, hz],
            [0, 0, -1, hx, -hy, -hz, -hx, -hy, -hz, -hx, hy, -hz, hx, hy, -hz],
            [0, 1, 0, -hx, hy, hz, hx, hy, hz, hx, hy, -hz, -hx, hy, -hz],
            [0, -1, 0, -hx, -hy, -hz, hx, -hy, -hz, hx, -hy, hz, -hx, -hy, hz],
            [1, 0, 0, hx, -hy, hz, hx, -hy, -hz, hx, hy, -hz, hx, hy, hz],
            [-1, 0, 0, -hx, -hy, -hz, -hx, -hy, hz, -hx, hy, hz, -hx, hy, -hz],
        ];
        for (let f = 0; f < 6; f++) {
            let face = faces[f];
            let base = <u16>(verts.length / 9);
            for (let v = 0; v < 4; v++) {
                verts.push(cx + face[3 + v * 3]);
                verts.push(cy + face[4 + v * 3]);
                verts.push(cz + face[5 + v * 3]);
                verts.push(face[0]); verts.push(face[1]); verts.push(face[2]);
                verts.push(r); verts.push(g); verts.push(b);
            }
            idx.push(base); idx.push(<u16>(base + 1)); idx.push(<u16>(base + 2));
            idx.push(base); idx.push(<u16>(base + 2)); idx.push(<u16>(base + 3));
        }
    }

    makePipelines(): void {
        let shader = this.shader;
        if (shader == null) {
            return;
        }
        let color = new GPUColorTargetDesc();
        color.format = TextureFormat.rgba8unorm;
        let depth = new GPUDepthStencilDesc();
        depth.format = TextureFormat.depth32float;
        depth.compare = CompareFunction.lessEqual;
        depth.write = true;

        let solidLayout = new GPUVertexBufferLayout();
        solidLayout.stride = 36;
        solidLayout.attributes = [
            new GPUVertexAttribute(VertexFormat.float3, 0, 0),
            new GPUVertexAttribute(VertexFormat.float3, 1, 12),
            new GPUVertexAttribute(VertexFormat.float3, 2, 24),
        ];
        let sd = new GPUPipelineDesc();
        sd.vertexModule = shader;
        sd.vertexEntryPoint = "vs_solid";
        sd.fragmentModule = shader;
        sd.fragmentEntryPoint = "fs_solid";
        sd.colorTargets = [color];
        sd.vertexBuffers = [solidLayout];
        sd.depthStencil = depth;
        sd.indexFormat = IndexFormat.uint16;
        this.solidPipeline = new GPUPipeline(sd);

        this.solidUbo = new GPUBuffer(BufferUsage.uniform, 80);
        this.solidBindGroup = new GPUBindGroup(this.solidPipeline!.getBindGroupLayout(0), [new GPUBindGroupUBO(0, this.solidUbo!)]);

        // Billboard pipeline: premultiplied-alpha blend, depth tested but not
        // written (drawn back-to-front after the opaques).
        let bc = new GPUColorTargetDesc();
        bc.format = TextureFormat.rgba8unorm;
        let blend = new GPUBlendState();
        blend.srcColor = BlendFactor.one;
        blend.dstColor = BlendFactor.oneMinusSrcAlpha;
        blend.srcAlpha = BlendFactor.one;
        blend.dstAlpha = BlendFactor.oneMinusSrcAlpha;
        bc.blend = blend;
        let bdepth = new GPUDepthStencilDesc();
        bdepth.format = TextureFormat.depth32float;
        bdepth.compare = CompareFunction.lessEqual;
        bdepth.write = false;
        let bLayout = new GPUVertexBufferLayout();
        bLayout.stride = 20;
        bLayout.attributes = [
            new GPUVertexAttribute(VertexFormat.float3, 0, 0),
            new GPUVertexAttribute(VertexFormat.float2, 1, 12),
        ];
        let bd = new GPUPipelineDesc();
        bd.vertexModule = shader;
        bd.vertexEntryPoint = "vs_billboard";
        bd.fragmentModule = shader;
        bd.fragmentEntryPoint = "fs_billboard";
        bd.colorTargets = [bc];
        bd.vertexBuffers = [bLayout];
        bd.depthStencil = bdepth;
        bd.indexFormat = IndexFormat.uint16;
        this.boardPipeline = new GPUPipeline(bd);
    }

    makePassDesc(): void {
        let attachment = new GPUColorAttachment();
        attachment.loadOp = LoadOp.clear;
        attachment.storeOp = StoreOp.store;
        attachment.clearR = 0.06;
        attachment.clearG = 0.07;
        attachment.clearB = 0.10;
        attachment.clearA = 1;
        this.passDesc.color = [attachment];
        this.passDesc.depthLoadOp = LoadOp.clear;
        this.passDesc.depthStoreOp = StoreOp.discard;
        this.passDesc.depthClearValue = 1;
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

    // ---- billboard management ----

    readNumber(p: PropertyNumber?, fallback: f64): f64 {
        return p != null ? p.value : fallback;
    }

    syncBillboards(): void {
        let count = <i32>this.readNumber(this.pBillboards, 1);
        if (count < 0) { count = 0; }
        if (count > 5) { count = 5; }
        let texSize = <i32>this.readNumber(this.pTexSize, 256);
        if (texSize != 256 && texSize != 512) { texSize = 256; }
        let atlas = this.readNumber(this.pAtlas, 0) != 0;

        let wantRebuild = this.boards.length != count || this.curTexSize != texSize || this.curAtlas != atlas;
        if (!wantRebuild) {
            return;
        }
        this.curTexSize = texSize;
        this.curAtlas = atlas;
        this.boards = [];
        this.atlasTexBindGroup = null;
        let rider = this.rider;
        if (rider == null || count == 0) {
            let pt = this.pTexOk; if (pt != null) { pt.value = rider == null ? -2 : -1; }
            return;
        }
        // positions so several billboards overlap the boxes at different depths
        let spots: f32[][] = [
            [0.0, 0.55, 5.2],
            [-1.5, 0.45, 4.5],
            [1.6, 0.5, 5.9],
            [-0.9, 0.65, 6.6],
            [1.0, 0.35, 4.0],
        ];
        if (atlas) {
            this.atlasCanvas = new Canvas(<u32>(texSize * count), <u32>texSize);
            let v = this.atlasCanvas.image.view();
            this.atlasView = v;
            if (v != null) {
                this.atlasTexBindGroup = new GPUBindGroup(
                    this.boardPipeline!.getBindGroupLayout(1),
                    [],
                    [new GPUBindGroupTexture(0, v)],
                    [new GPUBindGroupSampler(1, this.sampler!)],
                );
            }
        } else {
            this.atlasCanvas = null;
            this.atlasView = null;
        }
        for (let i = 0; i < count; i++) {
            let b = new Billboard();
            b.inst = rider.instance(ViewModel.create("Ride"));
            let vm = b.inst!.data();
            if (vm != null) {
                let riding = vm.getBoolean("isRiding");
                if (riding != null) { riding.value = true; }
            }
            b.x = spots[i][0]; b.y = spots[i][1]; b.z = spots[i][2];
            b.ubo = new GPUBuffer(BufferUsage.uniform, 80);
            b.bindGroup = new GPUBindGroup(this.boardPipeline!.getBindGroupLayout(0), [new GPUBindGroupUBO(0, b.ubo!)]);
            if (atlas) {
                b.u0 = <f32>i / <f32>count;
                b.u1 = <f32>(i + 1) / <f32>count;
                b.texBindGroup = this.atlasTexBindGroup;
            } else {
                b.canvas = new Canvas(<u32>texSize, <u32>texSize);
                let v = b.canvas.image.view();
                b.texView = v;
                if (v != null) {
                    b.texBindGroup = new GPUBindGroup(
                        this.boardPipeline!.getBindGroupLayout(1),
                        [],
                        [new GPUBindGroupTexture(0, v)],
                        [new GPUBindGroupSampler(1, this.sampler!)],
                    );
                }
            }
            this.boards.push(b);
        }
        let pt = this.pTexOk; if (pt != null) { pt.value = this.boards.length > 0 && this.boards[0].texView != null ? 1 : (atlas && this.atlasView != null ? 1 : 0); }
        let pb = this.pBoardsMade; if (pb != null) { pb.value = this.boards.length; }
        console.log("s1 boards=" + this.boards.length.toString() + " atlas=" + atlas.toString()
            + " atlasView=" + (this.atlasView != null).toString()
            + " b0view=" + (this.boards.length > 0 ? (this.boards[0].texView != null).toString() : "n/a")
            + " texSize=" + texSize.toString());
    }

    curTexSize: i32 = -1;
    loggedNullFrame: bool = false;
    curAtlas: bool = false;

    override resize(width: f64, height: f64, scale: f64): void {
        this.width = width;
        this.height = height;
        this.scale = scale;
    }

    override advance(seconds: f64): bool {
        this.t += seconds;
        this.syncBillboards();
        let cad = this.readNumber(this.pCadence, -1);
        let cadence = cad >= 0 ? cad : Math.min(this.t * 25, 100);
        for (let i = 0; i < this.boards.length; i++) {
            let b = this.boards[i];
            let inst = b.inst;
            if (inst != null) {
                let vm = inst.data();
                if (vm != null) {
                    let p = vm.getNumber("cadence");
                    if (p != null) { p.value = cadence; }
                }
                inst.advance(seconds);
            }
        }
        return true;
    }

    drawArtboards(): void {
        // Draw each live artboard instance into its canvas (or into its atlas
        // column). beginFrame clears to transparent.
        if (this.curAtlas) {
            let atlas = this.atlasCanvas;
            if (atlas == null) { return; }
            let r = atlas.beginFrame(0);
            if (r == null) { return; }
            let s = <f32>(this.curTexSize / ARTBOARD_SIZE);
            for (let i = 0; i < this.boards.length; i++) {
                let inst = this.boards[i].inst;
                if (inst == null) { continue; }
                r.save();
                r.transform(Mat2D.values(s, 0, 0, s, <f32>(i * this.curTexSize), 0));
                inst.draw(r);
                r.restore();
            }
            atlas.endFrame();
        } else {
            let s = <f32>(this.curTexSize / ARTBOARD_SIZE);
            for (let i = 0; i < this.boards.length; i++) {
                let b = this.boards[i];
                if (b.inst == null || b.canvas == null) { continue; }
                let r = b.canvas!.beginFrame(0);
                if (r == null) {
                    if (!this.loggedNullFrame) { this.loggedNullFrame = true; console.log("s1 beginFrame returned null"); }
                    continue;
                }
                r.transform(Mat2D.values(s, 0, 0, s, 0, 0));
                b.inst!.draw(r);
                b.canvas!.endFrame();
            }
        }
    }

    writeMvp(ubo: GPUBuffer, mvp: Mat4, u0: f32, u1: f32): void {
        let u = this.uniforms;
        u[0] = mvp.m11; u[1] = mvp.m21; u[2] = mvp.m31; u[3] = mvp.m41;
        u[4] = mvp.m12; u[5] = mvp.m22; u[6] = mvp.m32; u[7] = mvp.m42;
        u[8] = mvp.m13; u[9] = mvp.m23; u[10] = mvp.m33; u[11] = mvp.m43;
        u[12] = mvp.m14; u[13] = mvp.m24; u[14] = mvp.m34; u[15] = mvp.m44;
        u[16] = u0; u[17] = u1; u[18] = 0; u[19] = 0;
        ubo.update(0, this.uniformBytes, 80, 0);
    }

    override draw(renderer: Renderer): void {
        let gpu = this.gpu;
        if (!this.ready || gpu == null) {
            return;
        }
        this.drawArtboards();

        let w = <u32>Math.max(1, this.width * this.scale);
        let h = <u32>Math.max(1, this.height * this.scale);
        if (gpu.width != w || gpu.height != h) {
            gpu.resize(w, h);
        }
        this.ensureDepth(w, h);

        let aspect = <f32>(this.height > 0 ? this.width / this.height : 1.6);
        let proj = Mat4.perspective(0.85, aspect, 0.1, 60);
        let deg = this.readNumber(this.pOrbitDeg, -1);
        let ang = deg >= 0 ? deg * Math.PI / 180 : this.t * this.orbitSpeed * Math.PI / 180;
        let cx = <f32>(Math.sin(ang) * 7.0);
        let cz = <f32>(5.2 + Math.cos(ang) * 7.0);
        let view = Mat4.lookAt(cx, 1.8, cz, 0, 0.4, 5.2, 0, 1, 0);
        let pv = proj * view;

        let pass = gpu.beginRenderPass(this.passDesc);
        // opaques
        pass.setPipeline(this.solidPipeline!);
        pass.setVertexBuffer(0, this.solidVerts!);
        pass.setIndexBuffer(this.solidIndices!, <u32>IndexFormat.uint16);
        this.writeMvp(this.solidUbo!, pv, 0, 1);
        pass.setBindGroup(0, this.solidBindGroup!);
        pass.drawIndexed(this.solidIndexCount);

        // billboards, back to front by camera distance
        let bp = this.boardPipeline;
        if (bp != null && this.boards.length > 0) {
            for (let i = 0; i < this.boards.length; i++) {
                let b = this.boards[i];
                let dx = b.x - cx;
                let dz = b.z - cz;
                b.depth = <f32>(dx * dx + dz * dz);
            }
            this.boards.sort((a: Billboard, b: Billboard): i32 => b.depth > a.depth ? 1 : (b.depth < a.depth ? -1 : 0));
            pass.setPipeline(bp);
            pass.setVertexBuffer(0, this.boardVerts!);
            pass.setIndexBuffer(this.boardIndices!, <u32>IndexFormat.uint16);
            for (let i = 0; i < this.boards.length; i++) {
                let b = this.boards[i];
                if (b.texBindGroup == null || b.bindGroup == null) { continue; }
                let model = Mat4.fromTranslation(b.x, b.y, b.z) * Mat4.fromRotationY(<f32>ang) * Mat4.fromScale(b.w / 2.2, b.h / 2.2, 1);
                this.writeMvp(b.ubo!, pv * model, b.u0, b.u1);
                pass.setBindGroup(0, b.bindGroup!);
                pass.setBindGroup(1, b.texBindGroup!);
                pass.drawIndexed(6);
            }
        }
        pass.finish();

        let inv = this.scale > 0 ? 1.0 / this.scale : 1.0;
        renderer.save();
        renderer.transform(Mat2D.values(<f32>inv, 0, 0, <f32>inv, 0, 0));
        renderer.drawImage(gpu.image, this.blitSampler, BlendMode.srcOver, 1);
        renderer.restore();
    }
}
