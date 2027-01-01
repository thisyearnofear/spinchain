# Dawn Chorus — Dev A state/event contract

**Owner:** Dev A (systems conductor) · `rive/dawnchorus/core/game.as`, ViewModel
bindings in `rive/dawnchorus/scene.rml`.
**Status:** frozen for the 35+ rescue. Everything visual should read these
properties from the `Game` ViewModel instead of inferring effects ad hoc.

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

## Event/cast properties (new)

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
- Finale fallback: if a ready First Light is unspent when the last 8 bars
  begin (or becomes ready during them), `maybeAutoFirstLight()` releases it
  automatically; `finish()` also releases any full unspent charge before the
  results freeze.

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

- `rive . --verify`: 0 errors, 20 pre-existing warnings; build 13,333,341 bytes.
- `node --test tools/*.test.mjs`: 21 pass, 0 fail.
- Mode 4 walkthrough taps (`autopilot=4`): first manual-path cast at
  `firstLightAt=11.281` with `wavePower=2`, next clean wave `wavePower=1.5`;
  finale fallback casts again (`firstLightSeq` 2, 3) with `wavePower=2`;
  results `medals=7`, `worldWoken=97.5`, `dawnGrade=3` stable across results.
- Mode 1 + `key 32:down/up` when READY: `firstLightSeq=1`,
  `firstLightActive=1`, `firstLightLeft=3.933`, `wavePower=2` at
  `songSeconds=11.347`.
- Mode 5 recovery: `duskRelapse` peaks `0.331` during a failed phrase and
  decays to `0.002` after the next clean phrase; `worldWoken` recovers from
  `25.3` to `30.6`; results `worldWoken=76.5`, `dawnGrade=2`, stable.
- Mode 6 Sustain: `cleanPhrases=16` of `18` phrases with the first note of
  every phrase missed — the two misses before the whale wakes fail, every
  one-miss phrase after it stays clean; results `worldWoken=93.7`,
  `dawnGrade=3`, stable.

## Consumers (world + UI)

- `world/sky3d.as` reads `waveSeq`, `wavePower`, `waveAt`, `songSeconds`,
  `worldWoken`, `firstLightActive` and `duskRelapse`. Dawnwave age is
  `songSeconds - waveAt` on the song clock, so pauses freeze the front; the
  128-byte env uniform is `a..h` (`g`: wave age/power, world-woken density,
  First Light; `h.x`: dusk relapse).
- `world/cloudway.wgsl` consumes `env.g` for the travelling front, persistent
  luminous veins, field catch-light and First Light heat, and `env.h.x` for
  the dusk-relapse grade change.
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
