# Dawn Chorus — agent responsibilities

Read `docs/RIVE-REALM-PLAN.md` first (what we are making and why), then `docs/RIVE-REALM-DECISIONS.md` (the owner's decisions, which outrank anything here), then your own section below. This file says who owns what, the contracts between streams, and what "done" means. Deadline: entries close **Dec 15, 11:59pm PST**; first Realm submission **Dec 13**.

## 1. Rules for every agent

1. **Stay in your files.** Each stream owns the paths in section 2. To change another stream's file or a contract in section 3, write the request in `docs/handoffs/<from>-to-<to>-<topic>.md` and tell the Lead; do not edit it yourself.
2. **Lead-only actions:** `rive push`, `rive pull`, every form of `--publish` (local signed builds included), `--unpublish`, merging to `rive-realm-dawn-chorus`, anything that spends money beyond your stated budget, and all communication with the owner about scope. **Publishes and pushes are metered per Workspace per month, and a local signed build counts as one** (the Free allowance of 50 ran out on Dec 11). Your loop is unmetered: `--verify`, `--screenshot`, `--commands`, `--render-audio`, `--bench`, the live preview. A browser needs a signed build, so browser runs happen on the Lead's gate builds; ask for one with a handoff note saying what it must prove.
3. **Git:** work in your own worktree on branch `dc/<stream>` cut from `rive-realm-dawn-chorus`. Small commits, no force-push, never commit `build/`, `node_modules/`, `.env*` or audio you have not logged. The Lead merges at the gates in section 5.
4. **CLI:** everyone uses the same Rive CLI version, set by the Lead in step 0. **The machine is on 1.14.1 as of Dec 11** — both spikes verify there; `docs/handoffs/lead-to-all-cli-1-14-1-and-scaffold.md` has the details, and Flowstate's six blob reads are handed to World. `rive docs`, `rive docs <topic>`, `rive docs --search <text>` and `$(rive samples --path)` are the API truth; read before guessing. Realm facts are in `rive docs publish-realm` (a copy from 1.14.1 is in `/tmp/flowstate-tour/realm-docs.txt`).
5. **This Mac is slow and shared.** Rive builds and headless captures must run here (the CLI is macOS-only), so keep them short and never loop them. Browsers run only in Daytona sandboxes named `dc-<stream>-<purpose>`; delete your own, leave `mise-remote2` alone. Nothing over 500 MB is downloaded without asking the Lead.
6. **Evidence, not claims.** A task is done when its check in your section passes and the capture, dump or number is in `rive/dawnchorus/build/<stream>/` with the path in your handoff note. Nothing about sound, feel or chart quality is "done" until the owner has played it.
7. **Secrets:** the ElevenLabs key is `ELEVENLABS_API_KEY` in the repo's `.env`. Never print it, log it, or put it in a file that is committed.
8. **Honest provenance.** Keep `rive/dawnchorus/PROVENANCE.md` current for anything you add: made by hand in the editor, authored as markup, generated (which tool), or taken from elsewhere (licence). The submission's handwork note is written from this file.

## 2. Project layout and ownership

One Rive project, `rive/dawnchorus/`, compiled into one `.riv`. Any number of `.rml`, `.as` and `.wgsl` files compile into that one file.

| Path | Owner | Contents |
|---|---|---|
| `rive.yaml`, `scene.rml` (root artboard, layers, script hookups, view models) | Lead | The composition root. Streams ask for hookups by handoff note. |
| `core/` | Core | `game.as` (clock reader, input, judging, scoring, chorus, ghost, daily), `songpack.as` (reader shared with Music) |
| `music/` | Music | `engine.as` (audio processor: stems + lead synth + accents), `songs/*.song.json`, `audio/` stems and one-shots, `GENERATIONS.md` |
| `world/` | World | `world3d.as`, `*.wgsl`, mesh packs, bake scripts |
| `ui/` | UI | `ui.rml` (screens, HUD, state machines), `ui.as` if needed |
| `art/` | Art | `rider.rml`, `musicians.rml`, `lettering.rml`, `medals.rml`, `cover/`, SVG sources |
| `tools/` | QA and tools | song compiler, chart reducer, chart checker, browser harness, bots |
| `build/<stream>/` | each stream | evidence; never committed |

Object ids in markup are `namespace:number`. Use namespace `0` and stay in your range so files never collide: Lead 1–999, Core 1000–1999, Music 2000–2999, World 3000–3999, UI 4000–7999, Art 8000–15999, Tools 16000–16999.

## 3. Contracts (v0 — change only through the Lead)

### 3.1 Time

- Musical time is in **ticks, 12 per beat**. One BPM per song for the challenge build; sections change feel and density, not tempo.
- The song clock comes from the audio processor: it publishes `{state, sampleRate, framesRendered, framesAtBeatZero}` through a `Snapshot`. `state`: 0 idle, 1 playing, 2 failed.
- Core derives `songSeconds = (framesRendered − framesAtBeatZero) / sampleRate`, interpolates between audio blocks with frame time, and applies the player's `audioOffsetMs`. Every song starts with a 2-bar count-in before tick 0.
- If the processor reports `failed` (no threads on that browser), Music plays the pre-rendered mix asset instead and Core runs the same clock from frame time started at that play call. The game must be fully playable on this path.
- Key presses carry no timestamp; they are judged at the frame they arrive in. Pointer presses use their `timeStamp` where it is non-zero.

### 3.2 Song and chart data

Source of truth is `music/songs/<id>.song.json`, written by Music:

```json
{
  "id": "r1-first-light", "title": "First Light", "bpm": 112, "beatsPerBar": 4,
  "key": "A minor", "bars": 40,
  "sections": [{ "name": "wake", "startBar": 0, "bars": 8, "terrain": "flat", "gate": false }],
  "lead": [{ "t": 96, "len": 12, "pitch": 69, "phrase": 1, "accent": false }],
  "musicians": [{ "id": "whale", "role": "bass", "stem": "r1_bass", "wakeAtPhrase": 2 }],
  "stems": [{ "name": "r1_bass", "file": "audio/r1_bass.ogg", "bars": 8, "loop": true }]
}
```

- `lead` is the featured part exactly as heard. Nothing is ever charted that is not a `lead` note.
- Tools turns each song into three charts, `build/tools/charts/<id>.<level>.json`: `{"lanes": 4 | 2, "notes": [{"t", "lane", "len", "chord": [lanes]}]}`.
  - **virtuoso** (4 lanes): every lead note; lane follows pitch within a phrase (same pitch, same lane; steps move one lane; a repeated phrase lands on the same lanes).
  - **rhythm** (2 lanes): lanes 0–1 become left, 2–3 become right; keeps about 80 % of notes by metric weight; holds and two-lane chords allowed.
  - **cruise** (2 lanes): a subset of rhythm; on-beat notes first; at most 2.6 notes a second; no chords.
  - Every easier note is a note of the level above at the same tick and side. Density rises with level on every song.
  - Hand gates: same lane at least 150 / 190 / 300 ms apart (virtuoso / rhythm / cruise); any two notes at least 85 ms apart; busiest second at most 10 / 6 / 3 notes.
- Tools compiles songs and charts into one blob, `songs.bin`, read by `core/songpack.as`. Core and Music both read that blob and nothing else.

### 3.3 Judging and scoring (Core)

- Windows, same on every level, player setting: normal ±45 / ±90 / ±135 ms (perfect / great / good); relaxed ×1.35; strict ×0.7.
- Inputs. Two-lane levels: left = `A`, `←`, `D`, `F`, left half of the screen, `LT`/`LB`; right = `→`, `J`, `K`, right half, `RB`/`RT`. Four-lane level: `D F J K` or `LT LB RB RT`. Sprint: `Space`, gamepad `A`, or the on-screen sprint badge.
- Holds: press in the window, release within the good window of the end. Chords: both lanes within 60 ms.
- Score per note 100 / 70 / 40 × `min(4, 1 + floor(streak / 10))`, doubled while sprinting. Accuracy = `(P + 0.7·G + 0.4·Gd) / judged`.
- A phrase is clean at 80 % of its notes. Each clean phrase adds 0.25 sprint charge. Musician *i* wakes when clean phrases reach its `wakeAtPhrase`; two failed phrases in a row put the most recent one back to sleep. A miss mutes the lead for that note.
- Nothing persists between visits (Realm gives no save), so bests, ghosts and medals live for the session; the daily ride is seeded from the date.

### 3.4 View model (`Game`, declared by the Lead in `scene.rml`)

| Property | Type | Writer | Readers |
|---|---|---|---|
| `screen` | enum title, routes, howto, calibrate, ride, pause, results | UI | all |
| `routeId`, `level` | number | UI | Core, Music, World |
| `audioOffsetMs`, `pictureOffsetMs`, `windowSetting`, `noteSpeed` | number | UI | Core, World |
| `songTicks`, `songSeconds`, `beatPhase`, `bar`, `sectionIndex` | number | Core | World, UI, Art via World |
| `clockState` | number (0 idle, 1 audio, 2 fallback) | Core | UI |
| `score`, `streak`, `multiplier`, `accuracy`, `sprintCharge`, `sprinting` | number / boolean | Core | UI, World |
| `hitSeq`, `hitLane`, `hitGrade` | number | Core (increments `hitSeq` per judged note) | World, UI, Music |
| `awake0` … `awake5` | number 0–1 | Core | World, Music, UI |
| `phraseSeq`, `phraseClean` | number / boolean | Core | World, UI |
| `started`, `finished`, `paused` | boolean | Core | all |
| `resultLine`, `medals` | string / number | Core | UI |
| `autopilot` | number (0 off, 1 perfect, 2 late, 3 random misses) | tests | Core |

### 3.5 The board (World draws it; Core defines what is on it)

- The road is the board. Four lane centres at x = −0.9, −0.3, +0.3, +0.9 world units (two-lane levels use ±0.6). Core gives World the next 64 notes as `(lane, ticksUntilStrike, lenTicks, state)` each frame through a shared buffer agreed between the two streams.
- The **strike line is the bike's lantern ring**, drawn on the road ahead of the rider, so the rider never covers a lane between the strike line and the horizon in any orientation. Notes travel for 2.4 s on cruise, 2.1 s on rhythm, 1.9 s on virtuoso, divided by `noteSpeed`.
- Lanes, notes and the ring are drawn after tone-mapping with no bloom, lens or fog applied, in lane colours that are at least 28 L* above the road under them. No world effect, musician or HUD element may cross the lane corridor.
- The camera never shakes. World motion follows bars and phrases.

### 3.6 Characters (Art makes them; World and UI place them)

- Each character is its own artboard with a state machine named `Main`, transparent background, origin at bottom-centre: rider 512×512, musicians 384×384.
- Rider view model `Rider`: `beatPhase` 0–1, `cadence` 0–1, `lean` −1..1, `mode` enum ride, glide, hop, sprint, bonk, celebrate, triggers `strokeL`, `strokeR`. Drawn as a **three-quarter rear view** with the legs visible.
- Musician view model `Musician`: `awake` 0–1, `beatPhase` 0–1, trigger `note`.
- World draws all in-world characters into **one shared atlas canvas** (S1 measured 0.83 ms for five characters that way against 1.30 ms with a canvas each). Canvas textures have no mipmaps, so each character is sized for its largest on-screen size. Every view-model default is written in the markup, or the web build starts from zero.

### 3.7 Budgets

- Phone: 60 fps on a three-year-old phone at 390×844 @3x, with automatic quality step-down (`rive docs gpu-performance`, "adapt quality to the device"). At most two full-screen render targets on phones.
- `.riv` size: check with `--publish=realm --check` (Lead) at every gate; cover image at most 5 MB, 240–4096 px a side.
- The title is submitted as "fills any screen", so every screen and HUD element is placed with layouts and checked at 390×844, 844×390 and 1600×700.

## 4. Streams

### Lead (integration and release)

- **Mission:** one coherent game that the owner approves; nothing ships that a person has not played.
- **Step 0 (before others start):** create `rive/dawnchorus/` with the layout above, the `Game` view model, empty script hookups per stream and a build that verifies; switch the machine to CLI 1.14.1 and confirm the scaffold and both spikes build; announce the switch. Flowstate needs six `BlobAsset` reads made explicit to build on 1.14.1 — hand that to World.
- **Ongoing:** owns contracts and `DECISIONS.md`; merges at gates; runs the full build and the phone/desktop/wide captures; publishes playtest pages; runs `--publish=realm --check`, then the submission; writes the Contra post, the handwork note from `PROVENANCE.md`, and the walkthrough capture plan.
- **Done when:** the Dec 13 build is in Realm review and the owner has played it.

### Core (game logic and charts-in-play)

- **Mission:** the keys you press are the music you hear, judged fairly on every device.
- **Owns:** `core/`.
- **First tasks:** (1) clock reader on top of the S2 prototype (`rive/spikes/s2-song-clock`) including the fallback clock; (2) input mapping, judging, holds and chords against `songs.bin` from Tools (use the Tools test song until Music delivers); (3) scoring, streak, sprint, phrases, chorus wake/sleep; (4) note buffer for World; (5) `autopilot` modes; (6) calibration logic for UI; (7) ghost, daily seed, encore.
- **Done when:** with `autopilot=1` every song at every level ends at 100 % accuracy and the note count on the results line equals the chart file's; real key presses scheduled off the audio clock land with mean error under 5 ms headless (`--render-audio`); offsets of ±80 ms in `audioOffsetMs` keep those presses perfect; the fallback clock passes the same test.
- **Not yours:** drawing anything, sound, chart reduction rules.

### Music (engine, songs, sound)

- **Mission:** five songs with a lead worth playing, heard on time, that build as the chorus wakes.
- **Owns:** `music/`.
- **Engine:** one audio processor is the whole mix — looped backing stems (one per musician) with gains driven by `awake0…5`, the lead voice played from the score (muted per missed note via `hitSeq`/`hitGrade`), per-lane hit ticks, and one-shots. Publish the clock of 3.1. First hour: confirm how a processor reads decoded audio assets (`rive docs animascript/api/audio`: streams / blobs); if it cannot, schedule stems with `Audio.playAtFrame` and measure the offset to the processor clock. Also build the fallback: a pre-rendered full mix per song (render it with `--render-audio`).
- **Songs:** written as data, lead first. Pedalling sections alternate low and high on strong beats so the two-lane chart alternates sides. One BPM per song, rising across the five routes (about 100 to 150), 75–90 s each, each with a hook that returns.
- **ElevenLabs:** use it for backing stems, ambience, one-shots and voice — never for the lead. Eleven Music holds a stated BPM and key well enough to layer with other material; prompt each stem as a loop with exclusions ("eight bars, 112 BPM, A minor, no melody — just drums"), use `model_id: music_v2_5`, composition plans when section lengths must be exact, your own rendered lead as an Audio Reference for feel, and stem separation only as a repair tool. Verify every stem offline (tempo, downbeat offset, loop seam) before it enters the build; trim to exact bar length at 48 kHz. Sound effects and voice lines (count-in, route names) come from the same account. **Budget: 30,000 credits** (about 900 per minute of music at v2.5; the account has about 66,000 until Dec 27). Log every generation in `music/GENERATIONS.md` with prompt, seed, length and credits.
- **Done when:** lead onsets land within 1 ms of the score offline; every charted note's attack is audible over the mix; a stem toggled by `awake` enters on a bar line with no click; loudness is even across songs; the owner has listened to song 1 on headphones and on a phone speaker.
- **Not yours:** which notes are charted on which lane (Tools), judging (Core).

### World (renderer and board)

- **Mission:** a road you can read at speed in a world that plays along.
- **Owns:** `world/`.
- **First tasks:** (1) make Flowstate's renderer build on CLI 1.14.1 and move it into `world/`; (2) camera for the board: raised and pitched down, rider in the bottom third, lantern ring ahead of the rider, portrait and landscape; (3) the board of 3.5 drawn from Core's note buffer with a test chart; (4) character atlas and billboards per 3.6 (start from `rive/spikes/s1-artboard-texture`); (5) five route looks (palette, weather, landmark) driven by `routeId` and `sectionIndex`; (6) musicians placed beside the road, reacting to `awake` and `beatPhase`; (7) automatic quality step-down.
- **Done when:** a capture with lanes in flat test colours shows no pixel of rider, musician or effect inside the lane corridor at 390×844, 844×390 and 1600×700; an in-page probe at the ring shows notes on every frame for two minutes; lane contrast is measured and meets 3.5; frame time on the published page on a real phone holds 60 fps or steps quality down without a hitch.
- **Not yours:** what a hit means (Core), the look of characters (Art), HUD and menus (UI).

### UI (screens, HUD, motion)

- **Mission:** a stranger gets from the title to playing in under 20 seconds and always knows the streak, the chorus and the sprint.
- **Owns:** `ui/`.
- **First tasks:** (1) screen state machine on `screen` with authored transitions; (2) title (press to start, which also unlocks audio), route and level select (level availability depends on input device), playable how-to-play, sight-and-sound calibration (a dot landing on a ring with a click; arrow keys or drag to nudge), pause with a count-in on resume, results with medals, settings; (3) HUD: streak and multiplier, chorus portraits, sprint badge showing charge, READY and time left; quieter than the notes and outside the lane corridor; (4) all placement with layouts for "fills any screen".
- **Done when:** every screen is captured at the three sizes with no clipped or overlapping text; keyboard, touch and gamepad reach every control; calibration offsets of ±80 ms line the dot and click up; the results note count matches the chart.
- **Not yours:** drawing the board or the world; game rules.

### Art (characters, lettering, cover — in the Rive Editor)

- **Mission:** the hand of an artist is visible in every character and screen.
- **Owns:** `art/`.
- **How:** design each piece as clean SVG or markup, bring it into the Rive file, then do the rigging, keying and refinement in the Rive Editor (the owner's browser session, through the ego-browser skill; file access is arranged by the Lead with `rive push` / `rive pull`). After the CLI switch read `rive docs drawing` (SVG import), `rive docs rigging`, `rive docs easing` (blend states, joysticks) and the experimental editor workspace topics.
- **Deliver, in order:** rider (three-quarter rear, boned; pedal cycle driven by `beatPhase`, stroke accents, glide, hop, sprint, bonk, celebrate; scarf follow-through); first musician with asleep, stirring and playing states; title lettering and reveal; remaining musicians (three or four per route share a family look); medals; route cards; animated cover (`coverRiv`, under 5 MB) and a still cover.
- **Done when:** each character passes its interface in 3.6 in a headless capture at every `mode`; captures at play size beside a named reference frame from a live Realm entry; `PROVENANCE.md` states truthfully what was drawn or keyed in the editor and what was generated or authored as markup. The owner decides how the handwork is described in the submission and may want to add their own passes.
- **Not yours:** where characters stand or how big they are on screen (World, UI).

### QA and tools

- **Mission:** find what the owner would find, before the owner has to.
- **Owns:** `tools/`.
- **Constraint:** browser runs need a signed build from the Lead; everything else must be provable headless.
- **First tasks:** (1) a test song and the song compiler to `songs.bin`; (2) the chart reducer and checker (subset rule, hand gates, density rising by level, length against audio) running every song at every level in seconds through the same reader the game uses; (3) browser harness on the threaded runtime with isolation headers (start from `rive/spikes/s2-song-clock/web`) plus bots: perfect, human-like jitter, masher, idle; (4) captures at the three sizes per gate, contact sheets, lane-corridor and contrast probes; (5) a cold-load and memory pass on the published page.
- **Done when:** the checker and bots run from one command and fail loudly; each class of defect the owner reports gets a check that would have caught it.
- **Not yours:** fixing what you find in another stream's files — file it.

## 5. Order of work and gates

| When | Gate | Needs |
|---|---|---|
| Step 0 | Scaffold builds on the agreed CLI; contracts frozen at v0 | Lead |
| Fri Dec 12, midday | **Tone test:** test song, board with notes, clock, one key judged, on a phone with sound | Core, Music, World, Tools |
| Fri Dec 12, night | **Vertical slice:** route 1 at three levels, title → calibrate → ride → results, rider and one musician in the world | all |
| Sat Dec 13 | Routes 2–4, HUD complete, first Realm submission (changes land at once while it waits for review) | all |
| Sun Dec 14 | Route 5, daily, encore, device pass, cover, walkthrough capture | all |
| Mon Dec 15 | Buffer and submission post | Lead |

Cut order if behind: encore, daily, route 5, unlocks, sprint, virtuoso on routes 4–5. Never cut: three finished routes, calibration, the fallback clock, honest provenance.

## 6. Known facts and open risks

- Proven: artboard textures in the 3D scene (S1); synth audio with a drift-free song clock (S2); the hosted pages and the Realm are cross-origin isolated. Evidence in `rive/spikes/`.
- **Blocked until the owner acts:** the Workspace's monthly CLI allowance is used up (50 of 50, resets Jan 1), so no signed build, web page, push or Realm submission can be made until the plan is upgraded.
- Not yet proven: audio processors on iOS Safari on the hosted player; whether a processor can read decoded stem audio directly; whether Realm lets scripts use the network (no leaderboard is planned until this is known).
- A rejected Realm title cannot be updated, only resubmitted, so the first submission must already be presentable.
- On the free plan the title may have to be remixable; the Lead confirms before submitting.
