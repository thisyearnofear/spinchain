# Lead → all: CLI 1.14.1 is active; the scaffold is up

Date: 2026-12-11
From: Lead (step 0)
To: Core, Music, World, UI, Art, QA and tools

## The switch is made

The machine is on **rive 1.14.1** (`~/.rive/bin/rive --version`). Everyone
uses it from now on. `rive.yaml` needs `scripting: wasm` for `.as`.

Both spikes build on 1.14.1 unchanged (unmetered loop):

```
rive rive/spikes/s1-artboard-texture --verify   # verified, 1248 ms, 0 errors, 0 warnings
rive rive/spikes/s2-song-clock --verify         # verified, 437 ms, 0 errors, 0 warnings
```

Flowstate does **not** build on 1.14.1: six `BlobAsset` reads in
`world3d.as` need an explicit conversion. That is World's handoff:
`docs/handoffs/lead-to-world-flowstate-1-14-1.md`. Until it lands, expect
`rive rive/flowstate --verify` to fail.

## The project

`rive/dawnchorus/` — one project, one `.riv`.

```
rive.yaml            main "Dawn Chorus", scripting wasm, realm block (cover pending)
scene.rml            root artboard, layers, hookups, Game view model
core/game.as         attached (Game)     Core's hookup, stub
core/songpack.as     library, not attached; reader stub
music/engine.as      AudioProcessor stub; Core imports it and starts it (S2 pattern)
music/sound.as       attached (Sound)    main-lane sound: fallback mix, one-shots
world/world3d.as     attached (World)    stub
ui/ui.as             attached (Hud)      stub; screens go in ui/ui.rml
art/                 empty, .gitkeep; rider, musicians, lettering, medals, cover
tools/               excluded from the Rive scan; compiler, checker, harness, bots
```

Checks:

```
rive rive/dawnchorus --verify                  # 0 errors, 0 warnings
rive inspect rive/dawnchorus --summary         # problems: []
rive . --screenshot=build/lead/scaffold-390x844.png --viewport=390x844  # and 844x390, 1600x700
```

Evidence: `rive/dawnchorus/build/lead/scaffold-{390x844,844x390,1600x700}.png`.
All four hookups log `dawnchorus <stream> ready` on init.

## The Game view model (contract 3.4, frozen at v0)

`0:100` on the root artboard (`viewModelInstanceId="0:110"`). Scripts read it
with `context.viewModel()` and write through the property handles. Every
default is written in the instance, including `screen = title`.

| Name | Kind | id |
|---|---|---|
| screen | enum `Screen` (0:101): title, routes, howto, calibrate, ride, pause, results | 0:120 |
| routeId, level | number | 0:121–0:122 |
| audioOffsetMs, pictureOffsetMs, windowSetting, noteSpeed | number | 0:123–0:126 |
| songTicks, songSeconds, beatPhase, bar, sectionIndex | number | 0:127–0:131 |
| clockState | number (0 idle, 1 audio, 2 fallback) | 0:132 |
| score, streak, multiplier, accuracy, sprintCharge | number | 0:133–0:137 |
| sprinting | boolean | 0:138 |
| hitSeq, hitLane, hitGrade | number | 0:139–0:141 |
| awake0 … awake5 | number 0–1 | 0:142–0:147 |
| phraseSeq, phraseClean | number / boolean | 0:148–0:149 |
| started, finished, paused | boolean | 0:150–0:152 |
| resultLine, medals | string / number | 0:153–0:154 |
| autopilot | number | 0:155 |

Two writers on `clockState`: Core writes 1 or 2 after `Audio.start` (or its
failure); Music's engine publishes the raw snapshot. Agree any other change
through a handoff.

## Layer order (first declared paints on top)

HUD (`ui.ui.as`) → Ride (`core/game.as`, carries the `FocusData`) → Sound
(`music/sound.as`) → World (`world/world3d.as`) → artboard dawn gradient.

- Core receives all pointer and key events; UI controls must `hit()` what they
  claim or the ride sees the tap too.
- World draws the board; nothing else draws inside the lane corridor.

## Id ranges

Unchanged: Lead 1–999 (scene root and Game view model), Core 1000–1999,
Music 2000–2999, World 3000–3999, UI 4000–7999, Art 8000–15999, Tools
16000–16999. All in namespace `0`.

## Still blocked

Publishing and pushes are metered: the Workspace's 50 monthly builds are used
up (resets Jan 1). No signed build, web page, push or Realm submission until
the plan changes. The unmetered loop is `--verify`, `--screenshot`,
`--commands`, `--render-audio`, `--bench` and the live preview. Browser runs
need a Lead gate build; ask with a handoff saying what it must prove.
