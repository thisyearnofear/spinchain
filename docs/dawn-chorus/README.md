# Dawn Chorus: the playable orchestra

**Current delivery plan · 2 Jan 2027 · Rive Realm Challenge**

**Status:** local candidate branch — the groove/rider pass and playable-orchestra pass 2 are committed here but not yet published to [Realm](https://rive.app/realm/posts/dawn-chorus-yjpg99). Deadline: 1 Jan, 11:59 pm PST (2 Jan, 07:59 UTC). **35+/40 is the goal, not a forecast.**

> You do not ride along to the music. You conduct the dawn.

A player should hear the difference between two performances with their eyes closed. With sound muted, they should be able to tell who is playing each part. Start with **First Light**, not five new soundtracks. Keep the player on melody: a missed note must leave a hole nobody else fills.

## Start here

**Next decision — owner listening pass.** Compare `~/Downloads/first-light-A-freeze.wav` (previous mix) with `~/Downloads/first-light-B-groove.wav` (groove working mix). Same 32 seconds of scripted First Light gameplay, both measured at -16.0 LUFS after matching. These are local excerpts, not repository assets, and they predate the playable-orchestra pass; recapture from this branch at matched loudness after the first listen. No listening verdict is recorded. Can you tell the two strokes apart? When do you notice a second musician? Does the percussion leave room for the melody? Keep A available until B or a revision wins by ear.

| Version | What it proves |
| --- | --- |
| [Realm](https://rive.app/realm/posts/dawn-chorus-yjpg99) | Last recorded publish: `747b1f5`, 1 Jan 14:41 UTC. Not the rescue or groove build. |
| Freeze footage | Trailer v5 and social v4 include the boiling dial, not the new groove or owner pass. Review copies, not final submission evidence. |
| Groove working build | Live processor routes 1–3: low drum and rim on successful strokes, distinct cast accents. First Light only: shorter bell tails, earned offbeat shaker and A/E bass before the recorded stems enter. Routes 4–5 retain fallback audio. All routes: graded shoulder drive, miss sag, wave lift and scarf response; boots and grips stay planted. |
| Playable-orchestra pass 2 | Route 1 conductor: 16th-grid flock shaker and whale breath/tail-stroke arrangement that yield to the recorded drums/bass at bars 16/24. First Light cast duck, next-8th fill, active shaker/bass/rim layer, perfect-stroke octave shimmer, and on-grid release resolution. Live routes 1–3: player/band pentatonic rest answers on a separate answer voice (never after a miss). World: release-tail visual fade, flock formation and offbeat wings, companion reply, higher earned sun, chest-open rider, 3D whale stroke, pitch-ordered citadel windows. Routes 2–3 keep the groove pass; routes 4–5 keep fallback audio. |
| Evidence so far | Daytona: verify clean of errors, inspect clear, 21 tool tests passed, proof and recovery checks passed. Full clean First Light capture: -15.1 LUFS, -1.9 dBTP. Playable-orchestra pass 2 (local branch, not published): saved-vs-spent mode 1/4 render-audio runs on route 1 confirm the release tail, 163 vs 161 band answers, 58050 vs 55100 score with the same 100/100 notes and 18 clean phrases, peak -2.2/-2.1 dB; verify 0 errors / 25 warnings, 21 tests pass. Scripted headless evidence, not a human performance, listening verdict or phone test. |

**Why the opening matters.** The existing First Light drum and bass files first cross -45 dB at about 38.04 s and 55.35 s respectively, including count-in. On a good run the flock and whale can wake well before that. Turning up an empty stem cannot announce a musician. The working mix gives them short parts that yield to the recordings around bars 16 and 24 (zero-based engine indices).

## Musical direction

Organic percussion against electronic harmony. Give the bicycle a recognizable voice: pedal pressure as frame drum, chain and freewheel as a seed shaker, bicycle bell as glass melody. Reserve plucked strings, warm brass and a restrained wordless choir for contrasts, not a permanent wall of sound. These are production directions, not claims about shipped samples.

- **[Monster Band](https://github.com/MatthewGreenberg/monster-band/blob/f5648700617e27174b0141b836a7b30b9169f085/studio/analysis/score.py): give each player a part.** Its score separates attacks from longer activity curves; [the gestures](https://github.com/MatthewGreenberg/monster-band/blob/f5648700617e27174b0141b836a7b30b9169f085/src/groove.js) run on different rhythms. We already have notes and stems. Use judged hits for contact, instrument activity for sustained motion and rests for recovery. No need to separate the mix again.
- **[Momo Rave](https://github.com/davidyen1124/momo-rave/blob/e138292118b468a923b71c744ff1731cf4586aa6/docs/MUSIC.md): edit the record before adding effects.** Compare takes at equal loudness, cut on bars, measure the decoded beat grid and [plan transitions](https://github.com/davidyen1124/momo-rave/blob/e138292118b468a923b71c744ff1731cf4586aa6/src/dj/brain.js) by phrase. Remove competing bass before the next entrance. Correct drift offline, never by stretching gameplay.

### Performance score (first pass implemented on First Light; routes 2–3 keep the groove pass)

| Performer | Musical job | Visible cue |
| --- | --- | --- |
| Cyclist | Player melody; low left and dry right strokes | Weight into the struck side; chest opens on a cast; recover on rests |
| Flock | Syncopated seed shaker and upper percussion | Wings alternate on offbeats; formation changes at phrase boundaries |
| Whale | Low, half-time bass answer | A breath across several beats, then a tail stroke on an accent |
| Citadel | Bell punctuation where Resonance exists | Windows light in pitch order, not all at once |
| Road | Kick pulse | Narrow travelling vein outside the timing targets |
| Companion bird | Short reply in a gap in the lead | Tilt, chirp or hop, then settle |
| Sun | Harmonic resolution | Rise on earned phrase boundaries, open at the final cadence |

First Light (route 1) wires all seven performers to the cues above; see the [state contract](DEV-A-STATE-CONTRACT.md) for the exact engine/shaders hookup. Routes 2–3 keep the groove pass (judged-hit drums, cast accents, rider feel) and the player/band rest answers, but not the route-1 conductor or First Light remix layer. Routes 4–5 remain fallback mixes. These are scripted/headless checks so far — no listening verdict or visual review of this pass yet.

### First Light arrangement

[Existing score](../../rive/dawnchorus/music/scores/r1-first-light.score.mjs): 112 BPM, A minor, 4/4, 36 bars. **One-based production bars below.** These are opportunities, not automatic unlocks. Effort wakes the band; clean phrases cast waves. Keep the original chart and section boundaries.

| Bars | Direction for the next mix |
| --- | --- |
| 1–4 | Stillness: air, exposed glass melody and player percussion. Establish left versus right. |
| 5–8 | First response: answer a short phrase in the space it leaves. |
| 9–12 | Gathering: syncopated shaker if the flock is awake; widen the harmony. |
| 13–16 | Awakening: whale bass if earned; make space for recorded drums. |
| 17–20 | Conversation: alternate player and band. Never double a missed melody note. |
| 21–24 | Climb: narrow the backing and build tension; hand off the low end once. |
| 25–28 | Dawn Chorus: bring back the opening hook with the earned orchestra. |
| 29–32 | Peak: resolve percussion, bass and bells together. Audition choir only if the lead stays clear. |
| 33–36 | Arrival: remove layers until the player's last note is exposed. |

This pass wires the engine-side conditions for those opportunities on route 1: earned flock and whale parts alternate on different rhythms and yield to the recordings at bars 16 and 24, player/band rest answers fill gaps after successful hits, and First Light ducks/fills/articulates/resolves the layer. Phrase-by-phrase re-mixing of the recorded stems, the climactic handoff and any auditioned choir remain future work.

### First Light as a live remix (implemented on route 1)

1. **On input:** retain READY, Space/tap/gamepad, immediate power-2 cast and four seconds of double points. The cast adds an accent and body lift. Never wait for a bar to acknowledge a press.
2. **Next subdivision:** the cast ducks the backing briefly and schedules a short rim/shaker fill on the next 8th subdivision before opening the earned bass and flock parts. A late or unearned part stays out.
3. **While active:** vary articulation (offbeat shaker/bass/rim layer, octave shimmer on perfect strokes) and let a short answering motif occupy rests. Contrast the same phrase played with the cast saved versus spent. Misses remove the player's attack; dusk thins the backing without muting timing cues.
4. **Release:** resolve the extra layer back into the earned arrangement with a soft A and a fifth landing on the next 8th. Four seconds at 112 BPM is not two bars: the tail never extends the score bonus. Preserve recharge and finale fallback.

No hitstop, clock changes, input delays, camera shake or effects over notes, pads or the strike line. Pause and resume must not replay attacks. Use the [state contract](DEV-A-STATE-CONTRACT.md) and the existing [audio processor](../../rive/dawnchorus/music/engine.as); do not introduce a second gameplay clock.

## Delivery order and cut line

| Priority / owner | Deliverable and acceptance test |
| --- | --- |
| P0 · Owner + music | Listen to A/B on headphones and a phone speaker. Audition revisions of the hook, edit on bar lines and compare level-matched takes. Check the decoded downbeat, attacks, peaks and quiet sections against the chart. Prefer existing stems. ACE-Step 1.5 on a remote GPU is an optional experiment, not a dependency or an approved spend. Check rights and source credits before adopting new music. |
| P0 · Dev A + D | Verify a clean versus imperfect ride: strokes come from successful judgments, earned entrances are audible, and the rider reacts without leaving the bike. Inspect the rider at normal speed and in slow review, including a chord, a miss and a cast. No chart or score drift. |
| Parallel · Owner + Dev C | Record genuine Rive Editor work from the first stroke. Refine the sigil first, then cards 4–5 or one flourish if time permits. Preserve bindings. Only credit work actually merged; current agent vectors and springs are not handwork. The [open-source-informed fast path](../handoffs/dawn-chorus-owner-editor-pass.md#fast-path-informed-by-open-source-references-2-jan) and verified references in the [human-touch reference pack](../handoffs/dawn-chorus-human-touch-reference-pack.md#open-source-inspiration-verified-2-jan-2027) cover the shortest route. |
| P1 · Dev A + B + D | Prove one saved/spent remix comparison, one player/band exchange and distinct whale/flock timing in the hero route. Less important effects yield to note readability and reliable audio. |
| P2 · After the hero passes | Extend the approach to other routes. Defer wholesale regeneration, extra modes, new biomes and speculative effects. If time runs short, keep the best verified mix and cut expansion, not QA or submission time. |
| Freeze · Dev E + owner | Integrate selected art and mix, rerun green build, inspect, proof/recovery/clean and responsive checks remotely. Recapture both cuts from that exact revision, check sync, endcards and levels, include actual process evidence, and preserve the prior showcase. |

**Release gate.** After development freeze, test the actual candidate with sound on iOS Safari and Android Chrome. Record the revision, device and result. If the only playable link is the older release, it cannot validate this build. Login/publish requires explicit owner approval; verify the updated link before making public claims. Contra and social posting need separate approval. No publish or submission is authorized by this plan.

## Document map

This page owns direction, priorities and current status. Update it when the chosen mix, evidence or release changes. Keep procedures and historical evidence in their own files.

- [Realm release log and challenge history](../RIVE-REALM.md) · [state/event contract](DEV-A-STATE-CONTRACT.md)
- [Owner editor contract](../handoffs/dawn-chorus-owner-editor-pass.md) · [craft references](../handoffs/dawn-chorus-human-touch-reference-pack.md) · [provenance](../../rive/dawnchorus/PROVENANCE.md) · [music sources](../../rive/dawnchorus/music/GENERATIONS.md)
- [Build, device QA and capture runbook](../handoffs/dawn-chorus-dev-e-runbook.md) · [submission draft](../handoffs/dawn-chorus-submission-package.md)
- History only: [showcase](../RIVE-REALM-TOP-TIER-PLAN.md), [rebuild](REBUILD-SPEC.md), [35+ rescue](../handoffs/dawn-chorus-35-rescue-plan.md), [Dev C](../handoffs/dawn-chorus-dev-c-completion.md), [Dev D](../handoffs/dawn-chorus-dev-d-completion.md).
- Current verification evidence: [Dev D groove/rider verification](../handoffs/dawn-chorus-dev-d-groove-verification.md) · [Dev C Rive Editor session (Dawn Sigil merged)](../handoffs/dawn-chorus-dev-c-editor-session.md).
