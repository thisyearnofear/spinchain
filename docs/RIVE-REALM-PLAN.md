# Rive Realm Challenge — plan to a frontrunner position

Written 2026-12-11. Entries close **Dec 15, 11:59pm PST**; Rive staff review every title before it goes live, so the build has to be in review well before that. This plan is cut to that date and lists what continues afterwards.

## 1. Where we are

Judging is 40 points: concept 10, depth 10, human touch 10, interactive motion design 5, execution and polish 5. "Human touch" means work made or refined by hand in the Rive Editor, listed in the submission.

My estimate of the current build is 12–15 / 40. The strong entries (The Last Light, Museum Heist, DRIVE, Snow Day, Tell, Quietwork) look like 28–34. Our gaps, in order of points lost:

| Criterion | Today | Why |
|---|---|---|
| Human touch | ~1 / 10 | Nothing in the build was made in the editor. |
| Depth | ~3 / 10 | One 60-second ride, no menu, no levels. Rivals ship 12 heists, 40 stages, six tracks. |
| Concept | ~4 / 10 | "In Flow – Cloud Surfer" (scarfed rider on dawn clouds) and "Embrace" (rhythm brings a song in) are already live. |
| Motion design | ~2 / 5 | One dial and some shader feedback; no authored transitions or character states. |
| Polish | ~2 / 5 | No title, pause or how-to-play; rider mesh is weak; audio unjudged. |

What is worth keeping: the per-stroke judging core and its tests, the `autopilot` test hook, the full-bleed 3D pipeline and ribbon world, portrait layout, and the Daytona browser harnesses.

## 2. The redesign

### Concept: a ride you play like an instrument

Working title **Dawn Chorus** (drops "flow", which two live entries already own).

You ride a cloud road before sunrise. The road is the score: notes travel down it toward your wheels, and every stroke you land plays the lead line of the song. Each clean phrase wakes one of the sky's musicians — a creature with its own instrument — and a missed phrase lets one drift back to sleep. Reach the citadel with the whole chorus awake and the sun comes up.

Why this can score: nobody else in the field makes rhythm the way you ride; the music, the world and the score are one system; and every musician is a hand-drawn, hand-rigged character, which is exactly what the human-touch points ask for.

### Input and difficulty (decided Dec 11)

Rhythm is the primitive. The same song is played at three nested levels: every note on an easier level is a note of the harder one, at the same time and on the same side of the road.

| Level | Where | Lanes | What it asks |
|---|---|---|---|
| Cruise | phone, desktop, gamepad | 2 (left / right) | The pulse: mostly on-beat strokes that alternate like pedalling, tempo changes at gates |
| Rhythm | phone, desktop, gamepad | 2 (left / right) | Specific rhythms: off-beats, doubles, rests, holds (glide on descents), both together (hop) |
| Virtuoso | desktop and gamepad | 4 (D F J K, or LT LB RB RT) | The lead as written: the rhythm plus the specific key, with keys following pitch |

- Phone play is two thumbs, left and right halves of the screen. Desktop keeps A/D or arrows for the two-lane levels and adds the four-key level on top.
- Timing windows are the same on every level and are a player setting (relaxed, normal, strict). Levels differ in density and key travel, not in strictness.
- Strokes are judged against the song clock, not against the previous stroke, so specific rhythms are possible. A short sight-and-sound calibration is offered before the first ride.
- The road is the board: lanes, notes and the strike line at the wheels are drawn sharp, with no bloom or lens effect on them, and the rider never covers a lane.

### Songs and charts

- We own every note. Each song is written as data (lead, bass, chords, drums) and played by the synth, or rendered to stems if the synth spike fails. The Virtuoso chart is the lead exactly as written; Rhythm and Cruise are reductions of it made by fixed rules, so the keys you press are always the music you hear.
- Pedalling sections are composed so the strong beats alternate low and high, which makes the two-lane chart alternate left and right naturally.
- Hand limits are gates, not taste: minimum spacing for the same key and for any two notes, a cap on the busiest second, no chords on Cruise.
- A checker runs every song at every level through the game's own chart code (subset rule, spacing, density rising by level, length against the audio) before anyone plays it.
- You are the only ear: each build gives you one named song on the hardest level, and nothing about sound or chart feel is reported as done until you have played it.

### Structure

- **Five routes**, each 75–90 seconds with its own song, key, tempo map, palette, weather, landmark and ensemble of three or four musicians, ordered by measured density.
- **Three medals per route and level**: finish, accuracy, full chorus awake.
- **Streak and sprint**: clean phrases charge a sprint; firing it doubles the score and lights the whole road.
- **Ghost** of your best run on each route.
- **Daily ride**: a chart assembled from composed phrases, seeded by the date, the same for everyone.
- **Encore**: endless mode that keeps raising the tempo.
- **Unlocks**: riders, bikes and scarves as hand-drawn variants.
- **Screens**: title, route and level select, playable how-to-play with calibration, pause, results, settings.

### Rendering split

- 3D by code: sky, road, clouds, landmarks, weather, lighting, post.
- 2D by hand in the editor: the rider and bike, the musicians, banners and signs, medals, title lettering, route cards, HUD, cover tile. These go into the 3D world as live artboards drawn to textures (the CLI docs describe this for screens, signs and HUDs), and onto the HUD directly.

### Audio

First choice is a live synth in an AnimaScript audio processor: a small sequencer locked to the game beat, one voice per musician, stroke accents on top. Fallback is composed stems per route layered by volume on a fixed tempo per section. The spike on day 0 picks one.

## 3. Spikes — day 0, before anything is built on them

| # | Question | Pass | If it fails |
|---|---|---|---|
| S1 | Can an editor-made artboard with a state machine render to a texture on a quad in our 3D scene, with depth, at 60 fps on a phone? | Rider plus four musicians inside a 2 ms frame budget | Draw 2D characters as an overlay layer registered to projected anchors |
| S2 | Can a script synthesise the music and give the game a song clock accurate enough to judge against, in the hosted player and on iOS Safari after the first tap? | Click onsets within 1 ms offline; clock usable for ±45 ms windows; audible for two minutes with no dropouts | Composed stems on a fixed tempo per section, with the frame clock and a calibration offset |
| S3 | Does a Realm title allow `fetch`, and does anything persist between sessions? | A request succeeds from a published page | Session-only bests and a share code; no leaderboard |
| S4 | `rive . --publish=realm` needs a newer CLI (we are on 1.9.2; latest is 1.14.1). Does the project build identically after `rive update`? | Tests A–G pass, bench within 10 % | Stay on 1.9.2 and publish from the editor |
| S5 | How long does Realm review take, and can a title in review be updated? | Answer from a throwaway submission or Rive staff | Assume one shot; submit a day earlier |

### Spike results (Dec 11)

**S1 — yes.** A hand-authored artboard with its own view model draws into a canvas each frame and is sampled as a texture on a depth-tested quad in the 3D scene; it occludes and is occluded correctly, updates live, and works in the browser at phone resolution. Prototype and captures: `rive/spikes/s1-artboard-texture/`.

| Billboards | Render mean (ms, 960×600 headless) |
|---|---|
| none | 0.40 |
| 1 at 256² | 0.62 |
| 5, one canvas each | 1.30 |
| 5 sharing one 1024² atlas | 0.83 |

Rules that follow: one shared atlas canvas for all characters; no mipmaps on canvas textures, so size each character for its on-screen size; premultiplied blending; view-model defaults must be written in the RML or the web build starts with zeros.

**S2 — yes, with one condition.** An audio processor synthesises the track from data; click onsets land within 0.07 ms of schedule across a tempo change; the game reads the song position from the processor's own frame counter with no drift over 60 seconds. Prototype: `rive/spikes/s2-song-clock/`.

- On the web this needs the threaded runtime on a cross-origin-isolated page plus a first tap. The hosted `rive.to` pages and `rive.app/realm` both send the isolation headers, and other entries ship live synth audio there, so this should hold; it is not yet proven on our own hosted page or on iOS.
- Keyboard events carry no timestamp, so a key press is judged at the frame it arrives in (up to 17 ms late at 60 fps). Pointer events do carry one.
- Scripts cannot read output latency. The sandbox browser showed a steady 0.45 s lead between the processor and what the script sees, so the sight-and-sound calibration step is required, not optional.
- A plain headless run has no audio device; clock tests must use the audio-render mode.

**Open art question from S1.** The existing vector rider is drawn side-on. A note road needs the camera behind the rider in portrait, so the hand-drawn rider should be a three-quarter rear view with the legs visible, standing just off the lanes. That drawing is editor work and belongs on the human-touch list.

**S3 — answered by the CLI docs.** A Realm visit always starts from the file's authored state, so nothing persists between visits: bests, ghosts and medals are per session. Whether Realm lets scripts use the network is still unknown, so no leaderboard is planned.

**S4 — the new project is on 1.14.1; Flowstate is not yet.** `rive update` to 1.14.1 breaks six blob reads in `world3d.as` (an implicit conversion was removed), so the machine went back to 1.9.2. At Lead step 0 (Dec 11) the machine was switched to 1.14.1 for good: `rive/dawnchorus/` was scaffolded there and verifies, both spikes verify, and the six `BlobAsset` reads were handed to World (`docs/handoffs/lead-to-world-flowstate-1-14-1.md`). `--publish=realm` exists only in the new CLI, and Realm asks for the current release, so the new project was built on 1.14.1 from the start.

**S5 — answered by the CLI docs, no throwaway submission needed.** "A title still waiting for review takes the change at once. A live title keeps what players see until Rive approves the update." A rejected title cannot be updated, only resubmitted. `--publish=realm --check` runs every check and submits nothing. A title needs a cover (240–4096 px a side, at most 5 MB), a category and its controls, and can be declared "fills any screen" if it is laid out with layouts.

Two more facts from the same docs: where a browser cannot run threads, an audio processor fails at start and the game must carry on (so a pre-rendered mix is the fallback), and audio only starts at the first press, so the title screen must ask for one.

**ElevenLabs.** The repo's `.env` already holds a working key with music access. The account is on the Creator plan with about 66,000 credits until Dec 27; a two-minute v2.5 track shows as 1,800 credits. Eleven Music holds a stated BPM and key precisely enough to layer with other material, takes composition plans with exact section lengths, can follow an uploaded 30-second reference for feel, and has a stem-separation endpoint. The plan: our synth plays the lead (so every charted note is ours), ElevenLabs supplies the backing stems that fade in as musicians wake, plus ambience, one-shots and voice.


## 4. Workstreams

Each stream owns its files; nobody edits another stream's files without a handoff. The full briefs and the contracts between streams are in `docs/RIVE-REALM-AGENTS.md`.

| Stream | Owner | Owns | Delivers |
|---|---|---|---|
| A. Game core and charts | dev 1 | `game.as`, score and chart data, chart checker | Song clock, judging, lanes, score format, reduction rules, five charts at three levels, scoring, sprint, medals, ghost, daily, encore; autopilot and checker runs per song |
| B. Audio | dev 2 (ideally with a composer) | audio processor module, songs | Sequencer, voices, five composed songs with a lead worth playing, lead muted on a miss, mix; or the stem path |
| C. World | dev 3 | `world3d.as`, shaders, mesh bakes | Route palettes, weather and landmarks; artboard-texture billboards; phone performance |
| D. Front end | dev 4 | `scene.rml` screens, state machines | Title, route select, how-to-play, pause, results, settings, unlocks |
| E. Art and motion | you / an artist, in the Rive Editor | rider, musicians, lettering, medals, cards, cover | See section 5 |
| F. QA and release | me | harnesses, captures, submission | Daily device pass, review gates, Realm publish, video, posts |

With fewer developers, merge A+D and B+C. Stream E cannot be done by a developer or an agent and be claimed honestly.

## 5. Human touch — the list that goes in the submission

Made by hand in the Rive Editor, with a before/after capture of each:

1. Rider and bike: drawn, boned and skinned; hand-keyed pedal cycle, sprint, glide tuck, hop, bonk and finish celebration; blend states by effort; scarf follow-through.
2. Four to six musicians (for example a whale for bass, a flock for melody, bell-ringers at the citadel for chords): each with asleep, stirring and playing states keyed to the beat.
3. Title lettering and its reveal.
4. Five route cards and the three medal tiers.
5. Pedal dial and results choreography timing.
6. Animated cover tile for the Realm.

Rough size: 25–35 hours of editor work. If only a few hours are available, do the rider and two musicians well and say so plainly; a short honest list beats a long thin one.

## 6. Schedule

| Day | Goal | Gate |
|---|---|---|
| Thu Dec 11 | Decisions in section 8; spikes S1–S5; rider and one musician designed | Spike results written down; fallbacks chosen |
| Fri Dec 12 | Vertical slice: route 1 end to end — title, ride with three verbs, live music, vector rider in the world, one musician waking, results | You play it on a phone with sound. If it is not fun, fix the loop before adding content |
| Sat Dec 13 | Routes 2–4, remaining musicians, route select, how-to-play, medals, ghost. First Realm submission by end of day | Build in review |
| Sun Dec 14 | Route 5, daily and encore if green; unlocks; device QA; cover tile; record the walkthrough | Resubmit final if review allows |
| Mon Dec 15 | Buffer. Contra submission post, social post tagging @rive_app, handwork notes | Submitted with hours to spare |

Cut order if we fall behind: encore, daily ride, route 5, unlocks, sprint, the Virtuoso level on routes 4–5. Never cut: the handwork, the title-to-results loop, three finished routes.

## 7. How we keep the bar honest

- Each screen has a named reference frame from a live Realm entry beside our capture.
- A person plays every daily build on a real phone with sound; no item closes on a metric alone.
- Your decisions go in a dated list that every brief carries.
- Three passes with no visible gain on one axis means the method changes.
- Everything is committed to git from day 0 (nothing under `rive/` is tracked today).

## 8. Decisions needed now

1. ~~Concept~~ Decided Dec 11: the instrument ride, rhythm as the primitive, specific rhythms on phone and rhythm plus specific keys as the harder desktop level. Still open: is "Dawn Chorus" the title?
2. Who does the editor work, and how many hours do they have before Dec 13?
3. How many developers, and from when? The plan assumes four; two is workable with the merges above.
4. Audio: is a composer available for stems if the synth spike fails?
5. May I run `rive update` (spike S4) and make a throwaway Realm submission to learn the review time (S5)?

## 9. After the deadline

The Realm pays royalties on play time, so depth keeps paying: more routes, a route editor that exports share codes, weekly rides, and — if S3 passes — a leaderboard backed by our own service.
