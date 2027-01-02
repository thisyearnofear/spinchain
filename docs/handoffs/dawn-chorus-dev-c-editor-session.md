# Dawn Chorus — Dev C Rive Editor session (Dawn Sigil)

**Date:** 2027-01-02 00:55 UTC  
**Owner:** Dev C (editor pass)  
**Scope:** plan delivery row *Parallel · Owner + Dev C* — genuine Rive
Editor work from the first stroke, sigil first, preserve bindings, only
credit work actually merged.

## Result

A real Rive Editor file contains a pen-drawn Dawn Sigil, and the drawn
geometry is now **merged into `scene.rml`** (2027-01-02 01:05 UTC) inside
the existing bound `DawnSigil` nodes:

- **File:** `Dawn Chorus Art`, id **2790691**
- **Workspace:** `dawn-chorus-playtest`
- **URL:** https://editor.rive.app/file/dawn-chorus-art/2790691
- **Artboard:** `Artboard 1`, 512 × 512, 1× editor screenshot scale

The editor was used in the owner's logged-in browser session (the Dec 11
owner decision allows opening the editor there). Every shape below was
drawn with the pen tool on the canvas, styled in the inspector, renamed
in the hierarchy, and the file was reloaded after saving to verify the
art persisted. No SVG import, `rive svg`, or generated vector source was
used for this pass.

## What was drawn (exact hierarchy)

| Editor name | Drawn / styled | Intent |
| --- | --- | --- |
| `SigilBase` | 16-point hand-inked closed pen ring around centre (256, 256), radius ~159–166 px; plum bed fill `2B2136`, gold ink stroke `E9B85C` 5 px | Etched dial / asleep bed |
| `Ray1` … `Ray8` | Eight separate 4-point pen and ink kite petals, one per 45° of the dial, fill `FFD27A` | Eight charge petals/pins |
| `SigilCore` | 12-point alternating-radius pen star/polygon at centre, fill `FFE8C6`, stroke `E9B85C` 4 px | Six-point bell-sun centre |
| `SigilPointer` | 4-point pen diamond at top of ring, fill `FFB079` | Fixed dawn pointer |

Editor pens created `Custom Shape > Path` groups; `SigilBase`,
`SigilCore`, `SigilPointer`, `Ray1` … `Ray8` are the renamed groups
under `Artboard 1`. The file also still has the empty original artboard
scaffolding only.

## Process evidence (gitignored)

`rive/dawnchorus/build/dev-c-editor/`:

- `proc-00-empty.png` — empty file before the first stroke
- `proc-01-pen.png`, `proc-02-stroking.png`, `proc-03-ring-closed.png` —
  pen tool active, ring mid-stroke and closed
- `proc-05-sigilbase.png`, `proc-09-styled.png` — renamed base + inspector
  styling (plum fill, gold stroke 5)
- `proc-10-ray1.png`, `proc-12-ray2-new.png`, `proc-14-rays-all.png` —
  first petal, second petal, all eight around the dial
- `proc-15-core.png` — bell-sun core styled
- `proc-16-pointer.png`, `proc-17-final.png` — pointer + finished sigil
- `proc-18-hierarchy-bottom.png` — lower hierarchy (Ray2, Ray1, SigilBase)
- `proc-19-reloaded.png` — file after reload, proving persistence
- `final-editor.png` (copy of reloaded final), `process-contact.jpg`,
  `process-stills.mp4` (slideshow of the above stills)

`process-stills.mp4` and the contact sheet are assembled from the real
session screenshots; they are **not** a continuous screen recording.

## Truthful authorship boundary

- This is **genuine Rive Editor vector work** (pen/ink/stroke/clicks on
  the canvas, inspector styling and hierarchy naming), not scripted SVG or
  `rive svg` output.
- It was performed by an agent operating the owner's logged-in Rive
  session, **not drawn by the owner's hand**. Do not describe it as owner
  hand-drawn or hand-keyed; the Dec 25 wordmark, first three route cards
  and three medal icons remain the only owner-editor art.
- No screen recording was running before the first stroke; the evidence
  is step screenshots, a reload check, and the editor file itself.
- **Merged into `scene.rml`.** The editor-drawn geometry was mapped at
  scale 0.18 into the existing `SigilBase`, `Ray1..8`, `SigilCore` and
  `SigilPointer` nodes, preserving every `DataBindContext`, node rotation,
  ID, spring, READY/ACTIVE/relapse layer and boil pattern. The editor-drawn
  outer ring replaced the plain outer circle/glass bed, the eight pen
  petals replaced the two-layer lens petals, the bell-sun star replaced
  the old core shapes, and the dawn pointer replaces the old dot/diamond.
  `PROVENANCE.md` records this truthfully as merged Rive Editor work
  performed by agent automation, not owner handwork.
- Cards 4–5 and the title/results flourish were **not** redone in this
  pass; only the sigil was drawn, in line with "refine the sigil first".

## Merge performed

1. Source file id `2790691` in workspace `dawn-chorus-playtest`
   (`Dawn Chorus Art`); the existing `DawnSigil` parent binding,
   `SigilRelapse`, `BoilRing1..3`, node IDs and `DataBindContext`s were
   preserved.
2. Editor art (512 × 512, centre `(256, 256)`, outer ring radius ~165)
   was mapped into the existing ~56 px dial at scale `0.18`.
3. The editor's Ray1 petal (pointing up) is the canonical local path in
   each existing `Ray1..8` node; the node rotations `0, π/4, …` place the
   eight petals around the dial, matching the editor layout without
   double-rotating.
4. Post-merge checks on the exact merged source:
   - `./tools/green-build.sh`: verify **0 errors**, tests **21 pass,
     0 fail**
   - `tools/dev-c-capture.mjs --check routes`: **pass** (title, sigil
     idle/casting/ready, results, unlocked route 4/5 cards, landscape)
   - Visual inspection of `sigil-idle`, `sigil-casting`, `sigil-ready`
     crops: the pen ring, eight gold petals, bell-sun star core and dawn
     pointer read clearly at phone size; READY/ACTIVE states and the
     existing bell/glow layers still animate; no HUD/lane overlap.
5. Evidence: `rive/dawnchorus/build/dev-c-editor/merged/` contains the
   post-merge capture stills and run log; `PROVENANCE.md` and the README
   handoff link were updated. Still not owner hand-drawn and no human
   screen recording is claimed.
