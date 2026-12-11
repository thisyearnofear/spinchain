// Renders a song's fallback mix: two bars of count-in, lead line, and the
// musicians waking at their phrases. The mix is an asset (music/mix/<id>.mp3);
// this script regenerates it from the song JSON. Pure synthesis, no samples.

import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";

const SAMPLE_RATE = 44100;
const ROOT = path.resolve(new URL("..", import.meta.url).pathname);

const args = process.argv.slice(2);
const songPath = args[0] ? path.resolve(args[0]) : path.join(ROOT, "music/songs/dc-test.song.json");
const song = JSON.parse(fs.readFileSync(songPath, "utf8"));

const outDir = path.join(ROOT, "build/tools/mix");
fs.mkdirSync(outDir, { recursive: true });
const wavPath = path.join(outDir, `${song.id}.wav`);
const mp3Path = path.join(ROOT, "music/mix", `${song.id}.mp3`);
fs.mkdirSync(path.dirname(mp3Path), { recursive: true });

const beat = 60 / song.bpm;
const bar = beat * song.beatsPerBar;
const ticksPerSecond = (song.bpm * 12) / 60;
const countInBeats = 2 * song.beatsPerBar;
const countIn = countInBeats * beat;
const songSeconds = (song.bars * song.beatsPerBar * 60) / song.bpm;
const totalSeconds = countIn + songSeconds + 0.6;
const frames = Math.ceil(totalSeconds * SAMPLE_RATE);
const mix = new Float32Array(frames);

const midiHz = (pitch) => 440 * Math.pow(2, (pitch - 69) / 12);
const tickSeconds = (t) => t / ticksPerSecond;

function envelope(t, dur, attack, release) {
  if (t < 0 || t > dur + release) return 0;
  if (t < attack) return t / attack;
  if (t <= dur) return 1;
  return Math.max(0, 1 - (t - dur) / release);
}

function addTone(start, dur, pitch, gain, options = {}) {
  const {
    attack = 0.008,
    release = 0.12,
    partials = [[1, 1], [2, 0.28], [3, 0.1]],
    vibrato = 0,
    decay = 1.6,
  } = options;
  const freq = midiHz(pitch);
  const from = Math.floor(start * SAMPLE_RATE);
  const to = Math.min(frames, Math.ceil((start + dur + release) * SAMPLE_RATE));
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

function addKick(start, gain = 0.34) {
  const from = Math.floor(start * SAMPLE_RATE);
  const length = Math.floor(0.16 * SAMPLE_RATE);
  let phase = 0;
  for (let i = 0; i < length; i++) {
    const idx = from + i;
    if (idx < 0 || idx >= frames) continue;
    const t = i / SAMPLE_RATE;
    const freq = 46 + 80 * Math.exp(-t / 0.035);
    phase += (2 * Math.PI * freq) / SAMPLE_RATE;
    const env = Math.exp(-t / 0.055);
    mix[idx] += Math.sin(phase) * env * gain;
  }
}

function addClick(start, gain = 0.12, pitch = 1568) {
  const from = Math.floor(start * SAMPLE_RATE);
  const length = Math.floor(0.03 * SAMPLE_RATE);
  for (let i = 0; i < length; i++) {
    const idx = from + i;
    if (idx < 0 || idx >= frames) continue;
    const t = i / SAMPLE_RATE;
    const env = Math.exp(-t / 0.004) * (1 - Math.exp(-t / 0.0008));
    mix[idx] += Math.sin(2 * Math.PI * pitch * t) * env * gain;
  }
}

function addShaker(start, gain = 0.035) {
  const from = Math.floor(start * SAMPLE_RATE);
  const length = Math.floor(0.05 * SAMPLE_RATE);
  let seed = Math.floor(start * 9973) % 2147483647;
  for (let i = 0; i < length; i++) {
    const idx = from + i;
    if (idx < 0 || idx >= frames) continue;
    const t = i / SAMPLE_RATE;
    seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    const noise = (seed / 0x7fffffff) * 2 - 1;
    const env = Math.exp(-t / 0.012);
    mix[idx] += noise * env * gain;
  }
}

// Harmony: one bar per root, cycling A minor, F, C, G.
const roots = [57, 53, 48, 55]; // A3, F3, C3, G3
const triads = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]];
const rootOfBar = (b) => roots[b % 4];
const triadOfBar = (b) => triads[b % 4];

// Count-in: two bars of clicks, accented on each bar's first beat.
for (let b = 0; b < countInBeats; b++) {
  addClick(b * beat, b % song.beatsPerBar === 0 ? 0.4 : 0.26, b % song.beatsPerBar === 0 ? 2093 : 1568);
}

// The click keeps time under the song, quiet.
for (let b = 0; b < song.bars * song.beatsPerBar; b++) {
  const isBar = b % song.beatsPerBar === 0;
  addClick(countIn + b * beat, isBar ? 0.08 : 0.045, isBar ? 2093 : 1568);
}

for (let b = 0; b < song.bars; b++) {
  const barStart = countIn + b * bar;
  addKick(barStart);
  addKick(barStart + 2 * beat);
  addShaker(barStart + 0.5 * beat);
  addShaker(barStart + 1.5 * beat);
  addShaker(barStart + 2.5 * beat);
  addShaker(barStart + 3.5 * beat);
}

// Bass (the whale) wakes at phrase 2 (bar 4) and plays root pulses.
const BASS_FROM_BAR = 4;
for (let b = BASS_FROM_BAR; b < song.bars; b++) {
  const root = rootOfBar(b);
  const barStart = countIn + b * bar;
  addTone(barStart, 1.4 * beat, root, 0.24, { partials: [[1, 1], [2, 0.45], [3, 0.12]], attack: 0.012, release: 0.09, decay: 1.1 });
  addTone(barStart + 2 * beat, 0.9 * beat, root, 0.19, { partials: [[1, 1], [2, 0.4], [3, 0.1]], attack: 0.012, release: 0.08, decay: 0.9 });
  if (b % 2 === 1) {
    addTone(barStart + 3.5 * beat, 0.4 * beat, root + 7, 0.1, { attack: 0.01, release: 0.07, decay: 0.7 });
  }
}

// The flock (pad) wakes at phrase 3 (bar 8).
const PAD_FROM_BAR = 8;
for (let b = PAD_FROM_BAR; b < song.bars; b++) {
  const barStart = countIn + b * bar;
  for (const pitch of triadOfBar(b)) {
    addTone(barStart, 0.86 * bar, pitch, 0.055, {
      partials: [[1, 1], [2, 0.12]],
      attack: 0.28,
      release: 0.35,
      decay: 60,
    });
  }
}

// Lead line from the score, with a small echo for air.
const lead = new Float32Array(frames);
for (const note of song.lead) {
  const start = countIn + tickSeconds(note.t);
  addToneInto(lead, start, tickSeconds(note.len), note.pitch, note.accent ? 0.19 : 0.15, note.accent);
}
function addToneInto(target, start, dur, pitch, gain, accent) {
  const freq = midiHz(pitch);
  const attack = 0.007;
  const release = 0.13;
  const from = Math.floor(start * SAMPLE_RATE);
  const to = Math.min(frames, Math.ceil((start + dur + release) * SAMPLE_RATE));
  for (let i = Math.max(0, from); i < to; i++) {
    const t = i / SAMPLE_RATE - start;
    const env = envelope(t, dur, attack, release) * Math.exp(-t / 2.2);
    if (env <= 0) continue;
    const vib = t > 0.13 ? 1 + 0.004 * Math.sin(2 * Math.PI * 5.2 * t) : 1;
    const sample =
      Math.sin(2 * Math.PI * freq * vib * t) +
      0.32 * Math.sin(2 * Math.PI * freq * 2 * vib * t) * Math.exp(-t / 0.5) +
      0.1 * Math.sin(2 * Math.PI * freq * 3 * vib * t) * Math.exp(-t / 0.25);
    target[i] += sample * env * gain * (accent ? 1.15 : 1);
  }
}

// Merge the lead with a 68 ms echo at low level.
const delay = Math.floor(0.068 * SAMPLE_RATE);
for (let i = 0; i < frames; i++) {
  const dry = lead[i];
  mix[i] += dry;
  if (i + delay < frames) mix[i + delay] += dry * 0.24;
}

// Master: gentle saturation, then peak normalize to -4 dBFS.
for (let i = 0; i < frames; i++) {
  mix[i] = Math.tanh(mix[i] * 1.15) / Math.tanh(1.15);
}
let peak = 0;
for (let i = 0; i < frames; i++) peak = Math.max(peak, Math.abs(mix[i]));
const gain = peak > 0 ? 0.63 / peak : 1;
for (let i = 0; i < frames; i++) mix[i] *= gain;

// Fade the last 0.35 s so the file ends clean.
const fade = Math.floor(0.35 * SAMPLE_RATE);
for (let i = 0; i < fade; i++) {
  mix[frames - 1 - i] *= i / fade;
}

const dataBytes = frames * 2;
const wav = Buffer.alloc(44 + dataBytes);
wav.write("RIFF", 0);
wav.writeUInt32LE(36 + dataBytes, 4);
wav.write("WAVEfmt ", 8);
wav.writeUInt32LE(16, 16);
wav.writeUInt16LE(1, 20);
wav.writeUInt16LE(1, 22);
wav.writeUInt32LE(SAMPLE_RATE, 24);
wav.writeUInt32LE(SAMPLE_RATE * 2, 28);
wav.writeUInt16LE(2, 32);
wav.writeUInt16LE(16, 34);
wav.write("data", 36);
wav.writeUInt32LE(dataBytes, 40);
for (let i = 0; i < frames; i++) {
  const s = Math.max(-1, Math.min(1, mix[i]));
  wav.writeInt16LE(Math.round(s * 32767), 44 + i * 2);
}
fs.writeFileSync(wavPath, wav);

execFileSync("ffmpeg", [
  "-y", "-loglevel", "error",
  "-i", wavPath,
  "-codec:a", "libmp3lame", "-b:a", "128k", "-ac", "1",
  mp3Path,
]);

const size = fs.statSync(mp3Path).size;
console.log(`${song.id}: ${totalSeconds.toFixed(2)}s @ ${SAMPLE_RATE} Hz mono`);
console.log(`wav ${(fs.statSync(wavPath).size / 1e6).toFixed(2)} MB -> mp3 ${(size / 1e3).toFixed(0)} kB`);
console.log(mp3Path);
