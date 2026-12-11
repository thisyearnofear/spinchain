# Handoff: playtest link is live

**For the owner.** The playable build now has a public production URL.

## URL

https://dawn-chorus-emkl4k3uv07.qoder.website/

Anyone with the link can open it — no account, no install. It works on phones
and desktops. Please try it once yourself before forwarding it.

## What it is

The tone-test build, not the full game: title screen → tap anywhere → eight
count-in ticks → a two-lane note road with the 45-second test song → results.
Every tap is judged left/right; the score, accuracy and multiplier move as you
play. This is the same build the temporary tone-test link served, now on a
stable host.

## What changed for production

- The page picks the audio-clocked runtime when the browser allows shared
  memory, and installs the cross-origin isolation headers from a service
  worker when the host cannot send headers. On a phone that means the first
  visit reloads itself once during start-up, then boots straight in next time.
- Browsers that block service workers (many in-app browsers) still play, but
  on the single-threaded runtime with the frame clock. The small tag at the
  bottom-left of the ride screen says `audio clock` or `frame clock`, so you
  can tell which path a test ran on.
- The Rive runtime and its wasm are vendored with the page; nothing loads from
  a CDN.

## Verified

Driven in Chrome on 2026-12-11, phone viewport 390×844 @2x:

- Service-worker path: isolated, threaded runtime, audio clock, mix playing,
  12 synthetic taps judged (score 280).
- Service workers blocked: single-threaded runtime, frame clock, mix playing,
  taps judged.
- Return visit boots in ~0.5 s; first visit ~5 s in headless software
  rendering (real GPUs are faster).

Screenshots: `rive/dawnchorus/build/lead/prod-*.png`.

## Caveats to pass on

- **Unsigned preview build.** It is the preview build from the headless
  grabber, not a published Rive build; its scripts carry fuel counters, so
  pacing may read slightly slower than a shipped build. The Realm submission
  will be the real build.
- **Banner.** Qoder Sites adds a dismissible "Made with Qoder" badge at the
  bottom-right. It does not block the two tap lanes.
- **Sound on.** There is no calibration or volume control yet; the title says
  SOUND ON and the tap begins the mix.

## What to ask playtesters

1. Could you hear the mix, and did it sound deliberate (kick/shaker/bass/lead)?
2. Did the notes arrive on the beat, or drift ahead/behind?
3. Did taps feel judged fairly on the side you hit?
4. Was anything unreadable on the phone screen?
5. Did the game keep time after a pause, a lock screen, or a phone call?

## Rebuilding the deployment

The site is staged at `rive/dawnchorus/site/` (gitignored) and published with
Qoder Sites. To rebuild:

1. `cd rive/dawnchorus/tools/web && /opt/homebrew/bin/pnpm install && node setup-assets.cjs`
2. copy `index.html`, `dawnchorus.riv`, `coi-serviceworker.min.js` and
   `runtime/` into `rive/dawnchorus/site/web/`
3. publish `site/` with `webDirectory: "web"`.

The page and the checks live in `rive/dawnchorus/tools/web/`
(`index.html`, `modecheck.cjs`, `prodcheck.cjs`), committed in 16e25d4.
