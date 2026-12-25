# Provenance

What is in `rive/dawnchorus/`, where it came from, and how to describe it
truthfully. Update this file whenever a new asset lands; the submission's
handwork note is written from it.

## Written by agents (not in the editor)

Everything in this list was authored as text — AnimaScript, RML markup,
tables and generators — by the agent streams. None of it was drawn or keyed
by hand in the Rive Editor.

| Item | How it was made |
| --- | --- |
| `scene.rml`, `core/`, `music/sound.as`, `world/`, `ui/` | Authored markup and AnimaScript |
| `world3d.as` board, `ui.as` HUD | Vector drawing in script (paths, text via Inter) |
| `world/sky3d.as`, `world/cloudway.wgsl`, `world/mesh.wgsl`, `world/worldpost.wgsl` | 3D sky/cloud world behind the board, ported from `rive/flowstate` (env/mesh/post pipeline; rider, road, gates, wisps, orbit camera removed) |
| `music/mix/dc-test.mp3` | Generated from the Tools chart by `tools/render-mix.mjs` (pure-Node synthesis: clicks, kick, shaker, bass, pad, lead from the score) |
| `music/audio/r1_sky.mp3`, `r1_drums.mp3`, `r1_bass.mp3` | Eleven Music `music_v2_5` generation, stem-separated; see `music/GENERATIONS.md` |
| `music/audio/r1_lead.mp3` | Synthesised by `tools/render-mix.mjs` from `music/scores/r1-first-light.score.mjs` (wood-block count-in + plucked-bell lead) |
| `music/mix/r1-first-light.mp3` | `tools/render-mix.mjs`: lead 1.0 + sky 0.9 + drums 1.0 + bass 1.0, peak-capped −1 dBFS |
| `music/songs/r1-first-light.song.json` | Compiled by `tools/compose.mjs` from the score (`music/scores/r1-first-light.score.mjs`) |
| `music/songs.bin` | Compiled by `tools/songpack.mjs` from `music/songs/*.song.json` and the Tools charts |
| `music/audio/r2_sky.mp3`, `r2_drums.mp3`, `r2_bass.mp3`, `r2_guitar.mp3`, `r2_piano.mp3`, `r3_sky.mp3`, `r3_drums.mp3`, `r3_bass.mp3` | Eleven Music `music_v2_5` generation, stem-separated; see `music/GENERATIONS.md` |
| `music/audio/r2_lead.mp3`, `r3_lead.mp3` | Synthesised by `tools/render-mix.mjs` from the route scores (music-box voice for Tailwind, muted trumpet for Stormbreak) |
| `music/mix/r2-tailwind.mp3`, `music/mix/r3-stormbreak.mp3` | `tools/render-mix.mjs` fallback mixes, peak-capped −1 dBFS |
| `music/songs/r2-tailwind.song.json`, `music/songs/r3-stormbreak.song.json` | Compiled by `tools/compose.mjs` from the scores in `build/lead-work/dc/music/work2` |
| `world/rider.cwm`, `bike.cwm`, `crank.cwm` | Baked mesh packs copied from `rive/flowstate` (project-generated geometry, Meshy-generated rider mesh) |
| `world/cloak.cwm` | Baked by `tools/bake-cloak.mjs` from scratch: grid sheet cut as part of a circle, pleats, numeric normals. The method (a cloth sheet on a cyclist, collar-to-hem waves) was inspired by a public write-up of a baked-cloth cyclist whose licence is non-commercial; no code or assets from that project were used or adapted — everything here is derived independently |
| `tools/bake-cloak.mjs` | Authored generator script |
| `art/cover/cover.png` | Rendered by the game's own `coverShot` flag (`rive . --commands` at 1024×1024: dawn held at 0.8, citadel part-way in, prompts hidden). Re-rendered 2026-12-25 so the cover carries the owner's hand-drawn wordmark; the composition is still a capture of the scene, **not** drawn by hand |
| `music/scores/r1-first-light.score.mjs`, `r2-tailwind`, `r3-stormbreak`, `r4-highwater`, `r5-first-sun` | Authored score notation (bars of note tokens, `+` for a two-note chord); r1 carries four chords (bars 12, 20, 24, 28), r2–r5 none yet; r4/r5 are scores only — no audio generated |
| `tools/web/` browser harness | Copied from `rive/spikes/s2-song-clock/web/` and adapted |
| `site/` production staging | Assembled by copying the preview build, vendored runtime and page from `tools/web/` |

## Third-party assets

| Item | Source | Licence |
| --- | --- | --- |
| `Inter.ttf` | The Inter typeface, copied from `rive/flowstate/Inter.ttf` | SIL Open Font License 1.1 |
| `world/*.cwm` (cloud-tower, cloud-sea, cloud-island, citadel, wisp) | Baked mesh packs copied from `rive/flowstate` (project-generated geometry) | project-internal |
| `@rive-app/webgl2{,-threads}` 2.57.1 (`runtime/*.js`, `runtime/*.wasm`) | npm packages of the Rive web runtime, vendored into the playtest site | MIT |
| `coi-serviceworker` 0.1.7 | npm package; injects COOP/COEP from a service worker on hosts that cannot send headers | MIT |

## Playtest build

**Live on Rive Realm (Dec 25):** https://rive.app/realm/posts/dawn-chorus-yjpg99
— title id `dawn-chorus-yjpg99` (in `rive.yaml`), signed build 25,129,772
bytes, published from the `dawn-chorus-playtest` workspace (1755191). It
contains the Dec 15 holds/pause fixes, route 1's four chords, the Virtuoso
touch mode, the owner's hand-drawn wordmark / route cards / medals, and the
audio stems, fallback mixes, `songs.bin`, meshes, font and cover. **The source
has since advanced** (chords on routes 2–3, daily ride, encore, ghost, motion
pass, routes 4–5 with synth mixes, audio trim — 21,443,932 bytes at `--check`)
and awaits one update publish. Players with service workers get the threaded
runtime on the audio clock; browsers that block them get the single-threaded
runtime and the frame clock.

This Realm link is the only live URL. The static harness in `site/web/` holds
the same Dec 25 signed build (`dawnchorus.riv`, 25,129,772 bytes) as the
reference for a first-party host; it is not deployed.

## Owner passes

| Date | What was made | Where | Evidence |
|---|---|---|---|
| 2026-12-25 | **Dawn Chorus wordmark** (custom letterforms, rising sun, gold flourish), **three route cards** (First Light — sunrise and hills; Tailwind — wind curls; Stormbreak — clouds and lightning) and **three medal icons** (pennant, diamond sparkle, musical notes): 82 vector shapes in seven top-level groups, drawn by hand in the Rive Editor on a 390 × 844 transparent artboard. Rive file `2821712` in the `dawn-chorus-playtest` workspace ("Dawn Chorus – Editor Sprint"). | Merged into `rive/dawnchorus/scene.rml` as the `ArtTitle` / `ArtCards` / `ArtMedals` Node groups (ids `0:8000`–`0:8863`, Art range) and wired to the view model: opacity, position and card scale are bound to `art*` properties that `core/game.as` publishes, so the art shows on the title, route-select and results screens only and follows the HUD layout at any viewport. `ui/ui.as` no longer draws the script title text, the route-card rectangles or the result medal circles. | Owner proof: `rive/build/editor-sprint/saved-proof.png` (art alone) and `saved/scene.rml` (the editor read-back). In game (390 × 844): `rive/dawnchorus/build/art-integration/title.png`, `routes.png`, `results.png`; wide/landscape: `wide.png`, `land-routes.png`. Before: the script-drawn screens of commit `72ac025` and earlier. |

Everything else on screen is still made by agents (see the tables above): the
rider, bike and world are 3D mesh packs, the HUD and board are drawn in script.
The editor art is the lettering, the route cards and the medal icons.

**Note (Dec 25, before the pass landed):** the artboard in `scene.rml` holds
one gradient fill and five `ScriptedLayout` nodes — no vector art, so the Rive
Editor showed nothing to draw on for the rider/bike rig. That is why the
hand-made pass is lettering, cards and medals rather than §6's original list;
see `docs/handoffs/lead-to-owner-editor-sprint.md`.
