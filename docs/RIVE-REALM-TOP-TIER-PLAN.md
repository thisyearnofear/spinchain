# Dawn Chorus → top tier: implementation plan (Dec 25 – Jan 1)

Owner-facing plan for the last week of the Rive Realm Challenge. Written
2026-12-25 against live data: Rive Realm feed (287 titles), Contra
`#RiveRealmChallenge` topic + guidelines, rive.app/pricing. Companion docs:
`docs/handoffs/lead-to-owner-competition-review.md` (raw field data),
`docs/handoffs/lead-to-owner-submission-review.md` (submission drafts),
`docs/handoffs/lead-to-owner-editor-sprint-2.md` (owner brief #2),
`docs/RIVE-REALM.md` (the living doc).

**Deadline:** 1 Jan 2027, 11:59pm PT (7 days). **Prizes:** $5k / $3k / $2k.
**Judges:** Mike Sunday (Storytelling, Rive), Chane Hollander (TPM, Netflix),
Ross Plaskow (Creative Technologist, Rive).

---

## 0. Status (2026-12-25, agent streams)

| Item | State | Evidence |
|---|---|---|
| C1 chords on r2/r3 | **done** | r2 4 chords (bars 8/16/24/28), r3 5 chords (bars 4/12/20/24/28); autopilot r2 187/187 `chords 4/4`, r3 205/205 `chords 5/5`; test asserts per-level chord counts |
| D2 size trim | **done (partial)** | 25,129,772 → 19,330,878 after the audio trim (dropped the 3 unused `*_lead` AudioAssets, re-encoded the 14 shipped streams to 96 kbps); C5 then added two synth mixes → **21,443,932** bytes at `--check`. Rider mesh (2.9 MB) untouched |
| C2 daily ride wired | **done** | `songs.bin` v2 with 90 daily rides (Dec 25 → Mar 24); `rive/os` date; `daily` toggle on the routes screen (bottom row: how to play \| daily \| sync); headless: daily 2026-12-25 → r1 96-note virtuoso, 98/98, `chords 2/2` |
| B2 motion pass | **done** | score pop on hit, timing word spring+fade, SPRINT ×2 badge + ring burst on entry, results score/accuracy count-up, breathing title prompt (captures `build/motion/`) |
| C3 encore | **done (loop variant)** | results row is again \| encore \| levels; encore restarts the same chart keeping score + streak and shows `ENCORE ×N` on the HUD (tempo stays fixed — the audio clock and fallback mix are BPM-bound, so no ×1.06 speed-up). Headless: after one encore score 124,300, streak 160, `encoreLoop` 1 |
| C4 ghost of best run | **done (pace ghost)** | best run's score curve sampled at 32 progress steps per route×level (session-only); HUD shows `BEST <score>` and a live `±delta` under the progress line. Headless: second ride after a 121,500 run shows ghostBest 121500, delta -138 → +200 |
| C5 routes 4–5 | **done (synth mixes)** | `render-mix` key-aware (G minor / C major) + missing-stem fallback; r4/r5 composed, mixes rendered (96k mono, no ElevenLabs spend), `songs.bin` now 5 songs / 15 charts / 90 dailies; `mix4`/`mix5` assets; routes 1–5 with unlock chain, second row of two script cards, haze palettes for 4 (sea-teal) and 5 (gold). Headless: r4 212/212 holds 11, r5 221/221 holds 13. Stems for r4/r5 are not generated (single fallback mix; musicians wake visually). |
| Owner: sprint #2 (musicians), Cadet, device pass, voiceover | waiting on owner | `docs/handoffs/lead-to-owner-editor-sprint-2.md` |
| Publish the Dec 25 source (21,443,932 bytes) | pending | live title still serves the 25,129,772 build; Free cap may be spent until Dec 31 16:00 PT → Cadet first |
| Walkthrough video re-capture | pending | the 97 s capture predates routes 4–5 and the routes-screen layout change |

Gates after each: `rive . --verify` 0 errors, `node --test tools/*.test.mjs`
21/21, `autopilot=4` unchanged on r1–r3, `--publish=realm --check` passes at
21,443,932 bytes (after C5).

---

## 1. The competition — what "top tier" means

**Field size:** 287 titles in the Realm feed, 166 approved since Dec 15. Median
21 plays; 27 titles have ≥ 250 plays; median average play 56 s.
**Ours today:** 4 plays, 45 s total, 11 s avg — 267th of 287.

**The entries we are measured against** (Contra recent + Realm top):

| Entry | What it is | Why it is top tier |
|---|---|---|
| **The Last Light** (Ayush Shukla) | cinematic story game | own 3D renderer in AnimaScript + WGSL, 1M+ vertices, ~300 lights, 54-person crowd, Blender-rigged/skinned/animated cast, **voiced cutscenes**, mixed score |
| **Twelve Blades** (Ayush Shukla) | 3D samurai fighter | 12 samurai, 4 arenas, ink-painting look, 3D in Rive |
| **PAWS ATV Snow Madness** (Ani Plankova) | 3D ATV race | 4 levels, WGSL, 360 spins + nitro |
| **Gritwick** (Arts Coder) | climbing game | five-part mountain, drag both hands |
| **Last Train Home** (종혁 임) | interactive story | characters, scenery, motion made in the editor |
| **Rude Table** (Anderton Medeiros) | table tennis | living, cheating, trash-talking opponent |
| **The World of Elias: The Yard** (Jeffry Miguel) | 3D anime world | playable 3D world, rain-soaked court |
| **Magic Alley** (lance_snider) | hidden object | **drawn entirely by hand** — 1,435 plays |
| **Dead End Drive** (Guido Rosso + JC) | zombie road shooter | "characters rigged and animated by JC in the Rive Editor, everything else CLI" — 3,481 plays, the human-touch poster child |
| **Bakuon Rush** (Jerry Liu) | arcade rhythm game | 1,054 plays — our direct genre neighbour |
| **GUMMY DROPS** (Ross Plaskow — a judge) | puzzle | 50 levels, 857 plays, 271 s avg |
| **Realm Buster / DRIVE / GHOUL TABLE / The Last Dockwalker** | games | 1.3k–2.7k plays, deep content, polish |

**Rubric (40 pts, from the Contra guidelines):** creative concept and vision
10 · depth of experience 10 · human touch 10 · interactive motion design 5 ·
execution and polish 5. The guidelines on human touch, verbatim: *"If you use
agents or the Rive CLI, don't stop there. Take your project further in the Rive
Editor and bring your own art, style, and motion sensibility to make it
uniquely yours."*

**Submission requirements:** submit to Rive Realm ✓, short description, a
video, note what you created/refined by hand in the Rive Editor, share the
invite link; **and post the submission on social tagging @rive_app** with a
30 s+ walkthrough video.

**What we cannot match:** a voiced 3D story with a Blender cast. **What we can
match or beat:** a distinct mechanic, a hand-drawn living sky, authored motion,
more depth and a cleaner build.

---

## 2. Ratings: where we are vs where we are going

| Criterion (max) | Now | Target | How the delta is earned |
|---|---|---|---|
| Creative concept & vision (10) | 5–6 | **7** | keep the hook ("the road is the score; every stroke plays the lead"), add the narrative + voiceover, show the "floor is a ride, not silence" principle in the video |
| Depth of experience (10) | 5–6 | **8–9** | chords on all routes; daily ride wired; encore (endless); ghost of best run; routes 4–5 with our own synth audio (15 charts, 5 songs) |
| Human touch (10) | 4 | **8** | hand-drawn sky musicians (Whale, Flock, Ringers, Moths) that wake with the phrase; hand-keyed title reveal; optional hand-drawn rider (replaces the Meshy mesh) |
| Interactive motion design (5) | 3 | **4–5** | authored title animation on the state machine (not a dummy); scripted motion pass (hit pop, lane flash, chord glow, wake, sprint, results choreography) |
| Execution & polish (5) | 3–4 | **5** | Cadet (no splash), size trim 25 MB → ~12–14 MB, device pass, locked-route contrast, rider mesh fix |
| **Total (40)** | **~21–24** | **~31–34** | |

Reference points: frontrunners ~32–39; the field median is ~15–18 by the same
lens. **Target = a credible top-3 conversation, not favourite.**

---

## 3. Workstreams

Each stream owns its files (§5 of `docs/RIVE-REALM.md`); cross-stream edits go
through a handoff note. Gates are the same for every stream: `rive . --verify`
0 errors, `node --test tools/*.test.mjs` all pass, `autopilot=4` on route 1
unchanged (153/153, 122/122, 100/100, `chords 4/4`), captures in `build/`.

### A. Human touch — owner (editor), 2 × 90 min — **biggest lever**

Brief: `docs/handoffs/lead-to-owner-editor-sprint-2.md`.

| Item | What | Effort |
|---|---|---|
| A1 `Whale` (bass) | 384×384 transparent, asleep + playing states | 45 min |
| A2 `Flock` (perc) | 384×384, roosting + wings-up | 45 min |
| A3 `Ringers` (melody) + `Moths` (chords) | 384×384, asleep + playing | 60–90 min |
| A4 *stretch* hand-keyed title reveal | wordmark/sun/flourish draw-on ~2–3 s on the main artboard | 60 min |
| A5 *stretch* hand-drawn rider | 512×512, ride/sprint/celebrate; replaces the 2.9 MB Meshy mesh | 90 min |

Lands via the Lead: merge groups into `scene.rml` (Art id range, same binding
pattern as `ArtTitle`/`ArtCards`/`ArtMedals`), draw into the sky in
`world/sky3d.as` driven by `awake0..awake5` + `beatPhase`.

Why first: the game *promises* "each clean phrase wakes another musician in the
sky" and today no musician is drawn anywhere (HUD dots + a warming road edge).

### B. Interactive motion design — agent + owner

| Item | Files | Effort |
|---|---|---|
| B1 bind the authored title animation (owner A4) to the state machine, replacing the dummy 60 s `Live` | `scene.rml` | 1 h |
| B2 hit feedback: ring pop/scale, lane flash, chord-link glow | `ui/ui.as`, `world/world3d.as` | 2 h |
| B3 musician wake: scale/fade + beat bob as `awake` crosses 0.5 | `world/sky3d.as` | 2 h |
| B4 sprint transition, results choreography, pause dim, screen-transition easing | `ui/ui.as`, `world/world3d.as` | 2–3 h |

### C. Depth — agent

Ordered by value ÷ effort; stop at the cut line (see §5).

| Item | What | Effort | Notes |
|---|---|---|---|
| C1 chords on r2/r3 | add `A+B` tokens to the scores, rebuild `songs.bin`, extend the chord test | 30 min | notation exists; `tools/compose.mjs` |
| C2 daily ride wired | `songs.bin` v2 with precomputed days, `rive/os` date at runtime (proven), route-select entry | 3–4 h | `tools/daily.mjs` done; needs `core/songpack.as` + `core/game.as` + `ui/ui.as` |
| C3 encore | endless mode: loop the chart, tempo ×1.06 per loop, score chase; results → encore | 3 h | `core/game.as`, `ui/ui.as` |
| C4 ghost of best run | record the session best hit sequence per route/level, replay it as a ghost lead | 3 h | session-only (no persistence in Realm) |
| C5 routes 4–5, our own audio | key-aware synth roots in `tools/render-mix.mjs` (no ElevenLabs spend), render r4/r5 mixes, add to `songs.bin`, palettes/weather for routes 4–5, route-select cards | 1–2 days | also removes the ElevenLabs licensing question |

### D. Polish — agent + owner

| Item | What | Effort | Owner |
|---|---|---|---|
| D1 Cadet plan ($9/seat/mo) | no splash screen, 500 publishes/month (see §4 budget), royalty qualification | 5 min | **owner** |
| D2 size trim | audio re-encode (17 streams), drop/decimate the 2.9 MB rider mesh (or A5 replaces it), target ~12–14 MB | 2–3 h | agent |
| D3 device pass | iOS Safari + Android Chrome, sound on (`docs/handoffs/lead-to-owner-device-pass.md`) | 30 min | **owner** |
| D4 contrast/polish | locked route rows, any device-pass findings | 1–2 h | agent |

### E. Concept, voiceover and submission — Lead + owner

| Item | What | Effort | Owner |
|---|---|---|---|
| E1 voiceover | 45–60 s over the walkthrough (the guidelines list it explicitly) | 20 min | **owner** |
| E2 tight cut | 45–60 s captioned cut: title → routes → ride highlight (chords, sprint, dawn) → results | 1 h | agent |
| E3 narrative | description + "how it was made" (agents + CLI, then taken further by hand in the editor) | 30 min | agent |
| E4 post | Contra submission + social post tagging @rive_app | 10 min | **owner** |
| E5 plays | post the Realm link in the Rive community/Realm feed; invite friends (250 players / 10 h for royalties) | ongoing | all |

---

## 4. Publish budget (must be planned around)

The workspace `dawn-chorus-playtest` (1755191) is on **Free: 50 pushes +
publishes per month, resetting on the 1st UTC** (= Dec 31 16:00 PT). Three
publishes were used on Dec 25 (first broken build, `exportFlags` fix, title
rename); older notes had the workspace at 47/50 before that, so **the allowance
may be at 0 until Dec 31 16:00 PT**.

Consequences:

- **D1 (Cadet, $9/seat/mo) is not only polish — it raises the cap to 500
  publishes/month and removes the splash screen.** Do it before the next
  publish attempt. (Pricing card marks royalty qualification "coming soon";
  the monetization page lists "Cadet plan or above" as a requirement — verify
  after upgrading.)
- If Cadet is not taken, the next publish may be refused (exit 9) until
  Dec 31 16:00 PT, leaving an 8-hour window before the Jan 1 23:59 PT deadline.
  Everything must be finished and verified **before** that window.
- Every signed build costs one publish; do not publish intermediate states.
  Target **one** update publish with all of A–D, then the submission post.

---

## 5. Schedule and gates

| Day | Owner | Agents | Gate |
|---|---|---|---|
| **Dec 25 (today)** | Cadet decision (D1); open sprint #2 (A1, A2) | C1 chords r2/r3; B2 motion pass start; D2 size trim; C2 daily wiring start | verify 0 errors; tests green; autopilot unchanged |
| **Dec 26** | A3 Ringers/Moths; A4 title reveal if time | C2 daily wiring; C3 encore | daily chart byte-identical; encore headless run |
| **Dec 27** | finish A; A5 rider if time | integrate musicians into `sky3d` (B3); C4 ghost | wake captures at 390×844; verify |
| **Dec 28** | **D3 device pass** | fix findings; C5 routes 4–5 if on track | device checklist filled; `--publish=realm --check` passes |
| **Dec 29** | E1 voiceover | E2 tight cut; E3 narrative; final captures | walkthrough ≤ 60 s, audio in sync |
| **Dec 30** | E4 post Contra + social (@rive_app) | E5 play drive | submission + social live |
| **Dec 31** | — | buffer; publish window opens 16:00 PT if Cadet not taken | — |
| **Jan 1** | deadline 11:59pm PT | — | — |

**Cut order if behind:** C5 routes 4–5 → C4 ghost → C3 encore → A5 rider →
A4 title reveal → C2 daily. **Never cut:** A1–A3 musicians, D1 Cadet, D2 size
trim, D3 device pass, E1 voiceover, E4 post (social post is a submission
requirement).

**Publish plan:** one `rive . --publish=realm` update after the last merge,
with a fresh `--publish=realm --check` immediately before it.

---

## 6. Risks

| Risk | Mitigation |
|---|---|
| Publish allowance exhausted (see §4) | Cadet first; otherwise hold all work ready for the Dec 31 16:00 PT window |
| Owner editor time is the bottleneck | briefs are scoped to 2 × 90 min; Whale + Flock alone move human touch 4 → ~6 |
| Daily wiring touches `songs.bin` format | version bump (v2) + round-trip test; cut C2 if it destabilises the pack |
| Routes 4–5 need palettes/weather + audio | they are last in the cut order; scores/charts already pass the checker |
| Size trim changes audio | re-encode only (same duration/levels); re-verify + re-capture; keep the originals in `build/` |
| ElevenLabs licence on royalty-earning title | C5's synth audio for r4/r5 avoids new spend; r1–r3 stems remain a documented open question (§9a of `docs/RIVE-REALM.md`) |
| Overclaiming human touch | `PROVENANCE.md` is the source of truth; the submission note lists exactly what was made in the editor |

---

## 7. What we deliberately will not do

- A voiced cinematic story or a Blender character pipeline (The Last Light's
  weight class) — not reachable in 6 days and not our concept.
- A full 2D rig replacement for the rider (A5 is a stretch, not a plan).
- Rewriting the Rive file's architecture (state machine stays script-driven
  except the title reveal).

---

## 8. Definition of done

- `rive . --verify` 0 errors; `node --test tools/*.test.mjs` all pass;
  `autopilot=4` 153/153, 122/122, 100/100, `chords 4/4`.
- Captures: title, routes, ride (musicians awake), results at 390 × 844; wide
  1600 × 700; landscape 844 × 390.
- `--publish=realm --check` passes; one signed update published; `rive
  --list-published=realm` shows `SpinChain - Dawn Chorus live`.
- Device pass filled in; walkthrough ≤ 60 s with audio; Contra submission and
  social post (tagging @rive_app) live; `PROVENANCE.md` owner row(s) written.
