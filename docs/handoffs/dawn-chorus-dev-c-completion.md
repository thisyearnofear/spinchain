# Dawn Chorus — Dev C completion (art, motion, evidence)

**Date:** 2027-01-01  
**Scope:** rescue-plan Dev C human-facing art/motion deliverables, implemented as vector art in the Rive artboard (`scene.rml`) with AnimaScript state/motion. No live Realm publish, no device pass.

## Truthful authorship boundary (read first)

This pass did **not** use the Rive Editor GUI, did not hand-key anything, and
has **no editor screen recording**. The art below was drawn as SVG sources by
an agent, converted to editable Rive shapes with the `rive svg` CLI and
assembled into `scene.rml`; the state motion is Rive RML/AnimaScript. It must
be described as **agent-authored vector art and scripted/keyed-in-code motion**,
never as hand-drawn or hand-keyed in the Rive Editor.

`rive/dawnchorus/PROVENANCE.md` records this in a dedicated "Written by agents"
row. The only owner-editor art remains the Dec 25 wordmark, first three route
cards and three medal icons. A genuine owner Rive Editor pass + process
recording is still the human-touch upside if the owner can do it before the
submission; this pass improves the visual result without overclaiming.

## Deliverables

### 1. Dawn Sigil / First Light bloom meter

- Added `DawnSigil` vector group in `scene.rml` (top-right HUD shelf, same
  hit-test coordinates as `core/game.as`): circular bell-sun rune with dark
  glass bed, etched rings, eight petal rays, bell centre and beads.
- Layers: `SigilBase` (asleep), eight independently lit `Ray1..8` charge
  petals, `SigilCore` (bright bell/sun), `SigilReady` (warm ring + outward
  ticks), `SigilActive` (bright halo ring + long interleaved rays),
  `SigilRelapse` (cool blue overlay, cracks, drooping drops), a fixed
  `SigilPointer` dawn needle at the top of the dial, and three nearly
  identical `BoilRing1..3` ink-edge variants.
- State motion in `core/game.as`:
  - charge petals fill one by one from `sprintCharge`;
  - READY and ACTIVE use underdamped springs with a mild overshoot/pulse;
  - relapse ramps with `duskRelapse`, cools/dims the warm layers and shows the
    blue overlay; pause holds the springs; title/routes/results hide it;
  - the three outer-ring variants step on twos at ~12 fps via a hold-style
    non-repeating 12-step pattern (`boilPattern` from `runClock`), so only the
    ink edge boils while the centre and charge value stay stable.
- The old script-drawn `drawFirstLightSigil` in `ui/ui.as` was removed so the
  vector art is the only sigil; the touch target and `FIRST LIGHT READY`
  text contract are unchanged.
- Legibility checked on 390×844 and 844×390: sits in the top-right shelf,
  never enters the note corridor, and the compact landscape placement stays
  clear of accuracy/multiplier stats.

### 2. Routes 4–5 cards (Highwater, First Sun)

- Added `ArtCards2` vector group in `scene.rml` with `Card4` and `Card5`,
  bound to new view-model numbers and laid out from the same row-2 maths as
  `ui/ui.as drawLevels` / `core/game.as`.
- Highwater motif: reeds, teal water ribbons and a heron with floating seed
  lights. First Sun motif: bell-sun, stepped citadel and lantern glints.
  Both use the same plum frame, gold hairline, top ticks/dots and bottom band
  grammar as the existing owner-drawn three cards.
- Row-2 script rectangles were replaced by the vector art; a dark glass bed
  stays in `ui/ui.as` behind the row-2 text so title/detail stay readable over
  the bright citadel/sunrise.
- Selected route cards now lift and settle with a short damped curve
  (`pickedAge` in `core/game.as`), and locked/unlocked/picked dimming matches
  the existing three cards.
- Checked portrait and landscape; both cards are readable and aligned with
  the simulated hit rects/text.

### 3. Title / results motion

- `TitleIntro` keyframes in `scene.rml` now overshoot slightly then settle:
  lettering y/scale, the sun-over-O rise/scale and the gold tail sweep.
- Results medallions in `scene.rml` are bound to new per-medal scale and
  rotation properties; `core/game.as` publishes a sampled spring
  0.78 → 1.08 → 0.97 → 1.00 over ~0.4 s with a tiny damped rotational
  correction (`medalTilt`, settling to 0) at each medal's strike time
  (0.15 / 0.45 / 0.75 s).
- The note board, strike line, pads and timing feedback are untouched.

### 4. Bird companion beat

- The companion bird visual/perch/flap beat is the Dev D shader companion in
  `world/cloudway.wgsl` (perches by the right handlebar below the strike line,
  hops/opens wings on big casts, fades on title/cover). It is script/shader
  work, not hand-keyed; no duplicate rig was added.

### 5. Evidence stills and capture tool

- Added `tools/dev-c-capture.mjs` (`routes` + `--check routes`): a real-input
  headless stream that plays First Light (captures title, sigil idle/casting/
  ready, results), finishes routes 2–4 with autopilot so the in-memory unlock
  flags open Highwater and First Sun, selects each new card, and switches to
  844×390 landscape. No test-only state overrides.
- Recovery sigil relapse still uses `tools/proof-capture.mjs recovery` at
  `f1000` (duskRelapse peak).
- Dev C evidence (gitignored): `rive/dawnchorus/build/dev-c-check/final/`
  - `dev-c/{title,sigil-idle,sigil-casting,sigil-ready,results,routes-unlocked,route4-highwater,route5-first-sun,routes-landscape}.{png,json}`
  - `dev-c/run.log`, `dev-c.cmd`
  - `recovery/f1000.png` (relapse) and `recovery/f1000-sigil.png` crop
  - full proof/recovery/clean/landscape/wide evidence in sibling folders
- Earlier visual check sheets: `build/dev-c-check/evidence/dev-c/crops/dev-c-contact.jpg`,
  `build/dev-c-check/title-motion-sheet.jpg`, `build/dev-c-check/crops2/*-sigil.png`.

## Verification (final pass)

Run from `rive/dawnchorus`:

```bash
./tools/green-build.sh
# -> rive verified 0 errors, 20 warnings; node --test tools/*.test.mjs 21 pass, 0 fail

mkdir -p build/dev-c-check/final/{proof,recovery,clean,landscape,wide}
for m in proof recovery clean landscape wide; do
  node tools/proof-capture.mjs "$m" build/dev-c-check/final > "build/dev-c-check/final/$m.cmd"
  rive . --seed=1 --commands < "build/dev-c-check/final/$m.cmd" > "build/dev-c-check/final/$m/run.log" 2>&1
  node tools/proof-capture.mjs --check "$m" build/dev-c-check/final/$m
done

mkdir -p build/dev-c-check/final/dev-c
node tools/dev-c-capture.mjs routes build/dev-c-check/final > build/dev-c-check/final/dev-c.cmd
rive . --seed=1 --commands < build/dev-c-check/final/dev-c.cmd > build/dev-c-check/final/dev-c/run.log 2>&1
node tools/dev-c-capture.mjs --check routes build/dev-c-check/final/dev-c
```

Results observed at the end of this pass:

- `./tools/green-build.sh`: **0 errors, 20 warnings**, **21 tests pass, 0 fail**.
- `proof`: title, hit, wave, First Light, whale, mid-run, finale, results state
  checks pass; results unchanged 58,050 / 100% / 97.5% / FIRST LIGHT / 7 medals.
- `recovery`: relapse peak and recovery checks pass, SUNRISE results.
- `clean`, `landscape`, `wide`: pass.
- `tools/dev-c-capture.mjs --check routes`: passes (title, sigil idle/casting/
  ready, results, unlocked route 4/5 cards, landscape), and asserts exactly one
  boil-ring variant is visible on ride frames (zero on routes) plus the
  medallion scales/rotations settle to 1 / 0.
- Visual inspection: sigil asleep/charging/READY/ACTIVE/relapse distinct at
  phone size, with the dawn pointer and irregular ink edge visible; Highwater
  and First Sun frames/motifs match the first-three card style and text stays
  legible in portrait and landscape; title reveal settles with a small
  overshoot; results show the three medallions at settled scale.

## Boundaries / not done

- No Rive Editor GUI work, hand-keying, or editor process recording was done
  by this agent; that remains an owner-only human-touch task. Do not edit the
  submission handwork note to claim otherwise.
- No real-device QA and no Realm publish; the live link still serves the older
  build until the owner explicitly authorizes a publish.
- The new sigil/card art is vector RML but not a bespoke Rive Editor layer
  tree with hand-named groups beyond the named groups added here; the SVG
  source generator lived in gitignored `build/dev-c-tools/` and is not a
  shipped asset; the committed art is the editable RML shapes and bindings.
  In particular, the boiling rings are three agent-drawn vector variants
  stepped in code, not hand-traced in the Editor, and the medallion spring is
  sampled in `core/game.as` rather than keyed in the Graph Editor.
- Trailer/social edit still needs moving clips and the owner's process/
  device footage; these stills are evidence, not the finished film.
