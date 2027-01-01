# Generated audio provenance

## r1 — "First Light" backing stems (`music/audio/r1_*.mp3`)

- Model: Eleven Music `music_v2_5`, one 77.2 s composition from the plan in
  `music/audio/r1-plan.json` (six chunks: Intro / Verse 1 / Verse 2 / Build /
  Chorus / Outro; instrumental, 112 BPM, A minor, dream-pop synthwave).
- Separated into stems after generation. Kept: `other` -> `r1_sky.mp3`,
  `drums` -> `r1_drums.mp3`, `bass` -> `r1_bass.mp3`. Vocals/lead discarded by
  design — the lead line is ours (`r1_lead.mp3`, synthesised by
  `tools/render-mix.mjs` from the score, not generated).
- Alignment (verified by the lead before handoff): file time 0 = count-in
  start; tick 0 sits at 4.2857 s (8 count-in beats at 112 BPM); kick within
  ~6 ms of the grid; tempo exactly 112.0. Stem length 82.47 s.
- Note: the bass stem only carries content in its last third, and drums enter
  around bar 12 — earlier bars of those files are quiet by generation, not a
  bug.

## r1 lead + fallback mix

- `music/audio/r1_lead.mp3`: `node tools/render-mix.mjs music/songs/r1-first-light.song.json`
  — wood-block count-in (last two clicks a fifth higher), plucked-bell lead,
  44.1 kHz mono 96k, same length/alignment as the backing stems.
- `music/mix/r1-first-light.mp3`: same command — lead 1.0 + sky 0.9 +
  drums 1.0 + bass 1.0, peak-limited to -1 dBFS, stereo 128k (later updated to
  backing-only leadless mix for Sunweaver).
- `music/mix/dc-test.mp3`: legacy all-synthesised fallback for the test song
  (now a fixture in `tools/fixtures/`).

## r2 — "Tailwind" backing stems (`music/audio/r2_*.mp3`)

- Model: Eleven Music `music_v2_5`, plan in `music/audio/r2-plan.json`
  (six chunks: Intro / Verse 1 / Verse 2 / Build / Chorus / Outro; instrumental,
  124 BPM, D minor, nu-disco french house; total planned duration ~77.4 s).
- Stem-separated after generation. Shipped in `scene.rml`: `r2_sky.mp3`,
  `r2_drums.mp3`, `r2_bass.mp3`, `r2_guitar.mp3`, `r2_piano.mp3` (5 stems).
  `r2_lead.mp3` was synthesised by `tools/render-mix.mjs` and is no longer
  referenced by `scene.rml`.
- `music/mix/r2-tailwind.mp3`: fallback mix rendered by `tools/render-mix.mjs`
  (backing-only in current source).

## r3 — "Stormbreak" backing stems (`music/audio/r3_*.mp3`)

- Model: Eleven Music `music_v2_5`, plan in `music/audio/r3-plan.json`
  (six chunks: Intro / Verse 1 / Verse 2 / Build / Chorus / Outro; instrumental,
  136 BPM, E minor resolving to G major, melodic synthwave; total planned
  duration ~77.6 s).
- Stem-separated after generation. Shipped in `scene.rml`: `r3_sky.mp3`,
  `r3_drums.mp3`, `r3_bass.mp3` (3 stems). `r3_lead.mp3` was synthesised by
  `tools/render-mix.mjs` and is no longer referenced by `scene.rml`.
- `music/mix/r3-stormbreak.mp3`: fallback mix rendered by `tools/render-mix.mjs`
  (backing-only in current source).

## r4 — "Highwater" & r5 — "First Sun" (pure synth — no ElevenLabs spend)

- `music/mix/r4-highwater.mp3` (142 BPM, G minor) and
  `music/mix/r5-first-sun.mp3` (148 BPM, C major): rendered purely by
  `tools/render-mix.mjs` from `music/scores/r4-highwater.score.mjs` and
  `r5-first-sun.score.mjs`. No stems generated.

## Licensing status

- Owner confirmation (2027-01-01): the r1–r3 Eleven Music stems were generated
  while the owner's ElevenLabs account was on a **paid plan**, and
  **SpinChain - Dawn Chorus qualifies as an Indie Game** under the ElevenLabs
  Music Terms revenue thresholds (game lifetime revenue under $500k and the
  developer/publisher entity's all-game revenue under $1m in the most recently
  completed financial year).
- Assessment based on those facts: use of the r1–r3 stems in the current indie
  game, showcase video, and promotional posts is **permitted / low contractual
  risk**. ElevenLabs documents the Music API as paid-only, says content
  generated during a paid subscription remains commercially usable
  indefinitely, and gives self-serve paid plans broad media rights except
  film/TV/radio and **Studio Games**. An Indie Game is outside the Studio Game
  category even if the game is monetized or royalty-earning.
- Continuing obligations: monitor the Indie Game revenue thresholds. If the
  game ceases to qualify, the Music Terms give 60 days to obtain a plan that
  permits Studio Game use. Do not distribute the raw stems as a standalone
  music library or music download pack; music-streaming distribution has its
  own plan-specific row. This is a project risk assessment, not legal advice.
- Conservative public credit, if included: “Backing stems for routes 1–3
  created in collaboration with ElevenLabs.”
