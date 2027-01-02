# Dawn Chorus — Dev D completion: world choreography and camera direction

**Owner:** Dev D (choreography and game feel).
**Status:** complete for the rescue scope, 2027-01-01 16:55 UTC.
**Files changed in this pass:** `rive/dawnchorus/world/sky3d.as`,
`rive/dawnchorus/world/cloudway.wgsl` (the uncommitted `world/mesh.wgsl`
material work from Dev B was left untouched and is already on the branch).

## Deliverables (plan §8, Dev D)

| Deliverable | Status | Implementation / evidence |
|---|---|---|
| Consume cast events | Done | `sky3d.as` reads `waveSeq`, `waveAt`, `wavePower`, `firstLightActive`, `duskRelapse`, `worldWoken`, `awake0..5`, `whaleWake`, `finale`. Wave age is `songSeconds - waveAt` on the song clock, so pauses freeze the front; no wall-clock dilation or hitstop. |
| Propagate wake front by depth | Done | Road shader `waveEnvelope` / `waveFrontZ` / `waveBand` in `cloudway.wgsl`; meshes use `meshWaveBand(i.depth)` in `mesh.wgsl` (arches, gates, whale, citadel ignite in depth order). Verified in proof frames f0326 (first clean wave) and f0562 (First Light wave). |
| Whale eye / glide answer | Done | Whale sleeps as a small distant silhouette, then `whaleWake`/`awake1` eases it into frame; eye and stars open in `mesh.wgsl` mode 8; finale drives it across the sun (`f0940` answer, `f1400` mid-run, `f2505` crossing the sun). No full breach attempted. |
| Flock formation change | Done (new) | `birdFlock` in `cloudway.wgsl`: seven birds are absent while the flock sleeps, fade in from a loose cluster and **burst into a shallow V** as `env.d.x` (`awake0`) rises, with a slight burst overshoot then settle. In the finale the V tightens and swings to the **right of the sun**, clear of the whale's path (previous version gathered behind/left of the whale and was occluded). Beat-locked wing flap remains. Evidence: f0562 V upper-right, f2505 V right of sun (crop inspected). |
| Bird attachment behavior | Done (new) | `companionBird` in `cloudway.wgsl`: one bird separates once the flock is awake and perches by the rider's **right handlebar**, attached to the rider screen position (`env.e.y`, `env.f.x/y`, so it follows carving and camera push). It sits **below the strike line** (outside the note corridor), hops and opens/flutters its wings on a big Dawnwave cast or First Light (`env.g.x/y/w`), is warmed by dawn/finale, and fades out on the title/cover hero shot. |
| Finale composition | Done | f2505: whale crossing the sun, flock V clear on the right, elevated sun, lit citadel windows, luminous veins/causeway, First Light cast active. Flock composition was adjusted in this pass so it is not hidden behind the whale. |
| Subtle world-only camera movement | Done (new) | `camZoom` state in `sky3d.as`: slow eased push-in driven by `worldWoken` (+0.005 max), `firstLightActive` (+0.009), and eased `finale` (+0.014), plus a 0.0022 gentle drift, clamped **1.000–1.035**; smoothing `seconds * 2.4`. Applied identically to the world shader via `env.h.y` (`st` scaled around screen centre) and to meshes via `meshEnv.g.y/g.z` in `writeUniforms` (all three call sites: clouds, objects, rider family). The 2D board/HUD are separate and never move. Pauses/preplay hold zoom; menus hold 1. No camera shake and no lane movement. |
| Preserve note-board readability | Done | World-only zoom max 3.5% (horizon shift ~2.5 px in portrait, ~2 px in landscape); flock is upper sky; companion is below the strike line; whale is above the horizon; no effects added to the note corridor. Captures at 390×844, 844×390 and 1600×700 show the board, lanes, pads, strike line and timing text unchanged. |

## Verification

- **Green build:** `./tools/green-build.sh` at 2027-01-01 16:55 UTC:
  `rive . --verify` **0 errors, 20 warnings**; `node --test tools/*.test.mjs`
  **21 pass, 0 fail**.
- **Capture checks (local, `build/dev-d-check/`):** proof, recovery, clean,
  landscape and wide all pass `tools/proof-capture.mjs --check`; every dump has
  `skyOk=1`, `stalls=0`; results unchanged from Dev E baseline (58,050 /
  100% / 97.5% woken / FIRST LIGHT / 7 medals; recovery 76.5% / SUNRISE).
  Contact sheet: `build/dev-d-check/proof-contact.jpg`.
- **Headless performance on Daytona** (`measure ride-perf 120`, updated
  snapshot, two runs): render mean **24.471 ms**, p50 **23.898 ms**, p95
  **25.452 ms**; GPU sky scene p50 **9.055 ms**, bloom H p50 2.284 ms, post
  p50 0.494 ms, bloom V p50 0.447 ms. Baseline before Dev D was render mean
  23.463 ms / p50 22.699 ms / p95 24.665 ms, sky scene p50 9.028 ms. Second
  run p50 23.898–24.048 ms; difference is within headless noise (~1 ms),
  sky-scene GPU unchanged within 0.03 ms. **Still headless, not real-device
  proof** — owner device pass remains the 35+ blocker (runbook §5).
- **Visual QA inspected:** proof contact sheet; f0562 companion hop/open wings
  and flock V; f0940 whale answer; f1400 mid-run; f2505 finale flock V right
  of sun + whale crossing sun + companion warm tone; landscape 844×390 and
  wide 1600×700 f1400 for companion/flock placement (no corridor or pad
  overlap).

## Reproduce

```bash
cd rive/dawnchorus
./tools/green-build.sh
mkdir -p build/dev-d-check/{proof,recovery,clean,landscape,wide}
for m in proof recovery clean landscape wide; do
  node tools/proof-capture.mjs "$m" build/dev-d-check > "build/dev-d-check/$m.txt"
  rive . --seed=1 --commands < "build/dev-d-check/$m.txt" > "build/dev-d-check/$m/run.log" 2>&1
  node tools/proof-capture.mjs --check "$m" "build/dev-d-check/$m"
done
```

Performance (Daytona or local): emit
`node tools/proof-capture.mjs perf build/dev-d-check > build/dev-d-check/perf.txt`
then `rive . --seed=1 --commands < build/dev-d-check/perf.txt` and read
`ok measure:` from the log.

## Boundaries / honest notes

- This is **script/shader choreography**, not hand-keyed Rive Editor
  animation. The hand-authority claim remains Dev C's wordmark, cards, medals
  and any editor-keyed work; do not describe the bird, flock, whale or camera
  as hand-keyed.
- No real-device QA and no Realm publish were performed; the live link still
  serves the earlier rebuild until the owner authorizes a publish.
- Flock finale is a tightened V to the right of the sun, not the optional cut
  "flock spiral finale formation"; it stays readable and clear of the whale.
- Dev E's `dawn-chorus-dev-e-runbook.md` proof stills were captured before
  these Dev D additions; use a fresh proof pass after feature freeze for the
  final submission evidence.
