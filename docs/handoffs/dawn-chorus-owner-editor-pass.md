# Dawn Chorus — owner Rive Editor pass: drop-in contract and integration plan

> Part of the [playable orchestra plan](../dawn-chorus/README.md).

**For the owner. Deadline 2027-01-01 11:59 pm PT.** You said yes to a genuine
Rive Editor handwork pass within a few hours. This is the fast path: what to
draw, the exact names to use so your art drops into the existing bindings
without code changes, and what happens after you finish.

Time is short. **Record your screen from minute zero** — the process clip is
recommended evidence. The required submission item is a truthful handwork
note.

## The situation you are improving

Dev C (an agent) already built a vector Dawn Sigil, routes 4-5 cards and
scripted spring motion — good-looking, but honestly documented as
agent-authored. The scoring win is **replacing or hand-refining the visible
art with your own hand-drawn shapes** so the human-touch note can truthfully
claim them. The binding/animation code already exists and does not need to
change if you keep the names below.

## Fast path informed by open-source references (2 Jan)

The [human-touch reference pack](dawn-chorus-human-touch-reference-pack.md#open-source-inspiration-verified-2-jan-2027)
now has verified permissive craft references (geomotion, vex, anidoodle,
line-art-animation, sketch-mechanisms, manim-handdraw and others). They are
**inspiration only** — do not paste third-party art or code into `scene.rml`.
The scoring point is your own strokes and keys in the Rive Editor. A generated
tracing board for the sigil and card motifs is at
[hand-touch-board.png](../dawn-chorus/visual-development/hand-touch-board.png)
([SVG](../dawn-chorus/visual-development/hand-touch-board.svg) ·
[source script](../dawn-chorus/visual-development/hand-touch.mjs)); it is
agent-made reference art, not handwork — keep it beside the artboard, never in
the export.

If time is short, do this in order and stop after 90 minutes:

1. **Dawn Sigil, 45–60 min.** Read the music-box dial recipe above. Draw the
   eight pins (`Ray1`–`Ray8`) and bell-sun core (`SigilCore`) by hand, then
   three outer-ring variants (`SigilBase` solo/keyed on twos at ~12 fps). Use
   one top-left light and a 1–1.5 px warm-fill offset; keep charge marks and
   the centre stable. Check at 42–48 px before adding any detail.
2. **One secondary target, 20–30 min, only if the sigil integrates cleanly.**
   Either hand-draw the results flourish underline (draw-on trim, not a fade)
   or ink one motif on `Card4`/`Card5` in the owner-card grammar.
3. **Proof, 5 min.** Keep the recording from minute zero, 3–5 hierarchy/key
   stills, and write the exact one-sentence claim. If the sigil does not land
   cleanly, keep the truthful base handwork note (wordmark, first three
   cards, medals) and cut the bracketed submission slot instead.

Guardrails: do not import open-source `.riv`/SVG art, do not rename bindings,
and do not let an agent-drawn vector or scripted boil be described as
hand-drawn. If a source's code were ever reused (none is planned), its licence
and attribution would go in `PROVENANCE.md`.

## Recommended scope (2-3 hours)

### 1. Dawn Sigil — draw it by hand (60-90 min, highest value)

Always visible in the top-right shelf during play, mechanically central,
currently the most procedural-looking element. Draw a small circular
bell-sun/music-rune instrument at about 128×128 (it displays at 42-48 px —
bold shapes, little detail).

**Use these exact group names** (they are the binding contract):

| Name | What it is | When visible |
|---|---|---|
| `SigilBase` | etched ring + rays, dim | always (asleep bed) |
| `Ray1` … `Ray8` | eight charge petals/pins | fill one by one as First Light charges |
| `SigilCore` | bright bell-sun centre | brightens with charge/ready/active |
| `SigilReady` *(optional)* | warm ring/ticks | READY pulse |
| `SigilActive` *(optional)* | bright halo/long rays | 4-second cast |
| `SigilRelapse` *(optional)* | cool blue droop/crack overlay | dusk relapse |
| `SigilPointer` *(optional)* | one fixed dawn pointer/ray at the top | always |

Only `SigilBase`, `Ray1-8` and `SigilCore` are required; the rest already
exist and can simply be replaced or refined. Rays are arranged clockwise at
45° intervals around the centre, rotation already applied by the parent —
draw each ray pointing up.

Design direction (from the reference pack): think **music-box dawn dial** —
a tiny hand-inked circular score with pin-like divisions and a bell-sun
centre, not a generic glowing progress ring. Plum/ink + gold/dawn palette to
match the cards.

### 2. Routes 4-5 cards — ink refinement (30-45 min, if time)

`Card4` (Highwater) and `Card5` (First Sun) exist as agent vector art in the
owner-card grammar (plum frame, gold hairline, ticks, bottom band). Hand-ink
pass options, cheapest first:

- redraw one motif per card (reeds/heron/seed-light for Highwater;
  lantern/citadel/bell-sun for First Sun) in your own hand;
- add imperfect corner/border marks matching your first three cards;
- or redraw the whole card at the same size (about 100×62 per card).

### 3. Do not spend time on

The whale, the rider, biome art, the note board, state machines, or anything
systemic. All working; integration risk is high.

## How the art gets into the game (lead-side, ~30-45 min)

When you finish, tell the lead your **file id and workspace** (or reuse the
existing art file `2821712` in workspace `dawn-chorus-playtest`). The lead
will:

1. `rive pull` the editor file and merge your groups into `scene.rml` inside
   the existing `DawnSigil` / `Card4` / `Card5` nodes, replacing the agent
   shapes but keeping every binding and animation;
2. verify with `rive . --verify` and capture title/sigil states/cards at
   390×844 + 844×390;
3. update `PROVENANCE.md` and the submission handwork note with your exact
   claims;
4. weave your process clip/stills into the trailer and Contra post.

## Evidence checklist (collect as you work)

- [ ] screen recording running before the first stroke (30-90 s trim is enough)
- [ ] 3-5 stills of the hierarchy/layers/keys in the editor
- [ ] file id + workspace name written down
- [ ] one sentence listing exactly what you drew (goes in the submission)

Example truthful claim once merged: "I hand-drew the Dawn Sigil — bell-sun
core, etched ring, eight pin petals, relapse overlay — in the Rive Editor,
and inked the Highwater and First Sun route card motifs; the charging,
spring and boil motion is driven by the game's scripts."
