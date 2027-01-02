// Renders a song's audio assets from its song JSON.
//
// Songs with generated backing stems (song.stems non-empty, files under
// music/): renders the lead stem music/audio/<lead file>.mp3 — a soft
// wood-block click on each count-in beat (the last two a fifth higher) then
// the lead from the score as a plucked bell — and the fallback mix
// music/mix/<id>.mp3 = count-in clicks + backing stems, no lead: the player
// sounds the melody through pitched bell one-shots (music/audio/bell*.mp3)
// or the processor synth.
//
// Songs without stems keep the legacy all-synthesised backing mix (also
// leadless). Pure synthesis for the lead, ffmpeg/LAME for decode and encode.

import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";

const SAMPLE_RATE = 44100;
const ROOT = path.resolve(new URL("..", import.meta.url).pathname);

// Engine gains with every musician awake (contract: sky 0.9, lead 1.0,
// musician stems 1.0). Applied to stems list order [sky, lead, m0, m1, ...].
const SKY_GAIN = 0.9;
const LEAD_GAIN = 1.0;
const MUSICIAN_GAIN = 1.0;
// The mix carries no lead (it is played live now): the music bed sits lower
// so a player-struck bell has headroom over it.
const MIX_PEAK = 0.7;

const args = process.argv.slice(2);
const songPath = args[0]
  ? path.resolve(args[0])
  : path.join(ROOT, "tools/fixtures/dc-test.song.json");
const song = JSON.parse(fs.readFileSync(songPath, "utf8"));

const outDir = path.join(ROOT, "build/tools/mix");
fs.mkdirSync(outDir, { recursive: true });
const mixDir = path.join(ROOT, "music/mix");
fs.mkdirSync(mixDir, { recursive: true });

const beat = 60 / song.bpm;
const bar = beat * song.beatsPerBar;
const ticksPerSecond = (song.bpm * 12) / 60;
const countInBeats = 2 * song.beatsPerBar;
const countIn = countInBeats * beat;
const songSeconds = (song.bars * song.beatsPerBar * 60) / song.bpm;

const midiHz = (pitch) => 440 * Math.pow(2, (pitch - 69) / 12);
const tickSeconds = (t) => t / ticksPerSecond;

function envelope(t, dur, attack, release) {
  if (t < 0 || t > dur + release) return 0;
  if (t < attack) return t / attack;
  if (t <= dur) return 1;
  return Math.max(0, 1 - (t - dur) / release);
}

// A soft wood-block click: a damped mid knock, ~25 ms long. `fifths` raises
// the pitch a fifth for the pickup pair at the end of the count-in.
function addWoodblock(mix, start, gain = 0.3, fifth = false) {
  const freq = (fifth ? 1260 : 840) * 1.0;
  const from = Math.floor(start * SAMPLE_RATE);
  const length = Math.floor(0.04 * SAMPLE_RATE);
  for (let i = 0; i < length; i++) {
    const idx = from + i;
    if (idx < 0 || idx >= mix.length) continue;
    const t = i / SAMPLE_RATE;
    const env = Math.exp(-t / 0.008) * (1 - Math.exp(-t / 0.0006));
    const tone = Math.sin(2 * Math.PI * freq * t) + 0.4 * Math.sin(2 * Math.PI * freq * 2.7 * t);
    mix[idx] += tone * env * gain;
  }
}

// The lead voice: a plucked bell/marimba. Attack <= 5 ms, 250-400 ms decay,
// a little vibrato once a note is longer than a beat, no tail past ~300 ms.
function addBell(mix, start, dur, pitch, gain, accent) {
  const freq = midiHz(pitch);
  const vibDepth = dur > beat ? 0.005 : 0;
  const from = Math.floor(start * SAMPLE_RATE);
  const to = Math.min(mix.length, Math.ceil((start + Math.max(dur, 0.45)) * SAMPLE_RATE));
  for (let i = Math.max(0, from); i < to; i++) {
    const t = i / SAMPLE_RATE - start;
    const env = envelope(t, Math.min(dur, 0.32), 0.004, 0.06) * Math.exp(-t / 0.28);
    if (env <= 0) continue;
    const vib =
      vibDepth > 0 && t > 0.15
        ? 1 + vibDepth * Math.sin(2 * Math.PI * 5 * t) * Math.min(1, (t - 0.15) / 0.25)
        : 1;
    const sample =
      Math.sin(2 * Math.PI * freq * vib * t) +
      0.38 * Math.sin(2 * Math.PI * freq * 3.01 * vib * t) * Math.exp(-t / 0.12) +
      0.14 * Math.sin(2 * Math.PI * freq * 5.4 * vib * t) * Math.exp(-t / 0.07);
    mix[i] += sample * env * gain * (accent ? 1.15 : 1);
  }
}

// Route 2 — Tailwind: a bright mallet/vibraphone. Sine-heavy partials, a
// slower decay than the bell, and a short tremolo once the note sustains.
function addMallet(mix, start, dur, pitch, gain, accent) {
  const freq = midiHz(pitch);
  const from = Math.floor(start * SAMPLE_RATE);
  const to = Math.min(mix.length, Math.ceil((start + Math.max(dur, 0.55)) * SAMPLE_RATE));
  for (let i = Math.max(0, from); i < to; i++) {
    const t = i / SAMPLE_RATE - start;
    const env = envelope(t, Math.min(dur, 0.45), 0.003, 0.09) * Math.exp(-t / 0.42);
    if (env <= 0) continue;
    const trem = dur > beat * 0.75 && t > 0.12
      ? 1 - 0.22 * (0.5 + 0.5 * Math.sin(2 * Math.PI * 6.5 * t)) * Math.min(1, (t - 0.12) / 0.2)
      : 1;
    const sample =
      Math.sin(2 * Math.PI * freq * t) +
      0.22 * Math.sin(2 * Math.PI * freq * 4.02 * t) * Math.exp(-t / 0.1) +
      0.08 * Math.sin(2 * Math.PI * freq * 2 * t);
    mix[i] += sample * env * trem * gain * (accent ? 1.15 : 1);
  }
}

// Route 3 — Stormbreak: a harder square-ish pluck with an octave shimmer.
// Odd harmonics give the hollow edge; the octave up rings a little behind.
function addSquarePluck(mix, start, dur, pitch, gain, accent) {
  const freq = midiHz(pitch);
  const from = Math.floor(start * SAMPLE_RATE);
  const to = Math.min(mix.length, Math.ceil((start + Math.max(dur, 0.4)) * SAMPLE_RATE));
  for (let i = Math.max(0, from); i < to; i++) {
    const t = i / SAMPLE_RATE - start;
    const env = envelope(t, Math.min(dur, 0.26), 0.002, 0.05) * Math.exp(-t / 0.22);
    if (env <= 0) continue;
    const p = 2 * Math.PI * freq * t;
    const squareish =
      Math.sin(p) + 0.34 * Math.sin(3 * p) + 0.15 * Math.sin(5 * p);
    const shimmer =
      0.24 * Math.sin(2 * p) * Math.exp(-t / 0.3) * Math.min(1, t / 0.03);
    mix[i] += (squareish * 0.8 + shimmer) * env * gain * (accent ? 1.15 : 1);
  }
}

const VOICES = {
  "r1-first-light": addBell,
  "r2-tailwind": addMallet,
  "r3-stormbreak": addSquarePluck,
};

// Renders the lead stem PCM (count-in clicks + lead notes) into a mono float
// buffer of `totalSeconds`. includeNotes=false returns just the count-in
// clicks — the fallback mix ships leadless so the player sounds the melody.
function renderLead(totalSeconds, includeNotes = true) {
  const addVoice = VOICES[song.id] ?? addBell;
  const frames = Math.ceil(totalSeconds * SAMPLE_RATE);
  const mix = new Float32Array(frames);
  for (let b = 0; b < countInBeats; b++) {
    const fifth = b >= countInBeats - 2;
    addWoodblock(mix, b * beat, b % song.beatsPerBar === 0 ? 0.38 : 0.28, fifth);
  }
  if (includeNotes) {
    for (const note of song.lead) {
      const start = countIn + tickSeconds(note.t);
      addVoice(mix, start, tickSeconds(note.len), note.pitch, note.accent ? 0.42 : 0.36, note.accent);
    }
  }
  let peak = 0;
  for (const s of mix) peak = Math.max(peak, Math.abs(s));
  const g = peak > 0 ? 0.8 / peak : 1;
  for (let i = 0; i < frames; i++) mix[i] *= g;
  return mix;
}

// Pitched bell one-shots (music/audio/bell<pitch>.mp3): the runtime plays
// these for every stroke on the fallback and click paths, and for the two
// practice taps, so the melody is always the player's. Union of the score's
// lead pitches. Not run for the test fixture.
function renderBells() {
  if (songPath.includes("fixtures")) return;
  const dir = path.join(ROOT, "music/audio");
  fs.mkdirSync(dir, { recursive: true });
  for (const pitch of new Set(song.lead.map((n) => n.pitch))) {
    const pcm = new Float32Array(Math.ceil(0.45 * SAMPLE_RATE));
    addBell(pcm, 0, 0.32, pitch, 0.36, false);
    const wav = path.join(outDir, `bell${pitch}.wav`);
    writeWav(wav, 1, pcm);
    encodeMp3(wav, path.join(dir, `bell${pitch}.mp3`), "96k", 1);
  }
}

function writeWav(wavPath, channels, ...buffers) {
  const frames = buffers[0].length;
  const dataBytes = frames * channels * 2;
  const wav = Buffer.alloc(44 + dataBytes);
  wav.write("RIFF", 0);
  wav.writeUInt32LE(36 + dataBytes, 4);
  wav.write("WAVEfmt ", 8);
  wav.writeUInt32LE(16, 16);
  wav.writeUInt16LE(1, 20);
  wav.writeUInt16LE(channels, 22);
  wav.writeUInt32LE(SAMPLE_RATE, 24);
  wav.writeUInt32LE(SAMPLE_RATE * channels * 2, 28);
  wav.writeUInt16LE(channels * 2, 32);
  wav.writeUInt16LE(16, 34);
  wav.write("data", 36);
  wav.writeUInt32LE(dataBytes, 40);
  for (let i = 0; i < frames; i++) {
    for (let c = 0; c < channels; c++) {
      const s = Math.max(-1, Math.min(1, buffers[c][i]));
      wav.writeInt16LE(Math.round(s * 32767), 44 + (i * channels + c) * 2);
    }
  }
  fs.writeFileSync(wavPath, wav);
}

function encodeMp3(wavPath, mp3Path, bitRate, channels) {
  execFileSync("ffmpeg", [
    "-y", "-loglevel", "error",
    "-i", wavPath,
    "-codec:a", "libmp3lame", "-b:a", bitRate, "-ar", String(SAMPLE_RATE), "-ac", String(channels),
    mp3Path,
  ]);
}

function probeSeconds(file) {
  const out = execFileSync("ffprobe", [
    "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", file,
  ]).toString().trim();
  return Number(out);
}

// Decode an mp3 to interleaved stereo f32 at SAMPLE_RATE.
function decodeStem(file) {
  const raw = execFileSync("ffmpeg", [
    "-v", "error", "-i", file, "-f", "f32le", "-ac", "2", "-ar", String(SAMPLE_RATE), "-",
  ], { maxBuffer: 1 << 30 });
  return new Float32Array(raw.buffer, raw.byteOffset, Math.floor(raw.length / 4));
}

// The songpack contract orders stems [sky, lead, m0, m1, ...]; the score may
// list them in any order, so apply the same ordering build-songs.mjs does.
function orderedStems(song) {
  const musicianStems = song.musicians.map((m) => m.stem);
  const lead = song.stems.find((stem) => /lead/i.test(stem.name));
  const sky = song.stems.find((stem) => stem !== lead && !musicianStems.includes(stem.name));
  const ordered = [];
  for (const stem of [sky, lead]) if (stem) ordered.push(stem);
  for (const name of musicianStems) {
    const stem = song.stems.find((entry) => entry.name === name);
    if (!stem) throw new Error(`${song.id}: musician stem "${name}" is not in stems`);
    ordered.push(stem);
  }
  for (const stem of song.stems) if (!ordered.includes(stem)) ordered.push(stem);
  return ordered;
}

// Stems path: lead stem + pre-mixed fallback from the generated backing stems.
function renderStemmed() {
  const stems = orderedStems(song);
  const files = stems.map((stem) => path.join(ROOT, "music", stem.file));
  for (const [i, file] of files.entries()) {
    if (!fs.existsSync(file) && i !== 1) throw new Error(`stem file missing: ${file}`);
  }
  const totalSeconds = Math.max(...files.filter(fs.existsSync).map(probeSeconds));

  const lead = renderLead(totalSeconds);
  const leadWav = path.join(outDir, `${song.id}_lead.wav`);
  writeWav(leadWav, 1, lead);
  const leadMp3 = path.join(ROOT, "music", stems[1].file);
  fs.mkdirSync(path.dirname(leadMp3), { recursive: true });
  encodeMp3(leadWav, leadMp3, "96k", 1);

  // Fallback mix: count-in clicks + sky*0.9 + musician stems*1.0 — no lead,
  // the player plays it. Peak-capped to leave the bells headroom.
  const frames = Math.ceil(totalSeconds * SAMPLE_RATE);
  const mix = new Float32Array(frames * 2);
  const gains = stems.map((stem, i) =>
    i === 1 ? LEAD_GAIN : i === 0 ? SKY_GAIN : MUSICIAN_GAIN,
  );
  const leadless = renderLead(totalSeconds, false);
  for (const [i, file] of files.entries()) {
    const pcm = i === 1
      ? monoToStereo(leadless)
      : decodeStem(file);
    const gain = gains[i];
    const n = Math.min(frames * 2, pcm.length);
    for (let s = 0; s < n; s++) mix[s] += pcm[s] * gain;
  }
  let peak = 0;
  for (const s of mix) peak = Math.max(peak, Math.abs(s));
  const headroom = peak > MIX_PEAK ? MIX_PEAK / peak : 1;
  if (headroom < 1) for (let i = 0; i < mix.length; i++) mix[i] *= headroom;

  const mixWav = path.join(outDir, `${song.id}.wav`);
  writeWavInterleaved(mixWav, mix);
  const mixMp3 = path.join(mixDir, `${song.id}.mp3`);
  encodeMp3(mixWav, mixMp3, "96k", 1);

  const stats = execFileSync("bash", ["-c",
    `ffmpeg -v info -i "${mixMp3}" -af ebur128=peak=true -f null - 2>&1 | tail -14`,
  ], { encoding: "utf8" });

  console.log(`${song.id}: lead ${totalSeconds.toFixed(2)}s mono 96k -> ${path.relative(ROOT, leadMp3)}`);
  console.log(`${song.id}: mix ${totalSeconds.toFixed(2)}s mono 96k -> ${path.relative(ROOT, mixMp3)}`);
  console.log(`mix peak ${(20 * Math.log10(Math.max(peak * headroom, 1e-9))).toFixed(2)} dBFS (headroom gain ${headroom.toFixed(3)})`);
  console.log(stats.trim());
}

function monoToStereo(mono) {
  const out = new Float32Array(mono.length * 2);
  for (let i = 0; i < mono.length; i++) {
    out[i * 2] = mono[i];
    out[i * 2 + 1] = mono[i];
  }
  return out;
}

// Interleaved stereo wav writer for the mix path.
function writeWavInterleaved(wavPath, interleaved) {
  const frames = interleaved.length / 2;
  const dataBytes = frames * 4;
  const wav = Buffer.alloc(44 + dataBytes);
  wav.write("RIFF", 0);
  wav.writeUInt32LE(36 + dataBytes, 4);
  wav.write("WAVEfmt ", 8);
  wav.writeUInt32LE(16, 16);
  wav.writeUInt16LE(1, 20);
  wav.writeUInt16LE(2, 22);
  wav.writeUInt32LE(SAMPLE_RATE, 24);
  wav.writeUInt32LE(SAMPLE_RATE * 4, 28);
  wav.writeUInt16LE(4, 32);
  wav.writeUInt16LE(16, 34);
  wav.write("data", 36);
  wav.writeUInt32LE(dataBytes, 40);
  for (let i = 0; i < interleaved.length; i++) {
    const s = Math.max(-1, Math.min(1, interleaved[i]));
    wav.writeInt16LE(Math.round(s * 32767), 44 + i * 2);
  }
  fs.writeFileSync(wavPath, wav);
}

// ---- Legacy path: a stem-less song gets a fully synthesised fallback mix ----

function addTone(mix, start, dur, pitch, gain, options = {}) {
  const {
    attack = 0.008,
    release = 0.12,
    partials = [[1, 1], [2, 0.28], [3, 0.1]],
    vibrato = 0,
    decay = 1.6,
  } = options;
  const freq = midiHz(pitch);
  const from = Math.floor(start * SAMPLE_RATE);
  const to = Math.min(mix.length, Math.ceil((start + dur + release) * SAMPLE_RATE));
  for (let i = Math.max(0, from); i < to; i++) {
    const t = i / SAMPLE_RATE - start;
    const env = envelope(t, dur, attack, release) * Math.exp(-t / decay);
    if (env <= 0) continue;
    const vib = vibrato > 0 && t > 0.14
      ? 1 + vibrato * Math.sin(2 * Math.PI * 5 * t) * Math.min(1, (t - 0.14) / 0.2)
      : 1;
    let sample = 0;
    for (const [k, a] of partials) {
      sample += a * Math.sin(2 * Math.PI * freq * k * vib * t);
    }
    mix[i] += sample * env * gain;
  }
}

function addKick(mix, start, gain = 0.34) {
  const from = Math.floor(start * SAMPLE_RATE);
  const length = Math.floor(0.16 * SAMPLE_RATE);
  let phase = 0;
  for (let i = 0; i < length; i++) {
    const idx = from + i;
    if (idx < 0 || idx >= mix.length) continue;
    const t = i / SAMPLE_RATE;
    const freq = 46 + 80 * Math.exp(-t / 0.035);
    phase += (2 * Math.PI * freq) / SAMPLE_RATE;
    const env = Math.exp(-t / 0.055);
    mix[idx] += Math.sin(phase) * env * gain;
  }
}

function addClick(mix, start, gain = 0.12, pitch = 1568) {
  const from = Math.floor(start * SAMPLE_RATE);
  const length = Math.floor(0.03 * SAMPLE_RATE);
  for (let i = 0; i < length; i++) {
    const idx = from + i;
    if (idx < 0 || idx >= mix.length) continue;
    const t = i / SAMPLE_RATE;
    const env = Math.exp(-t / 0.004) * (1 - Math.exp(-t / 0.0008));
    mix[idx] += Math.sin(2 * Math.PI * pitch * t) * env * gain;
  }
}

function addShaker(mix, start, gain = 0.035) {
  const from = Math.floor(start * SAMPLE_RATE);
  const length = Math.floor(0.05 * SAMPLE_RATE);
  let seed = Math.floor(start * 9973) % 2147483647;
  for (let i = 0; i < length; i++) {
    const idx = from + i;
    if (idx < 0 || idx >= mix.length) continue;
    const t = i / SAMPLE_RATE;
    seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    const noise = (seed / 0x7fffffff) * 2 - 1;
    const env = Math.exp(-t / 0.012);
    mix[idx] += noise * env * gain;
  }
}

function renderLegacy() {
  const totalSeconds = countIn + songSeconds + 0.6;
  const frames = Math.ceil(totalSeconds * SAMPLE_RATE);
  const mix = new Float32Array(frames);

  // Key-aware progression: the old synth hardcoded A minor (A F C G); derive
  // the tonic from song.key (e.g. "G minor", "C major") and build the
  // progression from the scale so routes 4-5 sound in their own key.
  const KEY_ROOT = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
  const keyMatch = /^([A-G])([#b]?)\s+(major|minor)/i.exec(song.key ?? "");
  const keyPc = keyMatch
    ? (KEY_ROOT[keyMatch[1]] + (keyMatch[2] === "#" ? 1 : keyMatch[2] === "b" ? -1 : 0) + 12) % 12
    : 9;
  const minorKey = keyMatch ? keyMatch[3].toLowerCase() === "minor" : true;
  const tonic = 48 + keyPc; // C3..B3; A minor lands on 57 as before
  const roots = minorKey
    ? [tonic, tonic - 4, tonic - 7, tonic - 2]
    : [tonic, tonic - 3, tonic - 7, tonic - 2];
  const triads = minorKey
    ? [
        [tonic, tonic + 3, tonic + 7],
        [tonic - 4, tonic, tonic + 4],
        [tonic - 7, tonic - 3, tonic],
        [tonic - 2, tonic + 2, tonic + 5],
      ]
    : [
        [tonic, tonic + 4, tonic + 7],
        [tonic - 3, tonic, tonic + 3],
        [tonic - 7, tonic - 3, tonic],
        [tonic - 2, tonic + 2, tonic + 5],
      ];
  const rootOfBar = (b) => roots[b % 4];
  const triadOfBar = (b) => triads[b % 4];

  for (let b = 0; b < countInBeats; b++) {
    addClick(mix, b * beat, b % song.beatsPerBar === 0 ? 0.4 : 0.26, b % song.beatsPerBar === 0 ? 2093 : 1568);
  }
  for (let b = 0; b < song.bars * song.beatsPerBar; b++) {
    const isBar = b % song.beatsPerBar === 0;
    addClick(mix, countIn + b * beat, isBar ? 0.08 : 0.045, isBar ? 2093 : 1568);
  }
  for (let b = 0; b < song.bars; b++) {
    const barStart = countIn + b * bar;
    addKick(mix, barStart);
    addKick(mix, barStart + 2 * beat);
    addShaker(mix, barStart + 0.5 * beat);
    addShaker(mix, barStart + 1.5 * beat);
    addShaker(mix, barStart + 2.5 * beat);
    addShaker(mix, barStart + 3.5 * beat);
  }

  const BASS_FROM_BAR = 4;
  for (let b = BASS_FROM_BAR; b < song.bars; b++) {
    const root = rootOfBar(b);
    const barStart = countIn + b * bar;
    addTone(mix, barStart, 1.4 * beat, root, 0.24, { partials: [[1, 1], [2, 0.45], [3, 0.12]], attack: 0.012, release: 0.09, decay: 1.1 });
    addTone(mix, barStart + 2 * beat, 0.9 * beat, root, 0.19, { partials: [[1, 1], [2, 0.4], [3, 0.1]], attack: 0.012, release: 0.08, decay: 0.9 });
    if (b % 2 === 1) {
      addTone(mix, barStart + 3.5 * beat, 0.4 * beat, root + 7, 0.1, { attack: 0.01, release: 0.07, decay: 0.7 });
    }
  }

  const PAD_FROM_BAR = 8;
  for (let b = PAD_FROM_BAR; b < song.bars; b++) {
    const barStart = countIn + b * bar;
    for (const pitch of triadOfBar(b)) {
      addTone(mix, barStart, 0.86 * bar, pitch, 0.055, {
        partials: [[1, 1], [2, 0.12]],
        attack: 0.28,
        release: 0.35,
        decay: 60,
      });
    }
  }

  // No lead and no echo: the mix is the backing only; bells answer the
  // player's strokes over it.
  for (let i = 0; i < frames; i++) {
    mix[i] = Math.tanh(mix[i] * 1.15) / Math.tanh(1.15);
  }
  let peak = 0;
  for (let i = 0; i < frames; i++) peak = Math.max(peak, Math.abs(mix[i]));
  const gain = peak > 0 ? 0.63 / peak : 1;
  for (let i = 0; i < frames; i++) mix[i] *= gain;

  const fade = Math.floor(0.35 * SAMPLE_RATE);
  for (let i = 0; i < fade; i++) {
    mix[frames - 1 - i] *= i / fade;
  }

  const wavPath = path.join(outDir, `${song.id}.wav`);
  writeWav(wavPath, 1, mix);
  const mp3Path = path.join(mixDir, `${song.id}.mp3`);
  encodeMp3(wavPath, mp3Path, "96k", 1);

  const size = fs.statSync(mp3Path).size;
  console.log(`${song.id}: ${totalSeconds.toFixed(2)}s @ ${SAMPLE_RATE} Hz mono (legacy synth)`);
  console.log(`wav ${(fs.statSync(wavPath).size / 1e6).toFixed(2)} MB -> mp3 ${(size / 1e3).toFixed(0)} kB`);
  console.log(mp3Path);
}

// A song whose non-lead stems have been generated uses the stem mix; routes
// 4-5 keep the all-synthesised backing. The lead stem is never required —
// it is no longer mixed in.
const stemsPresent = (song.stems ?? []).length > 0
  && song.stems.every((stem) => /lead/i.test(stem.name)
    || fs.existsSync(path.join(ROOT, "music", stem.file)));
renderBells();
if (stemsPresent) {
  renderStemmed();
} else {
  renderLegacy();
}
