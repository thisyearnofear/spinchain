# Dawn Chorus 35+ rescue plan

> **Historical plan.** For current scope, evidence and next actions see the
> [playable orchestra plan](../dawn-chorus/README.md). The schedule below is
> not active.

**Deadline:** 1 Jan 2027, 11:59 pm PT  
**Target:** credible 35+/40 Rive Realm entry  
**Core direction:** do not add breadth. Make the existing music visibly, mechanically, and emotionally transform the world.

This plan is the corrected synthesis of the owner review, competitor scan, Manus critique, and the local codebase inspection. It supersedes the earlier "visual transformation only" rescue concept.

## 1. Hard verdict

The previous transformation plan was directionally correct but not sufficient. It overinvested in renderer work and underinvested in the two largest scoring categories:

- Creative concept and vision: 10
- Depth of experience: 10
- Human touch: 10
- Interactive motion design: 5
- Execution and polish: 5

A better wave shader alone cannot reach 35. The rescue has to make dawn a visible performance system, make the player perform the cast, and make human authorship central rather than decorative.

A realistic outcome with disciplined execution is 31-34. A credible 35+ attempt requires every non-negotiable below to survive the cut process.

## 2. Corrected concept

Use this line everywhere:

> **You do not ride along to the music. You conduct the dawn.**

Supporting line:

> Every accurate phrase charges the dawn. Every clean phrase wakes the world. Every miss lets the night creep back in.

The game must stop reading as "tap notes while the road scrolls by" and start reading as a rhythm game about causing a sunrise.

## 3. Non-negotiable rhythm-game constraints

These override all visual ambition:

- The song clock never pauses, slows, or dilates.
- No hitstop or slow-motion cast effects.
- No camera shake.
- Notes, pads, strike line, timing feedback, and lane contrast are sacred.
- World effects must not cover or visually compete with the note corridor.
- Big full-screen moments are rare, centrally gated, and tied to musical structure.
- Motion follows bars/phrases and uses eased or springy transitions; nothing important grows linearly.
- Any camera motion affects the world only, never the board.

Manus suggested a short slow-motion cast; do **not** implement that. Use visual emphasis instead.

## 4. The system to build

### 4.1 Every hit creates light

Immediate feedback, already mostly present but needing legibility:

- harp flash
- lane-local ripple
- rider/pedal response
- nearby motes lift
- dawn/groove visibly nudges upward

This is feedback, not transformation.

### 4.2 Every clean phrase casts a Dawnwave

The core transformation grammar:

1. the final/accent note of the phrase visibly triggers the cast
2. a sigil or bloom meter snaps shut/flares
3. a ring overshoots slightly, then settles
4. a wavefront races down the causeway over roughly 1-1.5 seconds
5. props ignite in depth order as the front passes
6. luminous veins/windows remain lit for the rest of the run
7. the sun visibly advances in stepped but eased increments

This is the central cause-and-effect image.

### 4.3 First Light becomes a player-performed cast

The existing sprint system is already close to a proven rhythm-game power mechanic: accurate play charges it and activation doubles points.

Upgrade it rather than inventing a new system:

- reframe sprint as **First Light** or **Dawn Chorus**
- accurate play charges a visible sigil/meter
- at full charge it enters a clear `READY` state
- keyboard activation: Space
- touch activation: tap the sigil/meter
- activation produces a major cast:
  - double points while active
  - intensified wavefront
  - rapid prop/window ignition
  - stronger whale/flock response
  - faster sunrise progress
- if the player never activates it, auto-release it at the finale so casual players still see the payoff

This creates a meaningful decision: use First Light during a dense section or save it for the finale.

Risk control: if manual activation is not working cleanly within the first 90 minutes, cut it and keep automatic activation. Do not let this block the visual transformation.

### 4.4 Dawn is a visible tug-of-war

Dawn is already influenced by progress, awake musicians, groove, and flow. The missing piece is legibility.

Expose it as a petal/ray/sun meter:

- accurate play fills and warms it
- broken phrases visibly dim it
- misses cause a brief dusk relapse/desaturation
- recovery restores warmth
- final dawn amount contributes to the results grade

The aim is not a hard fail state. The aim is visible stakes and recovery.

### 4.5 Musician wakes grant lightweight abilities

Do **not** implement chart-changing Echo lanes or complex chain-note systems. They are too risky in the remaining time.

Use simple modifiers that reuse existing systems:

| Musician | Visual answer | Ability |
|---|---|---|
| Whale | eye opens, bass enters, whale glides past | **Sustain:** first miss in each phrase does not break phrase cleanliness |
| Flock | birds burst into formation | **Tailwind:** First Light charges faster from perfect/great hits |
| Bells/citadel | windows pattern with bells | **Resonance:** Dawnwave persistence and dawn gain are stronger |

Priority order: Whale, then Flock, then Bells only if ahead.

### 4.6 Results become a Dawn Portrait

Results should communicate consequence, not only score:

- percentage of world woken
- clean phrases
- musicians awakened
- grade: Dusk / Dawn / Sunrise / First Light

This creates replay value without adding content breadth.

## 5. World transformation scope

Do not attempt five bespoke biome shader systems.

Correct scope:

- **First Light:** full transformation treatment
- **one contrast biome:** Garden or Neon receives a meaningful material variation
- all other routes: palette/emissive variation only
- Stormbreak can appear in the montage if stable, but receives no new bespoke system

A brilliant hero level plus one contrast beat is stronger than five unfinished variations.

## 6. Emotional beats that matter

Prioritize these five:

1. **First Dawnwave** — ring snap, traveling front, props ignite in order, veins persist.
2. **Whale answer** — eye opens, bass enters, whale glides past or crosses the sun as a silhouette. Do not attempt a full breach.
3. **Dusk relapse and recovery** — misses visibly cost the player light; recovery restores it.
4. **Bird companion** — one bird separates from the flock and perches near the rider/handlebar, reacting on big casts.
5. **Sunrise poster frame** — whale silhouette, flock formation, luminous road, lit citadel, sun elevated.

If the whale answer does not happen within the first 60 seconds of a decent First Light run, move it earlier.

## 7. Human touch plan

Human touch is the main bottleneck for 35+. It is not a final polish task.

Dev C must make hand-authored work central:

1. **Dawn Sigil / bloom meter**
   - hand-drawn or hand-refined in the Rive Editor
   - visible during play
   - states: idle, charging, ready, active, relapse
   - hand-tuned spring/overshoot transitions

2. **Hand-refine routes 4-5**
   - make them visually coherent with the existing hand-drawn first three cards

3. **Title and results motion**
   - small but deliberate hand-keyed reveal/settle transitions

4. **Bird companion beat**
   - simple, small, personality-rich
   - blink/flap/perch reaction is enough

5. **Record the process from minute zero**
   - screen-record all Rive Editor work
   - use it as provenance in the submission video

The hand-made note must be specific and literally true. Example format:

> Designed and keyed the Dawn Sigil and bloom states in the Rive Editor; hand-refined the route cards and results transitions; keyed the bird's perch and flap; hand-tuned the phrase cast timing and relapse/recovery motion.

Do not claim generated or script-built work as hand-authored.

## 8. Five-developer assignments

### Dev A — systems conductor

Owns:

- `core/game.as`
- state/event contract
- activation logic
- deterministic validation states

Deliver:

- cast events with timestamps, not one-frame booleans
- clean phrase count/power
- First Light charge/ready/active state
- whale/flock/bell ability modifiers
- dusk-relapse tuning
- deterministic autopilot modes: perfect, imperfect, recovery demonstration

Do not rewrite the music engine.

### Dev B — Dawnwave and materials

Owns:

- `world/cloudway.wgsl`
- `world/mesh.wgsl`

Deliver:

- traveling wavefront
- persistent luminous veins
- shader support for depth-ordered prop ignition
- dusk relapse/desaturation
- intensified First Light state
- one bespoke contrast biome
- quality scaling for weaker devices

No extra bespoke biome systems.

### Dev C — human authorship

Owns:

- Rive Editor handwork
- process evidence
- human-facing motion sensibility

Deliver:

- Dawn Sigil/bloom meter
- hand-refined route cards/results/title transitions
- bird companion visual/keyed beat
- editor process recordings
- evidence clips/stills for the submission video

Do not pull this person into shader debugging.

### Dev D — choreography and game feel

Owns:

- `world/sky3d.as`
- world choreography and camera direction

Deliver:

- consume cast events
- propagate wake front by depth
- whale eye/glide answer
- flock formation change
- bird attachment behavior
- finale composition
- subtle world-only camera movement
- preserve note-board readability

No camera shake and no lane movement.

### Dev E — integration, device QA, capture, submission

Owns:

- build pipeline
- verification
- capture harness
- real-device QA
- video/copy/submission artifacts

Deliver in parallel from minute zero:

- baseline device test of the current build
- green-build ritual every 45 minutes
- deterministic capture setup
- comparison stills
- device performance checks
- submission copy drafted early
- trailer and social cut planned early
- protected upload buffer

This role is a critical path, not cleanup.

## 9. Ten-hour schedule

### Hour 0:00-0:30 — contract lock

- write the exact state/event contract
- baseline device test the current build
- start recording editor work
- define the six proof frames
- freeze scope

### Hour 0:30-1:30 — proof of causality

Must have:

- first visible wavefront on mock or real phrase state
- visible dawn/bloom meter state
- First Light activation prototype

If manual activation is not promising by 1:30, cut it and keep automatic activation.

### Hour 1:30-3:00 — first transformation

Must have:

- real clean phrase triggers wave
- veins persist
- first props ignite in sequence
- dawn visibly rises
- no note readability regression

### Hour 3:00-4:30 — emotional answer

Must have:

- whale eye opening
- bass entrance aligned with visual wake
- First Light active visual state
- dusk relapse on misses
- visible recovery

### Hour 4:30 — hard kill gate

On a real phone:

- wave visible
- whale answer visible
- dawn meter understandable
- no catastrophic input/audio issue
- acceptable performance

If this fails, immediately cut to the fallback: one hero level, one wave system, whale answer, bird if available, polished video.

### Hour 4:30-6:00 — abilities and finale

- Whale Sustain
- one additional ability if safe
- finale composition
- First Light payoff
- results grade/world-woken percentage

### Hour 6:00-7:00 — polish only

- readability
- contrast
- performance
- effect restraint
- device validation
- no new systems

### Hour 7:00 — feature freeze

After this point: bugs, publish, capture, edit, submit only.

### Hour 7:00-8:30 — evidence production

- publish candidate
- capture clean/imperfect comparison
- capture six proof frames
- record real-device footage if possible
- record/editor process clips
- assemble trailer and social cut

### Hour 8:30-9:15 — submit

- Contra upload
- required social post tagging `@rive_app`
- Realm link check
- copy check

### Hour 9:15-10:00 — emergency buffer only

No planned work here.

## 10. Cut list

Cut in this order:

1. bespoke materials for Stormbreak/Highwater
2. manual First Light activation, if input risk appears
3. Flock/Bells abilities
4. hard or soft Nightfall fail state
5. flock spiral finale formation
6. voiceover, replaced by captions
7. bird companion, only if it threatens the whale/core wave
8. second contrast biome

Do not cut:

- first Dawnwave
- persistent transformation
- whale answer
- visible dawn/bloom meter
- device QA
- process/human-touch evidence
- submission buffer

## 11. Six proof frames

Capture these before judging the work internally:

1. asleep world before input
2. first hit spark
3. first clean-phrase wavefront
4. whale answer
5. mid-run transformed world
6. finale sunrise poster

A cold viewer should be able to answer: "what did the player just cause?"

Also compare start/midpoint/finale side by side. They must be materially different, not merely brighter.

## 12. Submission video shape

Main video target: 90-150 seconds, not raw capture.

Recommended structure:

- 0:00-0:05 — sunrise poster shot/title
- 0:05-0:15 — dark world and logline
- 0:15-0:45 — real gameplay: hit spark, phrase cast, Dawnwave
- 0:45-1:05 — whale answer and bird/companion beat
- 1:05-1:20 — miss, dusk relapse, recovery
- 1:20-1:40 — fast biome montage using the same transformation grammar
- 1:40-2:05 — human process: Rive Editor, handwork, sigil, keying
- 2:05-2:20 — finale and end card

Social post: separate 35s cut, gameplay-forward, tagged `@rive_app`, with the Realm link.

Do not open with tutorial text. Do not use long stretches of identical note tapping.

## 13. What has to be true for 35+

A plausible 35+ distribution is approximately:

- Creative concept: 9/10
- Depth: 8/10
- Human touch: 8/10
- Interactive motion: 5/5
- Execution: 5/5

That requires all of these to survive:

1. visible dawn resource/stakes
2. player-triggered or clearly player-performed major cast
3. persistent world transformation
4. whale answer inside the first minute
5. at least one real ability that changes play
6. strong central hand-authored Rive artifact
7. process evidence in the video
8. real-device performance proof
9. a trailer that shows actual cause-and-effect gameplay

If two or more are missing, the honest expectation is closer to 31-33, not 35+.

## 14. Immediate implementation priority

The first implementation slice should be the systems contract:

- cast sequence/time/power
- clean phrase count/power
- First Light charge/ready/active
- wake sequence/id/time
- dawn relapse signal
- deterministic validation states

Everything visual should consume those events rather than inferring them ad hoc.
