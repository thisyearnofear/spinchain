// Route 2 — Tailwind. 124 BPM, D minor, 40 bars. Lead on the D minor
// pentatonic (D F G A C) over a nu-disco backing.
// Four two-lane chords mark the section turns (bars 8, 16, 24, 28), each a
// pitch pair already inside its own phrase's pentatonic: D5+A4, F5+C5,
// D5+A5, D5+F5.
export default {
  id: "r2-tailwind",
  title: "Tailwind",
  bpm: 124,
  key: "D minor",
  sections: [
    { name: "open sky", terrain: "flat", bars: [
      "D5 - . . A4 - . .",
      "F4 - . . G4 - A4 -",
      "D5 - . . C5 - . .",
      "A4 - - - . . G4 A4",
    ] },
    { name: "the whale hums", terrain: "flat", gate: true, bars: [
      "D5+A4 . D5 C5 . A4 . C5",
      "D5 - . A4 C5 . A4 .",
      "F4 . G4 A4 . C5 . A4",
      "G4 - . . F4 G4 A4 .",
      "D5 . D5 C5 . A4 . C5",
      "D5 - . F5 D5 . C5 .",
      "A4 . C5 D5 . C5 A4 G4",
      "A4 - - - . . C5 D5",
    ] },
    { name: "tailwind", terrain: "descent", gate: true, bars: [
      "F5+C5 . D5 C5 D5 . A4 .",
      "C5 D5 . C5 A4 . G4 .",
      "F5 . D5 C5 D5 . F5 .",
      "G5 - . F5 D5 . C5 .",
      "A4 C5 D5 . C5 D5 F5 .",
      "D5 C5 A4 . G4 A4 C5 .",
      "A4 C5 D5 F5 . D5 C5 A4",
      "D5 - - - . A4 C5 D5",
    ] },
    { name: "lift", terrain: "climb", gate: true, bars: [
      "F5 D5 F5 G5 . F5 D5 C5",
      "D5 C5 D5 F5 . D5 C5 A4",
      "C5 D5 F5 G5 A5 G5 F5 D5",
      "F5 - G5 - A5 - - -",
    ] },
    { name: "full chorus", terrain: "ridge", gate: true, bars: [
      "D5+A5 . A5 G5 . F5 G5 A5",
      "D5 - . . C5 D5 F5 D5",
      "C5 . A4 C5 . D5 F5 G5",
      "A5 - - . G5 - F5 -",
      "D5+F5 . A5 G5 . F5 G5 A5",
      "C6 - . A5 G5 . F5 .",
      "G5 F5 D5 F5 G5 F5 D5 C5",
      "D5 - - - . . A4 C5",
      "D5 F5 . D5 F5 G5 . F5",
      "G5 A5 . G5 A5 C6 . A5",
      "G5 F5 D5 C5 D5 F5 G5 A5",
      "D5 - - - . . . .",
    ] },
    { name: "glide home", terrain: "descent", bars: [
      "A4 - . . C5 - . .",
      "D5 - . . F5 - . .",
      "G5 . F5 . D5 - - -",
      "D4 - - - - - - -",
    ] },
  ],
  musicians: [
    { id: "flock", role: "perc", stem: "r2_drums", wakeAtPhrase: 2 },
    { id: "whale", role: "bass", stem: "r2_bass", wakeAtPhrase: 5 },
    { id: "moths", role: "chord", stem: "r2_guitar", wakeAtPhrase: 9 },
    { id: "ringers", role: "melody", stem: "r2_piano", wakeAtPhrase: 13 },
  ],
  stems: [
    { name: "r2_sky", file: "audio/r2_sky.mp3", bars: 40, loop: false },
    { name: "r2_lead", file: "audio/r2_lead.mp3", bars: 40, loop: false },
    { name: "r2_drums", file: "audio/r2_drums.mp3", bars: 40, loop: false },
    { name: "r2_bass", file: "audio/r2_bass.mp3", bars: 40, loop: false },
    { name: "r2_guitar", file: "audio/r2_guitar.mp3", bars: 40, loop: false },
    { name: "r2_piano", file: "audio/r2_piano.mp3", bars: 40, loop: false },
  ],
};
