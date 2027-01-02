# Lead → owner: tone-test link

Date: 2026-12-11
Gate: Fri Dec 12, midday — test song, board with notes, clock, one key
judged, on a phone with sound.

## Link

https://8191-983301d1-7c3c-458f-b92f-19b956bd1963.ash-1.daytonaproxy03.net/

Open it on the phone, sound on (iPhone: silent switch off), tap once.

## What is in the build

- First tap starts the 36.6 s test mix and the audio clock. If the audio
  processor cannot start, the frame-clock fallback takes over and the mixer
  still plays; the small label bottom-left says `audio clock` or `frame clock`.
- Title → tap → count-in (GET READY plus eight ticks, two bars) → the board:
  two lanes, notes travelling to the lantern ring, hit flashes by grade.
- Tapping the left or right half of the screen judges the nearest note in that
  lane (touch has no keys). Score, accuracy and multiplier sit top-left/right.
- The run ends in a results panel with the note count, accuracy and score.

## What to report back

1. Is the mix audible and does it sound deliberate (count-in clicks, bass,
   pad, lead)? Anything ugly or missing?
2. Do notes meet the ring on the beat, or is the music early/late against them?
3. Are taps judged — flashes and score moving when a note is on the ring?
4. The label bottom-left: `audio clock` or `frame clock`.
5. Anything that reads badly on a phone (sizes, colours, reach).

## Caveats

- This is the unsigned preview build over the CLI's local serve channel
  (`tools/riv-grab.mjs`); its scripts carry fuel counters and run slower than
  a shipped build. Judge sound, feel and layout, not frame rate.
- It is served from the Daytona sandbox `dc-owner-playtest` (port 8191);
  the S2 spike harness is a different server on 8177 in the same sandbox.
  The sandbox is left running with no auto-stop until the test is done.

## Evidence

- Automated Chromium run at 1280×800 and 390×844 @3 (audio clock state 1,
  `core: mix playing`, taps judged: score 400 / 26 judged on synthetic taps,
  full run finishing 87/87):
  `rive/dawnchorus/build/tools/web/shots/` (not committed).
- Grab + serve recipe: `tools/riv-grab.mjs`, harness in `tools/web/`.
