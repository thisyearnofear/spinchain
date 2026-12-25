# Handoff: real-device pass (Dec 28–29) — checklist

**For the owner.** Everything here is Lead-verified except the device steps
themselves. Do it on the **next signed build** (not the Dec 13 playtest URL —
see `docs/RIVE-REALM.md` §7), with sound on.

## Before the pass (Lead, ~10 min)

1. `rive . --verify` on the combined source (0 errors) and
   `rive . --publish=realm --check` (passes — 25,100,682 bytes as of Dec 25).
2. One signed build: `rive . --publish` (local) → copy the `.riv` to
   `site/web/dawnchorus.riv` and deploy the site. **This spends one of the
   workspace's 50 monthly publishes** (project is pinned to workspace 1755191,
   `dawn-chorus-playtest`; `papa` is out until Jan 1).
3. Note the exact byte size of the signed build in `PROVENANCE.md` and §7.

## On each device (iOS Safari, Android Chrome)

Open the playtest URL with sound **on** (not silent mode / not muted).

| Check | What good looks like |
|---|---|
| Load | Title screen within ~10 s on wifi; no white screen; if the page reloads once, that is the service worker installing — expected |
| Sound | Stems play on the title; a hit sounds its note; count-in clicks are audible |
| Sync / calibrate | The three taps register; the ride starts on the beat (if it feels late/early, run sync again and note the offset) |
| Route select | Three routes; CRUISE / RHYTHM / VIRTUOSO all tappable; Virtuoso caption reads "four tap lanes" |
| Cruise + Rhythm | Left/right taps register; holds: press and keep the finger down, the ribbon fills, the tail pays |
| Virtuoso (touch) | Four numbered pills below the strike line; each pill's tap judges that lane; **chords** (route 1, bars 12/20/24/28) need both lanes within a blink — one lane alone gives "good" and the other misses |
| Pause | Top-centre pause freezes the ride and the audio; resume continues (no restart) |
| Results | Score, accuracy, "N of M notes on the pulse", CHORUS row, medals all appear; no overlap at 390×844 or landscape |
| Rotate / desktop | 844×390 and 1600×700 layouts do not clip buttons or the strike line |
| Gamepad | If you have one: connect, press a button — the route screen should switch to keyboard/gamepad hints and the ride should be playable on the pad. **If not tested, the Lead drops `gamepad` from `rive.yaml` `realm.controls` before submitting.** |

## Record what you saw

For each device: model, OS version, browser, what passed, what felt wrong
(latency, legibility, frame rate, audio glitches), and a screenshot or a short
screen recording. Drop them in `rive/dawnchorus/build/device-<date>/` and note
the result in `docs/RIVE-REALM.md` §7.

## Known facts to judge against

- Free plan watermark is expected; "allow remixes" cannot be turned off.
- ~25 MB first load (audio stems + fallback mixes dominate); second visit is
  cached.
- Touch Virtuoso is new (Dec 25) and has only been proven headless: a
  pointer-only capture reached a level-2 ride with the score ticking
  (`build/ui-virtuoso/virtuoso-touch.png`), and the chords were proven with
  `autopilot=4` (route 1: 4/4 chords at all three levels). A real finger on
  glass is the missing evidence — if the pills feel too small or the chord
  window too tight, say so and the Lead can widen the pills or drop chords from
  cruise/rhythm.
