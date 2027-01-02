# Resume note — paused for a restart, Dec 11 evening

Everything below is on disk; nothing lives only in /tmp any more.

## State of the game (`rive/dawnchorus`, branch `rive-realm-dawn-chorus`)
- Committed: tone-test build; the 3D cloud world behind the note road (T1); song 1 "First Light", the
  stem engine with an audio-locked clock, chorus wake/sleep, lead ducking, medals (T2).
- Checkpointed in the commit after this note, verified to build but **not yet reviewed**: tranche 3
  parts A and B — engine headroom and limiter (peak −0.89 dBFS), stall counter, two-lane charts that
  alternate, the full loop title → routes → how-to → calibrate → ride ⇄ pause → results, shared button
  rects, pause knob, click count-ins.
- Not started: tranche 3 part C (the road playing back: beat lines, lane colours, strike feedback, key
  hints, chorus edge lighting). Still to prove from part B: frozen clock during pause, ±80 ms
  calibration, captures at the three sizes, the browser run, gamepad input.

## Where the working files are
- Briefs: `rive/dawnchorus/build/lead-work/dc/T1-sky.md … T4-ride.md` (gitignored, on disk).
- Songs 2 and 3, ready to land in tranche 4: scores in `…/dc/music/work2/music/scores/`, aligned stems
  and composition plans in `…/dc/music/out2/`, raw generations and stem zips beside them.
- Tranche 3 evidence: `rive/dawnchorus/build/t3/`.
- ElevenLabs key for this project: `~/.config/spinchain/dawnchorus.env` (not in the repo).
- Rive CLI is on 1.14.1. No Daytona sandbox of ours is running.

## Next steps, in order
1. Review the tranche 3 checkpoint diff; finish part C and the missing proofs (brief: T3-flow.md).
2. Tranche 4 (brief: T4-ride.md): routes 2 and 3, the rider with a cloak, the chorus visible in the
   sky, the cover, `--publish=realm --check`.
3. Submission: needs the owner's choice of route (ask Rive about the allowance / second free workspace)
   and the Rive account email confirmed.
