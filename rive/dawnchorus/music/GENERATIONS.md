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
  drums 1.0 + bass 1.0, peak-limited to -1 dBFS, stereo 128k.
- `music/mix/dc-test.mp3`: legacy all-synthesised fallback for the test song
  (now a fixture in `tools/fixtures/`).
