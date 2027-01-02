# Review pack: Contra submission + social post (SpinChain - Dawn Chorus)

> **Archived draft.** Use the
> [current submission package](dawn-chorus-submission-package.md) for review.

**For the owner to review before posting.** Nothing here has been posted to
Contra or social.

> **Update 2027-01-01 16:35 UTC — Dev E rescue pack:** the 35+ rescue adds
> First Light (charged/READY/cast), persistent Dawnwaves, whale/flock/bells
> abilities, dusk relapse/recovery and the results Dawn Portrait. Refreshed
> draft copy, proof evidence, device checklist and trailer/social plan are in
> [`dawn-chorus-dev-e-runbook.md`](dawn-chorus-dev-e-runbook.md). The copy in
> this file is superseded on mechanics. The live Realm link still serves the
> earlier rebuild (`747b1f5`), not the rescue candidate; nothing has been
> published or posted.

> **Rebuild pack ready (2027-01-01, commits `bbafeb7` → `8c6e4bc` → `8aeb790` → `b54807a` (P4) → `4a59113` (Cloud Kingdom vapour) → `912a71d` / `adc8dfa` (cover refreshes) → `15a793b` (windborne motes + pedal/whale readability) → `e70e0b3` (Stormbreak split) → `098df89` (pre-audio route reload + fallback film audio)):**
> The local/Daytona source is now **13.3 MB** (`13,314,051` bytes reported by
> `--verify` at `098df89`, **−8.1 MB** vs live Sunweaver) and upgrades the world to instanced **Blender 3.4.1** 3D
> biome kits (**Cloud Kingdom**, cyan **Tailwind** neon, violet **Stormbreak** neon, and **Garden**), a sculpted
> 3D constellation sky whale, an analytical 2-bone IK Keeper cyclist
> (`keeper.cwm`, 129.6 KB replacing the 2.86 MB Meshy rider), dense windborne
> seed/pollen instancing, and a real multi-state Rive State Machine
> (`TitleIntro` → `TitleBreathe` ↔ `Playing`).
> **Published to Realm on 2027-01-01** (14:41 UTC) from commit `747b1f5`, so
> the live URL now serves the rebuilt title (publish build `12,902,740` bytes,
> `--verify` `13,314,051` bytes, 0 errors; controls `keyboard, touch`).

## 1. The thing being submitted

| | |
|---|---|
| Live title | **SpinChain - Dawn Chorus** — https://rive.app/realm/posts/dawn-chorus-yjpg99 *(live — rebuilt title published 2027-01-01 from `747b1f5`)* |
| Title id | `dawn-chorus-yjpg99` (`rive.yaml` → `realm.titleId`) |
| Status | **published** — live serves rebuild `747b1f5`; device pass and Contra/social posts remain (§6) |
| Build size | **13.3 MB** (`13,314,051` bytes reported by `--verify` at `098df89`; `13,287,090` at P4 `b54807a` — down from 21.9 MB Sunweaver via IK `keeper.cwm` + 64k/56k audio) |
| Category / controls | game · keyboard, touch |
| Cover | `rive/dawnchorus/art/cover/cover.png` (1024×1024 — hand-drawn wordmark over Cloud Kingdom bell arches, sculpted 3D sky whale, IK Keeper cyclist, and bell-sun) |
| Showcase film | `rive/dawnchorus/build/showcase-final/dawn-chorus-showcase.mp4` (58.10 s · 390×844 · 30 fps · H.264 + AAC, headless Daytona capture across Cloud → cyan/violet Neon → Garden with game audio — **replace/supplement with real-device capture after the device pass**) |
| Challenge | Rive Realm Challenge — deadline 1 Jan 2027, 11:59pm PT |

**One-line pitch (draft):** "The sun has forgotten how to rise. Ride across
Cloud Kingdom, Neon City and Garden sanctuaries, tap the glass harps to play
the melody, and wake the sky whale."

**What the player gets:** five routes (First Light, Tailwind, Stormbreak,
Highwater, First Sun) × three levels (cruise, rhythm, virtuoso) across three
distinct instanced 3D biomes; player-led two-stroke start (blue → gold glass
harps); holds with tail bonuses; two-lane chords on routes 1–3 (both lanes
within 60 ms); four-zone touch play for virtuoso; groove driving dawn, sky,
road reflections and speed; daily ride (90 days), encore, best-run ghost;
results with three hand-drawn medals.

## 2. Handwork note (from `PROVENANCE.md` — read this before writing any claim)

**Made by hand in the Rive Editor (the owner, 2026-12-25):**
the **Dawn Chorus wordmark** (custom letterforms, rising sun, gold flourish),
**three route cards** (First Light — sunrise and hills; Tailwind — wind curls;
Stormbreak — clouds and lightning) and **three medal icons** (pennant, diamond
sparkle, musical notes). 82 vector shapes in seven top-level groups, drawn on a
390 × 844 transparent artboard in Rive file `2821712` (workspace
`dawn-chorus-playtest`), merged into `scene.rml` as the `ArtTitle` / `ArtCards`
/ `ArtMedals` groups and wired to the view model.

**Made by agents / code (not in the editor):**
everything else on screen — the **Blender 3.4.1** procedural CWM2 3D assets
(`neon-tower`, `neon-gate`, `cloud-arch`, `garden-arch`, `garden-tree`,
`whale`, and the 8-frame 2-bone IK `keeper` cyclist); the baked instrument
bicycle (`tools/bake-cycle.mjs`); the GPU instanced renderer and WGSL shaders
(`world/*.as`, `world/*.wgsl`); the script-authored RML State Machine
(`TitleIntro` → `TitleBreathe` ↔ `Playing` on `ArtTitle` children); the HUD,
glass harps and results layout (`ui/ui.as`); the songs (Eleven Music
`music_v2_5` stems for r1–r3 logged in `music/GENERATIONS.md` + synth mixes
for r4–r5 via `tools/render-mix.mjs`); the chart compiler/checker and daily
generator; the cover capture and showcase video.

**Third-party:** Inter (SIL OFL 1.1), `@rive-app/webgl2` 2.57.1 (MIT),
`coi-serviceworker` 0.1.7 (MIT).

**Say plainly:** the hand-drawn Rive Editor art is the wordmark, three route
cards, and three medals. The State Machine keyframes, 3D biomes, sky whale, and
IK cyclist were authored via code/scripts and headless Blender. Do not claim
hand-keyed character animation.

## 3. Walkthrough video (30 s+ requirement)

**File:** `rive/dawnchorus/build/showcase-final/dawn-chorus-showcase.mp4`
**58.10 s · 390×844 · 30 fps · 27,537,941 bytes · H.264 + AAC · 48 kHz stereo**.
Measured audio: **−16.0 LUFS integrated**, **−1.8 dBFS true peak**.

Shot order: title/wordmark and **Wake the sky** → blue-then-gold practice →
First Light first strokes → cyan **Tailwind** neon → violet **Stormbreak**
neon → **Highwater** garden daylight → **First Sun** garden sunset → First
Light flock/whale awake → finale sunrise and results (**“You woke the
morning”**) → route/level epilogue. The five-route contact sheets were
visually inspected: Tailwind and Stormbreak now read as distinct cyan vs
violet neon routes, while Highwater and First Sun share the garden geometry
under distinct dawn/sunset grading.

How it was made: headless Daytona captures of the final source (`098df89`)
with `autopilot=4`, assembled frame-accurately with ffmpeg. The route-1 master
run reaches results with **score 67,050, medals 7, `finale=1`,
`whaleWake=1`, `stalls=0`**. The biome segment end states confirm the correct
route chart underneath each skin: Tailwind `songTicks=297.9 / score=2,750 /
clockState=1`; Stormbreak `336.9 / 5,050 / 1`; Highwater `359.3 / 3,200 / 2`;
First Sun `378.6 / 3,600 / 2`.

Audio honesty: routes 1–3 use captured audio-processor output. Routes 4–5 use
the game's fallback `Audio.play` path, which Rive's headless `--render-audio`
cannot record; their film audio is reconstructed by
`tools/render-fallback-performance.mjs` from the same shipped backing mix,
bell synthesis, chart notes, and timing the runtime uses. It is representative
game audio, not a bit-exact device capture. The whole film is a scripted
autopilot capture, **not a human performance or real-device recording**; it
has no voiceover. A real-device clip remains the strongest supplement if time
allows.

## 4. Contra submission post (draft)

**Title:** SpinChain - Dawn Chorus — a rhythm ride you play as an instrument

**Short description (one or two lines):**
The sun has forgotten how to rise. Ride to the beat, wake the sky whale and
bring the morning back.

**Long description:**

The sun has forgotten how to rise. Ride the cloud road and wake the orchestra
that brings back the morning. SpinChain - Dawn Chorus is a small rhythm game
built for the Rive Realm Challenge — a standalone experiment that grew out of
SpinChain. **Wake the sky** opens a short two-note practice — blue, then gold —
and the second stroke puts you on the road; notes travel toward your lantern
ring. On First Light with the live audio engine, your strokes play the melody.
Even if you miss, the ride continues. Keep the beat and the flock joins in,
the whale wakes and the sky turns gold. Bring the whole chorus together to
wake the morning.

Five routes (First Light, Tailwind, Stormbreak, Highwater, First Sun) × three levels. Cruise keeps
the pulse, Rhythm plays the rhythm, Virtuoso plays the lead as written across
four lanes — on a phone those four lanes are four thumb targets, on desktop
they are keys. Holds pay a tail bonus if you keep the lane held;
routes 1–3 carry two-lane chords that only count when both lanes land within
60 ms. Perfects charge a sprint: four
seconds standing on the pedals, doubled points, the whole road lit.

It is built as a single Rive file: AnimaScript scripts drive the clock, the
judging, the synthesised lead, the HUD and a GPU Canvas 3D world (WGSL), with
compact Blender-generated meshes instanced across Cloud Kingdom, Neon City and
the Garden sanctuaries, and the songs compiled into one binary blob. The
whale's swim, the bird flock, the cyclist's pedal stroke and the title reveal
are driven by the run and State Machine data, not hand-keyed animation. The
wordmark, three route cards and three medal icons were drawn by hand in the
Rive Editor; everything else — the world, the rider and bike meshes, the HUD,
the music and the charts — was made by agent streams with the Rive CLI.

**Links:**
- Play: https://rive.app/realm/posts/dawn-chorus-yjpg99 *(live, rebuilt title published 2027-01-01)*
- Walkthrough: `rive/dawnchorus/build/showcase-final/dawn-chorus-showcase.mp4` (add a real-device clip after the device pass)
- Cover: `rive/dawnchorus/art/cover/cover.png`

**What to be honest about (if asked):**
Free-plan Rive splash screen on the title; **13.3 MB** first load (down from
21.9 MB Sunweaver — full stems + fallback mixes for 5 routes); sound required;
the hand-drawn Rive Editor art is the wordmark, 3 route cards, and 3 medals —
the 3D biomes, sky whale, IK Keeper cyclist, and State Machine keyframes are
script/Blender-authored; the showcase video is a headless autopilot capture,
not a human performance or device recording; routes 4–5 film audio is an
exact-source reconstruction of the fallback mix + bell performance because
headless captures cannot record `Audio.play`.

## 5. Social post (draft)

**X / Twitter (single post, draft):**

> The sun has forgotten how to rise. Tap the glass harps to play the melody
> across Cloud Kingdom, Neon City and Garden sanctuaries — SpinChain - Dawn
> Chorus, a 13 MB multi-biome 3D rhythm game built on Rive's GPU Canvas +
> instanced Blender assets + State Machine. https://rive.app/realm/posts/dawn-chorus-yjpg99 @rive_app #RiveRealm

**Thread version (optional, three posts):**
1. The pitch + link (above).
2. "A short blue-then-gold practice puts you on the road. Every hit adds to
   the effort that lifts the dawn — the constellation whale swims awake, the
   flock gathers, and a full-chorus finish is what wakes the morning. Five
   routes × three levels; two-lane chords on routes 1–3."
3. "Made with the Rive CLI: AnimaScript for the clock, judging, synth lead and
   HUD; GPU Canvas/WGSL with instanced Blender biome meshes; hand-drawn
   wordmark, route cards and medals in the Rive Editor. Walkthrough: <video> @rive_app #RiveRealm"

**Alt text for the video:** "A phone-shaped screen shows a rhythm game on a
cloud road at dawn: notes fall toward a glowing ring, a whale breaches above
the horizon as the sky brightens with the score, and a results screen ends
with three hand-drawn medals under 'You woke the morning'."

**Other channels:** same copy works on Bluesky/LinkedIn — drop the @handle if
the platform doesn't resolve it, keep the link first. **Nothing here has been
posted** — these are drafts for review; the challenge requires tagging
@rive_app and linking the Realm post, and the device-pass caveat
in §6 still stands before anything goes public.

## 6. Before you post — the open items

- [ ] **Device pass on the live title** (iOS Safari + Android Chrome, sound on;
      `docs/handoffs/lead-to-owner-device-pass.md`). Nothing about touch
      Virtuoso, chords or sound is device-proven yet — the video is headless.
- [x] **Gamepad claim:** dropped from `rive.yaml` `realm.controls` (never
      device-tested) — now `keyboard, touch`; published to the live listing
      on 2027-01-01.
- [x] **ElevenLabs licence:** owner confirmed on 2027-01-01 that the r1–r3
      stems were generated on a paid ElevenLabs plan and that the title meets
      the Music Terms' Indie Game revenue thresholds. Assessed as permitted /
      low contractual risk for the current indie game and promotional use;
      monitor the thresholds and do not release the raw stems or a standalone
      streaming soundtrack as a music product. See `rive/dawnchorus/music/GENERATIONS.md`.
- [x] **Name collision:** the Realm title is now **SpinChain - Dawn Chorus**
      (renamed 2026-12-25, same link and title id) — distinct from the itch.io
      visual novel of the same short name. Keep the prefix in posts and listings.
- [ ] Read the Contra copy once for voice and claims (§2 is the honesty
      guardrail).
- [ ] Post the Contra submission, then the social post (tagging @rive_app).
