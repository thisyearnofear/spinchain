# Editor sprint #2 — the musicians (and a title reveal)

**For the owner.** Sprint #1 gave the game its wordmark, route cards and
medals — that moved human touch from ~1 to ~4. To reach the top tier of the
challenge field (entries with hand-drawn worlds, rigged characters, keyed
animation) the next pass should make the game's core promise *visible*:

> "each clean phrase wakes another musician in the sky"

Right now the musicians exist only as HUD dots and a warming road edge — **no
musician is drawn anywhere**. Drawing them is the single biggest human-touch
win left, and it is also the game's story.

## What to draw (priority order)

All on **one new Rive file**, artboard **384 × 384, transparent**, origin
bottom-centre (Contract 6), one top-level group per character named exactly as
below so the Lead can merge them (same routine as sprint #1 — your file id is
enough, no push needed).

| # | Group name | Character | States to draw (2 each is plenty) |
|---|---|---|---|
| 1 | `Whale` | the bass — a big gentle sky-whale, side view | **asleep**: eye closed, body low and dim; **playing**: eye open, spout/glow, tail raised |
| 2 | `Flock` | the percussion — 3–5 small birds in a loose cluster | **asleep**: roosting/huddled; **playing**: wings up, scattered |
| 3 | `Ringers` | the melody — little bell-ringers in the citadel tower | **asleep**: bowed/still; **playing**: arms up, bells out |
| 4 | `Moths` | the chords — a small cluster of moths | **asleep**: folded dim shapes; **playing**: wings open, glowing |

Keep the same palette as the wordmark/cards (cream `#FFE8C6`, gold, the
existing purple/pink dawn). Flat vector shapes, 20–40 shapes per character is
plenty. You do not need to animate them in the editor — the Lead keys the wake
(a scale/fade in + a gentle beat bob) from the existing `awake` view-model
value; a second "playing" group per character is enough.

## Stretch (only if there is time)

- **Hand-keyed title reveal** on the main artboard: the wordmark/sun/flourish
  drawing on over ~2–3 s, replacing the empty 60 s `Live` animation. This is
  the one thing that also scores **interactive motion design** — the state
  machine currently holds a dummy animation and all motion is scripted.
- **Hand-drawn rear-view rider** (512 × 512, three poses: ride / sprint /
  celebrate) to replace the Meshy 3D rider mesh — the weakest visual in the
  build, and it would also trim ~2.9 MB from the download.

## How it lands (Lead, no work for you)

1. `rive create` from your file id → merge the four groups into `scene.rml`
   (Art id range) with the same binding pattern as `ArtTitle`/`ArtCards`/`ArtMedals`.
2. `world/sky3d.as` draws each character into the sky at its side of the road,
   driven by `awake0..awake5` (already published by Core) and `beatPhase`:
   asleep → playing as the phrase wakes them, with a small beat bob.
3. Captures before/after at 390 × 844 and a fresh walkthrough video.

## Time box

Two sessions × ~90 min: `Whale` + `Flock` first (they are on route 1, the
route in the video), then `Ringers` + `Moths`, then the stretch items.

## Provenance row (add under `## Owner passes` in `PROVENANCE.md`)

```
| 2026-12-<day> | Hand-drawn sky musicians: Whale (bass), Flock (perc), Ringers (melody), Moths (chords) — 384x384 transparent artboards, asleep + playing states, <n> shapes in <m> groups, drawn by hand in the Rive Editor (file <id>). | Merged into scene.rml as the Whale / Flock / Ringers / Moths groups and drawn into the sky on wake. | Owner proof: <path>; in game: <capture path>. |
```
