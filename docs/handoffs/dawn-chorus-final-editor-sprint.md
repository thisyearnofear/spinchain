# Dawn Chorus — final Rive Editor sprint (human touch)

> **Earlier brief.** Use the
> [owner editor contract](dawn-chorus-owner-editor-pass.md) for current group
> names and integration.

**For the owner/editor. Deadline: 2027-01-01 11:59 pm PT.** This is the
highest-leverage remaining scoring work. The rescue build now has the systemic
and shader side of the transformation: charged/manual **First Light**, clean-
phrase **Dawnwaves**, persistent world wake, dusk relapse/recovery, musician
abilities, wake toasts, the sleeping-to-answering whale, flock formation work,
and the results **Dawn Portrait**. Those are agent/script-authored. Human
touch is still the largest gap between a strong entry and a 35+ entry.

Do **not** try to replace the whale now. It is visually working and expensive
to integrate. Spend the remaining editor time where judges will repeatedly
see human authorship: the sigil, route cards, results, and process evidence.

## Non-negotiable: record the process

Start a screen recording before editing. Save or export:

- a 30–90 second trimmed Rive Editor process clip;
- 3–5 stills showing layers/groups/keyframes;
- the Rive file id/workspace name;
- a one-sentence list of exactly what you drew or keyed.

This evidence goes into the trailer and the required “what was made by hand”
submission note. Without evidence, even real editor work scores weaker.

## Priority 1 — Dawn Sigil / First Light bloom (60–90 min)

The current sigil is simple script geometry in the top-right HUD shelf. It is
functional but visibly procedural. Replace or art-direct it as a hand-drawn
circular bell-sun/music rune.

Needed states, even if simple:

1. **empty/asleep** — dim etched ring/rays;
2. **charging** — rays/petals fill;
3. **READY** — warm pulse, visually obvious but not flashing;
4. **active/cast** — four-second bright state;
5. optional **relapse** — cool/dim cracked or petals-drooping state.

Design constraints:

- must remain legible at about 42–48 px on a 390×844 phone screen;
- avoid covering or visually competing with the note corridor;
- a little overshoot/spring on READY and cast is enough — no elaborate motion;
- keep the silhouette circular/medal-like so it can sit in the existing shelf.

Best implementation path: one transparent artboard/group named `DawnSigil`,
with clearly named subgroups for `Empty`, `Charge`, `Ready`, `Active` and (if
made) `Relapse`. Unkeyed layers are acceptable; the lead can drive opacity,
scale and rotation from view-model state. Hand-keyed READY/ACTIVE transitions
are better if time allows.

## Priority 2 — routes 4–5 cards (30–45 min)

Routes 1–3 already have owner-drawn cards. Routes 4–5 still read as the less
authored half of the route select screen. Even a modest hand refinement makes
the handwork feel coherent across the whole game.

- **Highwater:** reeds/water/heron or seed-light motif.
- **First Sun:** lantern/citadel/bell-sun motif.

Match the existing three cards rather than redesigning them. Consistency is
the win.

## Priority 3 — results/title motion polish (20–40 min, only if ahead)

Small hand-keyed transitions are worth more than new static decoration:

- results medallion or Dawn Portrait line settles with a soft overshoot;
- title wordmark flourish draws on or settles;
- route card selection has a hand-tuned lift/settle.

Do not animate the note board, strike line, pads, or timing text.

## Do not spend time on

- a replacement whale rig;
- a full rider redraw;
- new biome art;
- complex nested state machines;
- more routes, modes, characters, or particle systems.

Those either risk the build or duplicate systems that are already working.

## Integration contract for the lead

When the editor pass is ready, provide the file id/workspace and export or
save proof. The lead/integration pass should:

1. merge `DawnSigil` into `scene.rml` using the existing `ArtTitle` /
   `ArtCards` / `ArtMedals` binding pattern;
2. drive states from `sprintCharge`, `firstLightReady`, `firstLightActive`,
   and `duskRelapse` without changing input logic;
3. preserve the existing invisible/visible touch target in the top-right
   shelf;
4. capture title, ride READY, active cast, routes, results at 390×844 and
   844×390;
5. update `PROVENANCE.md` with a specific owner-pass row before submission.

## Truthful submission sentence once complete

Use only the parts that actually happened, for example:

> In the Rive Editor I drew and keyed the Dawn Sigil states, refined the
> Highwater and First Sun route cards, and hand-tuned the results/title
> transitions; the rider, world, whale, shaders, music system and gameplay
> logic were built with agents, scripts and Blender-generated meshes.

That specificity is much stronger than a vague “hand-crafted in Rive” claim.
