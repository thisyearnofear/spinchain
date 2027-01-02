# Handoff: real-device pass — checklist

**For the owner.** Test [Sunweaver](https://rive.app/realm/posts/dawn-chorus-yjpg99)
on a real phone (2026-12-26 02:40 UTC, 21,451,613 signed bytes). Use a fresh
session with sound on. Look for the side-on cyclist and red musical scarf
above Wake the sky; a small rear cyclist with a cape means an older build.
Record cold load time; Rive flagged size on mobile.

> **Update 2027-01-01 — rescue candidate:** this page is the original Sunweaver
> checklist. For the First Light / Dawnwave / dusk-recovery build use the
> updated real-device pass in
> [`dawn-chorus-dev-e-runbook.md`](dawn-chorus-dev-e-runbook.md) §5. No
> physical device test has been run on the rescue build; the live Realm link
> still serves `747b1f5` until the owner approves a publish.

## On each device (iOS Safari, Android Chrome)

Run the live Realm link above, with sound **on** (not silent
mode / not muted).

| Check | What good looks like |
|---|---|
| Lagoon first frame | Title within ~10 s on wifi, **and the lagoon actually draws** — midnight-indigo water, bell-sun right of centre, citadel on the waterline, wet causeway to the wheel, reed/fireflower banks. `skyOk` can report ready while the world draws nothing; if you see only the gradient, note the GPU/browser |
| Waiting test | In a fresh session tap **Wake the sky** and wait 10 s at the blue prompt: no lead melody plays, no count-in starts, nothing scores |
| Wrong first tap | Tap gold while blue is requested: the practice does not advance, the count-in does not start, nothing scores |
| Practice: blue then gold | The two-stroke practice waits for a real blue tap then a real gold tap, then counts in — it cannot be skipped or auto-completed |
| Count-in | The count-in clicks are audible before the first note |
| Hit vs miss | A correctly timed stroke sounds its bell and scores; a miss is silent where the melody should be — no auto melody fills in |
| Auto-pause + resume | Four consecutive misses plus inactivity pauses the ride; resume continues cleanly with audio |
| 4-lane instruments | Virtuoso shows four thumb harps (LB LT RT RB), not numbered pills; each harp's tap judges its lane, a scored stroke visibly plucks its tines; chords need both lanes within a blink and holds pay the held tail |
| No-hit run | A full no-hit ride ends with score 0 — no medals, no unlock, no sunrise |
| Heating + frame pacing | After a few minutes of riding: stable frame pacing, no hitching; water reflections and field strokes stay coherent (no crawling static noise) |
| Portrait + rotated | Fresh portrait layout and 844×390 rotated: no clipped buttons, pads, plates, strike line or results medals |
| Gamepad | If you have one: south/start begins the ride from title, dpad moves focus, a button activates it. **If not tested, the Lead drops `gamepad` from `rive.yaml` `realm.controls` before submitting.** |

## Record what you saw

For each device: model, OS version, browser, what passed, what felt wrong
(latency, legibility, frame rate, audio glitches — listen specifically for the
count-in clicks and the end of the ride; the end-of-stream stall is fixed and
the headless replay now reports 0 stalled blocks, but that is still not
on-device proof), and a screenshot or a short screen recording. Drop them in
`rive/dawnchorus/build/device-<date>/` and note the result in
`docs/RIVE-REALM.md` §7.

## Known facts to judge against

- Free plan watermark is expected; "allow remixes" cannot be turned off.
- ~22 MB first load (audio stems + fallback mixes dominate); second visit is
  cached.
- Touch Virtuoso is only headless-proven. A real finger on glass is the
  missing evidence — if the harps feel too small or the chord window too
  tight, say so.
