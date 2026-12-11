# Handoff — `songs.bin` v1 (Tools → Core, Music)

From: Lead, Dec 11. This settles the "one blob" part of contract 3.2. It is a
Lead-owned interface; changes go through the Lead and bump the version.

- Source of truth: `music/songs/<id>.song.json` (Music owns the songs; Tools
  owns the test song `dc-test`).
- Generated: `rive/dawnchorus/music/songs.bin` by
  `node tools/build-songs.mjs` (run from `rive/dawnchorus/`). Commit the blob
  with the JSON change; the compiler is deterministic.
- Declared in `scene.rml` as `<BlobAsset file="music/songs.bin" name="songs"
  id="0:810"/>`. Reach it with `context.blob("songs")`.
- Chart files for reading by eye are written to
  `build/tools/charts/<id>.<level>.json` and are not committed.
- The builder decodes its own blob, deep-compares it to the source and re-runs
  every chart check on the decoded form. It exits non-zero on any failure.

## Byte layout (little-endian)

```
u32  magic 0x31435344 ("DCS1")
u16  version 1
u16  songCount
per song:
  string id, title, key            // ULEB128 byte length + UTF-8
  f32    bpm
  u8     beatsPerBar               // 4
  u16    bars                      // total ticks = bars * beatsPerBar * 12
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
  u8     levelCount                 // always 3, in this order
    string levelName; u8 lanes; u16 noteCount
      u16 t; u8 laneMask; u16 len
        // laneMask bit i = lane i; 2-lane charts use bits 0,1
        // a multi-bit mask is one chord player at one tick
```

All times are ticks (12 per beat) from tick 0 at the first downbeat. There is
no audio length in the blob; duration is `bars * beatsPerBar * 60 / bpm` and
the 2-bar count-in happens before tick 0 (contract 3.1).

## What the charts contain

- **virtuoso**: every lead tick. Lane is the scale-degree index within the
  song's key modulo 4 (diatonic steps move one lane, the same pitch always
  lands on the same lane, so a repeated phrase repeats its lanes). Chords are
  simultaneous lead notes; a pitch collision is moved to the nearest free lane.
- **rhythm**: two lanes, lane 0 = left half of the four-lane board, lane 1 =
  right. All on-beat ticks, plus off-beats spread to about 80% of the
  virtuoso lane notes. Holds and two-lane chords are kept.
- **cruise**: two lanes, on-beat ticks only, one lane per tick (no chords),
  thinned if needed to stay at or under 2.6 notes/s on average.
- Every rhythm note exists in virtuoso at the same tick and side; every cruise
  note exists in rhythm at the same tick and side. Gates: same lane 150 / 190
  / 300 ms apart, distinct ticks at least 85 ms apart (chord members share a
  tick and are exempt), busiest second at most 10 / 6 / 3 lane notes. The 2.6
  figure is the cruise average; the 3 is its one-second window cap.

## The test song

`dc-test` is 16 bars at 120 BPM in A minor (32 s) and deliberately has no
stems: Music synthesises its backing. Its three charts are the ones the tone
test plays. `node tools/build-songs.mjs` prints each level's note count and
density; `node --test tools/build-songs.test.mjs` covers the reducer, checker
and round-trip.

## Reader status

- Node reference reader: `tools/songpack.mjs` (`decodeSongpack`).
- AnimaScript reader: Core owns `core/songpack.as`. Until it lands, no runtime
  code reads the blob. When it does, log song/level/note counts on init so the
  builder's numbers can be compared with the game's.
