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
