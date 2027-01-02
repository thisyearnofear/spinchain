# Dawn Chorus → top tier: implementation plan (Dec 25 – Jan 1)

> **Historical plan.** For current scope, evidence and next actions see the
> [playable orchestra plan](dawn-chorus/README.md). The schedule below is not
> active.

Owner-facing plan for the last week of the Rive Realm Challenge. Written
2026-12-25 against live data: Rive Realm feed (287 titles), Contra
`#RiveRealmChallenge` topic + guidelines, rive.app/pricing. Companion docs:
`docs/handoffs/lead-to-owner-competition-review.md` (raw field data),
`docs/handoffs/lead-to-owner-submission-review.md` (submission drafts),
`docs/handoffs/lead-to-owner-editor-sprint-2.md` (owner brief #2),
`docs/RIVE-REALM.md` (the living doc).

**Deadline:** 1 Jan 2027, 11:59pm PT (~25 h left as of 2027-01-01 06:45 UTC). **Prizes:** $5k / $3k / $2k.
**Judges:** Mike Sunday (Storytelling, Rive), Chane Hollander (TPM, Netflix),
Ross Plaskow (Creative Technologist, Rive).

---

## Rive Showcase Plan (current — 2027-01-01, ~25 h remaining)

**Decision (2027-01-01):** Do **not** submit the current Sunweaver build as-is
to Contra — it falls short of the visual bar (compare `art/cover/cover.png` to
`docs/dawn-chorus/visual-development/directions.jpg`). Use the remaining window
to rebuild around what **the latest Rive actually excels at**, with a **strict
go/no-go quality gate** before posting to Contra or social (`@rive_app`).

**Why Rive can hit the bar (verified against late-2026 Rive docs & releases):**
The visual craft ceiling is **not** blocked by Rive — the gap is Dawn Chorus's
current architecture (a fullscreen procedural shader in `cloudway.wgsl`, a raw
2.9 MB Meshy rider mesh, and uninstanced baked foliage blobs in
`rive/garden-prototype/`). The latest Rive stack gives us:

| Capability | How we use it | What it replaces |
|---|---|---|
| **Production GPU Canvas (`rive/gpu`)** | Single WGSL pipeline compiled to Metal / Vulkan / D3D / WebGPU / WebGL2 (+25 KB runtime) | Current flat fullscreen-shader-only look |
| **True GPU instancing** (`VertexStepMode.instance` + `drawIndexed(count, instanceCount)`) | Small reusable meshes × per-instance transform/color buffers (**tens of KB**) | Naive baked foliage blobs (`garden-leaves` 9.9 MB + `garden-flowers` 6.7 MB = **21.4 MB with zero audio**) |
| **Compact `.glb` + `rive/jobs` / `rive/shared`** | Blender-sculpted, rigged rider, bike & whale skinned on worker threads straight into `GPUBuffer` (*The Last Light* pattern) | Raw 2.9 MB Meshy rider + capsule shader whale |
| **SIMD `Mat4` + reverse-Z + compressed textures + threaded decode** | Smooth camera sweeps, deeper z-precision, smaller payloads, `context.decodeFile(..., Isolation.threaded)` | Heavy ad-hoc CPU projection & bloated blobs |
| **Rive-native hybrid 2D+3D** | **2D Rive artboards as live 3D textures**, native Editor vector wordmark/cards/medals, **authored State Machine transitions** | Empty 60 s `Live` dummy animation & script-only UI boxes |
| **Optional host networking (post-challenge)** | `RuntimeLoader.setScriptFetch()` (opt-in on `@rive-app/react-webgl2` 4.44.0+ / CLI) + `FileAssetLoader` for self-hosted builds | Realm sandbox limit (no built-in persistence, multiplayer, or voice) |

> **Realm vs. *Eternal Summer* scope boundary:** For a persistent, voice-enabled
> living village (*Eternal Summer* style), **self-host** the `.riv` inside
> SpinChain (or pair with a backend) using `setScriptFetch` + `FileAssetLoader`.
> Rive Realm starts from authored state with `fetch()` off by default — keep
> the challenge entry self-contained and focused on **rendering craft, motion,
> and playable depth**.

### Multi-environment direction (not Garden-only)

Per [`docs/WORLD-SYSTEM.md`](WORLD-SYSTEM.md), SpinChain already defines three
complete worlds — **Cloud Kingdom** (`cloud`, default), **Tron / Neon City**
(`tron` — `neon`, `alpine`, `mars`, `anime`, `rainbow`, `daybreak`, `sunset`),
and **Greenwood** (`woodland`). **Garden** (`docs/dawn-chorus/visual-development/`)
is a **candidate fourth environment**, not a replacement.

**Core Rive showcase hook:** *one* compact instanced 3D renderer + rig swapping
**biome prop kits, palettes, fog, and lighting** seamlessly as you ride —
proving real-time multi-world craft inside a single lightweight `.riv`:

| Environment | Source | Instanced prop kit (tiny meshes, KBs) | Signature light / mood |
|---|---|---|---|
| **Cloud Kingdom** | `WORLD-SYSTEM.md` (`cloud`) | Cloud arches, bell towers, floating rings, lantern motes | Soft dawn apricot / periwinkle sky, warm halo |
| **Neon / Tron City** | `WORLD-SYSTEM.md` (`tron` / `neon`) | Lit towers, ribbon gates, reflections, road pylons | High-contrast night indigo + cyan/amber rim |
| **Greenwood** | `WORLD-SYSTEM.md` (`woodland`) | Canopy arches, trunks, fern cards, sun shafts | Dappled teal-emerald canopy, golden rays |
| **Garden** *(candidate 4th)* | `docs/dawn-chorus/visual-development/` | Arched bridge piers, reed clusters, poppy/flower cards, hanging wisteria | Warm golden-hour pond reflections, layered foreground parallax |

*Constraint:* pick **1–2 hero environments** (e.g., **Cloud Kingdom → Neon** or
**Cloud Kingdom → Garden**) to take to showcase quality in the remaining ~25 h,
rather than shipping four half-finished biomes.

### Time-boxed execution plan (~25 h to Jan 1, 11:59pm PT)

Ordered by **rubric points per hour** (Human Touch 10 · Concept 10 · Depth 10 ·
Motion 5 · Execution/Polish 5):

| Window (PT) | Track | Deliverable | Gate |
|---|---|---|---|
| **Now (0–2 h)** | CLI & Architecture | Confirm latest `rive` CLI (> 1.16.0 if safe; keep `exportFlags="1"` on all script-referenced assets). Commit live Sunweaver state cleanly (excluding the 3 deleted `public/circuits/effort_threshold/` files). Pick the **1–2 showcase biomes** to polish. | `rive . --verify` 0 errors; `node --test tools/*.test.mjs` 21/21; clean git checkpoint |
| **2–9 h** | **3D Asset + Instancing Slice** | Replace capsule shader whale & clunky rider presentation with sculpted/clean low-poly silhouettes (Blender `.glb` or compact procedural rig skinned via `rive/jobs` if available on CLI version). Convert scenery/foliage/neon props to **GPU instancing** (`VertexStepMode.instance`) — **no multi-MB baked foliage blobs**. Add strong framing depth (foreground parallax + curved vanishing cue + cohesive horizon lighting). | `.riv` size stays well under **15 MB** (ideally ≤ 10–12 MB with audio); 60 fps check; visually side-by-side improved vs `art/cover/cover.png` |
| **9–14 h** | **Rive Signature Pass (Motion + Editor)** | Replace the empty 60 s `Live` dummy state machine with **authored State Machine transitions** (title reveal, biome shift, hit/wake/sprint states). Add at least one unmistakable **"only Rive can do this"** showcase moment (e.g., a **live 2D Rive artboard mapped as a 3D texture** on a floating sign/arch/score card, or crisp hand-keyed whale/musician states in the Editor). Update `PROVENANCE.md` truthfully as each piece lands. | Real Editor-authored motion visible in the first 10 s; `PROVENANCE.md` exact |
| **14–18 h** | **Biome Transition + Polish** | Wire live **biome/world switch** across routes (e.g., Cloud → Neon or Cloud → Garden) driven by the same instanced renderer + beat/groove. Tune cover framing (`cover.png`), lighting contrast, and glass-harp legibility. Decide `gamepad` (verify or drop from `rive.yaml`). Confirm ElevenLabs terms & add missing `r2`/`r3` entries to `music/GENERATIONS.md`. | `--publish=realm --check` passes; `autopilot=4` green on shipped routes |
| **18–21 h** | **Go / No-Go Gate + Real-Device Capture** | Publish **one** updated signed build (Free cap reset at 00:00 UTC Dec 31). Test on **iOS Safari + Android Chrome** with sound on (`docs/handoffs/lead-to-owner-device-pass.md`). **Record a 30–60 s real-device video with audio.** Honest check: *does this show what Rive can do and clear your bar?* If **no**, hold the Contra post. | Real-device video + checklist filled; explicit owner "go" |
| **21–24 h** | **Submit (if GO)** | Refresh `docs/handoffs/lead-to-owner-submission-review.md` (fix stale Dec 25 refs, match actual Sunweaver/showcase build & strict handwork note). Post **Contra submission** + **social post tagging `@rive_app`** with Realm link + 30–60 s video. | Submitted ≥ 1 h before Jan 1, 11:59pm PT |

**Pre-submission hygiene checklist (must resolve before posting):**
- [ ] Real-device walkthrough video (30–60 s, with audio) — `build/morning/v2/film/dawn-chorus-review.mp4` is stale and `rive/dawnchorus/build/` is absent locally.
- [ ] `music/GENERATIONS.md` updated for `r2` and `r3` (8 shipped stems currently missing entries) + ElevenLabs commercial-use terms confirmed.
- [ ] `gamepad` either hardware-tested or dropped from `rive.yaml` (`--controls=keyboard,touch`).
- [x] Unrelated deleted ZK files (`public/circuits/effort_threshold/target/...`) excluded from any commit — resolved by PR #142 (`46c24cf`): artefacts moved to `circuits/effort_threshold/artifacts/`, public copy generated + gitignored.
- [ ] No overclaiming in `PROVENANCE.md` or Contra copy — explicitly distinguish hand-made Editor art/motion from agent/scripted 3D/shaders.

---

## Historical: Art production sprint (Dec 26)

**The road is the score.** The rider plays the lead and brings the morning back. Freeze new modes and charts. The Dec 25 plan below is history, not today's release instructions or a forecast. Live: [Sunweaver](https://rive.app/realm/posts/dawn-chorus-yjpg99) published 2026-12-26 02:40 UTC (21,451,613 signed bytes). Release updated the existing title, description and cover. Next: phone QA, then owner review of the Contra entry and film. Preview with `rive .` from `rive/dawnchorus`. Generated evidence under `build/` is local, not checked in.

Study [Burrow](https://github.com/akella/codevember-2026/tree/main/27-burrow) for depth, cloth and ground contact; [Portal](https://github.com/akella/codevember-2026/tree/main/29-portal) for grouped colour, directional strokes and reflected light. No imported artwork or code. Judge identical moments beside `build/light-study/v2/{title,left,hit,f0930,f2459}.png` and `first-light.mp4`, not the older Ember cover. The 12 s film uses scripted input, not a device performance.

Review evidence: `rive/dawnchorus/build/reedglass/` (local captures: play/ls/vt probes, walkthrough stills, `first-light.mp4`, pairs vs `build/light-study/v2/`); `rive/dawnchorus/build/sunweaver/rc/` (release-candidate captures: play/vt/ls/cover probes, tiny 568×320 and tablet 640×480 titles, zero/resume/nohit probes, five-route autopilot dumps 153/187/205/212/221 hits, walkthrough stills, `dawn-chorus-review.mp4` 90 s and `sunweaver.mp4` cut). All captures are scripted `rive . --commands` runs — Rive software EGL rendering with processor audio, not a human or device performance. Title CTA taps at 390x844: Wake 195,703, routes 195,757; 844x390: Wake 422,216.

| Pass | Evidence needed |
|---|---|
| Now: painted materials | Wind follows clouds, broken horizontal reflections follow water, reed strokes move with their bank. No crawling static noise. Keep the whale, cyclist, notes, timing rings and text sharp. Use the existing world pass, no extra full-screen buffers. Reduce scenery first under load. |
| Now: glass and brass instruments | A waiting instrument invites a tap; press depresses it, only a scored stroke or valid practice stroke excites its strings. Keep touch zones and keyboard/gamepad labels; check holds, wrong side and four simultaneous pad positions. |
| Done in Sunweaver: rider and bicycle | The scripted hero/chase rider, bicycle, face and pennant shipped 2026-12-26 — the first pass is scripted, not an owner-keyed whale. Future update: integrate one owner-keyed whale in place of the scripted animal, never both. |
| Next: living banks | Build overlapping foliage with foreground parallax; a hit sends a local wake into it. Check calm, sprint and wrap points for popping. |
| Done in Sunweaver: camera and finale | Hero/chase camera sweep, flower banks, choir staff and cover whale staging shipped 2026-12-26. Future update: phrase-driven scenery moves, never shaking the playable board. |

Palette: navy ink and cream highlights; First Light blue/apricot, Tailwind teal/gold, Stormbreak slate/ember, Highwater deep cyan, First Sun copper. Blue/mint/gold/coral always identify playable lanes, not rewards in the scenery.

For each review: `rive . --verify`, `rive inspect . --summary`, `node --test tools/*.test.mjs`; seed 1 with `--render-audio` for timed input. Review title, waiting and wrong tap, first hit, idle, four lanes, whale and finale in motion. No-input must not play the lead or award a sunrise. Before release: all five routes on the correct clocks, phone timing/audio and sustained frame pacing on iOS and Android, matching cover and fresh footage, accurate provenance, Realm validation, new explicit publish approval. Publishing, spending and posting are separate decisions.

---

## 0. Status (2026-12-25, agent streams)

| Item | State | Evidence |
|---|---|---|
| C1 chords on r2/r3 | **done** | r2 4 chords (bars 8/16/24/28), r3 5 chords (bars 4/12/20/24/28); autopilot r2 187/187 `chords 4/4`, r3 205/205 `chords 5/5`; test asserts per-level chord counts |
| D2 size trim | **done (partial)** | 25,129,772 → 19,330,878 after the audio trim (dropped the 3 unused `*_lead` AudioAssets, re-encoded the 14 shipped streams to 96 kbps); C5 then added two synth mixes → **21,443,932** bytes at `--check`. Rider mesh (2.9 MB) untouched |
| C2 daily ride wired | **done** | `songs.bin` v2 with 90 daily rides (Dec 25 → Mar 24); `rive/os` date; `daily` toggle on the routes screen (bottom row: how to play \| daily \| sync); headless: daily 2026-12-25 → r1 96-note virtuoso, 98/98, `chords 2/2` |
| B2 motion pass | **done** | score pop on hit, timing word spring+fade, SPRINT ×2 badge + ring burst on entry, results score/accuracy count-up, breathing title prompt (captures `build/motion/`) |
| C3 encore | **done (loop variant)** | results row is again \| encore \| levels; encore restarts the same chart keeping score + streak and shows `ENCORE ×N` on the HUD (tempo stays fixed — the audio clock and fallback mix are BPM-bound, so no ×1.06 speed-up). Headless: after one encore score 124,300, streak 160, `encoreLoop` 1 |
| C4 ghost of best run | **done (pace ghost)** | best run's score curve sampled at 32 progress steps per route×level (session-only); HUD shows `BEST <score>` and a live `±delta` under the progress line. Headless: second ride after a 121,500 run shows ghostBest 121500, delta -138 → +200 |
| C5 routes 4–5 | **done (synth mixes)** | `render-mix` key-aware (G minor / C major) + missing-stem fallback; r4/r5 composed, mixes rendered (96k mono, no ElevenLabs spend), `songs.bin` now 5 songs / 15 charts / 90 dailies; `mix4`/`mix5` assets; routes 1–5 with unlock chain, second row of two script cards, haze palettes for 4 (sea-teal) and 5 (gold). Headless: r4 212/212 holds 11, r5 221/221 holds 13. Stems for r4/r5 are not generated (single fallback mix; musicians wake visually). |
| Owner: sprint #2 (one hand-keyed whale to replace the scripted silhouette), Cadet, device pass, voiceover | waiting on owner | `docs/handoffs/lead-to-owner-editor-sprint-2.md` |
| Publish the source | **live 2026-12-25 19:50 UTC** | one update publish landed — file (21,482,237 bytes), description and cover on the existing title; "Your update is live!"; `--list-published=realm`: live. Logs `build/ember/realm-release-{preflight,publish,status}.log` |
| Walkthrough video re-capture | **done** | 90 s review film `build/morning/v2/film/dawn-chorus-review.mp4` (390×844 @30fps, single-pass `--commands --render-audio`, autopilot=4, real audio clock); recipe + `--check` asserts in `tools/walkthrough.mjs` |

**Update after §0 was written — the "wake the sky" + Ember passes (landed in
the Dec 25 19:50 UTC publish):** title CTA + `wakeSky`, earned payoff via new VM props (`finale`
ramps the staged sunrise over the last eight bars, `whaleWake` breaches the
scripted whale over one bar on `awake1`), count-in clicks restored
(`EngineKnobs.introFrames`), "YOU WOKE THE MORNING" results, landscape/label/
cover fixes, new cover `art/cover/cover.png`, and the `GPUBuffer.update`
argument-order fix that finally makes the 3D world draw in captures. The
scripted whale/flock/citadels already animate with play, so sprint #2's whale
is now a human-touch upgrade to a working payoff rather than drawing the first
musician from nothing. Details in `RIVE-REALM.md` top status and
`docs/handoffs/lead-to-owner-submission-review.md`.

Gates after each: `rive . --verify` 0 errors, `node --test tools/*.test.mjs`
21/21, `autopilot=4` unchanged on r1–r3, `--publish=realm --check` passes at
21,443,932 bytes (after C5).

---

## 1. The competition — what "top tier" means

**Field size:** 287 titles in the Realm feed, 166 approved since Dec 15. Median
21 plays; 27 titles have ≥ 250 plays; median average play 56 s.
**Ours today:** 4 plays, 45 s total, 11 s avg — 267th of 287.

**The entries we are measured against** (Contra recent + Realm top):

| Entry | What it is | Why it is top tier |
|---|---|---|
| **The Last Light** (Ayush Shukla) | cinematic story game | own 3D renderer in AnimaScript + WGSL, 1M+ vertices, ~300 lights, 54-person crowd, Blender-rigged/skinned/animated cast, **voiced cutscenes**, mixed score |
| **Twelve Blades** (Ayush Shukla) | 3D samurai fighter | 12 samurai, 4 arenas, ink-painting look, 3D in Rive |
| **PAWS ATV Snow Madness** (Ani Plankova) | 3D ATV race | 4 levels, WGSL, 360 spins + nitro |
| **Gritwick** (Arts Coder) | climbing game | five-part mountain, drag both hands |
| **Last Train Home** (종혁 임) | interactive story | characters, scenery, motion made in the editor |
| **Rude Table** (Anderton Medeiros) | table tennis | living, cheating, trash-talking opponent |
| **The World of Elias: The Yard** (Jeffry Miguel) | 3D anime world | playable 3D world, rain-soaked court |
| **Magic Alley** (lance_snider) | hidden object | **drawn entirely by hand** — 1,435 plays |
| **Dead End Drive** (Guido Rosso + JC) | zombie road shooter | "characters rigged and animated by JC in the Rive Editor, everything else CLI" — 3,481 plays, the human-touch poster child |
| **Bakuon Rush** (Jerry Liu) | arcade rhythm game | 1,054 plays — our direct genre neighbour |
| **GUMMY DROPS** (Ross Plaskow — a judge) | puzzle | 50 levels, 857 plays, 271 s avg |
| **Realm Buster / DRIVE / GHOUL TABLE / The Last Dockwalker** | games | 1.3k–2.7k plays, deep content, polish |

**Rubric (40 pts, from the Contra guidelines):** creative concept and vision
10 · depth of experience 10 · human touch 10 · interactive motion design 5 ·
execution and polish 5. The guidelines on human touch, verbatim: *"If you use
agents or the Rive CLI, don't stop there. Take your project further in the Rive
Editor and bring your own art, style, and motion sensibility to make it
uniquely yours."*

**Submission requirements:** submit to Rive Realm ✓, short description, a
video, note what you created/refined by hand in the Rive Editor, share the
invite link; **and post the submission on social tagging @rive_app** with a
30 s+ walkthrough video.

**What we cannot match:** a voiced 3D story with a Blender cast. **What we can
match or beat:** a distinct mechanic, a hand-drawn living sky, authored motion,
more depth and a cleaner build.

---

## 2. Ratings: where we are vs where we are going

| Criterion (max) | Now | Target | How the delta is earned |
|---|---|---|---|
| Creative concept & vision (10) | 5–6 | **7** | keep the hook ("the road is the score; every stroke plays the lead"), add the narrative + voiceover, show the "floor is a ride, not silence" principle in the video |
| Depth of experience (10) | 5–6 | **8–9** | chords on all routes; daily ride wired; encore (endless); ghost of best run; routes 4–5 with our own synth audio (15 charts, 5 songs) |
| Human touch (10) | 4 | **8** | hand-drawn sky musicians (Whale, Flock, Ringers, Moths) that wake with the phrase; hand-keyed title reveal; optional hand-drawn rider (replaces the Meshy mesh) |
| Interactive motion design (5) | 3 | **4–5** | authored title animation on the state machine (not a dummy); scripted motion pass (hit pop, lane flash, chord glow, wake, sprint, results choreography) |
| Execution & polish (5) | 3–4 | **5** | Cadet (no splash), size trim 25 MB → ~12–14 MB, device pass, locked-route contrast, rider mesh fix |
| **Total (40)** | **~21–24** | **~31–34** | |

Reference points: frontrunners ~32–39; the field median is ~15–18 by the same
lens. **Target = a credible top-3 conversation, not favourite.**

---

## 3. Workstreams

Each stream owns its files (§5 of `docs/RIVE-REALM.md`); cross-stream edits go
through a handoff note. Gates are the same for every stream: `rive . --verify`
0 errors, `node --test tools/*.test.mjs` all pass, `autopilot=4` on route 1
unchanged (153/153, 122/122, 100/100, `chords 4/4`), captures in `build/`.

### A. Human touch — owner (editor), 2 × 90 min — **biggest lever**

Brief: `docs/handoffs/lead-to-owner-editor-sprint-2.md` — **narrowed after the
wake-the-sky pass to one hand-keyed `Whale`** (the scripted shader whale is
already in the world; the editor whale replaces it). A2/A3 remain stretch.

| Item | What | Effort |
|---|---|---|
| A1 `Whale` (bass) | 384×384 transparent, asleep + playing states — replaces the scripted shader silhouette, driven by `awake1`/`whaleWake`/`finale` | 45 min |
| A2 `Flock` (perc) | 384×384, roosting + wings-up, driven by `awake0` | 45 min |
| A3 `Ringers` (melody) + `Moths` (chords) | 384×384, asleep + playing | 60–90 min |
| A4 *stretch* hand-keyed title reveal | wordmark/sun/flourish draw-on ~2–3 s on the main artboard | 60 min |
| A5 *stretch* hand-drawn rider | 512×512, ride/sprint/celebrate; replaces the 2.9 MB Meshy mesh | 90 min |

Lands via the Lead: merge groups into `scene.rml` (Art id range, same binding
pattern as `ArtTitle`/`ArtCards`/`ArtMedals`), draw into the sky in
`world/sky3d.as` driven by `awake0..awake5` + `beatPhase`.

Why first (as written Dec 25): the game *promised* "each clean phrase wakes
another musician in the sky" and no musician was drawn anywhere. Post-pass the
musicians **are** present as scripted shader work — the whale sleeps, breaches
on `whaleWake` and rides the `finale` sunrise — so the remaining gap is
hand-drawn, hand-keyed craft, not a missing musician.

### B. Interactive motion design — agent + owner

| Item | Files | Effort |
|---|---|---|
| B1 bind the authored title animation (owner A4) to the state machine, replacing the dummy 60 s `Live` | `scene.rml` | 1 h |
| B2 hit feedback: ring pop/scale, lane flash, chord-link glow | `ui/ui.as`, `world/world3d.as` | 2 h |
| B3 musician wake: scale/fade + beat bob as `awake` crosses 0.5 | `world/sky3d.as` | 2 h |
| B4 sprint transition, results choreography, pause dim, screen-transition easing | `ui/ui.as`, `world/world3d.as` | 2–3 h |

### C. Depth — agent

Ordered by value ÷ effort; stop at the cut line (see §5).

| Item | What | Effort | Notes |
|---|---|---|---|
| C1 chords on r2/r3 | add `A+B` tokens to the scores, rebuild `songs.bin`, extend the chord test | 30 min | notation exists; `tools/compose.mjs` |
| C2 daily ride wired | `songs.bin` v2 with precomputed days, `rive/os` date at runtime (proven), route-select entry | 3–4 h | `tools/daily.mjs` done; needs `core/songpack.as` + `core/game.as` + `ui/ui.as` |
| C3 encore | endless mode: loop the chart, tempo ×1.06 per loop, score chase; results → encore | 3 h | `core/game.as`, `ui/ui.as` |
| C4 ghost of best run | record the session best hit sequence per route/level, replay it as a ghost lead | 3 h | session-only (no persistence in Realm) |
| C5 routes 4–5, our own audio | key-aware synth roots in `tools/render-mix.mjs` (no ElevenLabs spend), render r4/r5 mixes, add to `songs.bin`, palettes/weather for routes 4–5, route-select cards | 1–2 days | also removes the ElevenLabs licensing question |

### D. Polish — agent + owner

| Item | What | Effort | Owner |
|---|---|---|---|
| D1 Cadet plan ($9/seat/mo) | no splash screen, 500 publishes/month (see §4 budget), royalty qualification | 5 min | **owner** |
| D2 size trim | audio re-encode (17 streams), drop/decimate the 2.9 MB rider mesh (or A5 replaces it), target ~12–14 MB | 2–3 h | agent |
| D3 device pass | iOS Safari + Android Chrome, sound on (`docs/handoffs/lead-to-owner-device-pass.md`) | 30 min | **owner** |
| D4 contrast/polish | locked route rows, any device-pass findings | 1–2 h | agent |

### E. Concept, voiceover and submission — Lead + owner

| Item | What | Effort | Owner |
|---|---|---|---|
| E1 voiceover | 45–60 s over the walkthrough (the guidelines list it explicitly) | 20 min | **owner** |
| E2 tight cut | 45–60 s captioned cut: title → routes → ride highlight (chords, sprint, dawn) → results | 1 h | agent |
| E3 narrative | description + "how it was made" (agents + CLI, then taken further by hand in the editor) | 30 min | agent |
| E4 post | Contra submission + social post tagging @rive_app | 10 min | **owner** |
| E5 plays | post the Realm link in the Rive community/Realm feed; invite friends (250 players / 10 h for royalties) | ongoing | all |

---

## 4. Publish budget (must be planned around)

The workspace `dawn-chorus-playtest` (1755191) is on **Free: 50 pushes +
publishes per month, resetting on the 1st UTC** (= Dec 31 16:00 PT). Three
publishes were used on Dec 25 (first broken build, `exportFlags` fix, title
rename); older notes had the workspace at 47/50 before that, so **the allowance
may be at 0 until Dec 31 16:00 PT**.

Consequences:

- **D1 (Cadet, $9/seat/mo) is not only polish — it raises the cap to 500
  publishes/month and removes the splash screen.** Do it before the next
  publish attempt. (Pricing card marks royalty qualification "coming soon";
  the monetization page lists "Cadet plan or above" as a requirement — verify
  after upgrading.)
- If Cadet is not taken, the next publish may be refused (exit 9) until
  Dec 31 16:00 PT, leaving an 8-hour window before the Jan 1 23:59 PT deadline.
  Everything must be finished and verified **before** that window.
- Every signed build costs one publish; do not publish intermediate states.
  Target **one** update publish with all of A–D, then the submission post.

---

## 5. Schedule and gates

| Day | Owner | Agents | Gate |
|---|---|---|---|
| **Dec 25 (today)** | Cadet decision (D1); open sprint #2 (A1, A2) | C1 chords r2/r3; B2 motion pass start; D2 size trim; C2 daily wiring start | verify 0 errors; tests green; autopilot unchanged |
| **Dec 26** | A3 Ringers/Moths; A4 title reveal if time | C2 daily wiring; C3 encore | daily chart byte-identical; encore headless run |
| **Dec 27** | finish A; A5 rider if time | integrate musicians into `sky3d` (B3); C4 ghost | wake captures at 390×844; verify |
| **Dec 28** | **D3 device pass** | fix findings; C5 routes 4–5 if on track | device checklist filled; `--publish=realm --check` passes |
| **Dec 29** | E1 voiceover | E2 tight cut; E3 narrative; final captures | walkthrough ≤ 60 s, audio in sync |
| **Dec 30** | E4 post Contra + social (@rive_app) | E5 play drive | submission + social live |
| **Dec 31** | — | buffer; publish window opens 16:00 PT if Cadet not taken | — |
| **Jan 1** | deadline 11:59pm PT | — | — |

**Cut order if behind:** C5 routes 4–5 → C4 ghost → C3 encore → A5 rider →
A4 title reveal → C2 daily. **Never cut:** A1–A3 musicians, D1 Cadet, D2 size
trim, D3 device pass, E1 voiceover, E4 post (social post is a submission
requirement).

**Publish plan:** one `rive . --publish=realm` update after the last merge,
with a fresh `--publish=realm --check` immediately before it.

---

## 6. Risks

| Risk | Mitigation |
|---|---|
| Publish allowance exhausted (see §4) | Cadet first; otherwise hold all work ready for the Dec 31 16:00 PT window |
| Owner editor time is the bottleneck | briefs are scoped to 2 × 90 min; Whale + Flock alone move human touch 4 → ~6 |
| Daily wiring touches `songs.bin` format | version bump (v2) + round-trip test; cut C2 if it destabilises the pack |
| Routes 4–5 need palettes/weather + audio | they are last in the cut order; scores/charts already pass the checker |
| Size trim changes audio | re-encode only (same duration/levels); re-verify + re-capture; keep the originals in `build/` |
| ElevenLabs licence on royalty-earning title | Owner confirmed paid-plan generation + Indie Game status on 2027-01-01; assessed low contractual risk. Monitor revenue thresholds; no standalone stem/soundtrack distribution (see `rive/dawnchorus/music/GENERATIONS.md`) |
| Overclaiming human touch | `PROVENANCE.md` is the source of truth; the submission note lists exactly what was made in the editor |

---

## 7. What we deliberately will not do

- A voiced cinematic story or a Blender character pipeline (The Last Light's
  weight class) — not reachable in 6 days and not our concept.
- A full 2D rig replacement for the rider (A5 is a stretch, not a plan).
- Rewriting the Rive file's architecture (state machine stays script-driven
  except the title reveal).

---

## 8. Definition of done

- `rive . --verify` 0 errors; `node --test tools/*.test.mjs` all pass;
  `autopilot=4` 153/153, 122/122, 100/100, `chords 4/4`.
- Captures: title, routes, ride (musicians awake), results at 390 × 844; wide
  1600 × 700; landscape 844 × 390.
- `--publish=realm --check` passes; one signed update published; `rive
  --list-published=realm` shows `SpinChain - Dawn Chorus live`.
- Device pass filled in; walkthrough ≤ 60 s with audio; Contra submission and
  social post (tagging @rive_app) live; `PROVENANCE.md` owner row(s) written.
