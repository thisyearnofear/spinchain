# Review pack: Contra submission + social post (SpinChain - Dawn Chorus)

**For the owner to review before posting.** Everything here is drafted and
checked against the live title; nothing in this pack has been posted.

## 1. The thing being submitted

| | |
|---|---|
| Live title | **SpinChain - Dawn Chorus** — https://rive.app/realm/posts/dawn-chorus-yjpg99 |
| Title id | `dawn-chorus-yjpg99` (`rive.yaml` → `realm.titleId`) |
| Status | `live` (`rive --list-published=realm`), published 2026-12-25 |
| Signed build | live 25,129,772 bytes; source ready to publish at 21,443,932 bytes (5 routes, daily, encore, ghost, motion pass, trimmed audio) |
| Category / controls | game · keyboard, gamepad, touch |
| Cover | `rive/dawnchorus/art/cover/cover.png` (1024×1024, 260 KB, hand-drawn wordmark over the game's dawn road) |
| Challenge | Rive Realm Challenge — deadline 1 Jan 2027, 11:59pm PT |

**One-line pitch:** a one-minute rhythm ride through a cloud road before
sunrise — the road is the score, every stroke lands the lead line of the song,
and each clean phrase wakes another musician in the sky until the chorus brings
the sun up.

**What the player gets:** five routes (First Light, Tailwind, Stormbreak, Highwater, First Sun) ×
three levels (cruise, rhythm, virtuoso); holds with tail bonuses; two-lane
chords on route 1 (both lanes within 60 ms); four-zone touch play for virtuoso;
groove that drives the dawn, sky, ring and road speed; a sprint on perfects;
musicians who wake as you play; results with three hand-drawn medals.

## 2. Handwork note (from `PROVENANCE.md` — read this before writing any claim)

**Made by hand in the Rive Editor (the owner, 2026-12-25):**
the **Dawn Chorus wordmark** (custom letterforms, rising sun, gold flourish),
**three route cards** (First Light — sunrise and hills; Tailwind — wind curls;
Stormbreak — clouds and lightning) and **three medal icons** (pennant, diamond
sparkle, musical notes). 82 vector shapes in seven top-level groups, drawn on a
390 × 844 transparent artboard in Rive file `2821712` (workspace
`dawn-chorus-playtest`), merged into `scene.rml` as the `ArtTitle` / `ArtCards`
/ `ArtMedals` groups and wired to the view model (opacity, position, card
scale).

**Made by agents (not in the editor):**
everything else on screen — the 3D sky, road, rider, bike and cloud world
(`world/*.as` + WGSL + baked mesh packs, the rider mesh is Meshy-generated);
the HUD, board and results layout (`ui/ui.as`, `world/world3d.as`); the songs
(Eleven Music `music_v2_5` stems + lead/mixes rendered by `tools/render-mix.mjs`
from text scores); the chart compiler/checker and the daily generator; the
cover render (a capture of the game with the hand-drawn wordmark on top); the
project build.

**Third-party:** Inter (SIL OFL 1.1), `@rive-app/webgl2` 2.57.1 (MIT),
`coi-serviceworker` 0.1.7 (MIT).

The title screen also shows a small tracked **SPINCHAIN** eyebrow above the
hand-drawn wordmark — that one line is script-set text, not part of the
hand-drawn art.

**Say plainly:** the handwork is the wordmark, three route cards and three
medals — not the rider, bike or musicians (they are 3D mesh packs). Do not
claim hand-keyed animation; the state machine's only animation is an empty 60 s
`Live` and all motion is scripted.

## 3. Walkthrough video (30 s+ requirement)

**File:** `rive/dawnchorus/build/walk/dawn-chorus-walkthrough.mp4`
**97 s · 540×1168 · 30 fps · 4.1 MB · H.264 + AAC** — **STALE:** captured before routes 4–5, the routes-screen layout change, the motion pass, encore and ghost; re-capture before posting (the level-row click y moved from 473 to 545).

What it shows, in order: title screen with the hand-drawn wordmark (3 s) →
route select with the three hand-drawn cards (3 s) → how-to (2 s) → sync /
calibrate (2 s) → the full First Light ride on Virtuoso (77 s + count-in:
notes, holds, the four chords, the four thumb pills, musicians waking, the
dawn breaking) → results (5 s: 121,500, 100 %, 153 of 153 on the pulse, all
three hand-drawn medals).

How it was made: 2,910 headless frames from the shipped source
(`rive . --commands`, `data autopilot=4`), encoded with ffmpeg; the audio is
the game's own fallback mix (`music/mix/r1-first-light.mp3`, count-in + full
song) delayed to the ride start. **It is a headless capture of the source
build** — no Free-plan splash screen, and not a phone recording. Say "captured
headlessly from the build" if asked; the real-device pass is still the owner's.

Stills if a video is not wanted: `rive/dawnchorus/build/art-integration/title.png`,
`routes.png`, `results.png` (390 × 844) and `build/walk/f1500.png` (ride).

## 4. Contra submission post (draft)

**Title:** SpinChain - Dawn Chorus — a rhythm ride you play as an instrument

**Short description (one or two lines):**
SpinChain - Dawn Chorus is a one-minute rhythm ride through a cloud road before sunrise.
The road is the score: every stroke lands the lead line of the song, and each
clean phrase wakes another musician in the sky until the chorus brings the sun
up.

**Long description:**

SpinChain - Dawn Chorus is a small rhythm game built for the Rive Realm Challenge — a
standalone experiment that grew out of SpinChain. You
ride a cloud road before sunrise; notes travel down the road toward your
lantern ring and every stroke you land plays the lead line of the song. Nothing
is taken away for missing — the floor is a ride, not silence: the backing
stems, the sky and the road keep going, and a ghost lead carries the melody
after four misses. Hits *add*: melody, speed, light, and one by one the
musicians of the sky wake up. Play cleanly and the groove drives the sky from
dusk to a real sunrise over the citadel.

Five routes (First Light, Tailwind, Stormbreak, Highwater, First Sun) × three levels. Cruise keeps
the pulse, Rhythm plays the rhythm, Virtuoso plays the lead as written across
four lanes — on a phone those four lanes are four thumb targets, on desktop or
gamepad they are keys. Holds pay a tail bonus if you keep the lane held;
route 1 carries two-lane chords that only count when both lanes land within
60 ms. Perfects charge a sprint: four seconds standing on the pedals, doubled
points, the whole road lit.

It is built as a single Rive file: AnimaScript scripts drive the clock, the
judging, the synthesised lead, the HUD and a scripted 3D sky/road world
(WGSL), with the songs compiled into one binary blob. The wordmark, three route
cards and three medal icons were drawn by hand in the Rive Editor; everything
else — the world, the rider and bike meshes, the HUD, the music and the
charts — was made by agent streams with the Rive CLI.

**Links:**
- Play: https://rive.app/realm/posts/dawn-chorus-yjpg99
- Walkthrough: attach `dawn-chorus-walkthrough.mp4` (97 s)
- Cover: `art/cover/cover.png`

**What to be honest about (if asked):**
Free-plan Rive splash screen on the title; ~25 MB first load (audio stems +
fallback mixes); sound required; the handwork list is the wordmark, route cards
and medals; the walkthrough is a headless capture.

## 5. Social post (draft)

**X / Twitter (single post, 278 chars / 254 weighted — safely under 280):**

> SpinChain - Dawn Chorus is live on Rive Realm 🌅 a one-minute rhythm ride where
> the road is the score and every stroke plays the lead of the song. One Rive
> file: scripted 3D sky, synth lead, hand-drawn wordmark.
> https://rive.app/realm/posts/dawn-chorus-yjpg99 @rive_app #RiveRealm

**Thread version (optional, three posts):**
1. The pitch + link (above).
2. "Five routes × three levels. Cruise keeps the pulse, Rhythm plays the
   rhythm, Virtuoso plays the lead across four lanes — four thumb targets on a
   phone. Holds, two-lane chords (both within 60 ms), a sprint on perfects, and
   a dawn that rises with your groove."
3. "Made with the Rive CLI: AnimaScript for the clock, judging, synth lead, HUD
   and a scripted 3D sky/road; hand-drawn wordmark, route cards and medals in
   the Rive Editor. Walkthrough: <video> @rive_app #RiveRealm"

**Alt text for the video:** "A phone-shaped screen shows a rhythm game on a
cloud road at dawn: notes fall toward a glowing ring, four numbered thumb
targets sit below it, the sky brightens as the score climbs, and a results
screen ends with three hand-drawn medals."

**Other channels:** same copy works on Bluesky/LinkedIn — drop the @handle if
the platform doesn't resolve it, keep the link first.

## 6. Before you post — the open items

- [ ] **Device pass on the live title** (iOS Safari + Android Chrome, sound on;
      `docs/handoffs/lead-to-owner-device-pass.md`). Nothing about touch
      Virtuoso, chords or sound is device-proven yet — the video is headless.
- [ ] **Gamepad claim:** `rive.yaml` lists `gamepad` in `realm.controls` and it
      has never been device-tested. Either test it in the device pass or drop it
      (that needs one `--publish=realm --controls=keyboard,touch` update).
- [ ] **ElevenLabs licence** (`docs/RIVE-REALM.md` §9a): stems were generated
      with Eleven Music; commercial-use terms for a royalty-earning Realm title
      are not documented. Check before promoting the title commercially.
- [x] **Name collision:** the Realm title is now **SpinChain - Dawn Chorus**
      (renamed 2026-12-25, same link and title id) — distinct from the itch.io
      visual novel of the same short name. Keep the prefix in posts and listings.
- [ ] Read the Contra copy once for voice and claims (§2 is the honesty
      guardrail).
- [ ] Post the Contra submission, then the social post (tagging @rive_app).
