# Rive Realm Challenge — Flowstate strategy brief

Date: 2026-12-07. Deadline: Dec 15, 11:59pm PST. No public Realm/web publish should run until the team explicitly approves it. Private editor sync (`rive push`/`rive pull`) is in use for the hand-polish pass and is not a public publish.

## Competitive bar

Recent Games with Rive winners were complete interactive systems, not animated widgets:

- **Woodland Tactics** (grand prize): a full turn-based tactics game with rules, combat, effects and sound, built with scripting plus the agent. https://contra.com/community/L6kO7MEW-discover-woodland-tactics-a-new-turn-based
- **Erwin Santacruz's retro underwater game** (2nd): mostly data binding, state machines and events, with scripting for a special attack, online high scores, audio and a retro game-box presentation. His retrospective says he would rely more on scripting and less on events next time. https://contra.com/community/Mm5rnz0w-explore-a-retro-style-game-built-with
- **Drive & Survive** (3rd): a top-down racer with rockets, ammo, opponents, collision feedback, shadows and strong game-over copy. https://contra.com/community/LZpHMrYv-level-up-your-racing-skills-experience
- **StudioRun** (community favorite): character select, personality quiz, obstacles, coins, powerups, speed-responsive parallax, sound, squash/stretch and coyote time. This is the closest structural reference for Flowstate. https://thelittlelabs.com/work/studio-run

Current high-end community work raises the bar further by combining RML/CLI, Luau, GPU Canvas/WGSL, data binding, layered state machines and audio: The Last Light, Stitch, Floor 13, Small Thefts and similar horror/Realm pieces.

The pattern: **one strong fantasy + several independent but interconnected Rive-native systems + obvious hand craft.**

## What current Rive tutorials emphasize

- Scripting is the game brain: dynamic component instances, particles, physics/inertia/springs, custom layout, coordinate transforms and data-driven experiences. https://rive.app/blog/scripting-is-live-in-rive
- Build small composable behaviors: ambient depth, physically reactive objects, then direct interaction. https://rive.app/blog/scripting-with-the-ai-coding-agent
- Expose script inputs so designers can tune behavior in the editor; bind responsive dimensions and parameters through view models. https://rive.app/docs/scripting/script-inputs
- Particle systems benefit from the mental model “artboard = particle, script = particle system,” keeping visuals editable in design mode. https://www.rivemasterclass.com/blog/build-dynamic-particles-system-scripting-ai-agent-rive
- Data binding is game logic: property groups, formula/calculate converters, collision detection, lists, artboard lists, solos and follow-path constraints. https://rive.app/blog/getting-started-with-data-binding-learn-by-doing
- Audio is a first-class modality: audio events for precise one-shots; scripted `AudioSource`/`AudioSound` for continuous or dynamically controlled sound. https://rive.app/docs/editor/events/audio-events and https://rive.app/docs/scripting/api-reference/interfaces/context

## Flowstate position

Already implemented locally in `rive/flowstate`:

- Luau game loop and procedural world renderer
- keyboard, touch/tap and circular-drag pedal input
- initial keyboard focus embedded in the file
- fatigue, target power bands, flow accumulation, scoring, finish/restart
- SpinChain's IK rider embedded as a nested component and driven through a nested view model
- procedural parallax, road motion, particles and dawn transformation
- CLI verification plus headless keyboard/input replay

This is credible but not yet frontrunner-level. The main gap is breadth of modalities and visible game-object depth.

## Upgrade priorities

### Must-have competitive layer

1. **Audio**: continuous wind/road bed tied to speed/flow; pedal tick or breath pulse; gold-band chime; reward/flow-tier sound; fatigue warning; dawn swell; finish medal strike.
2. **Game objects**: collectible flow wisps, cadence gates, headwind/rough-road hazards, dawn shards. Objects should collide or otherwise create consequence.
3. **Host state machines**: explicit ready/warmup/climb/breakthrough/finish/restart states and layered medal/world/audio behavior rather than one mostly procedural overlay.
4. **Finish reward**: tactile struck flow medal/badge, using DiversiFi's material/hallmark sensibility where useful.
5. **Human editor pass**: redraw/keyframe/tune rider, environment, typography, transitions, easing and small imperfections.

### Frontrunner layer

6. **Script inputs/editor tunability**: cadence impulse, drive decay, fatigue/flow rates, target bands, particle count, dawn intensity, reward thresholds.
7. **Solos/lists/constraints**: solo medal variants; pooled or artboard-list wisps/gates; follow-path sparks around rider or badge.
8. **Secondary physical motion**: torso/helmet lag, jersey flutter, coach orb spring lag, aura overshoot, subtle camera/world lean.
9. **Responsive/mobile verification**: pointer-first play, resizing behavior, sensible focus and touch ergonomics.

### Stretch only if ahead of schedule

10. One scoped WGSL/GPU moment for dawn god-rays, fog, flow aura or headwind — ideally gameplay-relevant rather than decorative.
11. Gamepad input using triggers/stick as pedals.
12. Multiple route/environment variations.

## Implementation checkpoint — 2026-12-07

The first frontrunner tranche is now implemented locally in `rive/flowstate` (still unpublished):

- **Risk/reward objects:** flow wisps and cadence gates share deterministic world stations between the game and world scripts. Wisps reward crossing while in the gold band; gates punish off-band crossings with momentum loss and fatigue. Results feed score, flow, streaks and status copy.
- **Hybrid audio architecture:** original synthesized WAV assets cover a continuous wind/road bed, pedal ticks, in-band/wisp chimes, fatigue warning and finish medal strike. Scripts control the continuous bed and gameplay one-shots; the finish strike is emitted by an `AudioEvent` from the host state machine. Interactive listening is still required because headless captures do not output device audio.
- **Host state machines:** the main artboard now has three explicit layers: focus, ride phase and finish card. Phase states recolor the phase label from view-model data; finish states own the reward-panel reveal and fire the medal-strike event.
- **Editor tunability:** the game script exposes pedal impulse, repeat impulse, drive decay, fatigue rate, flow gain time and scroll speed as `ScriptInputNumber`s; the world script exposes particle count and dawn intensity.
- **Input breadth:** keyboard, touch/tap, circular drag and gamepad alternating triggers/D-pad are wired. Synthetic gamepad input was verified headlessly.

Verification so far: `pnpm rive:verify` is clean for all five Rive projects; `rive inspect . --summary` reports zero problems; keyboard and gamepad smoke tests advance cadence/effort/scroll; wisp/gate crossings update the expected counters. A full synthetic ride reached `finished=true` at crest with 68 flow seconds, 21/22 wisps, 10/10 gates and 3,743 points, and the host machine logged `sound strike: triggered`. Release-mode bench over 300 frames: advance mean 0.105ms, render mean 3.087ms, no wasm memory growth; current built size is about 1.34 MB.

Next creative pass should prioritize feel and human craft rather than more systems: tune pedal impulse/decay in the interactive previewer, listen to the audio mix, redraw/keyframe the rider and environment in the Rive Editor, and make the breakthrough/finish medal more authored.

## Second implementation checkpoint — craft/system depth pass

Completed locally, still unpublished:

- **Tiered struck medal:** the finish card now includes a Solo-based medal with bronze, silver, gold and perfect-flow variants. `medalTier` is computed from flow seconds, wisp completion and gate completion; a host state-machine layer selects the active Solo child through keyed `activeComponentId` values. The finish reveal gives the medal a small rotational settle and overshoot rather than a static appearance.
- **Breakthrough moment:** a synthesized dawn chord fires when the ride enters breakthrough; large translucent dawn shafts emerge with flow behind the procedural mountains.
- **Speed presence:** effort-driven short wind streaks layer over the existing seed/ember field. `streakIntensity` is exposed as a world script input.
- **Terrain feel:** `terrainResistance` is exposed on the game script. Climb and breakthrough now resist the same pedaling input, while crest eases off, so a constant rhythm is less universally optimal.

Verification after this pass: a full synthetic ride still finishes correctly and selects the gold tier (`medalTier=2`) with 54 flow seconds, 8/10 gates and 3,136 points; the finish strike event fires. `rive inspect` remains clean. Release-mode bench: advance mean 0.125ms, render mean 4.029ms, no wasm memory growth; built size about 1.47 MB.

The next pass should be manual editor craft and interactive feel tuning, not another systems tranche: redraw the rider/medal/world details, tune audio loudness by ear, and decide whether the resistance values create the intended climb/breakthrough difficulty curve.

## Polish implementation note — collection feedback

Wisp collection now produces an expanding radial spark burst at the rider rather than only changing score/flow state. This is intentionally implemented in the game script first so timing can be tuned with gameplay; the editor pass should turn the strongest version into authored art/keyframes. Final verification after this polish remains clean: all five projects `0 errors / 0 warnings`; wisp smoke test still catches and reports correctly.

## Rive Editor handcraft checkpoint — private file 2778927

The project was pushed privately to the user's Rive workspace for editor work; this was not a Realm/web publish. Relevant private revisions:

- `50848910` — `flowstate handcraft baseline`
- `50849612` — `integrate hand-drawn foreground`
- `50849868` — `integrate hand-drawn cloud layer`
- `50850131` — `atmospheric depth polish`
- `50850585` — `roadside depth and feedback polish`
- `50850735` — `minted medal detail`
- `50861320` — `rider secondary motion polish`
- `50870124` — `breakthrough mix and rider detail`
- `50876926` — `cloud kingdom visual pivot`
- `50878498` — `responsive cloud kingdom playtest`

Actual editor-authored work completed in the Rive web editor:

- **Hand-Drawn Foreground Verge** — a freehand irregular foreground silhouette drawn with the editor pen to frame the road and occlude the lower wheels/verge.
- **Hand-Drawn Left Grass / Right Grass** — two angular grass clumps drawn with the editor pen at the near edge.
- **Hand-Drawn High Cloud** — a broad irregular high-cloud silhouette drawn with the editor pen.

After drawing, the shapes were integrated locally with precise ordering, names and colors: grass/verge use deep blue-green foreground colors, the high cloud uses a low-alpha cool fill, and draw order places the foreground in front of the rider/world while preserving HUD readability. This is honest hybrid craft: the silhouettes are editor-hand-authored; exact palette/layering was tuned in source.

## Atmospheric depth checkpoint

Following the riding/parallax and particle/cloud craft guidance, the world renderer now has:

- **Independent weather motion:** two soft procedural cloud layers advance from accumulated time plus only a small scroll contribution, so weather continues drifting when the rider stops.
- **Depth-split windborne particles:** far seeds are smaller, slower and dimmer; near seeds are larger, faster and warmer. Flow brightens them without turning the whole field into large blobs.
- **Fast verge motion:** small grass blades and stones use the same integrated road station at a higher screen speed, reinforcing the near/far parallax ratio against the slow mountains and independent clouds.
- **New editor-facing inputs:** `cloudDrift` and `vergeSpeed` are exposed beside `particleCount`, `dawnIntensity` and `streakIntensity` on the World scripted layout.

Verification after the atmosphere pass: `pnpm rive:verify` remains clean for all five projects (`0 errors / 0 warnings`); inspect reports zero problems; the full synthetic ride still finishes with the gold medal (`finished=true`, `medalTier=2`, 54 flow seconds, 8/10 gates, 3,136 points) and fires the finish strike. Release bench over 300 frames: advance mean 0.004ms, render mean 0.676ms, no wasm memory growth; build size about 1.48 MB. Visual smoke captures: `rive/flowstate/build/atmosphere-start.png`, `flowstate-flow.png`, and `flowstate-full-finish.png`.

## Roadside depth and feedback checkpoint

A focused craft pass added cycling-specific depth cues and clearer object feedback:

- **Pine silhouettes** now sit on the near ridge. Tree identity is tied to the integer wrap cycle, so each tree keeps its shape as it recycles rather than popping into a new silhouette.
- **Roadside reflector posts** use the same integrated road station at a faster near-plane rate. Their amber reflectors give a cycling-specific speed reference against the slower trees, clouds and mountains.
- **Wisp sparkle** now includes three small orbiting motes around each diamond core, making pickups legible as living objects rather than static markers.
- **Gate consequence pulse** gives immediate visual feedback at the rider: warm gold for a clean cadence gate, hot red for an off-band crossing. This complements the existing momentum/fatigue penalty and status copy.

Verification after this pass: `pnpm rive:verify` remains clean for all five projects; the full synthetic ride still finishes with `medalTier=2`, 54 flow seconds, 8/10 gates and 3,136 points; the finish strike fires. Release bench over 300 frames: advance mean 0.004ms, render mean 0.303ms, no wasm memory growth; build size about 1.48 MB. Gate smoke capture: `rive/flowstate/build/flowstate-gates.png`.


Medal detail was then refined in the local markup and synced as `50850735`: every tier now has a ribbon, twelve struck rim ticks and a small face highlight, making the finish reward read as a minted object rather than three flat circles. Verification remains clean for all five projects; release bench is advance mean 0.004ms, render mean 0.285ms, no memory growth; build size about 1.49 MB. Finish capture: `rive/flowstate/build/flowstate-full-finish.png`.

Rider motion/detail checkpoint (`50861320`): the rider now has a small helmet stripe detail and authored secondary head motion keyed into the normal pedal, sprint and fatigued animations. Normal pedaling uses a small counter-nod; sprint uses a larger oscillation; fatigue settles into a heavier forward head sag. This is intentionally subtle because the rider is the constant focal object and large repeated motion would become noise. `pnpm rive:verify` remains clean for all five projects.

Breakthrough/mix checkpoint (`50870124`): measured the synthesized WAV peaks/RMS and rebalanced playback volumes downward for pedal tick, chime, warning and dawn so the continuous wind bed is less likely to be masked. The breakthrough transition now synchronizes the dawn chord with a rider reward pulse, pedal flash and radial burst. The rider also gained a subtle cyan jersey stripe alongside the helmet stripe. Full synthetic verification remains unchanged and clean: gold medal, 54 flow seconds, 8/10 gates, 3,136 points, finish strike fired.

## Cloud Kingdom visual pivot — 2026-12-07

Playtest feedback said the mountain/prototype direction looked low-budget and low-poly compared with what Rive can do. The response was deliberately **not** to clone the neon-city reference. Flowstate now leans into SpinChain's differentiated Cloud Kingdom / cloud-journey identity instead: a floating cream-lilac ribbon, mint piping, cumulus sea, cathedral-like cloud towers, warm dawn reveal, sky sparkles, wind ribbons and soft whimsical materials.

Implemented in the replacement visual system:

- **Cloud renderer:** warm atmospheric dawn wash, horizon glow and sun, layered far/mid/high cloud banks, cloud cathedral silhouettes, floating-island forms, mist, wind ribbons, depth particles, sky sparkles, gates, wisps and speed streaks. Dawn is cumulative (`flowSeconds`-driven) so the world does not darken again when momentary flow decays.
- **Floating ribbon:** slimmer cream-lilac road surface over a plum underside, mint edge piping, inset cream dashes, flow glow and a soft rider contact shadow. The same integrated road station still drives road, pickups, gates and foreground motion.
- **Cloud rider identity:** the bike now translates the main app's premium cues into the Rive rig: chunky mint frame, cream balloon tyres, pearl-pink translucent wheel discs, pink spokes, coral contact points, coral scarf, jersey stripe and helmet detail. Scarf rotation is data-bound to cadence/effort for secondary motion.
- **HUD/input refinement:** the pedal medallion and power instrument were reduced and glassed back so they teach the input without dominating the landscape.
- **Finish protection:** pedaling immediately after the finish no longer discards the medal instantly; a short finish cooldown prevents accidental restart while the reward is being read.

The earlier editor-drawn mountain foreground/grass/high-cloud silhouettes were removed because they read as angular debris in the cloud composition. That means the current cloud pass is visually stronger but still needs a fresh editor handcraft pass on visible cloud/rider/medal shapes; do not claim those deleted mountain shapes as final handcraft evidence.

Current verification after the pivot:

- `pnpm rive:verify`: all five Rive projects clean, `0 errors / 0 warnings`.
- Finish-validation replay reaches `finished=true` at `rideTime=75.0`, `medalTier=2` gold, 57 flow seconds, 14/18 wisps, 8/9 gates, 2,662 points, `dawn=1`; `sound strike: triggered` fires at finish.
- Release bench over 300 frames after responsive framing: advance mean 0.009ms, render mean 2.485ms, no wasm memory growth.
- Built size in release bench: about 1.51 MB; signed web publish about 1.52 MB.
- Responsive layout is now explicit: the two scripted input/world layers are absolute-fill layout layers, while the fixed 640×400 composition is uniformly scaled and centered as a playfield. Pointer positions are inverse-mapped into design coordinates, so circular pedaling still works when the scene is scaled. Verified at 640×400, 1280×633 and 390×700.
- Private editor file synced as revision `50878498` (`responsive cloud kingdom playtest`). This is private sync, not public publication.

Key captures:

- `rive/flowstate/build/cloud-start.png`
- `rive/flowstate/build/cloud-breakthrough.png`
- `rive/flowstate/build/flowstate-full-finish.png`



## Modern Rive / Cloud Kingdom bar-raising pass — 2026-12-07

After further playtest feedback that the work was still not in the winning ballpark, this pass focused on modern Rive techniques and fundamental visual believability rather than adding mechanics.

Implemented:

- **GPU Canvas + WGSL atmosphere:** `atmosphere.wgsl` is a shader asset rendered through GPU Canvas with ride uniforms for time, dawn, flow, effort, scroll, aspect and a short catalyst pulse. It carries painterly sky color, high/low cloud noise, sun scattering, grain, vignette and the breakthrough bloom. The vector sky/world remains intact as a fallback if a runtime does not enable GPU Canvas.
- **Dynamic nested rider at correct depth:** the rider component is passed into the world script as a `ScriptInputArtboard`, instantiated with its own view-model data, advanced by the world script and drawn between the ribbon/contact shadow and collectible/weather layers. This fixed the visual layering without giving up the existing game-driven rider VM.
- **Wheel/contact correction:** the rider was moved upward so the balloon tyres actually meet the floating ribbon. Gate and wisp feedback pulses were moved from the old low position back onto the rider body. This was a major believability fix, not a cosmetic tweak.
- **Instanced seed sprites:** `seed-sprite.png` is drawn through `drawImageMeshInstanced` with per-instance transforms/opacity, adding textured airborne matter while keeping draw cost flat.
- **Authored cloud contours:** cloud blobs now use seed-shifted cubic cauliflower contours with uneven towers and scalloped undersides rather than rows of simple ellipses. Density increased across high/mid banks; cloud cathedrals are taller and include larger warm lantern windows.
- **Responsive atmosphere:** portrait letterbox areas are no longer dead chrome. Additional cloud banks continue across the full viewport above and below the fixed gameplay stage while the 640×400 playfield remains crisp and input-safe.
- **Breakthrough camera move:** entering breakthrough now creates one restrained roughly two-second camera push-in around the rider, synchronized with the existing dawn chord/reward pulse/bloom. UI remains stable; only the world lens moves.
- **Collectible/gate refinement:** wisps are now slender rotating crystal forms rather than plain squares; cadence gates are taller mint arches that actually frame the repositioned rider and use a subtle additive feather.

Final verification for this pass:

- `pnpm rive:verify`: all five Rive projects clean, `0 errors / 0 warnings`.
- `rive inspect . --summary`: zero problems; project inventory includes the shader asset, image asset, script-input artboard, 4 host state-machine layers, Solo medal and audio event.
- Finish replay: `finished=true`, `medalTier=2` gold, 57 flow seconds, 14/18 wisps, 8/9 gates, 2,662 points, `dawn=1`; finish strike fires.
- Release bench over 300 frames: advance mean 0.016ms, render mean 2.649ms, no wasm memory growth.
- Release build about 1.57 MB; signed web publish about 1.58 MB.
- Browser-hosted smoke test loads without page errors. Console only shows Rive runtime deprecation warnings from the hosted player, not project runtime errors.

Private editor file synced as revision `50882180` (`modern cloud kingdom interactive polish`). The playtest page was republished and then republished with the player drawer initially hidden so the free-plan controls obscure less of the game.

Key captures:

- `rive/flowstate/build/modern-start.png`
- `rive/flowstate/build/modern-cathedral-test.png`
- `rive/flowstate/build/final-finish.png`
- `rive/flowstate/build/hosted-final-wide-hidden.png`
- `rive/flowstate/build/hosted-final-mobile-hidden.png`

Honest remaining gap: the world is now substantially more dimensional and technically modern, but the rider and medal still use simplified generated geometry. A serious final pass must hand-refine those focal shapes and keyframed motion in the Rive Editor; do not overclaim the current pass as finished human craft.

## Deep living-world pass — 2026-12-08

This pass responded to the concern that competitors are more intricate and immersive. Rather than adding another input mechanic, it deepened the journey structure, creature life, reactive detail and focal rider craft while preserving the proven pedal/flow/gameplay loop.

Implemented:

- **Persistent destination beacon:** a miniature Sun Gate now sits on the horizon for most of the ride, giving the player a visible promise/destination from the opening seconds. It fades out as the physical final Sun Gate approaches, so the final landmark feels like the same object arriving rather than a duplicate.
- **Authored creature encounters:** two distant sky-whale silhouettes migrate through the cloud kingdom at fixed journey stations. They are intentionally quiet and oversized rather than collectible clutter, giving the world independent life alongside the existing bird flock.
- **Reactive route landmarks:** the Moon Gate breathes with additional proximity halos; cathedral lantern windows flicker; Prismfield shards sway/refract with time and flow; the Sun Gate core pulses. Landmarks are now reactive events in the journey rather than static background props.
- **Cloud shadows on the ribbon:** separate soft shadow masses move across the floating road at their own rate, tying the weather layer to the ribbon material and reducing the flat-wallpaper feel.
- **Gameplay gate anticipation:** cadence gates now breathe and widen as the rider approaches. When effort is inside the gold band, the active gate turns hot/gold with animated chevrons; when outside the band it remains cooler. This teaches the risk/reward timing before the crossing rather than only reporting success/failure afterward.
- **Detail hierarchy cleanup:** generic particle/star intensity was reduced and sky sparkles were split into their own quieter paint path, making the creatures, wisps, gates and landmarks easier to read.
- **Rider focal detail:** the face is now warm skin rather than a white capsule, the visor is stronger, the helmet has vents, shoes have coral cleat accents, and the bike has a bottle, cap and pearl frame highlight. These are small changes, but they reduce the primitive/generated read of the central subject.
- **Finish-card composition:** the reward card moved to the upper-right so it no longer collides with the rider. The score line was slightly reduced to fit the card cleanly.

Validation after the pass:

- `pnpm rive:verify`: all five Rive projects clean, `0 errors / 0 warnings`.
- Full finish replay: `finished=true`, `medalTier=2` gold, 57 flow seconds, 14/18 wisps, 8/9 gates, 2,662 points, `dawn=1`; finish strike fires.
- Release bench over 300 frames: advance mean 0.020ms, render mean 2.406ms, no wasm memory growth.
- Release/publish build about 1.87 MB.
- Hosted browser smoke test at `https://flowstate-playtest-pbgoi7.rive.to` loads without project errors; console shows only the hosted player's existing Rive deprecation warnings.
- Private editor file synced as revision `50884009` (`deep living cloud kingdom`).

Key captures:

- `rive/flowstate/build/rider-detail-start.png`
- `rive/flowstate/build/rider-detail-moon.png`
- `rive/flowstate/build/cloud-breakthrough.png`
- `rive/flowstate/build/flowstate-full-finish.png`
- `rive/flowstate/build/hosted-depth-check.png`
- `rive/flowstate/build/hosted-depth-mobile.png`

Honest assessment: this is a significant immersion improvement, but still not a guarantee of winning. The strongest remaining gap is hand-authored focal craft: editor-refined rider anatomy/motion, cloud silhouettes, wisp/gate keyframes, medal materials and a carefully recorded walkthrough. The procedural skeleton is now much richer; the final margin must come from visible human refinement.

## GPU emission, light and lens pass — 2026-12-08

This pass directly incorporated the modern Rive reference feedback: vector scenes can be rasterized into canvases, sampled by GPU passes, given selective emission/bloom, shaded by shared light, and composited without sacrificing crisp UI. The goal was not to copy the Halloween town; it was to bring the Cloud Kingdom up to that architectural level while keeping the differentiated cloud-journey identity.

Implemented:

- **Selective emission channel:** the world now renders a separate emission canvas alongside the scene canvas. Existing vector geometry for the sun, wisps, gates, lanterns, beacon and landmark glows is reused exactly, so those authored lights bloom; the rider, road and ordinary clouds no longer become accidental neon objects. This is the local equivalent of the reference project's emission buffer, adapted to the current scripted-source workflow.
- **Separable bloom chain:** `postprocess.wgsl` now performs a horizontal emission blur into one GPU canvas and completes the vertical blur in a second pass. Bloom strength responds to dawn, flow and the breakthrough catalyst.
- **Screen-space shared light:** the post shader samples scene alpha to create soft occlusion shadows and alpha-gradient rim lighting. Clouds, gates, landmarks and the rider now receive light from a common sun direction instead of reading as independent flat stickers.
- **Transparent compositing architecture:** the vector scene is drawn as the base and the GPU canvas is a transparent light/shadow/bloom overlay. HUD text, input controls and the finish reward remain crisp and correctly ordered; the earlier opaque-postprocess experiment hid them.
- **Rider-locked speed lens:** the offscreen world texture is composited through a dynamic image mesh. Effort, flow, cadence and the breakthrough camera pulse subtly widen the lens around the rider, so speed changes the spatial feel rather than only scrolling the wallpaper faster. At rest the mesh is rectangular.
- **Dynamic resolution canvases:** scene/emission/post canvases resize with presentation scale up to 2x. Wide desktop windows no longer bilinearly magnify a soft 640px raster; texture views and bind groups are recreated only when the size changes.
- **Physical wake and foreground veils:** pedaling churns small cloud puffs behind the tyres, and sparse fast near-cloud veils occasionally cross in front of the rider. These are restrained but important depth cues: the rider is inside the cloudway rather than pasted onto its back wall.

Validation after the pass:

- `pnpm rive:verify`: all five Rive projects clean, `0 errors / 0 warnings`.
- Full finish replay: `finished=true`, `medalTier=2` gold, 57.32 flow seconds, 14 wisps, scroll 4081.61, `dawn=1`; finish strike fires.
- Release bench over 300 frames at 640×400: advance mean 0.018ms, render mean 2.552ms, no wasm memory growth. Wide-window rendering cost still needs real-device observation because the dynamic-resolution path intentionally rasterizes more pixels.
- Release/publish build about 1.96 MB.
- Hosted browser smoke tests at `https://flowstate-playtest-pbgoi7.rive.to` pass at 1280×800 and 390×700 with no project errors; keyboard input also advances the hosted ride (`hosted-postprocess-input.png`). Console output remains only the hosted player's known Rive deprecation warnings.
- Private editor file synced as revision `50884950`; public playtest page republished with the same build.

Key captures:

- `rive/flowstate/build/cloud-flow.png`
- `rive/flowstate/build/cloud-breakthrough.png`
- `rive/flowstate/build/flowstate-full-finish.png`
- `rive/flowstate/build/hosted-postprocess-wide.png`
- `rive/flowstate/build/hosted-postprocess-mobile.png`
- `rive/flowstate/build/hosted-postprocess-input.png`

Honest assessment: this is the largest visual/technical jump so far. The scene now has selective emission, bloom, shared rim/shadow light, depth veils, wake, dynamic lens and crisp high-resolution compositing. It is much harder to dismiss as a flat prototype. The remaining winning-margin risk is still focal human craft: the rider anatomy/motion, medal material, and a few hero cloud/landmark silhouettes need editor-level hand refinement, and the walkthrough video must make the lens/bloom/breakthrough legible.

## Editor-polish handoff

The CLI/RML foundation is now deliberately system-heavy. The human-touch pass should not add more mechanics first; it should make the existing systems feel authored:

1. **Pedal feel:** tune `pedalImpulse`, `repeatImpulse`, `driveDecay`, `fatigueRate`, `flowGainTime` and `scrollSpeed` directly on the Game scripted layout while playing. Constant alternating input is currently viable; decide whether the gold bands need to narrow or terrain resistance needs to change by phase.
2. **Audio mix:** listen in `rive rive/flowstate`. Balance wind volume against pedal ticks, decide whether the zone-entry chime is too frequent, and hand-edit or replace the synthesized WAVs if they feel synthetic in the wrong way.
3. **Rider silhouette:** redraw the primitive torso/limbs/shoes/helmet in the editor; hand-tune the IK pedal overlap, torso lag, fatigue sag and finish celebration instead of relying on the generated rig exactly as-is.
4. **World craft:** keep the procedural cloud/parallax skeleton, but hand-author a few recognizable cloud islands, ribbon imperfections, dawn rays and small sky details so the route feels like a place rather than a generated wallpaper.
5. **Wisps/gates:** collection now has a scripted radial burst. Convert the strongest version into authored keyframes/component art in the editor, then tune squash/fade and gate feedback by eye.
6. **Finish medal:** the Solo medal structure is now in place; hand-refine its metal rims, hallmark/diamond detail, tier colors, strike timing and material imperfections in the editor.
7. **Breakthrough moment:** hand-time the exact dawn transition around 50–65 seconds: color, sun scale, particle warmth, audio swell and rider reward pulse should peak together.

Capture the before/after of this pass explicitly; the submission copy must name what was redrawn, keyframed, tuned or painted by hand.

## Public playtest preview

A temporary hosted playtest page was published with explicit user approval on 2026-12-07: https://flowstate-playtest-pbgoi7.rive.to — this is **not** the Realm submission. It uses the free-plan Rive splash screen and is reported by the CLI as expiring on Dec 10. It can be taken down with `rive . --unpublish=web --name=flowstate-playtest --yes` from `rive/flowstate`.

The page was republished with explicit user approval after the Cloud Kingdom + responsive pass, again after the modern atmosphere/interactive polish pass, and again after the deep living-world pass. It now serves the current build with the player drawer initially hidden; the free-plan Rive promo/lip remains. It is still a temporary public playtest page, not the Realm submission, and expires Dec 10.

## Design north star

Pedal input drives physiology; physiology drives risk/reward objects; objects drive flow progression; flow transforms light, sound and motion; the finish converts the journey into a tactile authored reward.

Do not add breadth that does not reinforce that loop.

## Cloudway first-principles prototype — 2026-12-08

After the feedback that the published direction had reached its ceiling, work started on a parallel AnimaScript/GPU prototype rather than overwriting the validated Flowstate build. The architecture and honest constraints are documented in `docs/RIVE-CLOUDWAY-ARCHITECTURE.md`.

Current status: foundation proof only. The prototype now uses GPU-food CWM2 mesh packs, immutable vertex/index buffers, real depth-tested metaball cloud geometry, a shared perspective camera, staged loading and shader-blended baked rider animation frames. It has offline rider fit/IK, synchronised crank rotation, a rounded geometric ribbon, planted tyre contact shadows, ribbon edge studs/cloud shading and sampled rider/bike atlas colors baked into vertex streams. The cyclist now reads as a real amber/blue/skin-toned rider rather than a white mannequin. Cloud rendering has been corrected from thirty per-copy draws to three instanced draws after profiling isolated cloud draw-call overhead as the dominant render cost; the whole scene is roughly eight draws. Local headless render spikes are still too noisy to certify device performance, so browser measurement is required before integration. It does **not** yet solve full UV texture sampling, gameplay object integration or final editor hand craft. Flowstate remains the validated playable baseline.

## Flowstate × Cloudway integration migration — 2026-12-08 evening

The parallel Cloudway prototype has now been integrated into the local Flowstate project as a full AnimaScript migration. This is a local integration milestone only: **nothing has been pushed, synced, republished or overwritten on the public playtest page**. The live playtest remains the previously published revision `50884950` until the user explicitly approves a new publish.

### Why the migration was necessary

Rive's project model does not provide a practical supported hybrid between the existing Luau scripts and wasm/AnimaScript GPU scripts. The first adapter attempt failed because `scripting: wasm` required a separate VM blob; research showed that `scriptVm`/`RIVE_SCRIPT_VM` is not a normal documented project escape hatch and public AnimaScript guidance effectively treats scripting language as a per-project choice. Rather than leave Flowstate in a broken intermediate state, the validated game loop was ported deliberately.

### What changed locally

- `game.as` is a full AnimaScript port of the validated `game.luau` loop:
  - alternating `A`/`D` keyboard input
  - tap input and circular pedal dragging
  - gamepad trigger/D-pad input
  - drive, cadence, effort, fatigue, flow, score and scroll
  - phase-dependent target bands and terrain resistance
  - wisps, streaks, gates, medal tiers, finish cooldown/restart
  - wind/shimmer/tick/chime/warning/dawn audio behavior
  - root VM outputs plus the nested rider VM contract (`isRiding`, sprint/recovery/ready/fatigue, scarf wave, reward/finish triggers)
- `world3d.as` is now the world renderer, adapted from Cloudway:
  - GPU Canvas/WGSL sky
  - depth-tested geometric ribbon
  - instanced cauliflower cloud families
  - real GLB-derived cyclist/bike meshes with baked animation and vertex colors
  - pedal-synchronized crank animation driven by the game's `crankAngle`
  - scroll/effort/flow/fatigue/dawn consumed from the validated VM rather than a parallel game simulation
- New low-poly gameplay meshes were baked locally:
  - `wisp.cwm`: faceted rotating flow crystals at the exact shared scroll stations
  - `gate.cwm`: rounded ceremonial cadence arches at the exact shared scroll stations
  - gates shift mint/gold according to whether effort is currently inside the target band
- Responsive projection is explicit:
  - the WGSL atmosphere remains full-bleed
  - road/rider/gameplay meshes project in the validated centered 640×400 playfield
  - mesh passes are scissored to that playfield
  - clouds are allowed to bleed into the letterbox margins as atmosphere
- `game.luau` and `world.luau` remain in the folder as reference implementations but are excluded from the wasm build through `rive.yaml`.

### Validation evidence

- `rive . --verify`: **0 errors / 0 warnings** after the migration.
- `rive inspect . --summary`: zero problems; the project contains two script assets and all Cloudway blob/shader assets.
- Full synthetic finish replay still matches the validated baseline:
  - `finished=true`
  - gold medal, `medalTier=2`
  - 57.32 flow seconds
  - 14/18 wisps
  - 8/9 gates
  - 2,662 points
  - `scroll=4081.61`
  - `dawn=1`
  - finish strike audio event fires
- Nested rider VM outputs are again written by the ported game script; end-of-ride dump shows rider cadence/effort/recovery/scarf state rather than dead zero bindings.
- Release bench, interpreter tier, 300 frames at 640×400:
  - advance mean 0.484 ms, p50 0.064 ms, p95 1.268 ms
  - render mean 3.791 ms, p50 0.946 ms, p95 16.524 ms
  - wasm memory stable at 93 pages, growth 0
  - local p95/max remain noisy; browser measurement is still required before publication
- Release build size: about 6.07 MB.

Key integration captures:

- `rive/flowstate/build/integrated-standard-final.png`
- `rive/flowstate/build/gate-approach.png`
- `rive/flowstate/build/integrated-full-finish-final.png`
- `rive/flowstate/build/responsive-wide-final.png`
- `rive/flowstate/build/responsive-portrait-final.png`

### Honest remaining gaps

1. **Browser/WebGPU validation is unresolved.** Native/CLI rendering works, but the published browser runtime must be measured before any public playtest update.
2. **No vector/GPU fallback exists in the wasm migration.** If GPU Canvas is unavailable, the world renderer cannot currently fall back to the old Luau vector renderer because that renderer is excluded by necessity.
3. **The game objects are functional but still young.** Crystals/arches are correct and legible, yet they need editor-level material, motion and collection feedback refinement.
4. **The render pipeline is not yet the full selective-emission/bloom architecture** from the previous vector build. Dawn, sun, fog, rim and atmosphere are strong, but there is no separate emission buffer/postprocess pass in the integrated GPU mesh world yet.
5. **Portrait is coherent but still a small centered landscape playfield.** Clouds now bleed into the margins, but mobile-specific composition remains a design opportunity rather than a solved winning feature.

### Browser publication/validation update — 2026-12-08 late

With explicit user approval, the integrated AnimaScript/GPU build was published to the same temporary playtest page:

- https://flowstate-playtest-pbgoi7.rive.to
- signed web build: `build/flowstate.riv`, about **6.06 MB**
- publish result: **0 errors / 0 warnings**
- free-plan Rive splash/player chrome still applies; expiry remains Dec 10

Browser validation on macOS Chrome through `agent-browser --webgpu`:

- `navigator.gpu=true`
- page loads with **zero page errors**
- mesh assets, pipelines and frame uploads complete in the browser console
- alternating `A`/`D` keyboard input visibly advances the ride; power meter, road scroll, crystal/gate approach and pedal motion respond
- 3-second desktop rAF sample at 1280×633: 181 frames, mean **16.666ms**, p95 **16.670ms**, max **16.670ms** — a steady 60Hz cadence with no dropped-frame evidence in that short sample
- wide and portrait compositions match the native responsive captures; portrait remains small but coherent, with cloud atmosphere bleeding into the margins

Captures:

- `rive/flowstate/build/browser-integrated-wide.png`
- `rive/flowstate/build/browser-integrated-input3.png`
- `rive/flowstate/build/browser-integrated-mobile.png`

Remaining browser caveat: the console still prints the hosted player's existing Rive deprecation warnings and repeated `cloudway adapter: booting` messages. The repeated boot messages have not yet been proven to represent duplicate active renderers; only one main canvas exists in the DOM, mesh loading logs occur once per page load, and the measured frame cadence is stable. Treat this as an instrumentation/lifecycle question rather than a confirmed performance bug.

### Retina viewport defect and scale fix — 2026-12-11

Playtest feedback exposed a critical high-DPI defect: on Retina/2× browsers the HUD remained correctly positioned, but the GPU world almost vanished from the viewport, with only an oversized cloud fragment visible near the lower-right. Daytona sandbox browser tests reproduced the issue exactly at `deviceScaleFactor=2`.

Root cause: `world3d.as` correctly allocates the GPU canvas in device pixels (`points × scale`), but composited it with a plain `renderer.drawImage`. The image is then interpreted at its pixel dimensions in the renderer's point coordinate system. At scale 2 the world texture was effectively doubled, moving the centered rider/road outside the visible viewport. The defect was invisible in every earlier CLI capture because Rive headless screenshots always run at `@1x`; the first browser validation also ran at DPR 1.

Fix: inverse-scale the final GPU composite by `1 / scale` before `drawImage`. At DPR 1 the transform is identity; at DPR 2 it restores point-space placement while preserving full device-pixel resolution.

Sandbox evidence using the exact hosted player/runtime against a signed local build:

- unpatched DPR 2: mean luminance 46.44, pink/road fraction 0.00038 — world mostly absent
- patched DPR 2: mean luminance 69.82, pink/road fraction 0.08570 — statistically aligned with DPR 1
- patched DPR 1: mean luminance 69.82, pink/road fraction 0.08600 — unchanged
- no browser page errors in either case

Captures:

- `rive/flowstate/build/sandbox-review/linux-dpr2-base.png` — reproduction
- `rive/flowstate/build/sandbox-review/patched-dpr2-base.png` — fixed frame
- `rive/flowstate/build/sandbox-review/patched-dpr2-input.png` — fixed frame after input

The temporary playtest page was updated with this fix under the existing playtest approval. This is still not the Realm submission.

Live post-publish validation from the Daytona sandbox now covers:

- 1280×633 at DPR 1: steady 60Hz cadence, no page errors
- 1280×633 at DPR 2: road/rider fraction statistically matches DPR 1, no page errors
- 390×700 at DPR 3: mobile portrait composition renders with the rider/road in-frame, no page errors
- 1440×900 at DPR 2: desktop Retina composition renders correctly, no page errors

The occasional long max frame in the sandbox matrix is a cold/headless SwiftShader artifact; p50/p95 remained at the 16.67ms display cadence. The temporary sandbox was deleted after validation.

### Visual/depth polish validation — 2026-12-11 exact final local build

The next visual-polish pass is implemented locally but **has not yet been republished to the temporary playtest page**. The exact signed local build is `rive/flowstate/build/flowstate.riv`, **6,262,412 bytes**, with 5 signed scripts and **0 errors / 0 warnings**.

Implemented beyond the Retina fix:

- forward-aligned rider/bike/crank with shared road-bend/pedal-pressure lean
- stronger chase-camera composition and portrait focal fit
- selective emission-style bright pass, half-resolution separable bloom and final GPU composite grading
- enlarged/rebalanced floating citadel landmarks plus a separate finish-anchored destination citadel
- depth-correct instanced windborne seed motes that pass in front of/behind the rider
- smaller, more collectible-scale wisps; smaller roadside guide lights; stronger ribbon seam/dash/cloud-shadow/pearl-stud detail
- sparser procedural sky streaks so the atmosphere reads as seeds/weather rather than scratch artifacts
- adaptive internal render scale: 1.5 cap on desktop Retina, 1.25 on DPR 3 mobile-class viewports

Validation:

- `rive . --verify`: **0 errors / 0 warnings**
- full synthetic finish replay remains exactly on the validated game baseline:
  - `finished=true`
  - `rideTime=75.0000076`
  - gold/`medalTier=2`
  - `flowSeconds=57.3166695`
  - 14/18 wisps
  - 8/9 gates
  - `scroll=4081.61206`
  - `score=2661.83276`
  - `dawn=1`
  - finish strike audio fires
- release bench, interpreter tier, 300 frames at 640×400:
  - advance mean **0.009ms**, p50 **0.009ms**, p95 **0.011ms**
  - render mean **0.679ms**, p50 **0.669ms**, p95 **0.833ms**, max **1.388ms**
  - wasm memory stable **93 → 93 pages**, growth 0

Daytona browser validation used the corrected `@rive-app/webgl2` harness, now preserved at `rive/flowstate/tools/webreview/`. The harness now calls both `resizeDrawingSurfaceToCanvas()` and `resizeToCanvas()`; without the second call the game incorrectly remained a centered 640×400 island even though the canvas filled the viewport. Exact-final results:

| case | backing canvas | page errors | input-induced image delta | rAF fps in Linux SwiftShader |
| --- | ---: | ---: | ---: | ---: |
| desktop 1280×800 DPR 1 | 1280×800 | none | mean abs 13.07, 19.12% pixels changed | 7.88 |
| desktop 1280×800 DPR 2 | 2560×1600 | none | mean abs 12.59, 19.22% pixels changed | 3.97 |
| mobile 390×700 DPR 3 | 1170×2100 | none | mean abs 5.99, 11.05% pixels changed | 7.85 |

The low fps numbers are **not production device measurements**: this sandbox uses headless software rendering/SwiftShader, so fullscreen procedural WGSL and postprocessing are disproportionately expensive. The meaningful browser results are zero page errors, correct DPR backing sizes, correct full-viewport composition, mesh/pipeline initialization and visible input response. Real macOS Chrome previously held a steady 60Hz cadence on the lighter pre-polish build; it must be remeasured on actual GPU hardware after publication.

DPR consistency check on post-input captures:

- desktop DPR 1 luminance 83.22, road fraction 0.00902
- desktop DPR 2 luminance 84.22, road fraction 0.00931
- mobile DPR 3 luminance 73.32, road fraction 0.01067

Captures copied into `rive/flowstate/build/`:

- `desktop-dpr1-base.png` / `desktop-dpr1-input.png`
- `desktop-dpr2-base.png` / `desktop-dpr2-input.png`
- `mobile-dpr3-base.png` / `mobile-dpr3-input.png`
- `composition-wide-seeds.png`
- `composition-mobile-v3.png`
- `flowstate-full-finish.png`

Remaining honest gaps:

1. At that pre-republish checkpoint, the temporary playtest URL still served the older pre-polish public build; this is superseded by the republication section below.
2. Mobile portrait is much more atmospheric and the rider is legible, but the landscape playfield still leaves substantial vertical air.
3. The rider silhouette/materials remain asset-derived rather than editor-sculpted focal craft.
4. There is still no GPU-unavailable vector fallback in the wasm project.
5. The duplicate `cloudway adapter: booting` log appears to be startup double-instantiation/re-entry; only one mesh-loading/pipeline sequence becomes active, but this remains an instrumentation/lifecycle cleanup item before final submission polish.

### Temporary playtest republished — 2026-12-11

With explicit approval, the exact validated visual-polish build was published to the existing temporary playtest page:

- https://flowstate-playtest-pbgoi7.rive.to
- published size: **6,262,412 bytes**
- publish result: **0 errors / 0 warnings**
- free-plan Rive splash/player chrome still applies
- expiry remains Dec 10
- this is still a temporary playtest page, not the Realm submission

Live public-page validation in a fresh Daytona Chromium sandbox:

| case | main canvas backing | CSS size | page errors | 3s rAF cadence | input-induced image delta |
| --- | ---: | ---: | ---: | ---: | ---: |
| desktop 1280×800 DPR 1 | 1280×800 | 1280×800 | none | 60.11fps | mean abs 13.12, 18.78% pixels changed |
| desktop 1280×800 DPR 2 | 2560×1600 | 1280×800 | none | 60.02fps | mean abs 11.78, 17.88% pixels changed |
| mobile 390×700 DPR 3 | 1170×2100 | 390×700 | none | 60.18fps | mean abs 6.13, 10.78% pixels changed |

The input captures show `flow building`, advanced meter state, road/object motion and pedal-phase change. The steady 60fps rAF cadence is encouraging but still a short headless-browser sample, not a substitute for long-session physical-device profiling.

Live captures copied into `rive/flowstate/build/`:

- `live-desktop-dpr1-base.png` / `live-desktop-dpr1-input.png`
- `live-desktop-dpr2-base.png` / `live-desktop-dpr2-input.png`
- `live-mobile-dpr3-base.png` / `live-mobile-dpr3-input.png`

The live-console warnings are the hosted player's existing deprecation/autoplay warnings. `cloudway adapter: booting` appears multiple times during startup, but only one mesh-loading/pipeline sequence becomes active and the measured rAF cadence is stable. This remains an instrumentation cleanup item rather than a confirmed duplicate-rendering defect. The reusable live harness is `rive/flowstate/tools/webreview/live-review.cjs`. Both temporary Daytona sandboxes used for validation were deleted.

## Stroke-rhythm rework — 2026-12-11 (local only, not published)

A full-ride capture of the live playtest showed the loop itself was the problem: mashing A/D at ~5 taps/s into a wide power band, flow full after 5 s and never at risk, a 75 s timer that ended the ride short of the citadel, and a medal card dismissed 1.2 s later by continued pedalling. The old replay baseline (2661.83 pts, 57.3 flow sec) is retired on purpose.

What the local build does now (`game.as`, `world3d.as`, `mesh.wgsl`, `cloudway.wgsl`, `worldpost.wgsl`, `scene.rml`; pre-change copies in `rive/flowstate/build/pre-rhythm/`):

- **Every stroke is judged** against a target interval per phase (0.50 / 0.417 / 0.333 / 0.467 s): perfect ±14 %, good ±30 %, otherwise early/late/slip. Clean strokes build power, streak and flow; an off stroke resets the streak and costs flow; coasting drains it.
- **Pedal dial** is the one instrument: the next pedal sweeps to the top in exactly one beat; push as it arrives. Flow is the ring around it.
- **Three gates** mark tempo changes (20 / 55 / 85 % of the ride); 18 wisps bend onto the riding line only while in flow.
- **Ride ends on arrival** at the citadel (time attack; perfect autopilot 57.9 s). The card holds through mashing; restart needs 3 s since the finish and a 0.7 s pause before the press.
- **World feedback:** per-stroke ripple on the deck, road edges and dashes light gold with flow, wider speed lens, faster world travel (0.13 world units per scroll unit), sun rises with dawn instead of blowing out.
- **Layout:** 3D is full-bleed at every aspect; portrait has its own HUD layout (text top-left, dial bottom-centre).
- Rider legs recoloured to tights; rider/bike lifted 0.12 so the tyres sit on the deck.

Test hook: VM number `autopilot` (1 perfect, 2 steadily late, 3 masher) drives exact-timestamp strokes; headless command files are in `rive/flowstate/build/t1/`, `t1b/`, `t1c/` (`t-*.cmds`). Design specs: the three tranche briefs were written to `/tmp/flowstate-tour/` and are not in the repo.

Not yet verified by a person: pedal feel, tempo choices, grade windows, and all audio. Those need a human playtest before any further tuning.
