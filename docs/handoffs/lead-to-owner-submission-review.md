# Review pack: Contra submission + social post (SpinChain - Dawn Chorus)

**For the owner to review before posting.** Nothing here has been posted to
Contra or social.

> Sunweaver is the live listing (published 2026-12-26 02:40 UTC). Review
> media for this release: `build/sunweaver/rc/sunweaver.mp4` (61.67 s story
> cut), `dawn-chorus-review.mp4` (90 s continuous), `art/cover/cover.png`.
> The films in `build/sunweaver/rc/` show this release's source in Daytona,
> not device footage: scripted input and processor audio, no voiceover, no
> newly hand-keyed animation. Contra and social remain drafts.

## 1. The thing being submitted

| | |
|---|---|
| Live title | **SpinChain - Dawn Chorus** — https://rive.app/realm/posts/dawn-chorus-yjpg99 — **serves Sunweaver** (updated 2026-12-26 02:40 UTC) |
| Title id | `dawn-chorus-yjpg99` (`rive.yaml` → `realm.titleId`) |
| Status | **live** — Sunweaver publish landed; `--list-published=realm` reports `live` (`build/sunweaver/rc/realm-{preflight,publish,status}.log`) |
| Signed build | **21,451,613 bytes** live (file + description + cover; preflight `--check` measured 21,442,262) |
| Category / controls | game · keyboard, gamepad, touch |
| Cover | `rive/dawnchorus/art/cover/cover.png` (1024×1024, 1,472,462 bytes — wordmark over the Sunweaver cover: hero cyclist, whale low-left with choir staff, bell-sun right; captured headlessly at `coverShot=1`) |
| Challenge | Rive Realm Challenge — deadline 1 Jan 2027, 11:59pm PT |

**One-line pitch (draft):** "The sun has forgotten how to rise. Ride the
cloud road and wake the orchestra that brings back the morning."

**What the player gets:** five routes (First Light, Tailwind, Stormbreak, Highwater, First Sun) ×
three levels (cruise, rhythm, virtuoso); holds with tail bonuses; two-lane
chords on routes 1–3 (both lanes within 60 ms); four-zone touch play for virtuoso;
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
medals. The rider and bike are meshes; the whale and flock are shaders. Do not
claim hand-keyed animation; the state machine's only animation is an empty 60 s
`Live` and all motion is scripted.

## 3. Walkthrough video (30 s+ requirement)

**File:** `rive/dawnchorus/build/morning/v2/film/dawn-chorus-review.mp4`
**90 s · 390×844 · 30 fps · 20,704,016 bytes · H.264 + AAC** — **previous
media**: it predates Ember and Sunweaver alike (new whale shape, vermilion
pennant, Sunweaver bicycle and hero camera) so it is **not the current
character look**. It is a headless software-renderer capture, not a human
performance or a device recording; **fresh footage on real hardware is still
needed** for anything that ships.

**Timing study for the voiceover review (previous media):**
`rive/dawnchorus/build/ember/dawn-chorus-timing.mp4` — **62.27 s**, cut by
`tools/cut-review.mjs` **from that same older media** (the v2 MP4 + its own
48 kHz WAV), no new footage, same caveats. The current-release cut is
`build/sunweaver/rc/sunweaver.mp4` (61.67 s). Regenerate after a new capture
with `node tools/cut-review.mjs build/film <out.mp4>` from the project root —
it edits any 390×844 @30 fps `build/film` MP4/WAV pair with the same frame
clock.

**Optional voice pickup guide for the owner (not recorded — suggestions
only), timed against the timing study:**

| At | Try saying |
|---|---|
| 0:03 | "The sun has forgotten how to rise." |
| 0:09 | "I wanted the road to be a score you could play." |
| 0:15 | "Each stroke you land gives the morning another sound." |
| 0:22 | "Keep the beat and the sky starts to sing." |
| 0:32 | "I drew the title, the three route cards and the medals in Rive." |
| 0:43 | "Even if you miss, the ride goes on." |

…then let the music finish.

The 90 s walkthrough shows, in order: title screen (2 s: wordmark, "Wake the sky" CTA,
"Choose route") → tap **Wake the sky** → the full First Light ride on Cruise
(**100/100, 67,050, holds 10, chords 4/4** — count-in clicks, notes, holds,
the whale breaching awake, musicians joining, the sun rising through the last
eight bars) → results (**"You woke the morning"**, all three medals) → tap
**levels** → routes screen held 3 s (Tailwind unlocked by the finish; all five
routes visible).

How it was made: **one** `rive . --commands --seed=1
--render-audio=build/film/live.wav` run on the Daytona sandbox with
`data autopilot=4` — 2,700 frames (`advance 2` + screenshot each), the audio
rendered by the same engine clock the video clock reads, so no offset was
needed. Encoded with ffmpeg. **It is a headless capture of the source build:**
not a human performance, not a device recording, no voiceover, no fallback
mix, no microphone. The synthesised count-in clicks and the hit-driven lead
are the engine's own output.

The **v2 results dump** reports 30 stalled audio blocks after the last sampled
ride checkpoint. That bug is **fixed in source** — streams now signal
end-of-queue (`queuedEndMask`) so a finished reader's last partial block
drains instead of stalling; the Ember replay of the same ride reports **0
stalls** (all five routes: r1–r3 on the audio processor, r4–r5 on the
fallback clock). `walkthrough.mjs --check` now asserts `results.stalls == 0`
and will reject the old v2 dumps. Human listening of the WAV and **device**
timing are still pending — nothing here is on-device proven. `skyOk=1` can
pass while the world fails to draw — inspect the actual frames, don't trust
the flag.

Reproduce it in a fresh remote copy from the project root:

```
mkdir -p build/film/frames
node tools/walkthrough.mjs > build/film/commands.txt
rive . --seed=1 --commands=build/film/commands.txt --render-audio=build/film/live.wav >build/film/run.log 2>&1
node tools/walkthrough.mjs --check
ffmpeg -v error -framerate 30 -i build/film/frames/%04d.png -i build/film/live.wav -t 90 -c:v libx264 -pix_fmt yuv420p -crf 17 -preset veryfast -c:a aac -b:a 160k -movflags +faststart build/film/dawn-chorus-review.mp4
```

`tools/walkthrough.mjs` emits the command stream used for the current
captures, and `--check` now asserts the **eight** checkpoint dumps (f29 title,
wake at 30, first stroke at 45, f59 waiting for gold, second stroke at 60,
ride, results, routes; clockState 1 and zero stalls at sampled ride frames,
whale/finale values).
Frame PNGs are disposable and deleted after encoding; dumps, the master WAV
and the MP4 are kept.

Stills if a video is not wanted (previous media, Ember pass):
`build/ember/film/0059.png` (title), `0659.png` (whale sleeping),
`0930.png` (breach), `2459.png` (finale sunrise), `2609.png` (results),
`2699.png` (routes), and `build/ember/cover.png` (1024²).

## 4. Contra submission post (draft)

**Title:** SpinChain - Dawn Chorus — a rhythm ride you play as an instrument

**Short description (one or two lines):**
The sun has forgotten how to rise. Ride to the beat, wake the sky whale and
bring the morning back.

**Long description:**

The sun has forgotten how to rise. Ride the cloud road and wake the orchestra
that brings back the morning. SpinChain - Dawn Chorus is a small rhythm game
built for the Rive Realm Challenge — a standalone experiment that grew out of
SpinChain. One tap on **Wake the sky** puts you straight on the road; notes
travel toward your lantern ring. On First Light with the live audio engine,
your strokes play the melody. Even if you miss, the ride continues. Keep the
beat and the flock joins in, the whale wakes and the sky turns gold. Bring
the whole chorus together to wake the morning.

Five routes (First Light, Tailwind, Stormbreak, Highwater, First Sun) × three levels. Cruise keeps
the pulse, Rhythm plays the rhythm, Virtuoso plays the lead as written across
four lanes — on a phone those four lanes are four thumb targets, on desktop or
gamepad they are keys. Holds pay a tail bonus if you keep the lane held;
routes 1–3 carry two-lane chords that only count when both lanes land within
60 ms (routes 4–5 run fixed mixes only). Perfects charge a sprint: four
seconds standing on the pedals, doubled points, the whole road lit.

It is built as a single Rive file: AnimaScript scripts drive the clock, the
judging, the synthesised lead, the HUD and a scripted 3D sky/road world
(WGSL), with the songs compiled into one binary blob. The whale's breach and
the bird flock are scripted shader work driven by the run, not hand-keyed
animation. The wordmark, three route cards and three medal icons were drawn
by hand in the Rive Editor; everything else — the world, the rider and bike
meshes, the HUD, the music and the charts — was made by agent streams with
the Rive CLI.

**Links:**
- Play: https://rive.app/realm/posts/dawn-chorus-yjpg99 (live — the
  2026-12-25 update serves this build)
- Walkthrough: attach the final hardware capture after review.
- Cover: `art/cover/cover.png`

**What to be honest about (if asked):**
Free-plan Rive splash screen on the title; ~22 MB first load (audio stems +
fallback mixes); sound required; the handwork list is the wordmark, route cards
and medals — the whale, flock and sunrise are scripted shader animation, not
hand-keyed; the walkthrough is a headless autopilot capture, not a human
performance or a device recording.

## 5. Social post (draft)

**X / Twitter (single post, draft):**

> The sun has forgotten how to rise. Ride the cloud road and wake the
> orchestra that brings back the morning — SpinChain - Dawn Chorus, a
> one-minute rhythm ride on Rive Realm. One tap to play; every hit builds the
> dawn. https://rive.app/realm/posts/dawn-chorus-yjpg99 @rive_app #RiveRealm

**Thread version (optional, three posts):**
1. The pitch + link (above).
2. "One tap on Wake the sky and you're riding. Every hit adds to the effort
   that lifts the dawn — a scripted shader whale breaches awake, the flock
   gathers, and a full-chorus finish is what wakes the morning. Five routes ×
   three levels; two-lane chords on routes 1–3."
3. "Made with the Rive CLI: AnimaScript for the clock, judging, synth lead, HUD
   and a scripted 3D sky/road; hand-drawn wordmark, route cards and medals in
   the Rive Editor. Walkthrough: <video> @rive_app #RiveRealm"

**Alt text for the video:** "A phone-shaped screen shows a rhythm game on a
cloud road at dawn: notes fall toward a glowing ring, a whale breaches above
the horizon as the sky brightens with the score, and a results screen ends
with three hand-drawn medals under 'You woke the morning'."

**Other channels:** same copy works on Bluesky/LinkedIn — drop the @handle if
the platform doesn't resolve it, keep the link first. **Nothing here has been
posted** — these are drafts for review; the challenge requires tagging
@rive_app and linking the Realm post, and the device pass / ElevenLabs licence
caveats in §6 still stand before anything goes public.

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
