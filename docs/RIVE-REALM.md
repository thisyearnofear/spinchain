# Rive Realm Challenge — Dawn Chorus

Single living doc. Consolidated 2026-12-13 from the former `RIVE-REALM-PLAN.md`,
`RIVE-REALM-AGENTS.md`, `RIVE-REALM-DECISIONS.md` and
`RIVE-REALM-T5-FUN-REDIRECT.md`; those files are gone, this one replaces them.
Point-in-time handoffs stay in `docs/handoffs/`.

**Deadline: January 1, 2027, 11:59pm PT** — extended from Dec 15. Sources, both
after the original date: Rive's Contra post (Dec 11), "Rive Realm Challenge
Deadline Extended to January 1st!"; Guido Rosso on Threads (Dec 12), "Enter the
Rive Realm Challenge by January 1 for a shot at $10K." The Contra tile read
"$10K · 19d left" on Dec 13.

Target submission: **Dec 28–30**, not Jan 1 (holiday, staff review, and the
`papa` Workspace allowance resets on Jan 1). A title still in review takes
updates at once; a live title keeps what players see until approval; a rejected
title can only be resubmitted.

---

## 1. The game

Working title **Dawn Chorus**. You ride a cloud road before sunrise. The road is
the score: notes travel down it toward your wheels, and every stroke lands the
lead line of the song. Play wakes the sky's musicians one by one; the ride ends
at the citadel where the whole chorus awake brings the sun up.

- **Rhythm is the primitive.** The same song is played at three nested levels;
  every easier note is a note of the harder level at the same tick and side.
- **The floor is a ride, not silence.** Zero input still gives a complete,
  alive ride: backing stems, ambient world, a ghost lead that carries you after
  four misses. Hits *add* — melody, speed, light, musicians. Nothing is
  removed as punishment. This inversion (Dec 11, after "why does this look like
  Guitar Hero?") is the core design commitment.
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
| Virtuoso | desktop, gamepad, phone (4-zone touch) | 4 (D F J K / LT LB RB RT) | The lead as written: rhythm plus the specific key, keys following pitch |

Two-lane: left = `A` `←` `D` `F`, left screen half, `LT`/`LB`; right = `→` `J`
`K`, right half, `RB`/`RT`. Timing windows are identical on every level and are
a player setting; levels differ in density and key travel. A sight-and-sound
calibration runs before the first ride (scripts cannot read output latency; the
measured lead was ~0.45 s, so calibration is required).

### Songs, charts, structure

- Every song is our data (lead, bass, chords, drums), 75–90 s, one BPM per
  song, rising across five routes (~100–150). The synth plays the lead;
  ElevenLabs supplies backing stems that layer in as musicians wake, plus
  ambience, one-shots and voice.
- Charts are reductions of the lead by fixed rules, so the keys you press are
  always the music you hear.
- Five routes, each with its own palette, weather, landmark and 3–4 musicians.
- Depth: three medals per route and level (finish, 90 % accuracy, full chorus),
  streak/multiplier, sprint, ghost of the best session run, **daily ride**
  (date-seeded chart from composed phrases), **encore** (endless, rising tempo),
  unlocks (riders, bikes, scarves).

### Rendering split

3D by code (`world3d.as`, WGSL): sky, road, clouds, landmarks, weather,
lighting, post. 2D by hand in the editor: rider and bike, musicians, lettering,
medals, route cards, HUD art, cover — as artboard textures in the 3D world and
directly on the HUD.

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

Estimate at the T5 playtest build: **~15–18 / 40**. Frontrunners (The Last
Light, Museum Heist, DRIVE, Snow Day, Tell, Quietwork) look like 28–34.

| Criterion | Now | Gap |
|---|---|---|
| Human touch | ~1 / 10 | Still nothing in the build made in the editor. Only the owner/artist can close this. |
| Depth | ~4 / 10 | One song per route × 3 routes; holds are in core locally, chord judging is still absent; no daily/encore/ghost, no unlocks. |
| Concept | ~5 / 10 | Instrument ride is differentiated; two live entries already own "flow" and rhythm-brings-a-song. |
| Motion design | ~3 / 5 | Groove, beat bead, wake flourishes; no authored transitions or character states yet. |
| Polish | ~3 / 5 | Labelled results, early/late, hidden notes on sync; weak rider mesh, no god rays, audio unjudged. |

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

### Depth track (started Dec 13 — current focus)

Ordered by depth points per day of work:

1. **Holds** (landed Dec 13, pending signed-build pass) and **two-lane
   chords** (to do). Chart data already carries `len` and `laneMask`; the board
   draws ribbons and chord links. Holds judge the head on press and pay a
   small bonus when the tail is held to its release point (auto-completed if
   the key stays down; an early release just forfeits the bonus — nothing is
   taken away), with release handling for keyboard, pointer and gamepad and a
   `autopilot=4` regression hook that drives the real press path. Chords still
   judge lane-by-lane; the 60 ms both-lanes rule is the next piece.
2. **Virtuoso as a real touch mode.** The pointer already maps to four zones at
   level 2; it needs visual affordances (four thumb targets, lane labels), a
   device pass, and the route screen to stop implying a keyboard is required.
3. **Daily ride** — a chart assembled from composed phrases, seeded by the
   date, identical for everyone. Reason to come back; cheap with the existing
   phrase data.
4. **Encore** — endless mode that keeps raising tempo (section tempo map, not
   per-song BPM).
5. **Ghost** of the best session run.
6. **Routes 4 and 5** with their own songs and musicians (Music + Tools first,
   then chart reduction through the checker).
7. **Unlocks** (riders/bikes/scarves as hand-drawn variants — pairs with the
   editor pass).

Every item is gated by the chart checker (subset rule, hand spacing, density
rising by level, length against audio) and by `autopilot` runs at all levels.

### Editor / human-touch track (critical path, owner sessions)

Rider + bike first (hero), then three musicians, title lettering, medals and
route cards, then the animated cover. Agents prep artboards, bones/skins and
state machines before each session so the owner's time is drawing and keying;
before/after captures feed the submission list. See §6.

### Schedule

| Window | Goal | Gate |
|---|---|---|
| Dec 13–19 | Chord judging; Virtuoso touch; daily ride; first editor session on the rider | Autopilot clean at all levels; owner plays holds/chords on a phone |
| Dec 20–27 | Encore, ghost, routes 4–5, unlocks; deferred polish (shaders, rig lean/wheelie/birds, lite mode, stereo pan, 2 dB duck, haptics, quantize) | Checker green on five songs × three levels; phone pass each day |
| Dec 28–30 | Freeze: device QA at 390×844 / 844×390 / 1600×700, cover tile, walkthrough capture, handwork note, **Realm submission** | `--publish=realm --check` clean; owner plays the frozen build |
| Dec 31–Jan 1 | Buffer only. Never depend on Jan 1 (holiday, review, allowance reset) | — |

**Cut order if behind:** encore → daily → route 5 → unlocks → sprint → Virtuoso
on routes 4–5. **Never cut:** the handwork, the title-to-results loop, three
finished routes, calibration, the fallback clock, honest provenance.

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
4. **CLI 1.14.1** (`~/.rive/bin/rive`, macOS arm64). `rive docs`, `rive schema`,
   `$(rive samples --path)` are the API truth — check before guessing.
5. **CPU:** this Mac is constrained. Heavy work (node test matrices, browser
   harnesses, capture sweeps, encodes) runs in Daytona sandboxes named
   `dc-<stream>-<purpose>` via the `daytona` CLI; delete your own, leave
   `mise-remote2`/`mise-remote3` alone. Keep Rive CLI invocations single and
   short; never loop builds locally. Nothing over 500 MB is downloaded without
   asking the Lead.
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
(0 off, 1 perfect, 2 late, 3 random misses, 4 real press path including holds).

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

Made by hand in the Rive Editor, each with a before/after capture:

1. Rider and bike: drawn, boned, skinned; hand-keyed pedal cycle, sprint, glide
   tuck, hop, bonk, finish celebration; blend states by effort; scarf
   follow-through.
2. Three to six musicians (whale bass, flock melody, citadel bell-ringers for
   chords…): each with asleep, stirring and playing states keyed to the beat.
3. Title lettering and its reveal.
4. Five route cards and the three medal tiers.
5. Pedal dial and results choreography timing.
6. Animated cover tile for the Realm.

Rough size: 25–35 hours of editor work. With less time, do the rider and two
musicians well and say so plainly — a short honest list beats a long thin one.
`PROVENANCE.md` is the source for the submission's handwork note.

---

## 7. Playtest build and feedback status

**Live:** https://dawn-chorus-emkl4k3uv07.qoder.website/ — signed T5 build
(25,102,528 bytes), three routes × three levels, title → routes → how-to →
calibrate → ride → results.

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
drawing as active holds. Headless fallback-path checks are in
`rive/dawnchorus/build/review/`: pause keeps `songSeconds` frozen, a drifted
finger releases the original lane, a held tail pays its bonus, a 0.65 s late
stroke inside resume grace is accepted as good/late, and `autopilot=4` finishes
First Light rhythm 119/119 with all 10 holds. These still need the next signed
build and a phone pass.

Deferred to the depth/polish tracks: chord judging, Virtuoso touch affordances,
seeded/daily charts, god rays/shimmer, rig lean/wheelie/birds, lite mode,
haptics, stereo pan, 2 dB duck, late-note quantize. Locked route rows are
low-contrast (known polish).

Caveats: Free plan watermark on the signed build; ~25 MB first load (trim
toward 10 MB); sound required; Qoder badge bottom-right.

---

## 8. Submission checklist

- [ ] **Owner: confirm the Rive account email** (link sent to
  papaandthejimjams@gmail.com). `--publish=realm --check` currently refuses
  with "Please confirm your email address."
- [ ] Cover (240–4096 px/side, ≤ 5 MB), category (Game), controls (Keyboard and
  mouse, Gamepad, Touch) — metadata drafted in `rive.yaml`.
- [ ] `rive . --publish=realm --check` clean; fix every reported issue.
- [ ] Signed Realm publish from a Workspace with allowance (playtest Workspace
  has 47/50 left; `papa` is 50/50 and resets Jan 1, 2027).
- [ ] Handwork note written from `PROVENANCE.md`; walkthrough capture; Contra
  submission post; social post tagging @rive_app.
- [ ] Free-plan facts accepted: watermark, and "allow remixes" cannot be turned
  off.

---

## 9. Facts, risks, open questions

- **Publish allowance:** `papa` 50/50 used until Jan 1, 2027; `dawn-chorus-
  playtest` at 47/50. Every signed build, push and Realm submission is metered;
  `--publish=realm --check` is not (unsigned).
- **Spike findings (Dec 11):** S1 artboard textures work in the 3D scene
  (one shared 1024² atlas is cheapest: 0.83 ms for five); S2 synth clock is
  drift-free over 60 s with onsets within 0.07 ms, but needs the threaded
  runtime, a cross-origin-isolated page, a first tap, and calibration (scripts
  cannot read output latency); S3 Realm starts from authored state — nothing
  persists, so no leaderboard until network access is proven; S4/S5 the new
  CLI carries `--publish=realm`, and a title in review takes updates at once.
- **Still unproven:** audio processors on iOS Safari on the hosted player;
  whether Realm lets scripts use the network; frame time on a real phone for
  the heavier shader work.
- **Open:** title; composer; streak-break ducking vs never-sleep; whether a
  rejected submission leaves any update path (assume no).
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

---

## Appendix A — `songs.bin` v1 (little-endian)

```
u32  magic 0x31435344 ("DCS1")
u16  version 1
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
