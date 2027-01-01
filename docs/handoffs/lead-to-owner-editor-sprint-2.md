# Editor sprint #2 — one hand-keyed whale

**For the owner.** Sprint #1 gave the game its wordmark, route cards and
medals — that moved human touch from ~1 to ~4. Since then the world gained a
payoff driven by playing: a **scripted shader whale** that sleeps in the haze,
breaches awake on its phrase, and rides into the staged sunrise through the
last eight bars. It works, and the current Tideglass paint already gives it a pleated belly,
a sky-speckled back and a lit ridge — but it remains a scripted shader form
animated in `world/cloudway.wgsl`, and the docs are explicit that it is not
hand-keyed.

The single biggest human-touch win left is now narrower than "draw the
musicians": **one hand-drawn, hand-keyed whale in the Rive Editor** to replace
that scripted whale — not to sit alongside it (a scripted whale plus a
hand-drawn whale would read as two animals; the shader version gets removed or
dimmed to a shadow layer when the editor art lands).

## What to draw

**One character, the bass sky-whale**, side view, big and gentle — matching
what the scripted whale already does on screen (see
`build/light-study/v2/f0659.png` sleeping, `f0930.png` breaching and
`f2459.png` in the finale for the current Tideglass shape). Two states on a **384 × 384 transparent artboard**, origin
bottom-centre (Contract 6), one top-level group named `Whale` so the Lead can
merge it — same routine as sprint #1, your file id is enough, no push needed.

| State | What it looks like |
|---|---|
| asleep | eye closed, body low and dim — a silhouette in the haze |
| waking / playing | eye open, spout or gold rim glow, tail raised — this is the pose the breach lands on |

If you can key it: a 1–2 s **breach arc** (rise → arc → settle) and a slow
idle swim loop are the two clips the game needs. Unkeyed is fine too — the
Lead can drive pose from the props below — but keyed clips are the thing this
sprint is for.

## How the game drives it (so the poses land)

The view model already publishes everything a wake needs:

| Prop | Meaning |
|---|---|
| `awake1` | the bass musician's gate — 0 asleep, 1 awake (fires once, stays) |
| `whaleWake` | 0 → 1 over **48 ticks** (one bar) from the wake tick — the breach envelope; pauses with the song |
| `finale` | 0 → 1 over the **last eight bars** of a ride — the whale's drift into the sunrise |
| `awake0` | the percussion gate — same pattern, reserved for the flock next |

The scripted whale already consumes these, so the editor version slots into
the same choreography: asleep until `awake1`, breach on `whaleWake`, rise and
golden rim on `finale`, gold rim + open eye when awake.

## After the whale (same sprint, only if there is time)

- `Flock` — 3–5 small birds, asleep/roosting vs wings-up, driven by `awake0`.
- A hand-keyed title reveal on the main artboard (the wordmark/sun/flourish
  drawing on over ~2–3 s), replacing the empty 60 s `Live` — the one item that
  also scores interactive motion design.
- A hand-drawn rear-view rider (512 × 512: ride / sprint / celebrate) — the
  weakest visual in the build, and it would trim ~2.9 MB.

## How it lands (Lead, no work for you)

1. `rive create` from your file id → merge `Whale` into `scene.rml` with the
   `ArtTitle`/`ArtCards`/`ArtMedals` binding pattern.
2. `world/sky3d.as` / the env shader swaps the scripted whale for the
   hand-drawn group at the same wx/wy/scale anchors on `awake1`/`whaleWake`/
   `finale`; the old scripted-whale code path is removed (no duplicate whale).
3. Captures before/after at 390 × 844, 1024² cover, and a fresh
   `tools/walkthrough.mjs` film pass.

## Provenance

Add the `## Owner passes` row in `PROVENANCE.md` **only once the whale is
integrated** — until then the whale stays documented as scripted shader work
(the row drafted in the previous version of this note is superseded by this
one):

```
| 2026-12-<day> | Hand-drawn + hand-keyed sky whale (bass): asleep/waking poses, breach arc + idle clips keyed in the Rive Editor (file <id>), 384x384 transparent artboard. | Merged into scene.rml as the Whale group, driven by awake1/whaleWake/finale; replaced the scripted shader whale. | Owner proof: <path>; in game: <capture path>. |
```
