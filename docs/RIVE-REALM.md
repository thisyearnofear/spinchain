# Rive Realm Challenge — Dawn Chorus

**Start here: [Dawn Chorus — playable orchestra](dawn-chorus/README.md).**
That page owns current direction and priorities. This file records release
history, challenge rules and earlier decisions. The January showcase notes
below are dated snapshots, not the current work queue.

> **2027-01-01 strategic update (owner decision — ~25 h to deadline):** The
> owner judged the live Sunweaver build below the target bar and is **holding
> back the Contra submission** pending a focused showcase push built on the
> **latest Rive capabilities** (production GPU Canvas, true GPU instancing via
> `VertexStepMode.instance`, compact Blender `.glb` + multithreaded `rive/jobs`
> skinning, SIMD `Mat4`, authored State Machine motion, and live 2D Rive
> artboards as 3D textures). The showcase is **multi-environment** — matching
> SpinChain's existing worlds in [`WORLD-SYSTEM.md`](WORLD-SYSTEM.md) (**Cloud
> Kingdom**, **Tron / Neon City**, **Greenwood**), with **Garden** as a
> candidate fourth biome rather than the sole target. See the [current
> plan](dawn-chorus/README.md) and the historical go/no-go gate in
> [`RIVE-REALM-TOP-TIER-PLAN.md`](RIVE-REALM-TOP-TIER-PLAN.md#rive-showcase-plan-current--2027-01-01-25-h-remaining).
>
> **2027-01-01 post-publish status:** the showcase rebuild is committed locally
> through `098df89` on `rive-realm-dawn-chorus` (plus docs-only commits) and was
> **published to Realm at 14:41 UTC from `747b1f5`**; `build/` evidence is
> present locally again; `music/GENERATIONS.md` documents `r1`–`r3`; and the
> submission pack copy has been corrected for the two-stroke practice start,
> keyboard/touch controls, current biomes, and final build size. The owner has
> confirmed the ElevenLabs paid-plan and Indie Game facts, so stem licensing is
> assessed as low contractual risk rather than an open blocker. The 3 ZK circuit
> files that had been deleted locally under `public/circuits/effort_threshold/`
> were restored here and then relocated to `circuits/effort_threshold/artifacts/`
> with a generated, gitignored public copy (merged PR #142, `46c24cf`).
> Remaining blockers are owner-only: real-device QA
> with sound on, final copy review, and the Contra/social posting decision.

**[The rebuilt title is live](https://rive.app/realm/posts/dawn-chorus-yjpg99)**
(2027-01-01 14:41 UTC, published from `747b1f5`; publish build 12,902,740
bytes, `--verify` 13,314,051 bytes, controls `keyboard, touch`). It replaces
the Sunweaver build with the instanced multi-biome world, IK Keeper cyclist,
sculpted whale, windborne motes, refreshed cover, and final audio/visual
passes. iOS and Android performance and audio still need real-device testing.
No Contra or social post.

**Historical Sunweaver publish** (2026-12-26 02:40 UTC). Signed build
21,451,613 bytes, file + description + cover. It replaced Ember and included
the player-led start, backing-only mixes, glass harps, Tideglass world, new
bicycle, score scarf and whale finale. Logs:
`rive/dawnchorus/build/sunweaver/rc/realm-{preflight,publish,status}.log`.
[Showcase plan and go/no-go gate](RIVE-REALM-TOP-TIER-PLAN.md#rive-showcase-plan-current--2027-01-01-25-h-remaining).

---

**Archive — Dec 25 session notes (dated history, not current status):**

**Status update 2026-12-25 (submitted):** **SpinChain - Dawn Chorus is live on
Rive Realm** — https://rive.app/realm/posts/dawn-chorus-yjpg99 (title id
`dawn-chorus-yjpg99`, recorded as `realm.titleId` in `rive.yaml`;
`rive --list-published=realm`: `live`). The signed build is 25,129,772 bytes
and carries the audio stems, fallback mixes, `songs.bin`, meshes, font and the
owner's hand-drawn art. The title screen shows a tracked **SPINCHAIN** eyebrow
above the hand-drawn wordmark; the Realm title is `SpinChain - Dawn Chorus`
(renamed from `Dawn Chorus` on 2026-12-25, same link and title id).

- **Three publishes used** (of the workspace's 50/month): the first went out at
  573 KB **without any audio or the songs blob** — CLI 1.16.0 leaves out assets
  that only scripts reference unless they carry `exportFlags="1"` (the Dec 13
  build was made with 1.14.1, which shipped them). The 28 script-referenced
  assets (17 audio, 10 blob, 1 font) are now flagged; the update went live at
  once ("Your update is live!") and the artifact now has 19 audio streams and
  the `DSC1` song pack. See §9.
- **Owner pass landed:** the editor-sprint artwork (Rive file `2821712`: Dawn
  Chorus wordmark, three route cards, three medal icons — 82 vector shapes in
  seven groups) is merged into `scene.rml` as `ArtTitle` / `ArtCards` /
  `ArtMedals` and wired to the view model; title, route-select and results now
  show hand-drawn art, and the cover was re-rendered with the wordmark.
  `PROVENANCE.md` carries the owner row.
- **Site build / links:** the Realm title is the only live URL. The static
  harness in `rive/dawnchorus/site/web/` (same Dec 25 signed build, webgl2
  runtime + coi-serviceworker) is kept as the reference for a first-party host,
  not deployed. The SpinChain nav (rider mode) has a **Dawn Chorus** item that
  opens the Realm title in a new tab (`DAWN_CHORUS_URL` in `app/config.ts`);
  Rive sends `X-Frame-Options: DENY`, so it cannot be an iframe.
- **Gates before publishing:** `rive . --verify` 0 errors; `node --test
  tools/*.test.mjs` 21/21; `autopilot=4` on route 1: virtuoso 153/153
  `chords 4/4`, rhythm 122/122, cruise 100/100; `--publish=realm --check`
  passes. Evidence in `rive/dawnchorus/build/`.
- **Left to the owner:** review the refreshed submission pack
  (`docs/handoffs/lead-to-owner-submission-review.md`: handwork note, 90 s
  walkthrough film `build/morning/v2/film/dawn-chorus-review.mp4`, Contra post
  draft, social post draft), do the real-device pass on the live title
  (`docs/handoffs/lead-to-owner-device-pass.md`), then post.

**Live — 2026-12-25 19:50 UTC.** [SpinChain - Dawn Chorus](https://rive.app/realm/posts/dawn-chorus-yjpg99) now serves the five-route Ember update. Rive signed three scripts and accepted the file (21,482,237 bytes), description and cover on the existing title. The Free-plan splash remains. CLI status: live. See `rive/dawnchorus/build/ember/realm-release-{preflight,publish,status}.log`. Next: real-device sound and controls, fresh video, Contra and social review.

**Ember pass detail (pre-release):** whale reshape,
collar cape + rider/helmet shading, stream-end signalling (headless stalls
30 → 0), approved cover promoted to `art/cover/cover.png` (1,328,050 bytes),
new realm description. Checks at release: `rive . --verify` 0 errors, tests
21/21, five-route autopilot regression 153/187/205/212/221 all 0 stalls
(r4–r5 on the fallback clock), `--publish=realm --check` 21,472,888 bytes.
The 90 s film remains the older v2 capture — a hardware recording is still
owed. Highlights of the earlier Dec 25 "wake the sky" pass: title CTA (`Wake the sky` →
route 1 ride, `Choose route` → routes; Enter/Space/gamepad-south work);
earned payoff — `finale` prop ramps the sunrise over the last eight bars,
`whaleWake` breaches the whale over one bar on `awake1`, scripted whale/flock/
sun/citadels all animate from play; count-in clicks restored via
`EngineKnobs.introFrames` (first count-in click about 33 ms after the title
tap in the headless probe); results
reads "YOU WOKE THE MORNING" on a full-chorus finish; label-cache, landscape
layout and cover overlaps fixed; cover re-rendered to `art/cover/cover.png`
(1024², 1,327,295 bytes). Along the way a systematic `GPUBuffer.update`
argument-order bug in `sky3d.as` was found and fixed — it was why headless
renders showed only the gradient; the whole 3D world now draws in captures.
90 s review film captured single-pass (`rive . --seed=1 --commands
--render-audio`, autopilot=4, real audio clock); recipe + `--check` asserts in
`tools/walkthrough.mjs`. Gates: `rive . --verify` 0 errors; `node --test
tools/*.test.mjs` 21/21; autopilot: cruise 100/100 chords 4/4, virtuoso
153/153 chords 4/4. Owner editor-sprint-2 is now narrowed to **one
hand-keyed whale** to replace the scripted silhouette.

**Earlier today (login/email):** device login approved in the browser and the
account email verified (resend from `rive.app/account/profile`, link opened →
"EMAIL VERIFIED"); before that Realm refused with "Please confirm your email
address" — the morning's "Not logged in" was the same wall.
- **Gates (CLI 1.16.0, Daytona sandbox `dawn-chorus-lead`):** `rive . --verify`
  0 errors / 14 warnings; `node --test tools/*.test.mjs` 21/21; headless
  `autopilot=4` on route 1: virtuoso 153/153 `chords 4/4`, rhythm 122/122
  `chords 4/4`, cruise 100/100 `chords 4/4`. Evidence in
  `rive/dawnchorus/build/` (`verify.log`, `tests.log`, `realm-check.log`,
  `core-chords/`).
- **Live build vs source (important):** the live title serves the Dec 25 build
  of 25,129,772 bytes (rename publish, before the top-tier streams). The work
  below (chords r2/r3, daily, encore, ghost, motion pass, routes 4–5, size
  trim) is in the source and verified, **not yet published** — the next
  `--publish=realm` update (21,443,932 bytes at `--check`) ships it.
- **What the source now contains (Dec 25, after the top-tier streams):** holds
  and pause fixes; chord judging with chords on routes 1–3 (4/4/5 chords);
  **routes 4–5 playable** with synth mixes (5 songs × 3 levels = 15 charts,
  `songs.bin` v2 with 90 precomputed daily rides); **daily ride** toggle on the
  routes screen; **encore** (score/streak carried, `ENCORE ×N`); **ghost of the
  best run** (pace delta); Virtuoso four-zone touch; motion pass (hit pop,
  timing spring, sprint burst, results count-up); size trim **25.1 → ~21.4 MB**
  (lead stems dropped, audio 96 kbps, r4/r5 mixes); owner art (wordmark, three
  route cards, three medals); CI gate covering `rive rive/dawnchorus --verify`.
  Pending: the walkthrough is **re-captured** (90 s review film,
  `build/morning/v2/film/dawn-chorus-review.mp4`, recipe in
  `tools/walkthrough.mjs`) — it is a review film of the Wake-the-sky pass,
  not a release asset; owner sprint #2 (**one hand-keyed whale** to replace
  the scripted silhouette), Cadet, device pass, voiceover.
- **Workspace pin:** `rive.yaml` now pins `workspace: 1755191`
  (dawn-chorus-playtest, the workspace the Dec 13 handoff chose) after removing
  a stale `pages:` block that pinned the project to `papa` (1415095, allowance
  exhausted per the Dec 13 handoff). The remaining-allowance counter is not
  exposed by the CLI (`allowance: null` in the `--format=json` envelope) or the
  account UI, so "47/50" / "50/50" cannot be re-verified without spending a
  publish.
- **Owner pass landed (Dec 25):** the editor-sprint artwork (Rive file
  `2821712`: Dawn Chorus wordmark, three route cards, three medal icons — 82
  vector shapes in seven groups) is merged into `scene.rml` as `ArtTitle` /
  `ArtCards` / `ArtMedals` and wired to the view model; title, route-select and
  results now show hand-drawn art (captures in
  `rive/dawnchorus/build/art-integration/`). `PROVENANCE.md` carries the owner
  row. Everything else on screen is still agent-made (3D mesh packs + script).

**History of the Dec 25 session:** the morning review found no `rive/dawnchorus`
commits since Dec 15, `--verify` clean but `--publish=realm --check` refusing
with "Not logged in", no CI gate for Dawn Chorus, and the §4 schedule unexecuted;
the accelerated parallel plan in §4 was written then and four streams (Core, UI,
Tools, Music) ran on it.

**Deadline: January 1, 2027, 11:59pm PT** — extended from Dec 15. Sources, both
after the original date: Rive's Contra post (Dec 11), "Rive Realm Challenge
Deadline Extended to January 1st!"; Guido Rosso on Threads (Dec 12), "Enter the
Rive Realm Challenge by January 1 for a shot at $10K." The Contra tile read
"$10K · 19d left" on Dec 13.

Target submission: **Dec 28–30**, not Jan 1 (holiday, staff review, and the
`papa` Workspace allowance resets on Jan 1 — the project is now pinned to
`dawn-chorus-playtest`, but never depend on Jan 1). A title still in review
takes updates at once; a live title keeps what players see until approval; a
rejected title can only be resubmitted.

---

## 1. The game

Working title **SpinChain - Dawn Chorus** (the Realm title; the in-game
wordmark is hand-drawn and reads DAWN CHORUS, with a SPINCHAIN eyebrow above
it). You ride a cloud road before sunrise. The road is
the score: notes travel down it toward your wheels, and every stroke lands the
lead line of the song. Play wakes the sky's musicians one by one; the ride ends
at the citadel where the whole chorus awake brings the sun up.

- **Rhythm is the primitive.** The same song is played at three nested levels;
  every easier note is a note of the harder level at the same tick and side.
- The backing keeps time, the player owns the melody. The first two-lane
  ride waits for blue then gold, then counts in. Wrong practice taps wait.
  Misses stay silent on the lead; four consecutive misses plus inactivity
  pause the ride. A zero-hit run earns no medals, unlock or sunrise. The
  best-run ghost is a pace display only.
- **Speed is the visible score.** Hits build momentum, misses bleed it, the
  world streams faster with it. Perfects charge a sprint that unleashes itself:
  four seconds standing on the pedals, doubled points, the whole road lit.
- **The pulse drives the dawn.** Groove (long-memory hit signal) directly
  drives sky brightness, the strike-ring arc, the pad gain and the final
  sunrise. A sloppy run finishes in dusk; a clean run breaks dawn open.
- **You are the instrument.** The synth plays the lead from the chart; a hit
  sounds its pitch, a miss is silence where the melody should be, the chorus
  answers with its own stems on bar lines.

### Levels and input

| Level | Where | Lanes | Asks |
|---|---|---|---|
| Cruise | phone, desktop, gamepad | 2 | The pulse: mostly on-beat alternating strokes, tempo changes at gates |
| Rhythm | phone, desktop, gamepad | 2 | Specific rhythms: off-beats, doubles, rests, holds, two-lane chords |
| Virtuoso | desktop, gamepad, phone (4-zone touch) | 4 (D F J K / LB LT RT RB) | The lead as written: rhythm plus the specific key, keys following pitch |

Two-lane: left = `A` `←` `D` `F`, left screen half, `LT`/`LB`; right = `→` `J`
`K`, right half, `RB`/`RT`. Timing windows are identical on every level and are
a player setting; levels differ in density and key travel. A sight-and-sound
calibration is reachable from the routes screen (bottom row: how to play |
daily | sync) — it is not forced before Wake the sky (scripts cannot read
output latency; the measured lead was ~0.45 s, so calibration is still worth a
pass).

### Songs, charts, structure

- Every song is our data (lead, bass, chords, drums), 75–90 s, one BPM per
  song, rising across five routes (~100–150). The synth plays the lead;
  ElevenLabs supplies backing stems that layer in as musicians wake, plus
  ambience, one-shots and voice.
- Charts are reductions of the lead by fixed rules, so the keys you press are
  always the music you hear.
- Five routes, each with its own palette, weather, landmark and 3–4 musicians.
  Routes 4–5 scores landed Dec 25 (accelerated plan): r4 Highwater
  (142 BPM, G minor, 48 bars) and r5 First Sun (148 BPM, C major, 52 bars) in
  `music/scores/r4-highwater.score.mjs` / `r5-first-sun.score.mjs`, compiled
  charts pass `checkSong` with 0 errors. **Routes 4–5 are playable** (Dec 25,
  C5): their mixes are rendered by our own synth (`tools/render-mix.mjs`,
  key-aware — no ElevenLabs spend), `songs.bin` holds 5 songs / 15 charts / 90
  daily rides, `mix4`/`mix5` are in `scene.rml`, and the routes screen has a
  second row of two cards for them (hand-drawn cards stay on 1–3). Stems for
  r4/r5 are not generated yet: they play the single fallback mix and the
  musicians wake visually only.
- Depth: three medals per route and level (finish, 90 % accuracy, full chorus),
  streak/multiplier, sprint, **ghost of the best session run** (pace marker +
  live delta), **daily ride** (90 precomputed date-seeded charts, toggle on the
  routes screen), **encore** (same chart, score and streak carried, `ENCORE ×N`),
  unlocks (routes 2–5 gate on finishing the previous route; riders/bikes/scarves
  not built).

### Rendering split

`world/sky3d.as` + `world/*.wgsl` render the lagoon, causeway, citadel, rider,
whale and flock. `world/world3d.as` draws unfiltered timing cues after post
and retains a vector fallback. `ui/ui.as` draws instruments, prompts and text.
`scene.rml` includes the owner's `ArtTitle`, `ArtCards` and `ArtMedals`. The
scripted whale isn't Editor animation. Hand-made art is authored in a scratch
Rive file and merged in (see §6 and
`docs/handoffs/lead-to-owner-editor-sprint.md`); the rider, bike and musicians
are 3D mesh packs (`world/*.cwm`), not 2D rigs.

### Relationship to SpinChain

Dawn Chorus is a standalone Realm game **and** a compressed R&D laboratory for
the main SpinChain app. It is not an app feature yet, and it should not become
one by simply copying the whole project into `app/`. The challenge build stays
self-contained, static-hostable and free of wallet, backend, contract and ZK
dependencies; SpinChain consumes only proven artifacts and patterns later.

During the challenge, Dawn Chorus is the active Rive experiment. Flowstate and
Cloudway are reference material, not parallel products; rider, aura, orb and
badge components remain shared production assets for the main app.

The working boundary is:

```text
rive/dawnchorus
  standalone Rive project
  no Next.js imports, wallet, contracts or ZK dependencies
  exports a signed dawnchorus.riv artifact

app/
  owns accounts, wallet, ride data, proofs and contracts
  consumes stable .riv artifacts or deliberately ported patterns

shared over time
  visual language, rider/avatar assets, motion principles,
  carefully versioned Rive components
```

Harvest candidates, in order of expected value:

| Dawn Chorus experiment | SpinChain transfer |
|---|---|
| Timing calibration and early/late feedback | Sensor-latency handling and legible effort feedback |
| Groove driving dawn, sky, ring and road | Effort/flow visualization in the main ride |
| Pause/resume and fallback-clock resilience | Robust media/session behaviour |
| Pointer-identity holds | Correct mobile gesture handling |
| Results, medals and chorus progression | Ride summaries and achievements |
| Procedural world/GPU techniques | Route environments, weather, landmarks and transitions |
| Autopilot/headless evidence harness | Regression tests for interactive motion |

Keep a transfer log in this file or a handoff whenever an experiment teaches
something portable: what worked, evidence, main-app candidate, integration
difficulty and performance cost.

Harmonization phases:

1. **Challenge:** polish Dawn Chorus as a standalone game; do not embed it.
2. **Harvest:** port three to five proven pieces into SpinChain one at a time.
3. **Labs:** optionally embed the signed game at a labs/beta route through the
   app's existing Rive React runtime, playable without wallet connection.
4. **Productize:** connect real effort, achievements, ghosts, unlocks or proofs
   only after the game is fun; every such connection is progressive
   enhancement, never a requirement to play.

The main technical gate for integration is weight. The current prototype is
about 25 MB, acceptable for a challenge build but not for a mobile-first app.
Audio compression/streaming, duplicate stems/mixes, mesh/blob sizes, loading
behaviour and phone GPU cost must be attacked before full embedding.

---

## 2. Judging and where we stand

40 points: concept 10, depth 10, human touch 10, interactive motion design 5,
execution and polish 5. "Human touch" = work made or refined by hand in the
Rive Editor and listed in the submission.

Estimate at the T5 playtest build: **~15–18 / 40**. Re-estimated 2026-12-25
after external critical review (Tavily vs Contra guidelines + local
`rive docs publish-realm`): **~18–21 / 40** — depth/polish nudged up by the
landed holds and unlock chain, human touch unchanged at ~1. End of Dec 25:
chords are live on route 1, Virtuoso touch landed, and the owner's editor pass
(wordmark, three route cards, three medal icons) is in the build — human touch
moves from ~1 to ~4 (lettering, cards and medals are hand-drawn in the editor;
the rider, bike and musicians are still agent-made 3D meshes), so the estimate
is **~21–24 / 40**. Frontrunners
(The Last Light, Museum Heist, DRIVE, Snow Day, Tell, Quietwork) look like
28–34; those names are the team's own Dec 13 observation, not independently
re-verified Dec 25.

| Criterion | Now | Gap |
|---|---|---|
| Human touch | ~4 / 10 | The owner drew the **Dawn Chorus wordmark** (sun + gold flourish), **three route cards** and **three medal icons** in the Rive Editor on Dec 25 (82 shapes, 7 groups; `PROVENANCE.md` owner row) and they are live in the title, route-select and results screens. Still agent-made: the rider, bike and world (3D mesh packs) and all script-drawn HUD/board art — no hand-keyed animation yet. |
| Depth | ~7–8 / 10 (source; live build is the pre-streams one) | **5 routes × 3 levels = 15 charts** (routes 4–5 playable with synth mixes); holds; chords on routes 1–3 (4/4/5 chords, both lanes within 60 ms); **daily ride** (90 days, toggle); **encore** (score/streak carried, `ENCORE ×N`); **ghost of best run** (pace delta); Virtuoso four-zone touch; unlock chain across routes 1–5. No r4/r5 stems, no unlock cosmetics. |
| Concept | ~5–6 / 10 | Instrument ride is differentiated; two live entries already own "flow" and rhythm-brings-a-song. |
| Motion design | ~3 / 5 | Groove, beat bead, wake flourishes; no authored transitions or character states yet. The state machine is a dummy (`scene.rml` Main = one empty 60 s animation) — all motion is scripted. |
| Polish | ~3–4 / 5 | Labelled results, early/late, hidden notes on sync; weak rider mesh, no god rays, audio unjudged by a human on device, 25.1 MB load. |

**Ranked work orders, highest value first: 1) human touch (critical path — editor
hours), 2) depth, 3) motion/polish, 4) submission.**

---

## 3. Owner decisions

These outrank any brief, critic or agent preference. Append with the date and
the owner's words; never rewrite old ones.

| Date | Decision | Owner's words |
|---|---|---|
| Dec 11 | Redesign from first principles to reach a frontrunner position. | "willing to redesign from first principles" |
| Dec 11 | The concept is the instrument ride; rhythm is the primitive. | "instrument ride sounds good, rhythm is a great primitive" |
| Dec 11 | Phone play is built on specific rhythms. | "i could imagine it on the phone being based on specific rhythms" |
| Dec 11 | Desktop has a harder level: the rhythm plus specific keys. | "a higher difficulty level where the rhythm was required paired with pressing specific keys" |
| Dec 11 | Not only two keys. | "not a fan of it only being two keys e.g. a/d" |
| Dec 11 | Other agents are the developers; responsibilities are assigned from this doc. | "by developers i mean other agents" |
| Dec 11 | Editor work is done through the owner's logged-in browser session. | "you can open the editor in ego browser ... and get started" |
| Dec 11 | ElevenLabs music and audio features may be used. | "research their latest music api + music features which we can leverage" |
| Dec 11 | Approved: CLI update, Realm review spike, temporary audio test page, committing the work to git. | "go ahead and do those other steps too all good with me" |
| Dec 11 | Handwork is described truthfully from `PROVENANCE.md`; the owner adds their own passes to the hero pieces. | "happy to go with your recommended approach on 3" |
| Dec 11 | Test publishing from the editor before deciding on a plan upgrade. | "test publisheing from editor" |
| Dec 11 | No plan upgrade. The work fits the Free plan. | "i will not be updating, we have to work around the free plan" |
| Dec 11 | The ride is the hero; keep the rhythm mechanics; target akella's `27-burrow` feel; fun with or without nailing the music; free Rive only. | T5 redirect doc |
| Dec 13 | Use the extended deadline; start the depth track while the owner fixes the Rive email. | "focus on depth whilst i try to sort out the rive email" |
| Dec 13 | This Mac is CPU-constrained; heavy work runs in Daytona sandboxes via the CLI. | "remember that this mac is cpu constrained so the work should happen in daytona sandbox (accessible via cli)" |
| Dec 15 | Dawn Chorus is part of the Realm Challenge and an experimentation opportunity for SpinChain; harmonize them over time to improve the main app. | "building dawn chorus as part of [the challenge] ... the plan is to harmonise them over time + use the experimentation opportunity to improve the main app experience" |

Open, not decided: the title ("Dawn Chorus" is working); whether a composer
joins; whether a streak break may put a musician back to sleep (feedback asks
for a duck; the current contract says a woken musician never sleeps — see §5).

---

## 4. Plan to January 1

**Historical — the Dec 25 plan below is superseded by the
[playable orchestra plan](dawn-chorus/README.md); kept for the record.**

**Historical plan (Dec 25): the top-tier push —**
[`docs/RIVE-REALM-TOP-TIER-PLAN.md`](RIVE-REALM-TOP-TIER-PLAN.md). Written after
the competition review (`docs/handoffs/lead-to-owner-competition-review.md`):
rubric **~21–24 → ~31–34 / 40** via hand-drawn sky musicians + title reveal
(owner), authored motion, daily/encore/ghost/routes 4–5 (agents), Cadet +
size trim + device pass (polish), voiceover + submission (concept). The
sections below are the earlier Dec 13/Dec 25 plan, kept for the record.

### Depth track (started Dec 13 — current focus)

Ordered by depth points per day of work:

1. **Holds** (landed Dec 13, pending signed-build pass) and **two-lane
   chords** (judging landed Dec 25, live on route 1 from Dec 25 — see §9).
   Chart data carries `len` and `laneMask`; the board draws ribbons and chord
   links. Holds judge the head on press and pay a small bonus when the tail is
   held to its release point (auto-completed if the key stays down; an early
   release just forfeits the bonus — nothing is taken away), with release
   handling for keyboard, pointer and gamepad and a `autopilot=4` regression
   hook that drives the real press path. Chords: a lane press is pending until
   every lane of the same tick lands; the group is judged at the grade of its
   loosest stroke when the last press is within 60 ms of the first, and
   resolves non-punitively (pressed lanes bank good, unpressed lanes miss) if
   the window lapses. Route 1's score carries four chords (`A4+C5`, `E5+G5`,
   `A5+E5`, `A5+C6`); r2–r5 still have none.
2. **Virtuoso as a real touch mode.** Landed Dec 25: four numbered thumb pills
   below the strike line, each inside the quarter-zone Core judges; the
   Virtuoso row is no longer gated on `keypadSeen` and its caption reads "four
   tap lanes". Pointer-only capture in `build/ui-virtuoso/`. Still needs the
   device pass (a real finger on glass).
3. **Daily ride** — a chart assembled from composed phrases, seeded by the
   date, identical for everyone. Reason to come back; cheap with the existing
   phrase data. **Dec 25:** the generator is done (`tools/daily.mjs`; the node
   suite is 21/21, including 9 daily tests, byte-identical reruns) and the
   runtime wall clock is proven to work:
   `import { time, dateTable, date } from "rive/os"`; a probe logged
   `time=1798166944 date=2026-12-25 hour=2 iso=2026-12-25` in a headless run
   (note `dateTable` takes the format first: `dateTable("*t", time())`).
   **Wired Dec 25 (C2):** `songs.bin` v2 carries 90 precomputed days, the
   runtime reads the date via `rive/os`, and a `daily` toggle sits on the routes
   screen (bottom row: how to play | daily | sync).
4. **Encore** — endless mode that keeps raising tempo (section tempo map, not
   per-song BPM).
5. **Ghost** of the best session run.
6. **Routes 4 and 5** with their own songs and musicians (Music + Tools first,
   then chart reduction through the checker). **Dec 25:** scores and
   checker-clean charts landed (`music/scores/r4-highwater.score.mjs`,
   `r5-first-sun.score.mjs`; evidence `build/music-r45/`); stems, mixes,
   `songs.bin` and `scene.rml` are not touched (ElevenLabs spend + licence
   check), so routes 4–5 are not in the playable build.
7. **Unlocks** (riders/bikes/scarves as hand-drawn variants — pairs with the
   editor pass).

Every item is gated by the chart checker (subset rule, hand spacing, density
rising by level, length against audio) and by `autopilot` runs at all levels.

### Editor / human-touch track (critical path, owner sessions)

**Dec 25 correction — see §6:** the file has no vector art, so there is no
rider/bike rig to draw or key in the editor. The realistic session is title
lettering (then route cards and medals) drawn in a scratch Rive file and merged
in by the Lead; steps and handoff in
`docs/handoffs/lead-to-owner-editor-sprint.md`. Before/after captures feed the
submission list.

### Schedule

| Window | Goal | Gate |
|---|---|---|
| Dec 13–19 | Chord judging; Virtuoso touch; daily ride; first editor session on the rider | Autopilot clean at all levels; owner plays holds/chords on a phone |
| Dec 20–27 | Encore, ghost, routes 4–5, unlocks; deferred polish (shaders, rig lean/wheelie/birds, lite mode, stereo pan, 2 dB duck, haptics, quantize) | Checker green on five songs × three levels; phone pass each day |
| Dec 28–30 | Freeze: device QA at 390×844 / 844×390 / 1600×700, cover tile, walkthrough capture, handwork note, **Realm submission** | `--publish=realm --check` clean; owner plays the frozen build |
| Dec 31–Jan 1 | Buffer only. Never depend on Jan 1 (holiday, review, allowance reset) | — |

The Dec 13–27 rows above did **not** land (last Dawn Chorus commit Dec 15).
Superseded Dec 25 by the accelerated parallel plan below — several developers
working owned streams concurrently (§5), owner-only blockers first because
everything else depends on a submittable build:

| Window | Stream | Goal | Gate | Status Dec 25 |
|---|---|---|---|---|
| Dec 25 | Lead/owner | `rive login` + confirm account email; pin the project to a workspace with allowance; `rive update` to 1.16.0, then re-`--verify` once | `--publish=realm --check` reaches Realm and passes | **Done** — email verified, check passes (25,100,682 bytes), project pinned to `workspace: 1755191`, CLI 1.16.0, `--verify` 0 errors, tests 21/21 |
| Dec 26–27 | Owner (editor) | Handwork sprint — **scoped to what the file allows** (§6 correction): title lettering, then route cards + medals, drawn in a scratch Rive file (`docs/handoffs/lead-to-owner-editor-sprint.md`). Update `PROVENANCE.md` same-day | Before/after capture in `build/`; provenance row written | **Waiting on owner** — owner passes still zero |
| Dec 26–28 | Core | Two-lane chord judging (both lanes within 60 ms, §3 Contract 3) on the real press path, `autopilot=4` extended to chords | Headless run green at all levels; no regression to holds | **Landed** (fixture proof + route 1 chords: 4/4 at all three levels) |
| Dec 26–28 | UI | Virtuoso as a real 4-zone touch mode (lane labels/thumb targets, route screen no longer implies keyboard) | Phone-size capture; touch-only full loop headless | **Landed** (`build/ui-virtuoso/virtuoso-touch.png`); device pass pending |
| Dec 26–28 | Tools/QA | CI gate (`rive:verify` + CI job cover dawnchorus); daily-ride chart generator; size trim pass that does not remove the fallback mixes | Checker green; daily chart byte-identical for a fixed date across runs | **Landed** — CI gate, daily generator (wired C2), size trim (25.1 → 21.4 MB with C5) |
| Dec 26–29 | Music | Routes 4–5 only if stems can be generated+aligned through the existing pipeline without new spend beyond the approved ElevenLabs use; score files committed either way | Chart checker green per song; alignment measurement logged in `GENERATIONS.md` | **Scores + charts landed** (`build/music-r45/INTEGRATION.md`); no stems, no spend |
| Dec 28–29 | Lead | One signed build (holds + chords + touch included), replace the stale Dec 13 site build, real-device pass (iOS Safari + Android Chrome, sound on; gamepad tested or dropped from `controls`) | Owner plays the frozen signed build on a phone | **Ready** — awaiting owner go-ahead (spends 1 publish); checklist in `docs/handoffs/lead-to-owner-device-pass.md` |
| Dec 29–30 | Lead/owner | Realm submission (in-review titles take updates at once — submit early, refine after), 30 s+ walkthrough video, Contra post, social post tagging @rive_app | Title in review before Dec 31 | — |
| Dec 31–Jan 1 | — | Buffer only. Never depend on Jan 1 (holiday, review, allowance reset) | — | — |

**Cut order if behind:** encore → ghost-of-best → route 5 → route 4 extras →
unlock cosmetics. **Never cut:** login/submission unblock, the handwork
(lettering minimum — see §6 correction), the title-to-results loop, three
finished routes, calibration, the fallback clock, honest provenance. Encore
and ghost are the first sacrifices because both need new clock/state machinery;
daily is cheap (existing phrase data + checker) but its wiring needs a
`songs.bin` v2 or a reducer port, so it waits until after the submission.

**How we keep the bar honest:** each screen has a named reference frame from a
live Realm entry beside our capture; a person plays every daily build on a real
phone with sound (no item closes on a metric alone); three passes with no
visible gain on one axis means the method changes; everything is committed to
git from day 0.

---

## 5. Workstreams, rules and contracts

Each stream owns its files; nobody edits another stream's files without a
handoff in `docs/handoffs/<from>-to-<to>-<topic>.md`. Contracts change only
through the Lead.

| Stream | Owns | Delivers |
|---|---|---|
| Lead (integration/release) | `rive.yaml`, `scene.rml`, view models, contracts, `PROVENANCE.md` | Coherent build, gates, publishes, Realm submission, walkthrough, Contra post |
| Core | `core/` (`game.as`, `songpack.as`) | Clock, input, judging, scoring, chorus, board feed, charts-in-play, ghost/daily/encore |
| Music | `music/` (`engine.as`, `songs/*.song.json`, audio, `GENERATIONS.md`) | Sequencer, voices, five songs, stems or synth path, fallback mix |
| World | `world/` (`world3d.as`, WGSL, mesh packs) | Palettes, weather, landmarks, board drawing, character billboards, phone performance |
| UI | `ui/` (`ui.rml`, `ui.as`) | Title, route/level select, how-to, calibration, pause, results, settings |
| Art | `art/` (editor) | Rider, musicians, lettering, medals, cards, cover |
| QA/tools | `tools/` | Song compiler, chart reducer/checker, browser harness, bots, captures |

With fewer developers merge Core+UI and Music+World. Stream Art cannot be done
by a developer or agent and claimed honestly; the owner's editor session is
where it happens.

### Rules for every agent

1. **Stay in your files.** Cross-stream changes go through a handoff note.
2. **Lead-only:** `rive push`, `rive pull`, every `--publish`/`--unpublish`
   (local signed builds count as publishes), merges to
   `rive-realm-dawn-chorus`, spend beyond budget, owner scope communication.
   Unmetered loop: `--verify`, `--screenshot`, `--commands`, `--render-audio`,
   `--bench`, the live preview.
3. **Git:** own worktree, branch `dc/<stream>` from `rive-realm-dawn-chorus`;
   small commits, no force-push, never commit `build/`, `node_modules/`,
   `.env*`, or audio that is not logged.
4. **CLI 1.16.0** (`~/.rive/bin/rive`, macOS arm64; `rive update` Dec 25).
   `rive docs`, `rive schema`, `$(rive samples --path)` are the API truth —
   check before guessing.
5. **CPU:** this Mac is constrained. Heavy work (node test matrices, browser
   harnesses, capture sweeps, encodes) runs in Daytona sandboxes named
   `dc-<stream>-<purpose>` via the `daytona` CLI; delete your own, leave
   `mise-remote2`/`mise-remote3` alone. `dawn-chorus-lead` (node22, 4 cpu,
   8 GB, persistent, rive CLI 1.16.0 + the EGL/Wayland libs + a rive device
   login) is the Lead's current sandbox — it pauses after 4h idle. Keep Rive
   CLI invocations single and short; never loop builds locally. Nothing over
   500 MB is downloaded without asking the Lead.
6. **Evidence, not claims.** Done = your section's check passes and the
   capture/dump/number is in `rive/dawnchorus/build/<stream>/`, path in the
   handoff. Nothing about sound, feel or chart quality is "done" until the
   owner has played it.
7. **Secrets.** The ElevenLabs key is `ELEVENLABS_API_KEY` in the repo `.env`;
   never print, log or commit it. Keys live in gitignored files only.
8. **Provenance.** Keep `rive/dawnchorus/PROVENANCE.md` current: hand-made in
   the editor, authored as markup, generated (which tool), or sourced
   (licence). The submission's handwork note is written from it.

### Layer order and ids

HUD (`ui/ui.as`) → Ride (`core/game.as`, carries focus) → Sound
(`music/sound.as`) → World (`world/world3d.as`) → artboard gradient. Core
receives all pointer/key events; UI controls must `hit()` what they claim.
Object ids are `namespace:number`, namespace `0`; ranges: Lead 1–999, Core
1000–1999, Music 2000–2999, World 3000–3999, UI 4000–7999, Art 8000–15999,
Tools 16000–16999.

### Contract 1 — Time

Musical time is ticks, **12 per beat**, one BPM per song. The clock comes from
the audio processor's Snapshot (`state`, `sampleRate`, `framesRendered`,
`framesAtBeatZero`); Core derives `songSeconds` from it, applies
`audioOffsetMs`, and runs a 2-bar count-in before tick 0. If the processor
fails (no threads), the pre-rendered mix is the clock and the game must stay
fully playable. Pause freezes the processor clock and pauses the fallback
`AudioSound` rather than restarting it. Stem playback resumes through the
one-bar click count-in; the fallback has no processor clicks, so the first
second after input returns extends only the late side of the hit window.
Key events carry no timestamp (judged in their arrival frame); pointer events
use `timeStamp`.

### Contract 2 — Song and chart data

Source of truth is `music/songs/<id>.song.json` (Music), compiled by Tools into
one `music/songs.bin` blob read by `core/songpack.as`. Blob layout: Appendix A.
Chart rules:

- **virtuoso**: every lead tick, 4 lanes, lane = scale-degree index mod 4
  (diatonic steps move one lane; same pitch, same lane; repeated phrases repeat
  lanes). Chords are simultaneous lead notes.
- **rhythm**: 2 lanes (left/right halves), all on-beats plus ~80 % of
  off-beats; holds and chords kept.
- **cruise**: 2 lanes, on-beat only, one lane per tick, no chords, ≤ 2.6
  notes/s average.
- Subset rule: every rhythm note exists in virtuoso at the same tick and side;
  every cruise note exists in rhythm. Gates: same lane ≥ 150/190/300 ms apart;
  distinct ticks ≥ 85 ms apart; busiest second ≤ 10/6/3 lane notes.

Tools' builder decodes its own blob, deep-compares to source, re-runs every
check, and exits non-zero on failure. Core logs song/level/note counts so the
builder's numbers can be compared with the game's.

### Contract 3 — Judging and scoring

Windows (player setting): normal ±45 / ±90 / ±135 ms perfect / great / good;
relaxed ×1.35; strict ×0.7. Holds: press in window and keep the lane held
through the tail; release inside the good window of the end banks the tail
bonus, holding past the end auto-completes it, and an early release forfeits
only the bonus. Chords: both lanes within 60 ms. Score per note 100 / 70 /
40 × `min(4, 1 + floor(streak/10))`, doubled while sprinting, ×1.5 in flow;
a completed hold tail adds 50 × the same multiplier. Accuracy =
`(P + 0.7·G + 0.4·Gd) / judged`.

**Current model (supersedes the original wake/sleep contract):** musicians wake
on accumulated quality-weighted effort and never sleep; recent quality swells
or thins their stems. A streak break ducks nothing yet — the playtest asks for
a 2 dB backing duck; the recommendation is to duck without sleeping anyone.
Owner has not decided. Nothing persists between visits (Realm starts from the
authored state), so bests, ghosts and medals are session-only; the daily chart
is seeded from the date.

### Contract 4 — View model (`Game`, in `scene.rml`)

`screen` (enum title, routes, howto, calibrate, ride, pause, results),
`routeId`, `level`, `audioOffsetMs`, `windowSetting`, `noteSpeed`,
`songTicks`, `songSeconds`, `beatPhase`, `bar`, `beatsPerBar`, `sectionIndex`,
`clockState` (0 idle, 1 audio, 2 fallback), `score`, `streak`, `multiplier`,
`accuracy`, `groove`, `sprintCharge`, `sprinting`, `speed`, `progress`,
`dawn`, `hitSeq`, `hitLane`, `hitGrade`, `timing` (string), `awake0…awake5`,
`phraseSeq`, `phraseClean`, `started`, `finished`, `resultLine`, `medals`,
`best*`, `chorusTotal`, `routesInfo`, `hintMode`, `paused`, `autopilot`
(0 off, 1 perfect, 2 late, 3 random misses, 4 real press path including holds),
`unlocked2…unlocked5`, `dailyOn` (daily-ride toggle), `encoreLoop` (ENCORE ×N),
`ghostBest` / `ghostDelta` (best-run pace), and the art bindings `artTitle*`,
`artCards*`, `artCard1…3`, `artMedals*`, `artMedal1…3` (opacity / position /
scale of the hand-drawn groups).

### Contract 5 — The board

The road is the board. Four lane centres at x = −0.9, −0.3, +0.3, +0.9 world
units (two-lane levels ±0.6). Core feeds World the next 64 notes as
`(lane, ticksUntilStrike, lenTicks, state)` through the shared `NoteBuffer`,
plus up to 8 chord links. Strike line is the bike's lantern ring ahead of the
rider; look-ahead 2.4/2.1/1.9 s ÷ `noteSpeed`. Lanes, notes and ring draw after
tone-mapping with no bloom, lens or fog, in lane colours ≥ 28 L* above the road.
No world effect, musician or HUD element may cross the lane corridor. The
camera never shakes; world motion follows bars and phrases. A held note stays
on the board as a shrinking ribbon while its lane remains held; an early
release removes the active ribbon rather than making it look still-held.

### Contract 6 — Characters

Each character is its own artboard, transparent, origin bottom-centre, state
machine `Main`: rider 512×512 (three-quarter rear view, legs visible),
musicians 384×384. Rider VM: `beatPhase`, `cadence`, `lean` −1..1, `mode`
(ride, glide, hop, sprint, bonk, celebrate), triggers `strokeL`/`strokeR`.
Musician VM: `awake` 0–1, `beatPhase`, trigger `note`. World draws all
in-world characters into **one shared atlas canvas** (0.83 ms for five vs 1.30
ms with separate canvases); no mipmaps on canvas textures; premultiplied
blending; every VM default written in the markup.

### Contract 7 — Budgets

60 fps on a three-year-old phone at 390×844 @3x with automatic quality
step-down; at most two full-screen render targets on phones. `.riv` size
checked with `--publish=realm --check` at each gate; cover 240–4096 px a side,
≤ 5 MB. The title is submitted as "fills any screen": every screen checked at
390×844, 844×390 and 1600×700.

---

## 6. Human touch — the submission list

*(Submission target list — not a statement of what is live.)*

**Landed 2026-12-25 (owner session):** the Dawn Chorus wordmark (rising sun +
gold flourish), three route cards (First Light / Tailwind / Stormbreak) and
three medal icons (pennant, diamond sparkle, musical notes) — 82 vector shapes
in seven groups, drawn by hand in the Rive Editor (file `2821712`, artboard
390 × 844) and merged into `scene.rml` as the `ArtTitle` / `ArtCards` /
`ArtMedals` Node groups. `core/game.as` publishes their opacity, position and
card scale (`art*` view-model numbers) so each shows only on its own screen and
follows the HUD layout at 390 × 844, 844 × 390 and 1600 × 700; `ui/ui.as` no
longer draws the script title text, card rectangles or result medal circles.
Captures: `rive/dawnchorus/build/art-integration/`. Provenance row in
`PROVENANCE.md`. Still agent-made: rider, bike, world, HUD/board script art.

**Dec 25 correction:** the list below was written for a 2D rig in the editor.
`scene.rml`'s artboard holds one gradient fill and five `ScriptedLayout` nodes —
no vector art, no bones, no keyed animation — so the Rive Editor shows nothing
to draw on and items 1–2 (rider/bike/musicians) cannot be hand-made without a
rig rewrite. The realistic hand-made pass is **title lettering, route cards and
medals** (and optionally the cover), drawn in a scratch Rive file and merged in
by the Lead; exact steps in
`docs/handoffs/lead-to-owner-editor-sprint.md`. The cover
(`art/cover/cover.png`) is a capture of the game, not hand art.

The original list (written for a 2D rig in the editor — superseded by the
correction above; kept for the record), each with a before/after capture:

1. Rider and bike: drawn, boned, skinned; hand-keyed pedal cycle, sprint, glide
   tuck, hop, bonk, finish celebration; blend states by effort; scarf
   follow-through.
2. Three to six musicians (whale bass, flock melody, citadel bell-ringers for
   chords…): each with asleep, stirring and playing states keyed to the beat.
3. Title lettering and its reveal.
4. Five route cards and the three medal tiers.
5. Pedal dial and results choreography timing.
6. Animated cover tile for the Realm.

Rough size: 25–35 hours of editor work. With two sessions, do the lettering
well and say so plainly — a short honest list beats a long thin one.
`PROVENANCE.md` is the source for the submission's handwork note.

---

## 7. Playtest build and feedback status

**Live:** [SpinChain - Dawn Chorus](https://rive.app/realm/posts/dawn-chorus-yjpg99)
(title id `dawn-chorus-yjpg99`) — Sunweaver, published 2026-12-26 02:40 UTC,
signed build 21,451,613 bytes (see the live note at the top of this doc).
Everything below in this section is dated test history.

Verified 2026-12-13 in Chrome, 390×844 @2x, real GPU: full flow on both runtime
paths — service-worker/threaded runtime with the audio clock, and
SW-blocked/single-threaded with the frame clock — no shader-signature errors,
`sky3d: pipelines ready` on both. Captures in `rive/dawnchorus/build/t5/`.

Landed in the signed T5 build from round 1 feedback: groove meter tied to dawn,
sky pad, ring arc and road speed; "early"/"late" text on good-but-off strokes;
debug clock label removed; notes hidden during sync; labelled results block
(score, accuracy, N of M notes on the pulse, CHORUS row, medals); how-to and
sync hit zones made abutting (the dead gap swallowed taps); travelling beat bead
on the strike ring.

Landed locally after that signed build: hold heads/tails and tail bonuses;
fallback pause now pauses/seeks the `AudioSound` instead of restarting the mix;
resume grace extends only the late side for one second once input is live;
touch holds follow the finger id that started them; early-released ribbons stop
drawing as active holds; chord judging (both lanes within 60 ms) with route 1
shipping four chords; Virtuoso four-zone touch with numbered thumb pills.
Headless fallback-path checks are in `rive/dawnchorus/build/review/`: pause
keeps `songSeconds` frozen, a drifted finger releases the original lane, a held
tail pays its bonus, a 0.65 s late stroke inside resume grace is accepted as
good/late, and `autopilot=4` finishes First Light rhythm 122/122 with all 10
holds and chords 4/4 (virtuoso 153/153, cruise 100/100, all `chords 4/4`).
These still need the next signed build and a phone pass.

Deferred to the depth/polish tracks: daily wiring, encore, ghost-of-best, god
rays/shimmer, rig lean/wheelie/birds, lite mode, haptics, stereo pan, 2 dB
duck, late-note quantize. Locked route rows are low-contrast (known polish).

Caveats: Free plan watermark on the signed build; ~25 MB first load (trim
toward 10 MB); sound required.

**Dec 25 headless evidence (Daytona sandbox, CLI 1.16.0, combined source):**
`autopilot=4` on route 1: virtuoso 153/153 `chords 4/4`, rhythm 122/122
`chords 4/4`, cruise 100/100 `chords 4/4` — the four chords the score now
carries at ticks 576 / 960 / 1152 / 1344 (see §9). The 60 ms rule was also
proven both ways on an injected fixture before route 1 carried chords: all
lanes pressed → `chord complete at tick 24/120/216 grade 0`, `finished 152 of
152 … chords 3/3`; lone-lane presses → `chord incomplete … (partial credit,
unpressed lanes miss)`, `finished 149 of 152 … chords 0/3`. Logs in
`rive/dawnchorus/build/core-chords/` (`r1-*-shipped-chords.log`,
`fixture-virtuoso-autopilot4.log`, `fixture-partial-autopilot4.log`). UI
Virtuoso touch capture: `build/ui-virtuoso/virtuoso-touch.png` (pointer-only,
`keypadSeen=false`).

**Dec 25 art integration (owner's editor pass):** the seven art groups from
Rive file `2821712` are in `scene.rml` as `ArtTitle` / `ArtCards` / `ArtMedals`
(ids `0:8000`–`0:8863`) with opacity, position and card scale bound to `art*`
view-model numbers published by `core/game.as`; `ui/ui.as` stopped drawing the
script title text, card rectangles and result medal circles. Captures at
390 × 844: `build/art-integration/title.png`, `routes.png`, `results.png`;
wide/landscape: `wide.png` (1600 × 700), `land-routes.png` (844 × 390). Gates
re-run: `--verify` 0 errors, 21/21 tests, `autopilot=4` unchanged (153/153,
122/122, 100/100, `chords 4/4`), `--publish=realm --check` passes at
25,119,276 bytes.

**Dec 25 submission:** `rive . --publish=realm` ran twice in workspace
`dawn-chorus-playtest` (1755191): the first artifact was 573 KB because CLI
1.16.0 left out the 28 assets only scripts reference (audio, `songs.bin`,
meshes, font) — the second, after adding `exportFlags="1"`, is 25,129,411
bytes and the title is live. The Dec 13 static playtest page is retired; the
Realm title is the single live link.

---

## 8. Submission checklist

**Scope: the signed publish and proof below cover the Ember release only.** A
new build requires fresh publish approval, a device pass, a new cover and
recording, and Realm validation.

- [x] **Owner: `rive login` + confirm the Rive account email** — done
  2026-12-25 (device login approved in the browser; verification email resent
  from the account profile and the link opened → "EMAIL VERIFIED").
  `--publish=realm --check` then passes: "Rive Realm would take Dawn Chorus as
  a new title" (25,100,682 bytes; file, title, category, description,
  controls, cover; nothing submitted). Evidence:
  `rive/dawnchorus/build/realm-check.log`.
- [x] **Owner: editor handwork** — landed 2026-12-25: the owner drew the
  wordmark, three route cards and three medal icons in the Rive Editor (file
  `2821712`, 82 vector shapes in seven groups), merged into `scene.rml` as
  `ArtTitle` / `ArtCards` / `ArtMedals` and wired to the view model
  (opacity/position/scale via `art*` properties published by `core/game.as`);
  `ui/ui.as` no longer draws the script title text, card rectangles or result
  medal circles. Before/after: `rive/dawnchorus/build/art-integration/`.
  `PROVENANCE.md` owner row written. Not done: rider/bike/musicians (no vector
  art in the file — see §6 correction).
- [ ] Cover (240–4096 px/side, ≤ 5 MB), category (Game), controls (Keyboard and
  mouse, Gamepad, Touch) — metadata drafted in `rive.yaml`. Cover is ready
  (1024×1024, 1.1 MB). Gamepad is claimed in `controls` but has never been
  device-tested — test it or drop it before submitting.
- [x] `rive . --publish=realm --check` clean on the combined Dec 25 source
  (0 errors, 14 warnings; see the status block at the top of this doc).
- [x] Signed Realm publish — **live**: https://rive.app/realm/posts/dawn-chorus-yjpg99
  (title id `dawn-chorus-yjpg99` in `rive.yaml`; `--list-published=realm`:
  `live`), signed build 25,129,772 bytes, published Dec 25 from workspace
  `dawn-chorus-playtest` (1755191). **Three publishes used**: the first went out
  at 573 KB without the script-referenced assets (CLI 1.16.0 export rule); the
  second fixed that (`exportFlags="1"` on the 28 audio/blob/font assets); the
  third renamed the title to `SpinChain - Dawn Chorus` and added the SPINCHAIN
  eyebrow. The Free monthly cap may now be spent (resets Jan 1 00:00 UTC =
  Dec 31 16:00 PT) — the next update publish (source is at 21,443,932 bytes)
  ships the Dec 25 top-tier streams; Cadet ($9/seat/mo) raises the cap to 500
  and removes the splash.
- [x] CLI updated from 1.14.1 to 1.16.0 on Dec 25 (`rive update`); Dawn Chorus
  re-verified with 0 errors on the new CLI (warnings only, incl. the 25.1 MB
  `riv-size` notice). CI installs the latest CLI, so CI and local now agree —
  re-run `--verify` again after any CLI bump before a signed build.
- [ ] Real-device pass on the next signed build — iOS Safari + Android Chrome
  with sound on; checklist in `docs/handoffs/lead-to-owner-device-pass.md`.
  Nothing about touch Virtuoso, chords, or sound is "done" until a person has
  played it on a phone.
- [x] Handwork note written from `PROVENANCE.md`; 30 s+ walkthrough captured
  — superseded by the 90 s review film
  (`rive/dawnchorus/build/morning/v2/film/dawn-chorus-review.mp4`, recipe +
  `--check` in `tools/walkthrough.mjs`);
  Contra submission and social posts drafted — **review pack:**
  `docs/handoffs/lead-to-owner-submission-review.md`.
- [ ] Post the Contra submission and the social post tagging @rive_app (after
  the owner review + device pass).
- [ ] Free-plan facts accepted: watermark, and "allow remixes" cannot be turned
  off.

---

## 9. Facts, risks, open questions

- **Publish allowance:** the CLI caps pushes + publishes per Workspace per
  month (Free: 50, resetting on the 1st UTC — `rive docs publishing`). Older
  notes: `papa` 50/50 used until Jan 1, 2027; `dawn-chorus-playtest` 47/50.
  Neither number can be re-read from the CLI or the account UI. Since Dec 25
  the project is pinned to `workspace: 1755191` (dawn-chorus-playtest) after
  removing the stale `pages:` block that pinned it to `papa`. Every signed
  build, push and Realm submission is metered; `--publish=realm --check` is not
  (unsigned, `allowance: null` in the JSON envelope).
- **Chords (Dec 25 — landed for route 1):** the score notation had no way to
  write a chord, which is why all five songs produced zero `chord`-eligible
  entries. `tools/compose.mjs` now accepts `A4+E5` (a `+` joins notes sounded
  together; `-` holds every note of the chord; a same-tick group keeps its own
  length), and `r1-first-light.score.mjs` carries four chords on the section
  turns — bar 12 `A4+C5`, bar 20 `E5+G5`, bar 24 `A5+E5`, bar 28 `A5+C6`,
  each a pair already inside its phrase's A-minor pentatonic. `songs.bin`
  rebuilt (11,310 bytes); `checkSong` 0 errors; headless `autopilot=4` on the
  shipped charts: virtuoso 153/153 `chords 4/4`, rhythm 122/122 `chords 4/4`,
  cruise 100/100 `chords 4/4` (logs in
  `rive/dawnchorus/build/core-chords/r1-*-shipped-chords.log`). A test in
  `tools/build-songs.test.mjs` locks the four chords at all three levels.
  **r2–r5 still carry none** — the same notation is ready for them; do not
  claim chords beyond route 1 until a route actually has one.
- **The file had no editor art until Dec 25:** `scene.rml`'s artboard was one
  gradient fill plus five `ScriptedLayout` nodes (`Hud`, `Game`, `Sound`,
  `World`, `Sky`); every visible thing is script-drawn or a 3D mesh blob, and
  the state machine's only animation is an empty 60 s `Live`. That is why the
  §6 rider/bike/musician list cannot be hand-made without a rig rewrite, and
  why the owner's pass is lettering / route cards / medals. Those seven groups
  now live in the artboard (ids `0:8000`–`0:8863`) with their transforms and
  opacity bound to `art*` view-model numbers; the rest of the file is still
  code-drawn, so `rive push`/`pull` would round-trip a file whose art is
  mostly code.
- **Daily ride clock (Dec 25):** `rive/os` exposes `time()`, `dateTable`,
  `date`; a probe in a headless run logged `time=1798166944 date=2026-12-25
  hour=2 iso=2026-12-25`, so the date seed works in the CLI runtime (the Realm
  player is untested). Wired Dec 25 (C2): 90 precomputed days in `songs.bin` v2,
  date read with `rive/os`, toggle on the routes screen.
- **Script-referenced assets need `exportFlags="1"` on CLI 1.16 (Dec 25):**
  the export drops assets that only scripts reach by name — `songs.bin`, the
  17 audio streams (mixes + stems), the 9 world `.cwm` blobs and `Inter.ttf`.
  A publish on 1.16.0 went out at 573 KB with none of them (no music, no
  charts) while `--publish=realm --check` still reported a 25 MB payload, so
  the check size is not proof the bytes are in the artifact. All 28 now carry
  `exportFlags="1"`; the live build has 19 audio streams and the `DSC1` song
  pack. The Dec 13 build predates this because 1.14.1 shipped them by default.
  If the CLI is bumped again, verify the built `.riv` size before publishing.
- **Routes 4–5 audio (Dec 25):** both are playable on our own synthesised mixes
  (`tools/render-mix.mjs`, key-aware, 96 kbps mono) — no ElevenLabs stems, so
  no new licensing exposure. They have no stems yet: one fallback mix plays and
  the musicians wake visually only (the HUD chorus glyphs are the fixed four).
- **Spike findings (Dec 11):** S1 artboard textures work in the 3D scene
  (one shared 1024² atlas is cheapest: 0.83 ms for five); S2 synth clock is
  drift-free over 60 s with onsets within 0.07 ms, but needs the threaded
  runtime, a cross-origin-isolated page, a first tap, and calibration (scripts
  cannot read output latency); S3 Realm starts from authored state — nothing
  persists, so no leaderboard until network access is proven; S4/S5 the new
  CLI carries `--publish=realm`, and a title in review takes updates at once.
- **Still unproven:** audio processors on iOS Safari on the hosted player;
  whether Realm lets scripts use the network; whether the Realm player exposes
  `rive/os` `time()` (it works in the CLI runtime — Dec 25 probe — but the
  hosted player is untested, and the daily ride depends on it); frame time on a
  real phone for the heavier shader work.
- **Open:** title; composer; streak-break ducking vs never-sleep; whether a
  rejected submission leaves any update path (assume no).
- **Dec 25 additions:** (a) ElevenLabs stem licensing is logged in
  `music/GENERATIONS.md`; on 2027-01-01 the owner confirmed generation on a
  paid plan and Indie Game status, so the current use is assessed as low
  contractual risk with threshold monitoring, not an open submission blocker.
  (b) "Dawn Chorus" is also an existing itch.io
  visual novel — the Realm title is now **SpinChain - Dawn Chorus** (Dec 25)
  so the search name is distinct; keep the prefix in posts and listings. (c) File
  size: current CLI warns over 10 MB (advice, not a refusal; Realm's limit is
  fetched per submit — the Dec 11 "100 MB" editor-panel figure is stale
  hearsay, do not plan around it). The 25.1 MB build embeds stems *and*
  fallback mixes for all routes plus a 2.9 MB rider mesh blob; the mixes are
  load-bearing for the non-threaded fallback, so trim meshes/bitrates before
  touching audio redundancy. (d) Harvest honesty: the main app's
  `@rive-app/react-canvas` runtime cannot load scripting `.riv` files — §1
  phase 3 ("through the app's existing Rive React runtime") means porting
  patterns to the current webgl2 runtime, not embedding this file.
- **After the deadline:** the Realm pays royalties on play time, so depth keeps
  paying — more routes, a route editor with share codes, weekly rides, and (if
  network is allowed) a leaderboard on our own service.

---

## 10. History (compressed)

The contest entry began as **Flowstate** (Luau pedal/flow game, then an
AnimaScript/GPU migration) and peaked as a 75-second time-attack with gates,
wisps and a citadel finish. A full-ride capture on Dec 11 showed the loop
itself was the problem (mash A/D, flow full in 5 s), so the stroke-rhythm rework
made every stroke judged against a per-phase target interval, and the Dec 11
owner session redirected the game to **Dawn Chorus**: instrument ride, rhythm
primitive, notes as the score. Checkpoints and evidence live in
`rive/flowstate/build/`, `rive/dawnchorus/build/`, `rive/spikes/`, and git
history on `rive-realm-dawn-chorus`. The Cloudway renderer architecture is in
`docs/RIVE-CLOUDWAY-ARCHITECTURE.md`.

**Dec 25:** login + email unblocked, `--publish=realm --check` passing, project
re-pinned to workspace 1755191; Core chord judging landed and route 1 now
ships four chords (score notation gained `A4+E5`); UI Virtuoso four-zone touch;
Music r4/r5 scores; Tools daily generator; CI gate covers dawnchorus; heavy
gates run in Daytona (`dawn-chorus-lead`).

---

## Appendix A — `songs.bin` v1/v2 (little-endian)

Version 1 is the layout below. **Version 2** (Dec 25, daily rides) appends,
after the last song:

```
u16  dailyCount
per daily:
  string date                      // YYYY-MM-DD
  u8     songIndex                 // which song the charts derive from
  u8     levelCount                // 3, in LEVEL_ORDER (virtuoso, rhythm, cruise)
    string levelName; u8 lanes; u16 noteCount
      u16 t; u8 laneMask; u16 len
```

`core/songpack.as` accepts both versions; `tools/build-songs.mjs` writes v2
with 90 daily rides (2026-12-25 .. 2027-03-24).

```
u32  magic 0x31435344 ("DCS1")
u16  version 1 or 2
u16  songCount
per song:
  string id, title, key            // ULEB128 length + UTF-8
  f32    bpm
  u8     beatsPerBar               // 4
  u16    bars
  u8     sectionCount
    string name; u16 startBar; u16 bars; u8 terrain; u8 gate
      // terrain: 0 flat, 1 hills, 2 descent, 3 climb, 4 ridge, 5 storm
  u8     musicianCount
    string id; u8 role; string stem; u8 wakeAtPhrase
      // role: 0 bass, 1 melody, 2 chord, 3 perc
  u8     stemCount
    string name; string file; u16 bars; u8 loop
  u16    leadCount
    u16 t; u16 len; u8 pitch; u8 phrase; u8 accent
  u8     levelCount                 // always 3: cruise, rhythm, virtuoso
    string levelName; u8 lanes; u16 noteCount
      u16 t; u8 laneMask; u16 len
        // laneMask bit i = lane i; multi-bit = one chord at one tick
```

Ticks are 12 per beat from tick 0 at the first downbeat; the 2-bar count-in is
before tick 0. Duration is `bars * beatsPerBar * 60 / bpm`. Built by
`node tools/build-songs.mjs` (deterministic; commit the blob with its JSON).
