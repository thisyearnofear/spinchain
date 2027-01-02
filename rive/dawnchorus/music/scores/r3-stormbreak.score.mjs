// Route 3 — Stormbreak. 136 BPM, E minor, 44 bars. Lead on the E minor
// pentatonic (E G A B D); the chorus leans on its G major side.
// Five two-lane chords mark the section turns (bars 4, 12, 20, 24, 28), each
// a pitch pair already inside its own phrase's pentatonic: E5+B4, G5+E5,
// G5+E5, B5+E5, B5+G5.
export default {
  id: "r3-stormbreak",
  title: "Stormbreak",
  bpm: 136,
  key: "E minor",
  sections: [
    { name: "thunderheads", terrain: "storm", bars: [
      "E5 - - - . . B4 -",
      "D5 - - - . . A4 -",
      "E5 - . . G5 - . .",
      "B4 - - - - - . .",
    ] },
    { name: "headwind", terrain: "storm", gate: true, bars: [
      "E5+B4 . E5 . D5 . B4 .",
      "E5 . E5 . G5 . E5 .",
      "D5 . D5 . B4 . A4 .",
      "B4 - - . A4 . B4 .",
      "E5 . E5 D5 . B4 D5 .",
      "E5 . G5 E5 . D5 B4 .",
      "A4 . B4 D5 . E5 D5 .",
      "B4 - - - . . D5 E5",
    ] },
    { name: "the flock holds", terrain: "storm", gate: true, bars: [
      "G5+E5 . E5 D5 E5 . B4 .",
      "D5 E5 . D5 B4 . A4 .",
      "G5 . E5 D5 E5 . G5 .",
      "A5 - . G5 E5 . D5 .",
      "B4 D5 E5 . D5 E5 G5 .",
      "E5 D5 B4 . A4 B4 D5 .",
      "B4 D5 E5 G5 . E5 D5 B4",
      "E5 - - - . B4 D5 E5",
    ] },
    { name: "climb through", terrain: "climb", gate: true, bars: [
      "G5+E5 E5 G5 A5 . G5 E5 D5",
      "E5 D5 E5 G5 . E5 D5 B4",
      "D5 E5 G5 A5 B5 A5 G5 E5",
      "G5 - A5 - B5 - - -",
    ] },
    { name: "stormbreak", terrain: "ridge", gate: true, bars: [
      "B5+E5 . A5 G5 . E5 G5 A5",
      "B5 - - . A5 G5 E5 D5",
      "E5 . G5 E5 . D5 B4 D5",
      "E5 - - . G5 - A5 -",
      "B5+G5 . A5 G5 . E5 G5 A5",
      "B5 - - . D6 B5 A5 G5",
      "E5 G5 A5 G5 E5 D5 B4 D5",
      "E5 - - - . . G5 A5",
      "B5 A5 G5 A5 B5 . G5 .",
      "A5 G5 E5 G5 A5 . E5 .",
      "G5 E5 D5 E5 G5 A5 B5 .",
      "D6 - B5 - A5 - G5 -",
      "B5 . A5 G5 . E5 G5 A5",
      "B5 - - . D6 B5 A5 G5",
      "E5 G5 A5 B5 D6 B5 A5 G5",
      "E5 - - - - - . .",
    ] },
    { name: "clear air", terrain: "descent", bars: [
      "B4 - . . D5 - . .",
      "E5 - . . G5 - . .",
      "A5 . G5 . E5 - - -",
      "E4 - - - - - - -",
    ] },
  ],
  musicians: [
    { id: "flock", role: "perc", stem: "r3_drums", wakeAtPhrase: 6 },
    { id: "whale", role: "bass", stem: "r3_bass", wakeAtPhrase: 12 },
  ],
  stems: [
    { name: "r3_sky", file: "audio/r3_sky.mp3", bars: 44, loop: false },
    { name: "r3_lead", file: "audio/r3_lead.mp3", bars: 44, loop: false },
    { name: "r3_drums", file: "audio/r3_drums.mp3", bars: 44, loop: false },
    { name: "r3_bass", file: "audio/r3_bass.mp3", bars: 44, loop: false },
  ],
};
