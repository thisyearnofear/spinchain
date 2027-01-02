# Dawn Chorus — human-touch reference pack for Dev C

**Purpose:** a final-hours reference board for making the rescue build feel
visibly hand-authored without risking the working game. Research used a broad
Parallel deep-research sweep, then manual validation of the highest-value
sources. This file deliberately contains **no API keys or secrets**.

The goal is not to copy any reference wholesale. Borrow the **craft grammar**:

- stepped hand-drawn motion inside a smooth interactive game;
- tactile overshoot and settle;
- modular character layers rather than one big rig;
- instrument-like radial UI;
- play leaving a visible, personal mark;
- precise evidence of what the owner actually made.

## Priority order for Dawn Chorus

1. **Dawn Sigil / First Light meter** — highest value. It is always visible,
   mechanically important, and currently the most procedural-looking HUD piece.
2. **Results/title settle** — high value. Judges will see it in every capture
   and it is cheap to key well.
3. **Routes 4–5 cards** — medium-high value. They make the existing owner art
   feel coherent across the whole game.
4. **Companion bird** — only if integration ownership is clear. The scripted
   bird already works; do not endanger it. A tiny authored blink/ruffle asset
   is better than an unfinished replacement rig.
5. **Process evidence** — mandatory. Screen-record the work from the first
   minute. Without proof, even real handwork scores weaker.

## The central design idea: make the sigil a dawn instrument

The strongest reference combination points away from a generic magic meter
and toward a **music-box dawn dial**:

- **Antikythera**: bronze circular mechanism, concentric rings, radial marks,
  pointers, spiral cycles, visible craft.
- **Music-box cylinder notation**: music converted into divisions/pins around
  a circumference; time and pitch become physical marks.
- **Dawn Chorus**: accurate play charges First Light around a circular sigil;
  the player literally performs time into light.

That suggests this art direction:

> A small hand-inked circular score-dial: eight or twelve pin-like divisions
> around the ring, a bell-sun centre, one dawn ray/pointer, and slightly
> imperfect concentric circles. It should feel like a miniature instrument
> crafted for waking the sun, not like a game UI radial progress bar.

This is the best human-touch opportunity in the project.

## References worth stealing from

### 1. Antikythera Mechanism — working replica

- URL: <https://antikythera.live/>
- Why it matters: a bronze hand-cranked instrument where circular dials,
  radial markings, pointers, rings and spiral cycles make time legible. It is
  mechanically complex but visually quiet and crafted.
- Borrow for Dawn Chorus:
  - concentric rings rather than one flat progress circle;
  - small radial divisions that feel engraved/pinned;
  - one pointer/ray rather than many equal rays;
  - brass/ink materials with warm highlights.
- 30-minute adaptation: draw two slightly irregular concentric rings, add
  8–12 pin marks, a bell-sun centre, and one hand-drawn pointer. Use the outer
  ring as the charge meter; keep the centre stable for readability.

### 2. Music-box cylinder pinning / rigid notation

- Reference search trail: Mechanical Music Digest rigid notation discussion
  (<https://www.mmdigest.com/archives/Digests/199801/1998.01.04.06.html>) and
  Charlie Hind's music-to-cylinder method
  (<https://hindocarina.com/about/music_box/pin_cylinders.shtml>).
- Why it matters: musical time is physically divided around a cylinder and
  converted into pins. That is almost exactly the fantasy of Dawn Chorus:
  accurate notes become stored light.
- Borrow for Dawn Chorus:
  - make the sigil divisions feel like note pins rather than abstract ticks;
  - let each charged segment read as a small musical pin or indentation;
  - use irregular spacing very slightly, as if hand-set, but never enough to
    make charge unreadable.
- 20-minute adaptation: replace the current equal rectangular rays with tiny
  tapered pin/seed shapes. Eight is enough.

### 3. Boiling Line — JQ Visions

- URL: <https://visions.joaoqueiros.com/recipes/boiling-line/>
- Validated technique:
  - lines wobble on twos, twelve times per second;
  - each stroke can have a firm pass plus a thinner lighter pass;
  - motion steps with the drawing instead of gliding;
  - draw-on uses path length / trim-style progression.
- Why it matters: this is the clearest recipe for making vector work feel
  hand-drawn while staying small and deterministic.
- Borrow for Dawn Chorus:
  - boil only the sigil's outer ink ring, not the functional fill;
  - use two or three hand-traced ring variants, not noisy vertex animation;
  - let charge progression remain smooth/readable while the line quality is
    handmade.
- 25-minute adaptation: draw three nearly identical ring variants. Put them
  in a Solo or keyed visibility sequence and step them with Hold keys. Keep
  the central sun static. Rive docs: [Solos](https://rive.app/docs/editor/manipulating-shapes/solos),
  [Trim and Dash](https://rive.app/docs/editor/manipulating-shapes/trim-path),
  [Interpolation/Hold](https://rive.app/docs/editor/animate-mode/interpolation-easing).

### 4. RESONANCE: The Broken Music Box — Rive Realm entry

- URL: <https://contra.com/community/G50co1Zr-interactive-2-d-music-box-story-with-handcrafted>
- Why it matters: its handwork note is exactly the kind of specific evidence
  judges reward. It names modular artboards, data binding, a four-state state
  machine, hand-refined Graph Editor motion, and small material details such
  as eye glints/cheeks/collar clasp.
- Borrow for Dawn Chorus:
  - write our handwork note with the same specificity;
  - do not say “hand-crafted in Rive” vaguely;
  - name exact states, ranges, and groups.
- Adaptation for our submission evidence: if Dev C makes the sigil, record
  enough detail to write something like: “Hand-drew the three DawnSigil ring
  variants and bell-sun centre; keyed Ready as a 160 ms Cubic Value overshoot
  from 1.00→1.08→1.00; keyed the eight pin divisions lighting sequentially.”

### 5. Pip — interactive Rive companion character

- URL: <https://contra.com/p/vsmWEo2r-pip-interactive-rive-character-for-apps>
- Validated techniques:
  - four-second seamless idle breathing loop;
  - blink layer mixing single and double blinks;
  - jump uses anticipation squash, launch stretch, airborne pose, landing
    squash and springy settle;
  - contact shadow shrinks/fades at the apex;
  - eye tracking is a continuous layer while reactions interrupt it;
  - every movement uses eased curves with overshoot; nothing linear.
- Why it matters: this is the correct scope for a companion. Personality comes
  from small layered reactions, not a huge rig.
- Borrow for Dawn Chorus:
  - if the bird is hand-authored, prioritize idle breathing, blink, tiny hop,
    wing ruffle, and shadow response;
  - skip gaze tracking unless it is almost free;
  - do not attempt full skeletal flight.
- 35–50 minute adaptation: one body group, one head group, one wing group;
  hand-key a 2–3 second breathing/bob loop, a blink every few seconds, and a
  300 ms hop/ruffle reaction for First Light. Rive docs:
  [State Machine layers](https://rive.app/docs/editor/state-machine/state-machine),
  [Constraints](https://rive.app/docs/editor/constraints/constraints-overview).

### 6. Duolingo Lily official Rive case study

- URL: <https://rive.app/blog/duolingo-s-ai-powered-video-call-brings-lily-to-life>
- Validated techniques:
  - the state machine blends reactions in real time rather than pre-baking
    every sequence;
  - eight head animations and eight body animations combine into 64+ neutral
    variations;
  - nested artboards separate head and body;
  - performance stays small because modular pieces are reused.
- Why it matters: it proves modularity itself is craftsmanship when directed
  by taste.
- Borrow for Dawn Chorus:
  - separate bird head and body if a bird pass happens;
  - combine tiny head tilts and body bobs rather than drawing many full poses;
  - use randomness/variety only after the base loop works.
- 30-minute minimum version: two head tilts + two body bobs + one blink layer.

### 7. God of War: Ascension UI art — amber, ink, rage meter

- URL: <https://jakelv426.artstation.com/projects/3qdw0E>
- Validated notes from the project page: amber gemstones and flowing ink were
  the central material tropes; multiplayer needed ability readiness/refresh;
  the page includes meter explorations, inky prompts and post-match progress.
- Why it matters: game UI feels crafted when the meter is made of the world's
  material, not generic digital geometry.
- Borrow for Dawn Chorus:
  - the sigil should be brass/ink/dawnlight, not neon UI;
  - readiness should feel like the instrument warming or tightening;
  - activation can release a small ink/light flourish, but never cover notes.
- 20-minute adaptation: add one imperfect ink outer ring and one warm amber
  inner fill; make READY a tightening/brightening of the instrument rather
  than a generic flash.

### 8. Spellbreak HUD design

- URL: <https://katdolan.design/spellbreak-hud-design>
- Why it matters: strong reference for radial ability-readiness layout and
  compact HUD state legibility. Use it as a visual bar, not as a style to copy.
- Borrow for Dawn Chorus:
  - the center remains readable at all times;
  - radial state changes are visible at a glance;
  - decorative material supports, never obscures, the cooldown/charge state.
- 15-minute adaptation: check the sigil at 42–48 px on a 390×844 capture after
  every embellishment. If the pinwork reduces readability, delete it.

### 9. Rive Masterclass — squash toggle / like heart / rating row

- URLs:
  - <https://www.rivemasterclass.com/rive-animations/squash-toggle>
  - <https://www.rivemasterclass.com/rive-animations/like-heart>
  - <https://www.rivemasterclass.com/rive-animations/rating-row>
- Validated techniques:
  - squash toggle stretches with speed and squashes on landing;
  - heart pops elastically, ring expands/fades, burst dies as motion slows;
  - rating row uses one layer per star, staggered pops, and spring motion
    sampled into keys.
- Why it matters: this is the fastest way to make results feel hand-directed.
- Borrow for Dawn Chorus:
  - results medallions should not simply fade in;
  - each medallion or dawn ray can brace, overshoot, rotate slightly straight,
    then settle;
  - stagger by 6–10 frames, not a long cascade.
- 25-minute adaptation: key the results Dawn Portrait/medal row as
  `1.00 → 1.08 → 0.98 → 1.00` scale with 1° rotation correction over roughly
  180–240 ms. Rive docs: [Graph Editor](https://rive.app/docs/editor/animate-mode/graph-editor),
  [Cubic Value / Elastic interpolation](https://rive.app/docs/editor/animate-mode/interpolation-easing).

### 10. INKS — pinball that paints the path you play

- URL: <http://danfountain.com/work/inks>
- Validated idea: every hit leaves paint behind; the finished table records
  the route and quality of the run. Precise and difficult runs leave different
  visual artifacts.
- Why it matters: this is the conceptual cousin of Dawn Chorus's Dawn
  Portrait. Craft is not only how things look; it is how the system remembers
  the player's hand.
- Borrow for Dawn Chorus:
  - treat the results screen as a small artifact of the run, not a score table;
  - emphasize the world-woken percentage visually;
  - if time allows, add one hand-drawn flourish/underline whose lit portion or
    completeness depends on the grade.
- 20-minute adaptation: hand-draw a dawn flourish underline for the results
  grade. Use trim end or opacity states for Dusk/Dawn/Sunrise/First Light.

### 11. Runic / hand-painted HUD visual references

- Example visual reference: <https://www.artstation.com/artwork/QxWVDl>
- Why it matters: useful for material density, irregularity, carved/painted
  ornament, and stone/gold/rune styling.
- Borrow carefully:
  - borrow irregularity and edge treatment, not dark fantasy clutter;
  - Dawn Chorus should remain musical, luminous, and light.
- 15-minute adaptation: slightly imperfect ring edges, tapered pin ends, one
  or two tiny engraved marks. Stop before ornament competes with readability.

### 12. Peer Rive Realm submissions — inspect as evidence-writing references

These are useful less as art references and more as evidence of what kinds of
handwork claims feel credible:

- **SATURATED** — <https://contra.com/community/9qR8n5JL-saturated-a-pen-and-ink-cat-adventure-built>:
  a pen-and-ink cat adventure whose listing describes owner refinement of
  small character-life details. Relevant because tiny animal reactions can
  carry human touch more efficiently than a large rig.
- **RuneHoot** — <https://contra.com/community/3ZD9qBkq-rune-hoot-a-rune-tracing-survival-roguelite-in>:
  useful because the central rune/circle fantasy is close to our sigil problem;
  inspect how the owl, bosses and environment refinement are described.
- **The Last Jump** — <https://contra.com/community/usRGc7O9-the-last-jump-dark-neon-stickman-platformer>:
  useful as a contrast case. Its handwork language is much more general
  (“reviewed and refined”) than RESONANCE's exact state/curve/material list.
  We should aim for RESONANCE-level specificity, not this level of vagueness.

### 13. Official Rive feature references

Use these while implementing rather than guessing:

- State machines: <https://rive.app/docs/editor/state-machine/state-machine>
- Data binding: <https://rive.app/docs/editor/data-binding/overview>
- Graph Editor: <https://rive.app/docs/editor/animate-mode/graph-editor>
- Interpolation/easing: <https://rive.app/docs/editor/animate-mode/interpolation-easing>
- Keys: <https://rive.app/docs/editor/animate-mode/keys>
- Solos: <https://rive.app/docs/editor/manipulating-shapes/solos>
- Trim and Dash: <https://rive.app/docs/editor/manipulating-shapes/trim-path>
- Freehand drawing / Brush / Pencil: <https://rive.app/docs/editor/design/freehand-drawing>
- Pen tool: <https://rive.app/docs/editor/fundamentals/pen-tool-overview>
- Rigging overview, bones, meshes, joysticks, constraints: <https://rive.app/docs/editor/manipulating-shapes/manipulating-shapes>
- Bones: <https://rive.app/docs/editor/manipulating-shapes/bones>
- Constraints: <https://rive.app/docs/editor/constraints/constraints-overview>
- Components / nested artboards: <https://rive.app/docs/editor/fundamentals/components>

## Open-source inspiration (verified 2 Jan 2027)

Verified with a Parallel Search sweep and GitHub repository metadata. These are
**inspiration and technique references only** — no code or art from them is
imported into `scene.rml`. If any code or asset were ever reused, its licence
would need to be honoured and `PROVENANCE.md` updated. Third-party art — even
permissively licensed, even hand-drawn by someone else — is **not** the owner's
Rive Editor handwork and must never be described as such. Use these to choose
the mark, the timing and the evidence, then draw it yourself in the Rive Editor.
A generated tracing board applying this grammar to the Dawn Sigil and route
4–5 cards is at [hand-touch-board.png](../dawn-chorus/visual-development/hand-touch-board.png)
([SVG](../dawn-chorus/visual-development/hand-touch-board.svg)); it is agent-made
reference art, not handwork, and must not be imported into the game.

| Source | Licence | What is worth borrowing | For Dawn Chorus |
| --- | --- | --- | --- |
| [geomotion](https://github.com/hacimertgokhan/geomotion) | MIT | A hand-drawn ink stroke is a centreline turned into a filled outline with layered low/mid-frequency wobble, varying width, tapered open ends and a fresh seed about 12 times a second; fills sit slightly off the ink like a two-colour print. Output is deterministic. | Draw **three real outer-ring variants** (not procedural distortion of one ring) and step them on twos at ~12 fps. Keep the boil to the outer ink ring only; keep charge/READY marks steady. Offset the warm fill by about 1–1.5 px, never the pins or text. |
| [vex](https://github.com/uilianks/vex) | MIT | `ink` lines whose weight follows one light source and tapers at the ends; `shade` highlights/rim from the same light; `hatch` texture; line boil. Hand-drawn geometry stays deterministic. | Give the bell-sun core and pins a top-left light: heavier ink on the lower-right side, thin bright edge upper-left. Match the first three owner cards' ink weight rather than inventing a new line style. |
| [anidoodle](https://github.com/alexgreensh/anidoodle) | Apache-2.0 | 32 hand-drawn media styles (ink & line-wash, single-line engraving, woodcut, risograph); a [music-box mechanism](https://github.com/alexgreensh/anidoodle/blob/main/plugins/anidoodle/skills/anidoodle/engine/src/canvas-core/mechanism.ts) drawn as an exploded pinned-cylinder technical figure; the rule that every stroke grows in artist order rather than fading in. | Keep the **music-box cylinder / pinned dawn dial** metaphor explicit: pins as comb teeth, ring as cylinder, pointer as crank mark. Make results flourishes draw on by trim/draw-on, not opacity fade. Use one medium across sigil, cards and results. |
| [line-art-animation](https://github.com/wsrinin/line-art-animation) | MIT | Mechanics first, then draw around them: limbs are pairs of open pen strokes; idle life uses small breathing and randomised intervals; springs and pendulums for trailing parts; keyed gestures rather than endless free-running sines. | For the companion bird, borrow the layered idle + interrupting gesture: 2–4 s breathing loop, blink every 1–4 s on varied intervals, one 250–350 ms hop/ruffle on First Light, sleep when idle. Do not replace the working scripted bird unless the authored asset clearly beats it. |
| [sketch-mechanisms](https://github.com/MasoudMiM/sketch-mechanisms) | MIT | Live hand-drawn mechanism diagrams (four-bar, cam, gear, pendulum, spring) with sketchy line quality. | Treat the sigil as a small instrument, not a progress bar: a detent/cam feel on READY (brief tightening then overshoot), a pendulum-like settle on the pointer, and a visibly pinned ring. |
| [manim-handdraw](https://github.com/FTZ-OPUS/manim-handdraw) | MIT | Progressive hand-drawn animation: strokes appear one at a time, then colour washes in strip by strip, with a moving pen cue. | Great model for the **process evidence clip** and a 3–5 s trailer insert: show the owner's actual strokes being drawn in order. Also a model for the results underline drawing in with the grade. |
| [free-rive-mascots](https://github.com/charmotion/free-rive-mascots) | CC BY 4.0 (code MIT) | 23 Rive characters with state machines, data binding, ten blended moods and one-shot triggers (success/error/yes/no/enter/exit). Note: Charmotion is **AI-assisted**, so these are not hand-authored proof. | Borrow only the state grammar if a bird pass happens: one idle mood plus one-shot cast reaction, blended not hard-cut. Do not import a mascot `.riv`; it would need a Charmotion credit and still would not be owner handwork. |
| [rive-app/animations](https://github.com/rive-app/animations) | MIT | Official permissive Rive example collection (currently one loader file). | Licence/format reference only; not a hand-drawn art source. |
| [instruments](https://github.com/wustep/instruments) | MIT | Line-drawn instrument stage where cool lines are the instrument and amber marks are the sounding part. | Reinforces the Dawn Chorus material rule: plum/ink for the crafted object, warm gold/amber for the live First Light energy. Applies to sigil and results flourish. |

### What this changes in the editor pass

- **One hand, one medium.** Draw the sigil, card motifs and results flourish
  with the same brush/pencil weight and the same plum-ink + gold-dawn palette,
  so the pass reads as a single owner's hand rather than four unrelated fixes.
- **Boil is hand-drawn variants, not noise.** Make three ring variants in the
  editor and put them in a solo/keyed visibility sequence at ~12 fps. The
  current script already steps `boilPattern` on twos; the human-touch win is
  that the variants are your actual strokes.
- **Mechanical READY.** A short contract/tighten followed by a 1.00 → 1.08 →
  1.00 overshoot over 140–180 ms; ACTIVE holds a warm centre/pointer glow for
  the cast; RELAPSE cools the outer ring without reading as damage.
- **Draw on, then settle.** Results flourish grows via trim/draw-on in artist
  order, followed by a tiny spring settle; medallions stagger ~0/6–8/12–16
  frames, not a long cascade.
- **Readability beats ornament.** Check the sigil at 42–48 px on a 390×844
  capture after every addition. If pins/ring wobble make charge or READY
  unclear, remove detail — do not add noise.
- **Record the proof.** Capture the drawing from the first stroke; keep 3–5
  stills (layers, keys, Graph Editor) and a 30–90 s trim. The submission
  sentence should name exact groups and timings, e.g. “hand-drew three
  `SigilBase` ink-ring variants and eight music-box pins; keyed READY as a
  160 ms overshoot”, and nothing that was not actually done in the editor.

## Concrete recipes for the remaining editor pass

### Recipe A — Dawn Sigil, 45–60 minutes

1. Make a transparent artboard or component around 128×128 named `DawnSigil`.
   It will be displayed small; detail must survive at 42–48 px.
2. Draw a stable bell-sun centre: simple silhouette, one warm fill, tiny dark
   mouth/shadow. Do not boil the centre.
3. Draw three outer-ring variants with Brush or Pencil. They should differ by
   only a pixel or two. Put them in a Solo or keyed visibility sequence.
4. Add eight tapered pin divisions, referencing music-box pins. These can be
   separate shapes so charge states light them in sequence.
5. Add a thin hand-drawn dawn pointer/ray at the top or leading edge.
6. Motion:
   - charging: pins/rays fill one by one or trim end increases;
   - READY: 140–180 ms overshoot `1.00 → 1.08 → 1.00`, warm pulse;
   - ACTIVE: centre brightens, pointer/ray travels or ring glows for 4 s;
   - RELAPSE optional: outer ring cools/droops; never crack so much it reads
     as damage to gameplay.
7. Preserve the existing touch target and do not cover the note corridor.

### Recipe B — Results/title tactile settle, 25–40 minutes

1. Key the results medallions or Dawn Portrait flourish with spring-like
   overshoot sampled into a few keys.
2. Use staggered starts: 0, 6–8 frames, 12–16 frames.
3. Add a tiny anticipation dip or rotation before the pop.
4. Keep the text legible and do not block buttons.
5. If only one thing can be keyed, key the **First Light grade flourish**:
   it is the most aligned with the fantasy.

### Recipe C — Routes 4–5 cards, 30–45 minutes

1. Match the owner's existing first three cards rather than inventing a new
   card language.
2. Highwater: one reed/heron/seed-light motif, drawn in the same ink/fill
   style.
3. First Sun: one lantern/citadel/bell-sun motif.
4. Add one imperfect hand-drawn border or corner mark per card.
5. If time allows, key selection as a small press dent then overshoot settle;
   otherwise static refinement is enough.

### Recipe D — companion bird, only if safe, 35–60 minutes

1. Do not replace the working scripted bird unless integration is explicitly
   ready. The current bird already reads in play.
2. Minimum authored asset: tiny body/head/wing shapes, blink, breathing bob,
   one hop/ruffle.
3. Use layered motion: continuous idle + interrupting reaction.
4. If using bones, one short wing or tail chain is enough. Do not build a full
   flight rig.
5. If integration becomes risky, use the bird design on the results screen or
   sigil instead and still count it as honest handwork.

## What not to do

- Do not replace the whale or rider now.
- Do not animate the note board, strike line, pads, or timing text.
- Do not add large raster images; the `.riv` is already about 13.4 MB.
- Do not use generated art and describe it as hand-drawn.
- Do not build a complex state machine if simple keyed groups solve it.
- Do not make the sigil so ornamental that charge/READY is hard to read.
- Do not spend more than 60–90 minutes before checking integration feasibility.

## Evidence checklist for the submission

Capture and save:

1. screen recording of drawing/keying the sigil or cards;
2. zoomed still of the hierarchy/groups;
3. Graph Editor or timeline still showing hand-set keys;
4. before/after in-game frame at 390×844;
5. one sentence naming exact owner-made elements.

Truthful copy template:

> In the Rive Editor I drew the Dawn Sigil's bell-sun centre, three boiling
> ink-ring variants and eight music-box pin divisions; keyed its Ready overshoot
> and Active pulse in the Graph Editor; refined the Highwater and First Sun
> route cards; and hand-keyed the results flourish. The gameplay logic,
> shaders, rider, whale and world systems were built with agents/scripts.

Edit that sentence so it only claims what actually happened.
