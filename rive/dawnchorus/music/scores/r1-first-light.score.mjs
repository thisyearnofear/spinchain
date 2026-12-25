// Route 1 — First Light. 112 BPM, A minor, 36 bars.
// The lead stays on the A minor pentatonic (A C D E G) so it sits over the
// backing whatever chord it is on. Strong beats alternate low and high so the
// two-lane charts alternate sides like pedalling.
// Four two-lane chords mark the section turns (bar 12 flock wakes, bar 20
// climb, bars 24 and 28 dawn chorus), each a pitch pair already inside its
// own phrase's pentatonic: A4+C5, E5+G5, A5+E5, A5+C6.
export default {
  id: "r1-first-light",
  title: "First Light",
  bpm: 112,
  key: "A minor",
  sections: [
    { name: "stillness", terrain: "flat", bars: [
      "A4 - . . E5 - . .",
      "C5 - . . D5 - . .",
      "E5 - . . A4 - . .",
      "C5 - - - . . . .",
    ] },
    { name: "the whale stirs", terrain: "flat", gate: true, bars: [
      "A4 . C5 . E5 - . .",
      "D5 . C5 . A4 - . .",
      "C5 . D5 . E5 . G5 .",
      "E5 - - - . . . .",
      "A4 . C5 A4 . C5 D5 .",
      "E5 . D5 C5 . A4 . .",
      "A4 . C5 A4 . C5 D5 .",
      "E5 . G5 E5 D5 - . .",
    ] },
    { name: "the flock wakes", terrain: "hills", gate: true, bars: [
      "C5+A4 . D5 C5 . A4 G4 .",
      "A4 . C5 D5 . E5 . .",
      "G5 . E5 D5 . C5 D5 .",
      "E5 - - - . . D5 E5",
      "A4 C5 D5 E5 . D5 C5 A4",
      "G4 A4 C5 . D5 . C5 .",
      "A4 C5 D5 E5 . G5 E5 D5",
      "C5 - . A4 C5 . D5 .",
    ] },
    { name: "climb", terrain: "climb", gate: true, bars: [
      "E5+G5 D5 E5 G5 . E5 D5 C5",
      "D5 C5 D5 E5 . D5 C5 A4",
      "A4 C5 D5 E5 G5 E5 D5 C5",
      "E5 - - - G5 - A5 -",
    ] },
    { name: "dawn chorus", terrain: "ridge", gate: true, bars: [
      "A5+E5 . G5 E5 . D5 E5 G5",
      "A5 - - . G5 E5 D5 C5",
      "D5 . E5 D5 . C5 A4 C5",
      "D5 - - . E5 - G5 -",
      "A5+C6 . G5 E5 . D5 E5 G5",
      "A5 - - . C6 A5 G5 E5",
      "D5 E5 G5 E5 D5 C5 A4 C5",
      "A4 - - - . . . .",
    ] },
    { name: "arrival", terrain: "descent", bars: [
      "E5 - . . C5 - . .",
      "D5 - . . A4 - . .",
      "C5 . D5 . E5 - - -",
      "A4 - - - - - - -",
    ] },
  ],
  musicians: [
    { id: "flock", role: "perc", stem: "r1_drums", wakeAtPhrase: 4 },
    { id: "whale", role: "bass", stem: "r1_bass", wakeAtPhrase: 9 },
  ],
  stems: [
    { name: "r1_sky", file: "audio/r1_sky.mp3", bars: 36, loop: false },
    { name: "r1_drums", file: "audio/r1_drums.mp3", bars: 36, loop: false },
    { name: "r1_bass", file: "audio/r1_bass.mp3", bars: 36, loop: false },
    { name: "r1_lead", file: "audio/r1_lead.mp3", bars: 36, loop: false },
  ],
};
