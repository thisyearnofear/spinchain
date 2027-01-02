# Dawn Chorus — Dev A state/event contract

**Owner:** Dev A (systems conductor) · `rive/dawnchorus/core/game.as`, ViewModel
bindings in `rive/dawnchorus/scene.rml`.
**Status:** frozen for the 35+ rescue; extended by the playable-orchestra pass 2.
Everything visual should read these properties from the `Game` ViewModel
instead of inferring effects ad hoc.

## Rules

- The song clock (`songSeconds`) is never paused, slowed or dilated by any
  cast. Cast timestamps use `clockSeconds()` (song clock) so pauses freeze
  them with the chart.
- `castWave()` is the only Dawnwave cast function; `activateFirstLight()` is
  the only First Light cast path (Space / gamepad south / sigil tap / finale
  fallback all route through it).
- Waves and First Light flags are zeroed off the ride (`waveSeq`, `waveAt`,
  `wavePower`, `phrasePower`, `firstLightReady`, `firstLightActive`,
  `firstLightLeft` publish 0 on title, routes, results and cover). Persistent
  lit state on the world should be driven by `awake*`, `cleanPhrases`,
  `dawn`, `progress` and `finale`, not by a stale wave.
- `worldWoken` and `dawnGrade` are live during the ride and frozen at finish
  from `finalWoken`; results values do not drift after the song ends.

## Event/cast properties

| Property | Type | Range / meaning |
|---|---|---|
| `cleanPhrases` | number | count of clean phrases this run |
| `waveSeq` | number | increments on every cast; 0 off-ride. Edge-detect change to start a wave. |
| `wavePower` | number | power of the wave identified by `waveSeq`: `1.0` clean phrase, `1.5` clean phrase while First Light is active, `2.0` First Light. Bells Resonance adds `+0.25` (clean) or `+0.5` (First Light). |
| `phrasePower` | number | mirror of `wavePower` for HUD/boards |
| `waveAt` | number | song-clock seconds (`songSeconds` domain) when the latest wave was cast; 0 off-ride |
| `phraseAt` | number | song-clock seconds when the latest phrase finished |
| `firstLightSeq` | number | increments on every First Light activation |
| `firstLightAt` | number | song-clock seconds of the latest First Light cast |
| `firstLightLeft` | number | seconds of First Light remaining (`0..4`); 0 when inactive/off-ride |
| `firstLightRelease` | number | seconds of the First Light release tail remaining (0 when none). Presentation/musical resolution only: it never extends the score bonus (`firstLightLeft`), never re-opens READY and is 0 off-ride. |
| `wakeSeq` | number | increments for each musician wake event |
| `wakeAt` | number | song-clock seconds of the latest wake event |
| `wakeWho` | number | musician index of the latest wake event (`-1` none) |
| `duskRelapse` | number | `0..1` normalized dusk-relapse signal: miss adds 0.14, broken phrase adds 0.30, decays about 1.4/s; use for desaturation/relapse visuals |

Existing aliases kept for the HUD/world: `sprintCharge` (`0..1`, same as First
Light charge), `sprinting` (same as First Light active), `phraseSeq`,
`phraseClean` (latest phrase bool), `awake0..awake5`, `whaleWake`, `groove`,
`dawn`, `progress`, `finale`, `medals`.

## First Light

- Accurate play charges `sprintCharge`: perfect `+0.08`, great `+0.03`, good `0`.
  Flock Tailwind (`awake0`) multiplies that gain by `1.35`.
- Charge caps at `1.0` and waits: `firstLightReady = 1`, no automatic
  activation before the finale.
- Activation inputs while riding and after the count-in:
  - keyboard `Space` (key 32)
  - gamepad `south`
  - touch in the top-right sigil/meter shelf: `x >= 0.66 * width`,
    `0 <= y <= 170`; only consumed when READY, so it never steals a lane tap
    at any other time
- Activation: 4.0 seconds of `firstLightActive = 1`, double points, pinned
  high momentum, a `wavePower` 2.0 cast, groove `+0.22`, dawn target `+0.14`,
  and a small dusk-relapse reduction.
- Release tail (live remix): when the four-second `firstLightLeft` ends
  naturally, `beginFirstLightRelease()` sets `firstLightRelease` to the time
  until the next 8th subdivision on the song clock (one short musical tail)
  and increments the `releaseSeq` knob. Points still read `firstLightLeft`
  only, so the bonus is never extended; the tail freezes with the chart on
  pause. `world/sky3d.as` reads it to fade the First Light visual layer
  through the tail (chest, camera push, mesh First Light, sky heat, road
  veins and release glow), and the engine answers the edge with a soft A
  then a fifth above the cast root landing on the next 8th subdivision.
- Saved vs spent: `firstLightReady` (saved, waiting) versus
  `firstLightActive` (spent, four-second bonus) remains the comparison pair;
  the release tail is a third, non-scoring state after spent ends.
- Finale fallback: if a ready First Light is unspent when the last 8 bars
  begin (or becomes ready during them), `maybeAutoFirstLight()` releases it
  automatically; `finish()` also releases any full unspent charge before the
  results freeze.

## Performance score and live remix (First Light)

- **Arrangement conductor (engine, route 1).** The processor runs a 16th-note
  grid on the consumed-frame clock from `bridgeStart`, so stalls and pauses
  freeze the band with the stems. Flock and whale have different jobs and
  different timing rather than one shared loop:
  - **Flock (`m0`, shaker slot 2):** a syncopated 16th seed-shaker pattern
    with rests, ghosts and a phrase-end roll, varied across a four-bar cycle;
    it yields to the recorded drums at bar 16.
  - **Whale (`m1`, breath slot 5 + bass slot 3):** a soft breath swells
    across beats 1–3, then a low tail stroke lands on the beat-4 accent; the
    second bar stays open and answers late (beat 3 / offbeat 4). It yields to
    the recorded bass at bar 24.
- **Spent First Light layer (route 1).** `knobValues.firstLight` and
  `knobValues.remixTail` carry active/tail state to the engine:
  - the cast sets `duck` (pad + recorded stems dip up to 26% and recover over
    ~0.55 s) and schedules a short rim/shaker fill on the next 8th subdivision;
  - while active, the arranger adds offbeat shaker shimmer, a quiet bass
    reply on the offbeats and a rim answer; perfect player strokes carry a
    short octave shimmer (`fireLead`), so the same phrase with First Light
    saved is a dry single bell and with it spent is a fuller articulation;
  - on release the active layer stops, a soft A sounds immediately and the
    fifth lands on the next 8th subdivision; the release tail keeps only a
    quiet shaker thread that fades with `remixTail`.
- **Player/band rest answers (`scheduleAnswer` / `fireDueAnswers`).** After
  any successful judgment (grades perfect/great/good), if any band member is
  awake and the chart leaves a rest of at least 0.26 s after the note, the
  game queues a short A-minor-pentatonic answer in that gap: two soft
  descending notes, or three and slightly brighter while First Light is
  active, with the last note starting at least 60 ms before the next chart
  note. Answers use the engine's own `answerSeq` trigger and a dry
  wood-and-glass answer voice (kind 3), on a 0.15/0.18 s grid, and fire on
  the  song clock. A missed note never schedules an answer, so it leaves a
  hole nobody fills; no answer is placed on the struck tick. Answers run on
  live-engine routes 1–3; the fallback and click paths do not schedule them
  (routes 4–5 and stem-failure fallback are P2). `finish()` logs the total as
  `band answers N`.
- **Autopilot evidence.** Mode 4 spends early, mode 1 holds for the finale
  fallback; both use the same chart and note judgments, so the pair compares
  saved versus spent directly.

## Musician abilities

- **Whale — Sustain** (`awake1`): the first missed note in each phrase is
  forgiven when that phrase's cleanliness is scored (80% threshold), if the
  whale was awake at the miss.
- **Flock — Tailwind** (`awake0`): First Light charges 1.35× faster from
  perfect/great hits.
- **Bells / citadel — Resonance** (`awake2`, third musician where present):
  cast power `+0.25` clean / `+0.5` First Light, clean-phrase groove gain
  `+0.05` instead of `+0.03`, and dawn target `+0.03` while awake.

## Dawn tug-of-war and Dawn Portrait

- Dawn target: `0.06 + 0.20*progress + 0.16*awakeShare + 0.58*groove +
  0.10*flowValue + firstLightBonus(0.14) + resonance(0.03) -
  0.35*duskRelapse`, clamped `0..1`.
- `worldWoken` (percent, one decimal):
  `100 * (0.30*progress*awakeShare + 0.25*cleanShare + 0.25*awakeShare +
  0.20*dawn)`, clamped `0..100`, frozen at finish.
- `dawnGrade`: `0` Dusk `<55`, `1` Dawn `55..<75`, `2` Sunrise `75..<90`,
  `3` First Light `>=90`.
- `musiciansAwake`: count of `awake0..5` currently true.

## Deterministic autopilot validation modes

Set `data autopilot=<N>` in a headless `--commands` stream (mode 0 is off).

| Mode | Behavior |
|---|---|
| 1 | perfect timing; holds First Light so the finale fallback is validated |
| 2 | imperfect (great timing, +60 ms); normal fallback |
| 3 | fails phrases 2-3, 6-7, … and exercises the idle auto-pause path |
| 4 | real press path (holds/chords); spends the first ready First Light itself, later fallback at finale |
| 5 | recovery demonstration: fails phrases 2-3, 6-7, … without idle pause so `duskRelapse`, dawn drop and recovery are observable; finale fallback |
| 6 | drops the first note of every phrase; after the whale wakes, Sustain keeps one-miss phrases clean |

## Verification run (Daytona, headless)

Latest gate (playable-orchestra pass 2, 2027-01-01 UTC, local candidate branch):

- `rive . --verify`: 0 errors / 25 warnings; `node --test tools/*.test.mjs`:
  21 pass, 0 fail. These are the current warning/test counts; the runbook's
  older 20-warning baseline predates this pass.
- Headless `--render-audio` runs of mode 4 (spent) and mode 1 (saved) on
  route 1: both 100/100 notes and 18 clean phrases (mode 4 exercises the
  press path: 10 holds, 4/4 chords; mode 1 auto-judges: 0 holds, 0/4 chords).
  Mode 4 first active at `songSeconds=11.66`, release tail
  `firstLightRelease=0.205` at `15.33`, final score 58050, world woken 97.5,
  163 answers fired. Mode 1 first active at `73.66` (finale fallback), no
  early release, final score 55100, world woken 97.1, 161 answers fired.
  Rendered WAVs: mean -18.3 dB, peak -2.2 dB (mode 4) / -2.1 dB (mode 1), no
  clipping. Scripted render-audio checks, not a listening verdict or device
  test.
- Earlier baseline on the same branch: mode 4 walkthrough taps yielded
  `firstLightAt=11.281` with `wavePower=2`, a next clean wave at
  `wavePower=1.5`, finale fallback `firstLightSeq` 2 and 3, results
  `medals=7`, `worldWoken=97.5`, `dawnGrade=3` stable across results. Mode 1
  with Space when READY: `firstLightSeq=1`, `firstLightActive=1`,
  `firstLightLeft=3.933`, `wavePower=2` at `songSeconds=11.347`. Mode 5
  recovery: `duskRelapse` peaks `0.331` and decays to `0.002`; `worldWoken`
  recovers 25.3 -> 30.6; results `worldWoken=76.5`, `dawnGrade=2`. Mode 6
  Sustain: `cleanPhrases=16` of `18` with every phrase's first note missed
  (the two before the whale wakes fail, all one-miss phrases after stay
  clean); results `worldWoken=93.7`, `dawnGrade=3`.

## Consumers (world + UI)

- `world/sky3d.as` reads `waveSeq`, `wavePower`, `waveAt`, `songSeconds`,
  `worldWoken`, `firstLightActive`, `firstLightRelease` and `duskRelapse`.
  Dawnwave age is `songSeconds - waveAt` on the song clock, so pauses freeze
  the front. It combines active and release tail into `firstLightVisual`,
  flips `flockFormation` at clean-phrase boundaries, opens the rider's chest
  and drives the whale breath/tail uniforms. The 128-byte env uniform `a..h`
  carries: `g`: wave age/power, world-woken density, First Light visual;
  `h.x`: dusk relapse; `h.y`: camera zoom; `h.z`: flock formation variant;
  `h.w`: First Light release glow.
- `world/cloudway.wgsl` consumes `env.g` for the travelling front, persistent
  luminous veins, field catch-light and First Light heat; `env.h.x` for the
  dusk-relapse grade change; `env.h.z` for flock formation and alternating
  offbeat wings; and `env.h.w` for release glow on the road veins. The
  companion bird replies on clean phrases and the sun rises with earned
  `wakeDensity`. `world/mesh.wgsl` reads the whale tail stroke on cast/First
  Light and lights citadel windows in pitch order.
- `ui/ui.as` reads `sprintCharge`, `firstLightReady`, `firstLightActive`,
  `firstLightLeft`, `hintMode`, `worldWoken`, `dawnGrade`, `dawn`,
  `duskRelapse`, `cleanPhrases`, `musiciansAwake`, `chorusTotal`, `waveSeq`
  and `wavePower`: the top-right First Light sigil and READY/active labels
  with the Space/tap/south hint and remaining seconds, the left HUD dawn bloom
  that fills with `dawn` and cools under `duskRelapse`, the cast pulse ring,
  and the results Dawn Portrait line (grade, world woken %, clean phrases,
  musicians awakened). All of it stays in the HUD shelves outside the note
  corridor (horizon at 0.40h, strike at 0.80h).

Combined-tree verification after wiring: `rive . --verify` 0 errors; headless
Daytona mode 4 and mode 5 runs with `draw 1` at checkpoints boot the sky
(`skyOk=1`), draw without errors, and show live `worldWoken`, `duskRelapse`
recovery, and frozen results (`97.5`, grade 3 and `76.5`, grade 2).
