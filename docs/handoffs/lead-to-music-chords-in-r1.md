# Lead → Music: chords in route 1's score (2026-12-25)

Per §5 rule 1 (nobody edits another stream's files without a handoff), the
Lead touched two Music/Tools files to make Core's chord judging reachable:

- `rive/dawnchorus/tools/compose.mjs` — the score notation now accepts a chord
  token: `A4+E5` (a `+` joins notes sounded together, `!` once at the end
  accents the whole chord, `-` holds every note of the chord). The length-trim
  pass now compares against the next *distinct* tick, so a chord's notes keep
  their own length instead of collapsing onto each other.
- `rive/dawnchorus/music/scores/r1-first-light.score.mjs` — four chords on the
  section turns, each a pair already inside its own phrase's A-minor
  pentatonic:

  | bar | tick | token | pitches | lanes (virtuoso) |
  |---|---|---|---|---|
  | 12 (flock wakes) | 576 | `C5+A4` | C5, A4 | 2, 0 |
  | 20 (climb) | 960 | `E5+G5` | E5, G5 | 2, 3 |
  | 24 (dawn chorus) | 1152 | `A5+E5` | A5, E5 | 1, 3 |
  | 28 (dawn chorus reprise) | 1344 | `A5+C6` | A5, C6 | 2, 3 |

Rebuilt with `node tools/compose.mjs music/scores/r1-first-light.score.mjs`
then `node tools/build-songs.mjs`: `r1-first-light.song.json` and
`music/songs.bin` (11,310 bytes) changed; `checkSong` 0 errors; 21/21 node
tests pass (new test locks the four chords at all three levels).

Headless `autopilot=4` on the shipped charts: virtuoso 153/153 `chords 4/4`,
rhythm 122/122 `chords 4/4`, cruise 100/100 `chords 4/4`.

## For Music to review / carry on

- Listen on the next phone pass: the chord's second pitch sounds only when both
  lanes are struck, so bars 12/20/24/28 now play a two-note harmony. If any of
  the four is musically wrong, change the pitch pair (keep both pitches in the
  phrase's pentatonic) and re-run the two commands above — the chart gates and
  the chord test will hold the shape.
- r2–r5 still have no chords; the notation is ready. If routes get chords,
  re-run `tools/build-songs.mjs` and extend the test's route list.
