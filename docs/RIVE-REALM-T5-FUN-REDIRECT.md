# T5 — The ride is the hero: fun-first redirect

Written 2026-12-11 late, after the owner played the phone build and asked:
"why does this look like guitar hero?" This document is the tracked plan
for the redirect. Update the checkboxes as work lands; evidence goes in
`build/t5/`.

## Owner direction (Dec 11)

- The rider and the ride experience are the hero — it fits the spinchain
  brand.
- The rhythm mechanics are what differentiate us — keep them, they are how
  we judge how well you cycle.
- Target feel: akella's codevember `27-burrow` (cyclist, streaming cloak,
  fields rushing past, castle in the sky) recreated in Rive — the feeling,
  not a shot-for-shot clone. Everything built from scratch; concepts are
  free, assets are not (burrow is PolyForm Noncommercial — no reuse).
- Hitting rhythmic beats determines how well you cycle, and unlocks novel
  aspects of the experience that showcase what Rive can do.
- It must be fun whether or not you nail the music, with real gaming
  primitives layered on.
- We remain exclusively on free Rive. No Cadet.

## Recon insights (opengame.io, Dec 11)

Source: catalog scan + OG Hero trailer frame analysis + jam rules.
Raw material in /tmp/ogrecon (ephemeral).

1. **OG Hero** (@fate, staff pick, ~309 plays) is the direct comparable:
   a five-key rhythm game where "how well you play paints the stage around
   your OG." It uses unapologetic lane grammar — but the lanes fill only
   about half the frame; the rest belongs to a huge charming character, a
   band, confetti, and a world that visibly fills with paint as you play
   well. Lessons:
   - Lane grammar is fine *if the frame belongs to the world and the hero*.
   - Layered primitives around the core: setlist progression
     ("gentlest first"), score + accuracy% + streak + multiplier,
     timed power-ups (double points with countdown), an encore collectible,
     calibration ("sound check"), leaderboards, multiplayer.
   - The lanes are the mechanic; everything else is the game.
2. **Most-played single-player games share a shape**: a complete floor
   experience with accumulation on top. "A Journey" (carve/grind/boost a
   rider, avoid water, build score) is fun in the first seconds because
   *movement itself feels good*, before you understand anything.
3. **OpenGame jam criteria** (rhyme with Rive's): creativity; depth
   ("more to find the longer you play… a reason to come back"); fun
   ("the first minute makes you want a second, still fun an hour later");
   performance; visual fidelity.
4. **The uncomfortable finding about us**: our current design punishes
   weakness with emptiness. Miss → melody falls silent, musicians never
   wake, world stays dead. Skilled players get magic; struggling players
   get a quiet, dark, empty world. Exactly backwards.

## The design inversion

**The floor becomes a delightful ride.** Zero input still yields a complete
experience: a cyclist pedalling gently through fields at dawn, backing band
playing, world ambient and alive. Everything you hit *adds* — melody,
musicians, speed, color. Nothing is taken away. Low floor, high ceiling.

The differentiator survives intact: every hit still *causes* your lead
voice live in the audio engine. What changes is that absence is no longer
the punishment — presence is the reward.

## Implementation plan

### Phase 1 — floor inversion (core logic, headless-verifiable)

- [x] 1a. Musicians wake on accumulated *effort*, not clean-phrase
      perfection. Playing badly still wakes the chorus, slower and quieter;
      perfection makes them blaze. Sleep drift softened or removed below
      a floor of ambient life.
- [x] 1b. Freewheel mercy: after N consecutive misses the melody ghost-
      plays at low volume ("sitting in the draft" — the peloton carries
      you). The instant the player hits again, their voice takes back over.
      Implement as ghost triggers in the engine, clearly quieter than the
      player's own voice.
- [x] 1c. Audit: no-hit render-audio run must now have a full musical bed
      (stems + ghost lead). Perfect run must be unchanged in feel.

### Phase 2 — speed is the visible score

- [x] 2a. Momentum model: speed builds on hits (by grade), bleeds on
      misses, coasts otherwise. Drives world streaming rate, cloak flutter,
      wind audio loudness, rider pedal cadence emphasis.
- [x] 2b. The sprint: perfect hits charge a meter; when full the player
      can unleash a sprint — rider stands, world streaks, score multiplier
      blooms. Input: both-keys-together tap or dedicated gesture; must be
      phone-accessible.
- [x] 2c. Flow state: sustained clean riding tips the world into hyper-
      saturation — dawn accelerates, birds rise, bonus scoring. OG Hero's
      double-points expressed as the world rather than a badge.

### Phase 3 — the ride transformation (visual rebuild)

- [ ] 3a. Framing: rider large, lower-center foreground, cloak prominent;
      road recedes wide-to-narrow with enough lookahead for timing.
      Closest-to-burrow framing the lookahead allows.
- [ ] 3b. The road becomes a real streaming path: width, texture streaming
      under the wheels (speed-coupled), edges. No more hairline lanes.
- [x] 3c. (first pass landed) Notes are hoops of light standing on the road —
      gates you ride through. Chord links and hold ribbons unchanged.
- [x] 3d. (carve landed)  Carve/lean/wobble: rider visibly steers through gates on hits,
      wobbles on misses. Cloak responds.
- [~] 3e. (v1 landed)  Fields rushing past at the edges: procedural flowers/grass cards,
      speed-coupled parallax. The burrow speed-feel.
- [~] 3f. (fallback meadow landed)  Vector fallback versions of all of the above (unsigned browser
      testing depends on it).

### Phase 4 — spectacle unlocks (showcase what Rive can do)

- [ ] 4a. Musician wake-ups as staged events tied to effort milestones.
- [ ] 4b. Dawn-break finale at ride end scaled by performance.
- [ ] 4c. Whale/murmuration/citadel moments at streak milestones.

### Deferred (only if phases land early)

- Endless mode / daily ride (needs persistence research first — open
  question: does Rive Realm persist anything between sessions?)
- Cosmetic unlocks (bikes, cloaks)
- Hand-drawn musician editor art (procedural cast carries it otherwise)

### Phase 5 — submission (last 1.5 days, non-negotiable)

- [ ] 5a. Cover, 30s video, description, handwork note.
- [ ] 5b. OWNER BLOCKER: confirm email on the Rive account.
- [ ] 5c. OWNER BLOCKER: publish-allowance route decision (ask Rive in
      the challenge feed vs second free workspace). As of Dec 11 late,
      no route chosen. Critical: no signed build can exist without this.

## Progress log

- Dec 12 ~01:30: Phases 1-2 complete (effort chorus, draft mercy,
  momentum, sprint, flow). Phase 3 first pass: hoops replace note bars,
  rider +33% and carving, cloud meadows in both GPU and fallback paths,
  lantern posts, softened staff lines. Evidence in build/t5/.

## Evidence standards (unchanged)

- `rive . --verify` clean after every edit.
- Headless render-audio comparisons for audio claims (hit vs no-hit).
- Screenshot evidence at 390×844 + desktop for visual claims.
- Lane/gate contrast measured in L* where readability matters.
- Browser harness for input/audio real-time proof.
