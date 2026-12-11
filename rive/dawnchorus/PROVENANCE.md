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
| `music/songs.bin` | Compiled by `tools/songpack.mjs` from `music/songs/*.song.json` and the Tools charts |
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

The public playtest URL (Qoder Sites) runs the unsigned preview build from
`build/tools/web/dawnchorus.riv` — the same build the tone-test link served —
not a published Rive build. Players with service workers get the threaded
runtime on the audio clock; browsers that block them get the single-threaded
runtime and the frame clock.

## Owner passes

None yet. When the owner adds a pass (lettering, rider art, mixing), add a
row here saying what they made and that it was made in the editor.
