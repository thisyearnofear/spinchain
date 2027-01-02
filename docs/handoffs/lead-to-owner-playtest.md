# Handoff: Dawn Chorus playtest link is live

> **Superseded 2026-12-25.** The static playtest page described below is
> retired. Dawn Chorus is live on Rive Realm:
> https://rive.app/realm/posts/dawn-chorus-yjpg99 (title id
> `dawn-chorus-yjpg99`) — the same signed build, updated Dec 25 with holds,
> route 1 chords, Virtuoso touch and the owner's hand-drawn art. The text
> below is kept as the Dec 13 record.

**For the owner.** The signed, full T5 build is public and verified.

## URL

(retired static playtest URL)

Anyone with the link can open it — no account, no install. Phones and desktops.
Please try it once yourself before forwarding it.

## What it is

The T5 Dawn Chorus build, now signed: title → route select (FIRST LIGHT) →
how-to on real hoops → sync/calibrate → the full 1:17 ride with the live
three-stem mix and the synthesized lead → results. Three routes, three levels
(cruise / rhythm / virtuoso; virtuoso needs a keyboard or gamepad), musician
wake-ups, sprint, and the draw-lane fallback for browsers without GPU canvas.

First run is longer by design: it walks through how-to and sync once, then
later route picks go straight to the ride.

## What changed for this deployment

- **The build is signed.** `rive --publish` was run against a second Free
  Workspace (`dawn-chorus-playtest`) because the `papa` Workspace's monthly
  CLI allowance is exhausted (50/50, resets Jan 1, 2027). Signed WGSL is what
  lets the web runtime draw the 3D sky, rider and road; the old unsigned
  preview could only show the vector fallback in a browser.
- The page picks the audio-clocked threaded runtime when the browser allows
  shared memory, and installs COOP/COEP from a service worker where the host
  cannot send headers. First visit reloads itself once during start-up.
- Browsers that block service workers still play on the single-threaded
  runtime with the frame clock.

## Second iteration (2026-12-13) — playtest fixes + the pulse made visible

The same URL now serves a newer signed build (25,102,528 bytes). First-round
feedback drove these changes:

- **Groove v1.** Hits fill a live groove, misses spill it, and it seeps back
  to a dark idle. The groove now drives the dawn directly (plus song progress
  and woken musicians), the sky pad's gain in the mix, a lit arc around the
  strike ring, and a small GROOVE meter bottom-left. A run that keeps the
  pulse ends in a real sunrise; a sloppy run ends in dusk (measured: 24 %
  accuracy → dawn ≈ 0.47; clean runs converge much higher).
- **Early / late.** A good-but-off stroke now prints "early" or "late" under
  the ring for 0.7 s, so the player can hear and see which side of the beat
  they fell on.
- **The debug clock tag is gone** (no more "audio clock" / "frame clock" in
  the corner).
- **Hoops no longer fall behind the sync overlay** — notes are hidden while
  the sync screen is up.
- **Results are a labelled block:** score, "N.N% accuracy", "N of M notes on
  the pulse", a labelled CHORUS row of who woke, then the three medals.
- **Resume grace:** once input is live again after a resume, the late side
  of the hit window stays open for one second while the player re-orients.
  Future notes are not hittable early; a note already passing can still be
  recovered as a good late hit.
- **Sync / how-to hit targets** now split the full card width with no dead
  gap between them; the old 26-px gap swallowed taps aimed at either button.
  The "sync did nothing" reports could not be reproduced in Chrome — this gap
  is the likely culprit.
- The strike ring now carries a travelling bead that closes on the strike
  point each beat (a visual metronome).

## Verified (2026-12-13, Chrome, 390×844 @2x, real GPU)

- Service-worker path: isolated, threaded runtime, audio clock, full flow
  title→routes→howto→calibrate→ride→results (rides played to completion;
  both "early" and "late" observed; no shader-signature errors).
- Service workers blocked: single-threaded runtime, frame clock, ride
  reached and judged.
- Live artifact is the signed 25,102,528-byte file; page confirms
  `crossOriginIsolated`, `sky3d: pipelines ready` on both paths.

Screenshots: `rive/dawnchorus/build/t5/live-ride.png`, `signed-2-cal.png`,
`signed-3-ride.png`, `signed-4-results.png`.

Deferred to the next build (asked for, not in this iteration): two-thumb
chords, VIRTUOSO as a four-lane touch mode, seeded/varied charts, the heavier
shader work (god rays, shimmer), rig lean/wheelie/birds, lite mode, haptics,
stereo panning of hits, the 2 dB backing duck per lead note, and late-note
grid quantize. Hold tails are implemented locally now, but they are not in
the signed playtest link yet; they need the next signed build and a phone
pass.

One open contract question for the owner: the feedback asks for a duck when
a streak breaks, which implies musicians can lose their wake-up. The current
winner-takes-all contract says a woken musician never sleeps (the woken
chorus is the reward). Say which way it should go before the next audio pass.

## Caveats to pass on

- **Watermarked plan.** Both workspaces are Free, so the build carries the
  Rive plan watermark. It does not affect play.
- **25 MB first load.** Biggest assets: rider mesh 2.9 MB plus ten stems.
  Wifi is fine; cellular first-load is slow. The next build should trim it
  toward 10 MB.
- **Sound on** is required; sync screen exists but there is no volume slider.
- Known polish, deliberately not rebuilt before this playtest: locked route
  rows are low-contrast.

## What to ask playtesters

1. Could you hear the mix, and did the lead answer your hits?
2. Did the notes arrive on the beat, or drift ahead/behind?
3. Did taps feel judged fairly on the side you hit?
4. Did the sync step make a difference?
5. Was anything unreadable on the phone screen?
6. Did the game keep time after a pause, a lock screen, or a phone call?

## Still blocked on the owner

- **Realm submission.** `rive --publish=realm --check` refuses with "Please
  confirm your email address". Click the verification link Rive mailed to
  papaandthejimjams@gmail.com and the metadata already in `rive.yaml` can be
  submitted. This is separate from the playtest link.

## Rebuilding the deployment

1. `cd rive/dawnchorus && ~/.rive/bin/rive . --publish` (writes a signed
   `build/dawnchorus.riv`; costs one publish from the current Workspace)
2. `cd tools/web && pnpm install --frozen-lockfile && pnpm assets` — the asset
   script copies that canonical signed build plus the matching runtime files;
   do not copy from `build/t5/`, which is scratch evidence and may be older
3. copy `tools/web/index.html`, `tools/web/dawnchorus.riv`,
   `tools/web/coi-serviceworker.min.js` and `tools/web/runtime/` into
   `site/web/`
4. publish to Realm (`rive . --publish=realm` from `rive/dawnchorus`) — the static harness is no longer hosted

The page and checks live in `rive/dawnchorus/tools/web/` (`modecheck.cjs`,
`t5check.cjs`, `resultcheck.cjs`, `prod-t5.cjs`; package scripts
`check:modes`, `check:t5`, `check:results` and `check:prod-t5`).
