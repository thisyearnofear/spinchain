# Dawn Chorus — Dev E runbook: integration, evidence, device QA, submission

**Owner:** Dev E (integration, verification, capture harness, real-device QA,
video/copy/submission artifacts).
**Written:** 2027-01-01 16:35 UTC (08:35 PT). Deadline: 2027-01-01 23:59 PT
(2027-01-02 07:59 UTC). Nothing here has been published to Realm, posted to
Contra, or posted to social; all copy is draft until the owner approves it.

## 1. Current work

The [playable orchestra plan](../dawn-chorus/README.md) owns scope, candidate
status and release gates. This runbook owns checks and evidence. Section 4
and the older cuts in 7A are dated snapshots. The
[submission package](dawn-chorus-submission-package.md) owns all public copy.

## 1a. Official rules checked against Contra

Checked the live official guidelines at
<https://contra.com/community/topic/riverealmchallenge/guidelines> on
2027-01-01. The hard requirements are: short description, project video, a
note of what was created or refined by hand in the Rive Editor, the Rive
Realm invite/embed link, and a public social post tagging `@rive_app` on X,
LinkedIn or Instagram. The recommended social video is **30+ seconds**;
voiceover/on-camera is optional. Deadline: **Jan 1, 11:59 pm PST**. Judging is
Creative 10, Depth 10, Human touch 10, Interactive motion 5, Execution 5.
This confirms the rescue plan's social-post requirement rather than relying on
second-hand review notes.

## 2. Green-build ritual (every 45 minutes)

Run from `rive/dawnchorus/`:

```bash
./tools/green-build.sh 2>&1 | tee build/dev-e-capture/green-$(date -u +%H%M).log
```

`tools/green-build.sh` runs `rive . --verify` and `node --test tools/*.test.mjs`
and exits non-zero on the first failure. On Daytona set
`RIVE_BIN=/root/.rive/bin/rive`.

Pass criteria (all must hold):

- `rive . --verify`: **0 errors**; 25 warnings are the current baseline
  (asset/cover notices, lint, size; the old 20-warning count predates the
  playable-orchestra pass). A new error or a jump in warnings is red.
- `node --test tools/*.test.mjs`: **21 pass, 0 fail**.
- Proof-state check passes after any change that touches the ride, UI or world:
  `node tools/proof-capture.mjs --check proof build/dev-e-capture/proof`
  (or the existing evidence dir; see §3).
- Every capture dump has `skyOk=1` and `stalls=0`.

Last gate: 2027-01-01 23:42 UTC on Daytona, green (0 errors / 25 warnings,
21/21 tests; playable-orchestra pass 2). Earlier baseline:
2027-01-01 16:35 UTC (`build/dev-e-1617/green-build-final.log`).
Cadence from the 16:18 UTC baseline: 17:03, 17:48, 18:33, 19:18, 20:03, 20:48,
21:33, 22:18, 23:03, 23:48, 00:33, 01:18, 02:03, 02:48, 03:33, 04:18, 05:03,
05:48, 06:33, 07:18 UTC. If red: report in the handoff thread, do not merge,
do not publish. Stop new feature merges at the plan's feature freeze; keep the
last 45 minutes before the deadline (07:14–07:59 UTC / 23:14–23:59 PT) for
upload/verification only.

## 3. Deterministic capture harness

`tools/proof-capture.mjs` emits the exact `--commands` streams and validates
the resulting JSON dumps. It is the single source for the proof, comparison
and responsive runs; `tools/walkthrough.mjs` remains the full-film producer.

```bash
cd rive/dawnchorus
mkdir -p build/dev-e-capture/{proof,recovery,clean,landscape,wide,perf}

# one mode at a time (or a shell loop over the modes)
node tools/proof-capture.mjs proof > build/dev-e-capture/proof.txt
rive . --seed=1 --commands < build/dev-e-capture/proof.txt > build/dev-e-capture/proof/run.log 2>&1
node tools/proof-capture.mjs --check proof build/dev-e-capture/proof

node tools/proof-capture.mjs recovery > build/dev-e-capture/recovery.txt
rive . --seed=1 --commands < build/dev-e-capture/recovery.txt > build/dev-e-capture/recovery/run.log 2>&1
node tools/proof-capture.mjs --check recovery build/dev-e-capture/recovery

node tools/proof-capture.mjs clean > build/dev-e-capture/clean.txt
rive . --seed=1 --commands < build/dev-e-capture/clean.txt > build/dev-e-capture/clean/run.log 2>&1
node tools/proof-capture.mjs --check clean build/dev-e-capture/clean

node tools/proof-capture.mjs landscape > build/dev-e-capture/landscape.txt
rive . --seed=1 --commands < build/dev-e-capture/landscape.txt > build/dev-e-capture/landscape/run.log 2>&1
node tools/proof-capture.mjs --check landscape build/dev-e-capture/landscape

node tools/proof-capture.mjs wide > build/dev-e-capture/wide.txt
rive . --seed=1 --commands < build/dev-e-capture/wide.txt > build/dev-e-capture/wide/run.log 2>&1
node tools/proof-capture.mjs --check wide build/dev-e-capture/wide

node tools/proof-capture.mjs perf > build/dev-e-capture/perf.txt
rive . --seed=1 --commands < build/dev-e-capture/perf.txt > build/dev-e-capture/perf/run.log 2>&1
```

On Daytona use `/root/.rive/bin/rive`; the seed is always `1` and the viewport
is explicit in the stream. `proof`/`recovery`/`clean` use real taps
(title at iteration 30, practice left 45, practice right 60, results tap
2610). `landscape`/`wide` use real keyboard input (Space at 30, A at 45, K at
60) so the test is not relying on the autopilot flag for start-up.

Rules baked into the harness:

- **Results at iteration 2609, not 2550.** The results screen fades in from
  black over 1.2 s; a screenshot at 2550 still shows the ride underneath the
  fade even though the data says `screen=results`.
- **Frame map** (iteration / 30 fps; each `advance 2` steps two engine frames):
  proof `29 title`, `225 first hit`, `326 first clean wave`, `540/562 First
  Light cast (paired)`, `940 whale answer`, `1400 mid-run`, `2505 finale`,
  `2609 results`. Recovery: `450, 600, 700, 940/1000 dusk relapse (paired),
  1200, 1400, 2609`. Clean: `600, 700, 1000, 1200, 2609`. Responsive:
  `29, 300, 1400, 2609`.
- Checks cover: `skyOk=1`, `stalls=0`, screen transitions, a power-2 First
  Light cast (`firstLightActive=1`, `wavePower>=2`, `waveAt=firstLightAt`,
  `firstLightSeq>=1`) at 540 **or** 562, `whaleWake>0.2` at 940,
  `worldWoken>60` at 1400, `finale>0.5` at 2505,
  results `medals=7` + `dawnGrade=3` + `worldWoken>90` + `accuracy>0.95`;
  recovery peak `duskRelapse>=0.25` at 940 **or** 1000, recovery `<=0.05`
  at 1200, results `dawnGrade<=2`; responsive results and keyboard start.
  The cast and relapse checks accept paired frames because cross-host
  event timing drifts a few frames: a clean wave that lands right after
  the cast legitimately replaces `wavePower` even while First Light is
  active, so a single fixed frame is not stable evidence.

Existing evidence was captured on the frozen Daytona snapshot before the
harness files were committed, using the identical command streams. Its checks
pass against `build/dev-e-1617/capture/`:

```bash
node tools/proof-capture.mjs --check proof build/dev-e-1617/capture/proof
node tools/proof-capture.mjs --check recovery build/dev-e-1617/capture/recovery
node tools/proof-capture.mjs --check clean build/dev-e-1617/capture/clean
node tools/proof-capture.mjs --check landscape build/dev-e-1617/capture/responsive
node tools/proof-capture.mjs --check wide build/dev-e-1617/capture/responsive
```

Note: the committed harness writes into `<out>/<mode>/`; the frozen evidence
uses `capture/proof`, `capture/recovery`, `capture/clean` and
`capture/responsive` for the two responsive profiles. Both layouts are
accepted by `--check`.

## 4. Final integrated candidate refresh (16:58–17:02 UTC)

The deterministic harness was rerun after Dev D's flock/companion/camera
commit, the compact sigil input fix and the title hook copy. Artifacts are
under gitignored `rive/dawnchorus/build/final-candidate/`:

- `proof/`, `recovery/`, `clean/`, `landscape/`, `wide/` — PNG+JSON dumps and
  run logs; every `--check` passed and every checked dump has `skyOk=1`,
  `stalls=0`.
- `proof-contact.jpg` — inspected 8-up contact sheet. It shows the updated
  title hook (“Tap the beat to wake the sky”), first hit, first wave, active
  First Light, whale answer, transformed mid-run, whale/sun finale and Dawn
  Portrait results.
- `recovery-contact.jpg` — inspected comparison contact sheet. Mode 5 still
  reaches SUNRISE at 76.5% (intentional: imperfect play can recover), while
  the clean run reaches FIRST LIGHT at 97.5%.
- Landscape `landscape-f1400.png` / `landscape-f2609.png` — visually inspected
  after the sigil input fix. The compact sigil is clear of accuracy; board,
  pads, strike line, labels, medals and results buttons remain readable.
- Green gate immediately before that capture: `build/green-integrated.log`,
  0 errors / 20 warnings, 21/21 tests (pre-playable-orchestra baseline; see §2
  for the current 25-warning gate).

These remain scripted deterministic captures, not human performance or device
recordings. Dev D's separate completion note records the post-choreography
headless performance comparison. Use this `final-candidate` set for final
submission stills unless a later editor/handwork pass requires one last
recapture.

## 4A. Historical evidence captured on the snapshot (16:18–16:30 UTC)

All artifacts are under the gitignored
`rive/dawnchorus/build/dev-e-1617/`; logs are local, not in git. The stills
were captured on the frozen snapshot before the concurrent `da7d96a` wake
toast landed; a fresh proof pass after feature freeze will also show the
wake toast at musician wake moments. Protected
file check: the existing showcase film
`build/showcase-final/dawn-chorus-showcase.mp4` is untouched (26 MB, sha256
`04dcc0857497d9e064e4f9e1777241dc988799fdefad33ba19efdb5d37ab3bf7`,
mtime Jan 1 08:16). Nothing was written there.

### 4.1 Proof frames (mode 4, 390×844)

Contact sheet: `build/dev-e-1617/capture/proof-contact.jpg` (8-up: title, hit,
wave, First Light / whale, mid-run, finale, results). Individual PNG + JSON:
`build/dev-e-1617/capture/proof/f0029`, `f0225`, `f0326`, `f0562`, `f0940`,
`f1400`, `f2505`, `f2609`.

| Frame | Time | State read from the dump | What the still shows |
|---|---|---|---|
| 29 | 0.97 s | `screen=title`, `worldWoken=0`, `waveSeq=0` | Title/wordmark over the asleep lagoon and whale |
| 225 | 7.50 s | `screen=ride`, `hitSeq=1`, `score=100`, `worldWoken=3.9` | First scored hit spark, notes on the road |
| 326 | 10.87 s | `waveSeq=1`, `waveAt=3.23`, `wavePower=1`, `cleanPhrases=1`, `worldWoken=6.9` | First clean-phrase wavefront on the causeway |
| 562 | 18.73 s | `firstLightSeq=1`, `firstLightAt=11.28`, `firstLightActive=1`, `wavePower=2`, `musiciansAwake=1`, `worldWoken=27.2` | First Light cast ring; top-right sigil active; dawn bloom |
| 940 | 31.33 s | `whaleWake=0.44`, `awake1=1`, `score=6950`, `cleanPhrases=5`, `worldWoken=54.3` | Whale waking/answering above the horizon; world warmer |
| 1400 | 46.67 s | `worldWoken=68.7`, `dawnGrade=1` (DAWN), `cleanPhrases=9`, `whaleWake=1`, `score=20050` | Mid-run transformed world; dawn bloom, lit veins, whale awake |
| 2505 | 83.50 s | `finale=0.94`, `firstLightActive=1`, `firstLightSeq=3`, `wavePower=1.5`, `worldWoken=99.6` | Finale ride into sunrise |
| 2609 | 86.97 s | `screen=results`, `score=58050`, `accuracy=100%`, `worldWoken=97.5`, `dawnGrade=3` (FIRST LIGHT), `medals=7`, `cleanPhrases=18`, `musiciansAwake=2/2`, `resultsT=1.97` | Results / Dawn Portrait, 7 medals, **You woke the morning** |

Visual QA fixes applied in this workstream (in `ui/ui.as`, now part of
`da7d96a`): READY/active sprint label now uses the accent paint instead of
faint paint; results Dawn Portrait line uses accent paint; in compact
landscape (`h < 560`) the First Light sigil moves left to `w-140` at the top
shelf so it no longer overlaps the accuracy readout. Re-captured
proof/responsive stills confirm the fixes.

### 4.2 Clean vs recovery comparison (mode 4 vs mode 5, 390×844)

Contact sheet: `build/dev-e-1617/capture/clean-vs-recovery-contact.jpg`
(top row clean, bottom row recovery; frames 600 / 1000 / 1200 / 2609).

| Run | Peak/live duskRelapse | Mid worldWoken | Results |
|---|---|---|---|
| Clean (mode 4) | `duskRelapse=0` at every checkpoint | 68.7 at f1400; 99.6 at finale | 58,050; **100% accuracy**; **97.5% woken**; `dawnGrade=3` FIRST LIGHT; 7 medals; `stalls=0` |
| Recovery (mode 5) | 0.194 at f600; **0.331 at f1000**; 0.002 at f1200; 0.183 at f1400 | 25.3 at f1000, 30.6 at f1200, 58.3 at f1400 | 5,800; **49.0% accuracy**; **76.5% woken**; `dawnGrade=2` SUNRISE; 5 medals; `stalls=0` |

Both runs show `skyOk=1`, `stalls=0`. The stills show visibly cooler/dimmer
world, lower dawn bloom and different results grade in the recovery run — the
dusk tug-of-war is observable in both data and pixels.

### 4.3 Responsive runs (keyboard start, through results)

| Profile | Start | f1400 | Results f2609 |
|---|---|---|---|
| 844×390 landscape | title, Space/A/K | screen=ride, `worldWoken=68.7`, DAWN, skyOk=1, stalls=0 | 58,050; 100%; 97.5%; FIRST LIGHT; 7 medals; `stalls=0` |
| 1600×700 wide | title, Space/A/K | screen=ride, `worldWoken=68.7`, DAWN, skyOk=1, stalls=0 | 58,050; 100%; 97.5%; FIRST LIGHT; 7 medals; `stalls=0` |

Inspected landscape (844×390) and wide (1600×700) frames at 1400 and 2609:
no clipped buttons, pads, strike line, medals or labels after the sigil move;
the wide results layout is small but legible; the 390-wide results line fits.

### 4.4 Performance baseline (headless Daytona, 120-frame window mid-ride)

Source: `build/dev-e-1617/capture/perf/run.log` (`measure ride-perf 120`).

- advance: mean **0.129 ms**, p50 0.123, p95 0.158
- render: mean **23.463 ms**, p50 22.699, p95 24.665, max 108.492
- GPU passes p50: sky scene **9.028 ms**, bloom horizontal **2.134 ms**,
  post composite **0.512 ms**, bloom vertical **0.450 ms**

This is a headless Daytona software/GPU baseline, useful for regression
comparison only. It is **not** frame-rate proof on a phone; a real-device
performance check remains mandatory for the 35+ checklist.

## 5. Real-device QA — blocked on owner hardware

No physical device test was run in this workstream (no hardware access).
The existing checklist in `docs/handoffs/lead-to-owner-device-pass.md` covers
the earlier build; use the following updated pass on a **candidate build the
owner has authorized**, with sound on:

1. Cold load on iOS Safari and Android Chrome over wifi: record time to first
   frame, confirm the lagoon actually draws (not just the gradient), and
   confirm the free-plan splash is expected. The rescue build is 13.4 MB.
2. Start via **touch** (Wake the sky, blue then gold practice) and, on desktop,
   Space. Confirm count-in clicks are audible.
3. First 60 seconds: first scored hit spark, first clean-phrase wavefront,
   visible dawn bloom, whale answer inside the first minute.
4. First Light: charge by accurate hits; at READY check the top-right sigil
   and label; tap the visible sigil (the portrait corner, or left of the
   accuracy stack in compact landscape — input now mirrors the visual) and
   confirm it only triggers when READY and never steals a lane tap; verify the
   4-second
   active state, double points and the bright cast/wave.
5. Recovery: miss a phrase and watch the world cool (dusk relapse), then
   recover with a clean phrase; confirm results show a lower grade/percentage
   than a clean run (headless reference: 97.5 / FIRST LIGHT vs 76.5 /
   SUNRISE).
6. Results: "You woke the morning", 7 medals, Dawn Portrait line legible,
   accuracy/score count-up, buttons work.
7. Rotate portrait → landscape (844×390 reference) and check no clipped
   buttons, pads, strike line, labels or medals; check the First Light sigil
   sits clear of accuracy.
8. Hold play for several minutes: frame pacing, heat, audio glitches,
   especially the end-of-song transition and results.
9. Confirm whether gamepad is out of `realm.controls` (currently
   `keyboard, touch`; do not re-add without device proof).

Known facts to judge against: free-plan splash/watermark; touch Virtuoso is
still only headless-proven; the video is headless, not a human or device
recording; live Realm currently serves the older `747b1f5` rebuild, so device
testing the live link does **not** test the rescue mechanics until the owner
publishes the candidate.

Record for each device: model, OS version, browser, candidate commit/hash,
pass/fail notes, screenshots/short recording in
`rive/dawnchorus/build/device-<date>/`, and a line in `docs/RIVE-REALM.md` §7.
Headless checks cannot establish device performance. If no owner device is
available before the deadline, state that plainly in the submission rather
than claiming device proof.

## 6. Submission copy

Use the [single owner review draft](dawn-chorus-submission-package.md). Check
claims against [provenance](../../rive/dawnchorus/PROVENANCE.md) and the
published revision before posting.

## 7. Trailer and social cut plan

**Protect the old film:** never overwrite
`rive/dawnchorus/build/showcase-final/dawn-chorus-showcase.mp4` (sha256
`04dcc0857497d9e064e4f9e1777241dc988799fdefad33ba19efdb5d37ab3bf7`). New
captures/edits go in a new directory, e.g. `build/dev-e-candidate/`; the
approved final trailer gets a new path, e.g.
`build/dev-e-candidate/dawn-chorus-rescue-trailer.mp4`.

**Main trailer: target 90–150 s, H.264 + AAC, 390×844 master with landscape
inserts if useful.** Do not open on tutorial text; do not hold long identical
note tapping; show cause and effect.

| Target time | Beat | Source / status |
|---|---|---|
| 0:00–0:05 | Sunrise poster/title; wordmark | Proof f29 (title) + finale/dawn still f2505 for poster; title capture exists |
| 0:05–0:15 | Asleep world + logline; player wakes it | Proof f29 → f225; existing ride capture |
| 0:15–0:45 | Real gameplay: first hit spark, practice start, first clean phrase, **Dawnwave** wavefront, First Light cast | Proof f225, f326, f562; need full-frame clip from candidate via `walkthrough.mjs` or a trailer capture stream |
| 0:45–1:05 | Whale answer + flock/companion beat; world visibly transformed | Proof f940, f1400; clip needed |
| 1:05–1:20 | Miss → dusk relapse → clean recovery | Recovery mode 5 f600/f1000/f1200/f1400 + clean comparison; evidence stills exist; clip needed |
| 1:20–1:40 | Biome montage using the same transformation grammar (Tailwind, Stormbreak, Highwater, First Sun) | Not yet captured with rescue mechanics; capture routes 2–5 after freeze |
| 1:40–2:05 | Human process: Rive Editor wordmark/cards/medals, sigil/keying, handwork | **Game-side evidence now available** via `tools/dev-c-capture.mjs routes` (title, sigil idle/casting/ready, results, unlocked Highwater/First Sun cards, landscape) and proof/recovery stills; an authentic Rive Editor screen recording/keying proof is still owner-only, so do not present the agent-authored Dev C sigil/cards as hand-drawn |
| 2:05–2:20 | Finale sunrise, results Dawn Portrait, end card with Realm link | Proof f2505, f2609; clip needed |

**Social cut: 35 s, gameplay-forward, tagged `@rive_app`, Realm link.**
Suggested shape: 0–3 s title poster; 3–8 s first wave/hit spark; 8–14 s First
Light cast; 14–21 s whale answer + mid-run; 21–27 s dusk relapse → recovery;
27–33 s finale; 33–35 s results/end card. Cut from the same candidate capture;
captions only (no voiceover). Do not use old showcase footage for First
Light/dusk beats — it predates them.

**Audio:** use game audio captured with the film where the audio processor
applies; for routes 4–5 follow the existing `render-fallback-performance.mjs`
reconstruction and label it as representative. Check loudness/true peak and
listen before release. State whether the cut is headless or includes device
footage.

**Protected upload buffer:** keep the old `build/showcase-final/` untouched;
write new captures to `build/dev-e-capture/` or `build/dev-e-candidate/`;
never run a Realm publish or social post without explicit owner go-ahead. If
the owner publishes, record the published commit/build hash and check the
live Realm link plays before the Contra/social posts go out.

## 7A. Historical: rescue trailer + social cut v4/v3 captured and edited (19:10 UTC)

New pipeline, all committed: `tools/film-capture.mjs` (frame-exact capture
streams) and `tools/trailer-edit.mjs` (editor). Captured on the Daytona
sandbox `dawn-chorus-film` (`sbx_QBafVYXLuVLHG2XXsarFuy-us-east-iad-2`),
not the owner Mac:

- **Chain capture**: one continuous headless process, all five routes at
  390×844 30 fps with `--render-audio`; in-memory unlock chain; 13,876 film
  frames in 463 s; audio verified frame-aligned within ~0.06 s; routes 4-5
  are silent in the wav (Audio.play fallback) and use
  `tools/render-fallback-performance.mjs` reconstructions in the edit.
- **Recovery capture**: autopilot=5, 1,600 frames; dumps confirm the relapse
  arc (duskRelapse 0.046 → 0.137 at f1000 → 0.000 at f1200), `skyOk=1`,
  `stalls=0` throughout.
- **Main trailer** `build/dev-e-candidate/dawn-chorus-rescue-trailer.mp4`:
  **61.2 s**, 390×844, H.264+AAC, sha256
  `074c8810ea931a7020caece9394611c79857ee1fd6a2ccbbb7250f0468080c03`.
  Structure: title hero → practice → first notes → first Dawnwave → First
  Light cast → whale answer → transformed mid-run → dusk relapse → recovery
  → four-biome montage → finale → Dawn Portrait results → end card. Captions
  carry the mechanics story; the finale climax audio carries through the
  (authentically silent) results/epilogue. No dead air except the natural
  title fade-in and final decay.
- **Social cut** `build/dev-e-candidate/dawn-chorus-social-cut.mp4`:
  **36 s** (over the 30 s minimum), same grammar, tighter.
  sha256 `2ff7111e81e4cd8159a5818f8ee392104ed987ccc7288235bb4f60ee8e35c6f9`.
- Both cuts visually reviewed frame-by-frame (grids in
  `/tmp/dc-film-relay/review/` — not preserved) and volume-checked
  (max -2.5 dBFS after the headroom pass).

## 7B. Freeze review copies (v5/v4)

Under `build/dev-e-candidate/`: `dawn-chorus-rescue-trailer.mp4` (63.3 s,
SHA-256 `5c485a2705a7fed7b2371a46e992b21ed117ec44fe648619977666ec67dc54c7`)
and `dawn-chorus-social-cut.mp4` (36.7 s, SHA-256
`d835916df810d3e4965123de269343e56ccab56799b084148008a52f99eb9ab8`). These
supersede 7A and include the longer title hold and boiling sigil, not the
groove pass. Headless autopilot, not a human or device recording; routes 4–5
film audio is reconstructed.

## 8. Next actions

Follow the [current plan](../dawn-chorus/README.md). Stage new cuts
separately; validate both streams, frame timing, audio and endcards before
replacing candidates. Preserve `build/showcase-final/`.
