# Dawn Chorus — Dev D groove / rider verification

**Date:** 2027-01-02 00:50 UTC  
**Owner:** Dev D (verification pass)  
**Scope:** plan delivery row *P0 · Dev A + D* and *P1 · Dev A + B + D*
in `docs/dawn-chorus/README.md`.

## Result

All Dev D checks pass on a fresh snapshot of the local candidate tree
(2027-01-02 00:21 UTC, including the latest `core/game.as` answer-timing
update):

```text
rive . --verify: 0 errors, 25 warnings
node --test tools/*.test.mjs: 21 pass, 0 fail
node tools/dev-d-verify.mjs check build/dev-d-verify: exit 0
```

This is scripted headless evidence (seed 1, 390×844, autopilot streams),
not a human performance, listening verdict, device test or Realm publish.
No source art/mix values beyond the verification tool were changed in this
pass.

## Evidence (gitignored)

`rive/dawnchorus/build/dev-d-verify/`:

- `checks.txt` — full checked report and key frames
- `clean.{jsonl,wav,log,txt}` — clean ride (`autopilot=4`, 2700 loops)
- `saved.{jsonl,wav,log,txt}` — saved First Light (`autopilot=1`)
- `imperfect.{jsonl,wav,log,txt}` — imperfect ride (`autopilot=5`)
- `noinput.{jsonl,wav,log,txt}` — no-input ride (`autopilot=0`, 900 loops)
- `slow-clean.{log,txt}`, `slow-imperfect.{log,txt}` — per-frame captures
  around the clean cast/chord/release/hits and imperfect miss/relapse/recovery
- `sheets/cast.jpg`, `chord.jpg`, `normal-chord.jpg`, `release.jpg`,
  `miss.jpg`, `normal-miss.jpg`, `relapse.jpg` — contact sheets inspected

## P0 — clean vs imperfect ride

- **Strokes come from successful judgments.** Clean run: 100 successful
  strokes; imperfect: 51 misses. 51 same-note pairs: stroke-band energy at a
  clean hit vs the same note missed in the imperfect run has **min 2.5×,
  median 33×** (all 51 pairs > 1.4×). Misses do not raise their own band:
  median onset/pre ratio **0.94**.
- **Earned entrances are audible only after the musician wakes.**
  Flock wake frame **968** (song 9.65 s); whale wake frame **1772**
  (song 23.05 s).
  - Flock shaker 9–14 kHz: pre-wake **4.09e-3**, post-wake scheduled 16ths
    **4.74**, off-steps **0.317** (14.9× on/off, 1159× pre-wake).
  - Whale 55 Hz breath/tail: pre-wake **2.45e1**, accents **6.54e4**, rest
    **3.19e4** (2.0× accent/rest, 2667× pre-wake); 82 Hz answers 1.7×.
  - Distinct timing: flock **6–8 syncopated 16th steps/bar** (9–14 kHz)
    vs whale **2–3 sparse accents/bar** (55 Hz).
- **No chart or score drift** against the recorded baseline:
  clean **58,050 / 100% / 97.5% woken / grade 3 / 7 medals / 18 clean
  phrases / 2 musicians**; imperfect **5,800 / 49.0% / 76.5% / grade 2 /
  5 medals**; saved **55,100 / 100% / 97.1% / grade 3 / 7 medals**.
- **Rider visual review.** Normal-speed and per-frame slow contact sheets
  show the rider staying locked to the bicycle (boots/pedals and
  gloves/grips) through the cast, chord, release and miss; no lane, pad,
  strike-line or HUD drift. On the miss the ring stays red, the accuracy
  drops 100 → 80%, and the dusk/relapse dim is visible without removing
  the rider from the bike; recovery restores score/streak and world warmth.

## P1 — saved/spent remix, exchange and distinct timing

- **Saved vs spent First Light.** Spent cast at frame **1066** (song
  11.28 s); saved run still READY with `firstLightActive=0` at the same
  frame, holding until frame **3989** (song 60.00 s). Grade-0 hit points:
  saved-phase **100** vs spent-phase **400**. 110 Hz cast bloom:
  spent **4.70e4** vs saved **8.05e3** (5.8×); 164.81 Hz release tail:
  spent **2.32e3** vs saved **2.68e2** (8.7×). Octave-over-lead shimmer on
  the 6 perfect strokes during active: median **317×**, min **68×**.
- **Player/band exchange.** 63 scheduled answers after judged strokes once
  the band is awake; logs: clean **8**, imperfect **8**, noinput **0**.
  First exchange at tick **876** (song 39.36 s): answer pitch 72
  (523.3 Hz) rings **3.35e2** when the parent stroke hits vs **2.07e-2**
  when it is missed. Missed-parent answer comparison on **18 notes**:
  median **1,629×**, p10 **87.6×** — a missed note leaves a hole the band
  does not fill. The probe checks the fundamental and second harmonic
  separately because a steady backing tone at the fundamental can cancel
  the plucked answer's phase on some notes; the harmonic still separates
  them.

## Reproduction

Run from `rive/dawnchorus/` (Daytona recommended; `RIVE_BIN=/root/.rive/bin/rive`):

```bash
mkdir -p build/dev-d-verify/stills
for m in clean saved imperfect noinput; do
  node tools/dev-d-verify.mjs stream "$m" build/dev-d-verify > "build/dev-d-verify/$m.txt"
  rive . --seed=1 --commands \
    --render-audio="build/dev-d-verify/$m.wav" \
    --data-dump="build/dev-d-verify/$m.jsonl" --data-dump-every=1 \
    < "build/dev-d-verify/$m.txt" > "build/dev-d-verify/$m.log" 2>&1
done
node tools/dev-d-verify.mjs check build/dev-d-verify

mkdir -p build/dev-d-verify/slow-clean build/dev-d-verify/slow-imperfect
node tools/dev-d-verify.mjs slow clean build/dev-d-verify > build/dev-d-verify/slow-clean.txt
rive . --seed=1 --commands < build/dev-d-verify/slow-clean.txt > build/dev-d-verify/slow-clean.log 2>&1
node tools/dev-d-verify.mjs slow imperfect build/dev-d-verify > build/dev-d-verify/slow-imperfect.txt
rive . --seed=1 --commands < build/dev-d-verify/slow-imperfect.txt > build/dev-d-verify/slow-imperfect.log 2>&1
```

`tools/dev-d-verify.mjs` is the authored deterministic harness: it emits
the same loop-frame command streams as `tools/proof-capture.mjs`, then
checks the JSONL state deltas and WAV band energies. `check` reconstructs
the scheduled answer motif from the **rhythm** chart (118 notes) and the
current `scheduleAnswer` spacing (`0.15`/`0.18` s, `+0.03` s offset).

## Boundaries / not done

- No human listening verdict, phone/device test or Realm publish.
- The contact sheets are visual inspection of headless stills, not a
  recorded human play session.
- Full per-frame slow PNG folders live in the sandbox (`~/dc-final/` and
  `~/dc-dv/`); local evidence keeps the command streams, logs, JSONL/WAV
  pairs and the inspected contact sheets.
