# Cloudway: first-principles Rive architecture

Date: 2026-12-08
Status: parallel prototype; **not integrated into Flowstate and not published**

## Why the reset was necessary

The validated Flowstate build is system-rich, but its visual construction is still fundamentally a vector/procedural parallax scene with GPU post-processing. That ceiling is now clear: adding more wisps, gates, bloom passes or small props will not make it feel like the reference-class Rive work. The limiting factor is not effort or feature count; it is the rendering/model architecture.

The redesign therefore starts from a different premise:

> Treat Rive as a small game engine with a vector/editor toolchain — not as an animation format with scripting attached.

That means the scene needs a real camera, real depth, reusable mesh assets, offline asset baking, a shared lighting/fog model, and a strict separation between game state and presentation.

## Current Rive fundamentals that matter

Research against the installed Rive CLI/docs and `neurowave/rive-vehicle-interface` produced these constraints:

1. **AnimaScript is the forward scripting path.** Luau still runs, but it is deprecated for new scripting work. AnimaScript is TypeScript-like syntax over WebAssembly types and is where newer features land.
2. **Every script hook has a hard execution budget.** In the local CLI/runtime this is about 200 ms per call. Large GLB parsing, skinning, mesh generation, or allocation spikes cannot live in `init`, `advance`, or `draw`.
3. **The local CLI often runs AnimaScript in the interpreter.** Without `wamrc`, bench numbers are conservative and startup spikes are amplified. Browser wasm execution is faster, but architecture should not depend on that.
4. **GPU Canvas is real GPU programming.** It supports pipelines, vertex/index/uniform buffers, depth targets, MSAA, mip chains, cube textures, multiple color targets, dynamic-resolution canvases, immutable buffers and compositing through the normal Rive renderer.
5. **Reference-class projects combine modalities.** `rive-vehicle-interface` uses WGSL/PBR/render passes plus live Rive artboards. The Halloween example uses vector rasterization into canvases, emission buffers and bloom. The winning direction is hybrid, not “all shader” or “all vector.”
6. **GPU-food asset formats are the key unlock.** The engine can upload immutable vertex/index/uniform data directly; it should not be asked to parse GLB JSON or perform skinning in the interactive frame path.

## Reimagined architecture

### 1. Preserve the proven game contract

Flowstate's pedal/cadence/fatigue/flow/score/wisp/gate/medal loop is already validated. The redesign should keep that contract intact at the boundary:

- inputs: pedal impulses, circular input, gamepad/touch/keyboard, restart
- simulation outputs: cadence, effort, flow, fatigue, score, scroll, dawn, phase, wisps, gates, medal, finish state
- presentation inputs: camera impulse, breakthrough pulse, reward pulse, terrain resistance, object events

The game owns physiology and rules. The renderer owns camera, geometry, lighting, materials and atmosphere. Neither reaches into the other's implementation.

### 2. Move presentation to AnimaScript/GPU primitives

The prototype in `rive/cloudway` now uses this structure:

- `main.as` — orchestration, input simulation, camera/travel state, GPU resources, staged loading, draw submission
- `cloudway.wgsl` — sky, sun, floating ribbon, mist, wind seeds and dawn atmosphere
- `mesh.wgsl` — shared world-space mesh shader with camera projection, depth, rim/key/wrap light, fog and material zoning
- `tools/bake_mesh.py` — bakes rider/bike GLBs into CWM2 mesh packs
- `tools/bake_clouds.mjs` — bakes the exact SpinChain metaball cumulus silhouettes into CWM2 mesh packs
- `tools/bake_road.py` — bakes the camera-relative rounded ribbon cross-section into a CWM2 mesh; the shader evaluates the moving centerline
- `*.cwm` — compact GPU-food geometry packs embedded as Rive blobs

The important architectural point is not the temporary visual state. It is that the scene now has:

- a real perspective camera
- depth-tested mesh geometry
- world-positioned cloud objects
- shared camera-relative travel
- immutable GPU vertex/index buffers
- zero per-frame CPU skinning or vertex rewriting

### 3. Bake offline; never decode in the frame path

The first prototype parsed baked skinned data and interpolated vertices on the script lane. Even after unsafe memory optimization, this was architecturally wrong for Rive's budget model.

The revised pack format stores exact vertex streams offline:

- static normals in one vertex buffer
- indices in one immutable index buffer
- one immutable position buffer per baked animation frame

At runtime the mesh shader receives the two nearest position streams and blends them in the vertex shader. The script only chooses frame indices and writes a small uniform block. This is the correct Rive-native version of skinning for a fixed clip.

Repeated cloud copies are now GPU-instanced. The original implementation drew every cloud with its own uniform update, bind group and indexed draw. Profiling isolated that as the dominant render cost. The current mesh pipeline has a fifth vertex stream with `VertexStepMode.instance`; one small mutable vertex buffer carries translation/scale for all cloud copies, and the renderer makes one instanced draw per cloud family. The full scene is now roughly eight draws: environment, ribbon, three cloud-family draws, bike, crank and rider.

Startup is staged across frames: pipeline creation, pack parsing, static buffer creation, and frame uploads each happen in bounded slices. The current prototype no longer hits the 200 ms load watchdog.

### 4. Use real geometry where silhouette and occlusion matter

The cloud forms are no longer shader billboards. They are the same connected cauliflower metaball geometry family used by the production SpinChain cloud ride, baked offline into three variants:

- tower/cathedral cloud
- low sea cloud
- floating island cloud

They are instanced into a finite recycled field. This gives real silhouettes, normals, lighting, depth occlusion and scale variation. Shader atmosphere still handles sky, fog, mist, sun and airborne media; the ribbon is now geometric because its silhouette and underside matter — the hybrid split is deliberate.

### 5. Use shader work for continuous media, not discrete objects

WGSL is best at continuous phenomena:

- sky gradients and sun scattering
- aerial fog/mist
- the luminous ribbon surface
- wind streaks and seeds
- bloom/emission/light composite passes

Discrete objects with meaningful silhouettes should be geometry or editor-authored vector art:

- rider and bicycle
- clouds and islands
- gates, wisps, landmarks
- medal and HUD elements

This division avoids both the “flat vector wallpaper” trap and the “everything is noisy shader math” trap.

## Art direction

The differentiated direction remains the SpinChain cloud journey, not a neon city clone.

### World

**Blue-hour cloud kingdom opening into warm dawn.**

- a floating cream-lilac ribbon with mint piping
- connected cumulus sea below and beside the rider
- stacked cloud-cathedral towers framing the route
- floating islands and distant destination gates
- warm sun/dawn reveal as flow builds
- airborne seeds, mist and cloud shadows responding to speed

The world should feel like a place with weather, depth and destination — not a repeating wallpaper.

### Rider and bicycle

The focal object should be a premium stylized cyclist:

- porcelain/skin-like rider material rather than flat white plastic
- coral jersey accents and dark indigo leggings
- mint bicycle frame with dark tyres and pearl/cream highlights
- physically correct seated posture, hands on hoods, feet on pedals
- cadence-synchronised pedaling, torso bob, fatigue sag and finish celebration

The first correctness pass is now solved architecturally: hips, hands, feet, crank rotation and contact alignment are constrained in the offline bake. Material/anatomy polish remains incomplete, but it is no longer an unposed Meshy clip floating near the bicycle.

### Interface and reward

Rive's editor/vector system remains the right tool for:

- HUD typography and glass controls
- input affordances
- medal construction and material detail
- wisp/gate feedback keyframes
- finish-card choreography
- editor-authored hero silhouettes and imperfections

The final piece should visibly combine hand-authored vector/editor craft with GPU depth. Hiding the editor work would waste one of Rive's main advantages.

## Prototype evidence

Current proof frames:

- `rive/cloudway/build/cloudway-final-contact.png` — four-phase rider/crank contact sheet
- `rive/cloudway/build/cloudway-contactshadow.png` — textured rider/bike with ribbon contact shadows
- `rive/cloudway/build/cloudway-vcolor1-crop.png` — close crop of the sampled asset materials
- `rive/cloudway/build/cloudway-road-detail-cheap.png` — instanced clouds, lowered cloud sea and ribbon surface detail

Current validation on 2026-12-08:

- `rive . --verify`: clean, 0 errors / 0 warnings
- mesh assets load correctly:
  - rider: 6,866 vertices / 4,784 triangles / 32 baked frames
  - static bike: 9,565 vertices / 7,795 triangles / 1 frame
  - isolated animated crank: 735 vertices / 772 triangles / 32 baked frames
  - cloud tower: 1,628 vertices / 3,252 triangles
  - cloud sea: 998 vertices / 1,992 triangles
  - cloud island: 984 vertices / 1,964 triangles
  - geometric ribbon: 4,214 vertices / 8,400 triangles
- release build: about 5.13 MB
- render profiling, 240 frames at 960×600, interpreter tier:
  - before cloud instancing: render mean 3.538 ms, p50 0.918 ms, p95 16.270 ms, max 62.137 ms
  - clouds disabled diagnostic: render mean 1.467 ms, p50 0.641 ms, p95 4.752 ms, max 50.081 ms
  - first instanced-cloud run: render mean 1.346 ms, p50 0.647 ms, p95 4.734 ms, max 29.057 ms
  - advance in the first instanced-cloud run: mean 0.055 ms, p50 0.011 ms, p95 0.053 ms, max 4.550 ms
  - wasm memory stable at 93 pages, growth 0
- repeated local benches remain noisy even after instancing; later runs ranged from about 1.0 ms to 6.2 ms render mean with occasional very large max spikes. Because resolution scaling and repeat ordering do not explain that spread, treat p95/max as headless-interpreter/driver noise until measured in a published browser build. The robust architectural result is the draw-count reduction and much lower clean-run cost, not a guaranteed device frame time.
- no startup watchdog timeouts after GPU-food baking/staged loading

These numbers are not final platform numbers. They are evidence that the architecture is viable even under the local interpreter.

## Known gaps, in priority order

### 1. Rider fit is architecturally solved, but not yet visually final

The offline baker now performs procedural cyclist fitting rather than trusting the source clip:

- hips are pinned behind the bottom bracket with restrained pedal-frequency bob
- two-bone IK places both legs on four exact crank revolutions per baked loop
- two-bone IK places both hands on the hoods/bar shoulders
- feet are procedurally oriented forward/down instead of inheriting the loose capture pose
- the merged bike's crank/pedal triangles are split into a small animated mesh and rotate in the same baked phase as the rider
- measured frame-zero agreement is within roughly 1.5–7 degrees of the mesh crank angle; IK target error is numerically near zero

This is a major correctness milestone. Remaining rider work is craft rather than feasibility:

- sampled Meshy base-color atlases are now baked into a static vertex-color stream, restoring skin, amber jersey/helmet, blue kit separation and darker shoe material without runtime texture uploads
- the four-phase contact sheet reads as a cyclist rather than a white mannequin, but shoes still need close-up material/anatomy refinement
- hand-tune torso lean, elbow bend and knee planes in a rig-studio-style contact sheet
- decide whether the near/far leg depth ordering is physically consistent enough for close camera use
- eventually use true UV/texture sampling or editor-authored overlays for focal detail

### 2. Ribbon geometry exists, but its material/composition still needs craft

The road is now a real camera-relative mesh with a rounded cross-section, bevel, underside, piping and shader-evaluated centerline. It no longer relies on the flat shader plane. The remaining road work is art/integration quality rather than architectural feasibility:

- top/bevel/underside colors, piping, inset dashes, microtonal wear and tyre/rider contact shadows are now implemented; the wheels read as planted rather than floating
- the cloud sea has been lowered so side clouds read as weather below the journey rather than slabs crossing the rider; cheap moving cloud shading and pearl edge studs now give the near ribbon craft scale
- tune width, camera height and foreground crop so the rider carries more of the frame and the lower road triangle feels intentional rather than empty
- add gameplay reflectors/gates and finish landmarks in the same road-space frame
- preserve the now-validated wheel/road contact while changing width/camera composition

### 3. Material fidelity is improved, but still not final textured rendering

The rider/bike now use sampled GLB base-color atlases baked into vertex colors. This was a large visual unlock: the cyclist reads as skin/amber/blue kit rather than a porcelain mannequin, and the bicycle inherits cyan/pink/black asset separation. It is still not full textured rendering:

- current packs append one RGB color per vertex after the animation frames
- there is no UV stream or runtime texture sampler yet
- fine texture detail is limited by mesh vertex density
- full texture support would require a CWM3 UV stream, texture upload/reuse, sampler bind-group entries and a fallback path for untextured road/cloud meshes
- preserve stylized zoning only where it improves readability

### 4. Gameplay objects are not yet part of the 3D world

Wisps, gates, medals and finish objects are still only in the validated Luau Flowstate implementation. The Cloudway renderer needs a presentation adapter that maps the existing game outputs to world-positioned objects.

### 5. Editor hand craft is still absent from the prototype

The prototype proves architecture, not final human polish. Final quality still requires editor-authored rider silhouettes or overlays, medal materials, wisp/gate motion, hero cloud landmarks and walkthrough editing.

## Integration plan

1. **Measure in the browser.** The cloud draw-call regression is fixed through instancing, but local headless p95/max remains noisy; validate a published build before integration.
2. **Refine composition further.** Keep the validated rider/ribbon contact, but tune foreground crop, cloud silhouettes and focal scale.
3. **Create the Flowstate presentation adapter.** Keep the validated game loop and VM outputs, but let Cloudway render the world behind them.
4. **Port gameplay objects.** Gates/wisps become world-positioned mesh/vector hybrids; editor art remains for close/focal details.
5. **Restore selective emission and bloom.** Reuse the validated Flowstate post architecture, but apply it to the GPU-native scene with proper depth layering.
6. **Editor craft pass.** Human-refine focal objects and motion; document exactly what was hand-authored.
7. **Bench on optimized/published builds.** Treat interpreter numbers as a floor check only; validate browser/device performance before any publish.

## Non-negotiable constraints

- Do not overwrite the validated Flowstate implementation in place.
- Do not publish Cloudway as if it were the game.
- Do not regress the existing medal/finish/game loop.
- Do not add feature breadth before rider/material and road composition correctness are solved.
- Do not claim the current prototype is final art; it is a foundation proof.

## Integration status update — 2026-12-08 evening

The first two adapter steps are no longer hypothetical: Cloudway has been integrated into the local Flowstate project through a deliberate full AnimaScript migration. The validated Luau game loop was ported to `game.as`; `world3d.as` consumes the same VM contract and renders the GPU-native world. Wisps and cadence gates now exist as world-positioned CWM meshes at the exact shared scroll stations. Full finish validation still matches the prior baseline exactly, and responsive projection/scissoring keeps the 3D foreground aligned with the validated input/HUD playfield while clouds and atmosphere bleed full-viewport.

This integration is local only. Nothing has been pushed, synced or republished. Browser/WebGPU measurement and a GPU-unavailable fallback strategy remain mandatory before publication.

### Browser validation addendum — 2026-12-08 late

The integrated build has now been published to the temporary playtest URL with explicit approval and smoke-tested in macOS Chrome with WebGPU enabled. It renders the full mesh world, accepts keyboard input, reports no page errors and held a steady 60Hz rAF cadence over a short three-second desktop sample. This does not replace device/long-session profiling, but it removes the previous blocker that browser viability was entirely unmeasured.

### High-DPI compositing rule learned — 2026-12-11

Any GPU canvas sized in device pixels must be composited back through point-space explicitly. In this renderer the correct final step is an inverse device-scale transform before `renderer.drawImage`; otherwise Retina browsers enlarge the GPU image by the device scale and the world leaves the viewport. Never validate this only with `rive --screenshot`: those captures always run at scale 1. Browser validation must include `deviceScaleFactor=2` or a real Retina window.

## Flowstate integration polish addendum — 2026-12-11

The integrated Flowstate renderer now includes the first direct application of the depth principles from the riding references:

- **Forward-aligned rider/bike/crank.** Rider and bicycle mesh modes preserve the authored forward axis instead of using the cloud/GLB swizzle. A small rigid lean is shared by rider, bike and crank from upcoming road bend plus pedal pressure, so the mechanism remains registered.
- **Chase-camera composition.** The camera follows the road center with a slight right-side orbit/offset. Camera-relative clouds and citadels are inverse-rotated into world space so the orbit does not collapse them into the vanishing point.
- **Structured depth population.** The finite cloud pool remains instanced by family. Roadside guide lights recycle through a bounded corridor. Repeating citadels move at reduced parallax, while a separate monumental citadel is anchored to the finish-distance station rather than looping forever.
- **Depth-correct windborne seeds.** A fixed pool of tiny mesh instances advances through a 34-unit camera-space corridor. Some pass in front of the rider and some behind; near/far wrap points fade before reseeding. They use the same instanced mesh/depth pipeline rather than a screenspace rain overlay.
- **Selective bloom chain.** Scene color renders to a GPU target, a half-resolution bright pass extracts authored emissive material, separable blur uses a five-tap wide kernel, and the composite adds bloom plus vignette/grading. The bloom inputs are deliberately architectural/collectible lights rather than the whole rider.
- **Adaptive resolution cap.** The GPU canvas preserves Retina detail but caps internal render scale at 1.5 on desktop Retina and 1.25 on DPR 3 mobile-class viewports. The final composite remains inverse-scaled into point space.
- **Portrait focal fit.** Tall viewports apply a modest rider/bike scale boost using the validated contact-fit equation, keeping pedal/crank alignment while preventing the cyclist becoming a thumbnail in the letterboxed landscape playfield.

Important harness lesson: when using `Fit.Layout` in a custom `@rive-app/webgl2` page, call both `resizeDrawingSurfaceToCanvas()` and `resizeToCanvas()` after load and on window resize. The first sizes the backing surface for DPR; the second reflows the artboard layout. Omitting the second leaves the game as a centered 640×400 island even when the canvas itself is full viewport.
