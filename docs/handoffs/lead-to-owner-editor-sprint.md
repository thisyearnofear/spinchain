# Handoff: editor handwork sprint — what can actually be hand-made (2026-12-25)

**For the owner.** Read this before the Dec 26–27 session; it changes what the
session should be.

## The finding

`rive/dawnchorus/scene.rml` has **one artboard** and it contains only:

- a `Fill` (the dawn gradient), and
- five `ScriptedLayout` nodes — `Hud`, `Game`, `Sound`, `World`, `Sky`.

Everything you see in the game is drawn by script (`ui/ui.as` for the HUD and
all text, `world/world3d.as` + `world/sky3d.as` for the road, rider, bike and
sky) or is a 3D mesh blob (`world/*.cwm`, including the Meshy rider mesh).
There is **no vector art, no bones and no keyed animation** in the file.

So §6 of `docs/RIVE-REALM.md` (rider and bike drawn/boned/skinned, hand-keyed
pedal cycle, musicians, scarf follow-through) cannot be done by opening this
project in the Rive Editor — the editor would show a gradient and five scripted
components, with nothing to draw on. Those items were written for the old 2D
rig and do not fit the 3D-mesh architecture the game shipped with.

## What a hand-made pass can realistically be

Ranked by value per hour and by how cleanly it lands in the build:

1. **Title lettering** (highest value, ~60–90 min). The title screen currently
   sets "Dawn Chorus" in Inter via script (`ui/ui.as`). Hand-drawn lettering is
   the most visible "made by a person" signal on the submission and the
   easiest thing to replace.
2. **Three route cards + three medals** (~60–90 min). Currently script-drawn
   rectangles with text. Hand-drawn card frames and medal shapes read as craft
   on the route-select and results screens.
3. **Cover tile** (~30 min, optional). `art/cover/cover.png` is a capture of
   the game itself (`coverShot` flag), not hand art — see `PROVENANCE.md`. A
   hand-finished cover is a bonus, not a requirement.

Rider, bike, musicians: **not feasible** in this architecture without a rig
rewrite. Do not spend the session there.

## How to do it without touching the build (recommended)

Draw in a scratch Rive file, not in the project. No push, no monthly allowance
spent, no risk to the 25 MB project:

1. Open the Rive Editor in the browser (already signed in as
   `papaandthejimjams`), create a **new file** in the `dawn-chorus-playtest`
   workspace, and set the artboard to **390 × 844** (the game's logical size).
2. Draw on it in vector shapes (one node per piece, named — `Lettering`,
   `Card1`, `Card2`, `Card3`, `Medal1`, `Medal2`, `Medal3`). Keep each piece on
   its own top-level node so the Lead can place it separately. Draw the title
   on transparent ground (no background fill) so it composites over the game.
3. Save. Send the Lead the file's id or its editor URL.
4. The Lead converts it with `rive create <dir> --from-remote-file=<id>` (a
   read — it does not push or spend anything), copies the nodes into
   `scene.rml` with fresh ids, wires visibility to the view model (title
   screen only for the lettering, results for the medals, route select for the
   cards), then runs `rive . --verify` + a capture so you can see it in place.

If you would rather draw directly in the project: commit first, then the Lead
runs `rive push` (this **is** metered — one of the workspace's 50 monthly
pushes) and `rive open <fileId>`, you edit there, and the Lead runs
`rive pull rive/dawnchorus` to bring the editor state back down. Pull
overwrites `scene.rml` from the file, so it must be done on a clean tree. Use
this only if the scratch-file path gets awkward.

## After the session

Add a row under `## Owner passes` in `rive/dawnchorus/PROVENANCE.md`:

```
- <what you drew>, drawn by hand in the Rive Editor on 2026-12-<day>
  (artboard 390x844, <n> shapes, <approx minutes>). Before: <capture path>.
  After: <capture path>.
```

If the session does not happen, say so plainly in the submission note and in
`PROVENANCE.md` — the rubric rewards an honest handwork list more than an
overclaimed one.
