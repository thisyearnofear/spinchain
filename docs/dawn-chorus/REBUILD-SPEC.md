# Dawn Chorus — Rive Multi-Week Rebuild Spec (Blender + Instanced GPU + Hybrid 2D/3D)

> **Status:** Historical rebuild specification. See the [current plan](README.md).
> **Parent plan:** [`../RIVE-REALM-TOP-TIER-PLAN.md`](../RIVE-REALM-TOP-TIER-PLAN.md)
> **Worlds registry:** [`../WORLD-SYSTEM.md`](../WORLD-SYSTEM.md)
> **Remote compute:** Heavy work (Blender headless baking, Rive CLI verification/captures, headless browser/video encodes) runs in the Daytona sandbox **`dawn-chorus-lead`** (`sbx_E7hZtGdMscELSZWHakA185-us-east-iad-2`).

## Goal

Close the gap between the current **Sunweaver** build (fullscreen procedural shader + raw 2.9 MB Meshy rider + capsule whale) and **The Last Light / Eternal Summer** visual craft **inside the latest Rive** — while staying lightweight (**≤ 12–15 MB** total `.riv` with audio), 60 fps on phones, and multi-biome (aligned with SpinChain's worlds).

## Why the previous approaches stalled

| Bottleneck | What happened | Fix in this rebuild |
|---|---|---|
| Fullscreen procedural world (`cloudway.wgsl`) | Flat horizon banks and a capsule-like whale silhouette | Real sculpted 3D meshes with layered depth, atmospheric perspective, and grounded shadows |
| Raw Meshy rider (`world/rider.cwm`, 2.9 MB) | Heavy, weak proportions, awkward pedal alignment on cover | Compact Blender-sculpted, rigged **keeper cyclist + instrument bike** with quantized vertex/UV palette |
| Static baked foliage (`rive/garden-prototype/`) | `garden-leaves` (9.9 MB) + `garden-flowers` (6.7 MB) = **21.4 MB before any audio** | **True GPU instancing** (`VertexStepMode.instance` + `drawIndexed(count, instanceCount)`) using tiny reusable meshes (KBs, not MBs) |
| Empty 60 s `Live` state machine | All motion scripted; misses Rive's core judging strength | Authored Rive Editor **State Machine** transitions + **2D Rive artboard mapped as a live 3D texture** |

## Architecture

### 1. Asset pipeline (Blender headless on Daytona → compact pack)

Source models are authored/generated reproducibly in Blender (`blender -b --python ...`) inside Daytona, keeping `.py` generators in git and exporting **compact binary assets**:

- **Hero assets (sculpted + rigged in Blender):**
  - **Keeper cyclist** (target ≤ 6k tris, clean stylized silhouette, helmet + scarf bones)
  - **Instrument bicycle** (target ≤ 4k tris, brass rims, wheel/crank pivots, headlamp)
  - **Sky Whale (bass musician)** (target ≤ 5k tris, expressive face, pleated belly, articulated pectoral/fluke rig, choir staff anchors)
- **Biome prop kits (tiny reusable instanced meshes, ≤ 300–1,200 tris each):**
  - **Cloud Kingdom (`cloud`)**: sculpted cloud arch, bell tower spire, floating stone ring, lantern mote
  - **Tron / Neon City (`tron` / `neon`)**: chamfered tower slab, neon gate arch, light pylon, reflective curb marker
  - **Greenwood (`woodland`)**: curving trunk arch, layered canopy tuft card, fern frond cluster, light shaft card
  - **Garden *(candidate 4th)***: stone bridge pier/arch, reed clump, poppy/blossom cluster, hanging wisteria card
- **Binary format evolution:**
  - **Phase 1 (compatible with existing `MeshModel`):** continue emitting **CWM2** (`0x324d5743`: 48 B header, `u32` indices, `f32x3` normals, `f32x3` positions per frame, `f32x3` colors) — drop-in with zero `sky3d.as` breakage for static instanced props.
  - **Phase 2 (size & rig upgrade):** add **CWM3** (quantized `i16`/`f16` positions, octahedron normals, `u8x4` RGBA palette or tiny UV atlas, optional bone weights + matrices) and/or **`.glb` blob loader**, skinned on worker threads via AnimaScript **`rive/jobs` + `rive/shared` `Blob`** directly into `GPUBuffer` when CLI version supports it.

### 2. Instanced world renderer (`rive/dawnchorus/world/`)

Every environment renders through **one shared instanced pipeline**:
- **Single instance buffer layout** (`VertexStepMode.instance`, 32 B/instance — already wired in `sky3d.as` lines 692–708):
  - `instA`: `xyz` world translation + `w` uniform scale
  - `instB`: `x` yaw/rotation, `y` variant/phase seed, `z` tint/palette slot, `w` vertical sway / beat-wake weight
- **Biome data table** (zero shader forks per world): one uniform palette + fog/horizon gradient + wind/reflection params + active prop-kit mesh list (`cloud` / `neon` / `woodland` / `garden`).
- **Framing & depth discipline** (from `docs/dawn-chorus/visual-development/README.md`):
  - Three distinct depth layers (foreground framing silhouettes with parallax, midground architectural/flora landmarks, horizon silhouette + sun/moon disk).
  - Curved scenic vanishing cue while keeping the **4-lane playable corridor + strike ring** flat, crisp, unfiltered, and ≥ 28 L* above the road.
  - Grounded contact shadows beneath wheels and bridge piers.

### 3. Lighting & atmosphere (`cloudway.wgsl`, `mesh.wgsl`, `worldpost.wgsl`)

- **Cohesive one-sky lighting:** directional sun/moon key + sky hemisphere fill + warm/cool Fresnel rim + exponential height/distance fog driven by `dawn` and `groove`.
- **Water/road reflections:** broken horizontal sky reflections aligned to water/road perspective (zero crawling static noise).
- **Post pass (`worldpost.wgsl`):** gentle bloom strictly on bright emissives (sun rim, neon strips, hit sparks, bell glow) + unified filmic tone curve before **unfiltered 2D board/HUD/glass harps**.

### 4. Rive-native signature features (what beats pure Three.js)

- **Authored State Machine** replacing the empty 60 s `Live` animation (title reveal, biome crossfade, sprint, wake, results).
- **Live 2D Rive artboard as a 3D texture** on an in-world focal element (e.g., floating route monument / choir banner / score board reacting in real time to groove & combo).
- **Editor-crafted vector assets** (`ArtTitle`, `ArtCards`, `ArtMedals`, and eventually hand-keyed `Whale` states) kept honest in `PROVENANCE.md`.

### 5. Remote workflow & verification gates

All heavy steps run in **`dawn-chorus-lead`** (`sbx_E7hZtGdMscELSZWHakA185-us-east-iad-2`):
1. **Sync source** (small tarball / git pull — never commit `build/`).
2. **Blender headless build** of `.py` generators → `.cwm` / `.glb` + polycount/byte-size report.
3. **Rive CLI verification:** `rive . --verify` (0 errors, `exportFlags="1"` verified on every script-referenced asset) + `node --test tools/*.test.mjs`.
4. **Visual captures:** `rive . --seed=1 --commands=... --render-audio=...` at `390×844`, `844×390`, `1600×700`, and `1024×1024` cover — pull PNGs/MP4s back locally for visual review.
5. **Size budget:** `.riv` ≤ 15 MB target (fail review if any single prop mesh > 250 KB or hero pack > 1.5 MB).
6. **Device QA:** real iOS Safari + Android Chrome with sound on (`docs/handoffs/lead-to-owner-device-pass.md`) before any Realm publish or Contra submission.

## Phased Milestones

| Phase | Deliverable | Exit Gate | Status (2027-01-01) |
|---|---|---|---|
| **P0 — Remote & Baseline** | Checkpoint Sunweaver commit; wake `dawn-chorus-lead`; verify `rive` CLI version, Blender availability, and baseline `.verify` + size | Clean baseline log + tools verified | **Done** (`bd124c5`, Blender 3.4.1 + `rive 1.16.0` on Daytona) |
| **P1 — Instanced Multi-Biome Prop Kits** | Compact Blender-baked prop kits for **Cloud Kingdom** (`cloud-arch.cwm`), **Neon / Tron City** (`neon-tower.cwm`, `neon-gate.cwm`), and **Garden** (`garden-arch.cwm`) + sculpted 3D sky whale (`whale.cwm`) rendered via `VertexStepMode.instance` | Prop meshes < 150 KB each; 0 errors; visual renders across Cloud/Neon/Garden | **Done** (`bbafeb7`, 203 KB total across 5 packs; capsule shader whale retired) |
| **P2 — Hero Sculpt & Rig (Blender)** | Stylized IK **Keeper cyclist** (`keeper.cwm`, 129.6 KB, 8 frames) locking boots to `crank.cwm` and gloves to `bike.cwm` (replaces 2.86 MB raw Meshy `rider.cwm`) | Silhouette reads at 390 px; grounded contact; major size drop | **Done** (`8c6e4bc`, `.riv` dropped **22.1 MB → 19.4 MB**) |
| **P3 — Garden Trees, Lighting & State Machine** | Instanced `garden-tree.cwm` (20 KB) + golden-hour horizon glow + real multi-state State Machine (`TitleIntro` → `TitleBreathe` ↔ `Playing` with cubic easing on `ArtTitle`) | 0 errors; renders inspected; `GENERATIONS.md` updated for `r2`/`r3` | **Done** (`8aeb790`, 19.4 MB, 0 errors; renders inspected) |
| **P4 — Audio Trim & Fresh Showcase Reel** | Trim audio bitrates (96k → 64k stereo / 56k mono; 11 stems + 5 mixes, durations within 0.05 s via MP3 encoder padding, lead stems untouched); fresh 32 s multi-biome showcase MP4 (`Cloud → Neon → Garden` with live audio); refreshed submission copy | `.riv` ≤ 15 MB with audio; clean MP4 + contact sheet | **Done** (**13.3 MB**, `13,292,013` bytes at `912a71d`, −8.6 MB vs Sunweaver; 32 s MP4 + `sheet.png` inspected; vapour pass `4a59113`, cover `912a71d`) |
| **P5 — Device QA & Submission** | Real iOS + Android test with sound on; 30–60 s real-device walkthrough; updated `PROVENANCE.md` & submission pack; `gamepad` verified or dropped | Explicit owner go-ahead → Realm publish + Contra + `@rive_app` post | **Partially done** — published live to Realm 2027-01-01 from `747b1f5` (12.9 MB publish build, 0 errors, controls `keyboard, touch`); real-device QA, Contra and `@rive_app` post pending |
