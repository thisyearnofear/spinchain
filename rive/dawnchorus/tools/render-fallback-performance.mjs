#!/usr/bin/env node
// Renders the film/audio path a stem-less route takes at runtime: the shipped
// leadless fallback mix starts at the second practice tap, and each perfectly
// struck chart note rings the same pitched bell one-shot the game plays.
// Headless `--render-audio` cannot capture `Audio.play`, so the showcase film
// reconstructs that exact fallback performance here instead of substituting a
// stemmed or full-lead mix.
//
// Usage:
//   node tools/render-fallback-performance.mjs music/songs/r4-highwater.song.json out.wav \
//     --start-at=1.8166667 --seconds=18

import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { buildVirtuoso, reduceRhythm, reduceCruise } from "./charts.mjs";

const SAMPLE_RATE = 48000;
const root = path.resolve(new URL("..", import.meta.url).pathname);

function argValue(name, fallback) {
  const prefix = `--${name}=`;
  const found = process.argv.slice(2).find((arg) => arg.startsWith(prefix));
  return found ? Number(found.slice(prefix.length)) : fallback;
}

const positional = process.argv.slice(2).filter((arg) => !arg.startsWith("--"));
if (positional.length < 2) {
  console.error("usage: render-fallback-performance.mjs <song.json> <out.wav> [--start-at=s] [--seconds=s] [--level=0]");
  process.exit(2);
}

const songPath = path.resolve(positional[0]);
const outPath = path.resolve(positional[1]);
const song = JSON.parse(fs.readFileSync(songPath, "utf8"));
const mixPath = path.join(root, "music", "mix", `${song.id}.mp3`);
if (!fs.existsSync(mixPath)) throw new Error(`missing fallback mix ${mixPath}`);

const startAt = argValue("start-at", 109 / 60);
const seconds = argValue("seconds", 18);
const level = argValue("level", 0);

const beat = 60 / song.bpm;
const countIn = 2 * song.beatsPerBar * beat;
const ticksPerSecond = (song.bpm * 12) / 60;
const midiHz = (pitch) => 440 * Math.pow(2, (pitch - 69) / 12);

function decodeMono(file) {
  const raw = execFileSync("ffmpeg", [
    "-v", "error", "-i", file,
    "-f", "f32le", "-ac", "1", "-ar", String(SAMPLE_RATE), "-",
  ], { maxBuffer: 1 << 30 });
  const copy = raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.length);
  return new Float32Array(copy);
}

function envelope(t, dur, attack, release) {
  if (t < 0 || t > dur + release) return 0;
  if (t < attack) return t / attack;
  if (t <= dur) return 1;
  return Math.max(0, 1 - (t - dur) / release);
}

// Same voice used by tools/render-mix.mjs when it writes music/audio/bellNN.mp3.
function addBell(mix, start, dur, pitch, gain) {
  const freq = midiHz(pitch);
  const from = Math.floor(start * SAMPLE_RATE);
  const to = Math.min(mix.length / 2, Math.ceil((start + Math.max(dur, 0.45)) * SAMPLE_RATE));
  for (let i = Math.max(0, from); i < to; i++) {
    const t = i / SAMPLE_RATE - start;
    const env = envelope(t, Math.min(dur, 0.32), 0.004, 0.06) * Math.exp(-t / 0.28);
    if (env <= 0) continue;
    const sample =
      Math.sin(2 * Math.PI * freq * t) +
      0.38 * Math.sin(2 * Math.PI * freq * 3.01 * t) * Math.exp(-t / 0.12) +
      0.14 * Math.sin(2 * Math.PI * freq * 5.4 * t) * Math.exp(-t / 0.07);
    const v = sample * env * gain;
    mix[i * 2] += v;
    mix[i * 2 + 1] += v;
  }
}

function writeWav(file, interleaved) {
  const frames = Math.floor(interleaved.length / 2);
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
  for (let i = 0; i < frames * 2; i++) {
    const s = Math.max(-1, Math.min(1, interleaved[i]));
    wav.writeInt16LE(Math.round(s * 32767), 44 + i * 2);
  }
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, wav);
}

const virtuoso = buildVirtuoso(song);
const rhythm = reduceRhythm(song, virtuoso);
const cruise = reduceCruise(song, rhythm);
const chart = level === 2 ? virtuoso : level === 1 ? rhythm : cruise;

const pitchesAtTick = new Map();
for (const note of song.lead) {
  if (!pitchesAtTick.has(note.t)) pitchesAtTick.set(note.t, []);
  pitchesAtTick.get(note.t).push(note.pitch);
}
for (const pitches of pitchesAtTick.values()) pitches.sort((a, b) => a - b);

const frames = Math.ceil(seconds * SAMPLE_RATE);
const out = new Float32Array(frames * 2);
const backing = decodeMono(mixPath);
const backingAt = Math.round(startAt * SAMPLE_RATE);
for (let i = 0; i < backing.length; i++) {
  const at = backingAt + i;
  if (at >= 0 && at < frames) {
    out[at * 2] += backing[i];
    out[at * 2 + 1] += backing[i];
  }
}

let bells = 0;
for (const entry of chart.notes) {
  const pitches = pitchesAtTick.get(entry.t) ?? [];
  const at = startAt + countIn + entry.t / ticksPerSecond;
  for (const pitch of pitches) {
    addBell(out, at, 0.32, pitch, 0.36);
    bells++;
  }
}

// The runtime output bus is forgiving, but the film file should not clip when
// a chord bell lands over a drum transient. Keep the backing untouched and
// use the same soft saturation shape as the legacy mix renderer.
for (let i = 0; i < out.length; i++) out[i] = Math.tanh(out[i] * 1.1) / Math.tanh(1.1);
writeWav(outPath, out);
console.log(`${song.id}: ${chart.notes.length} chart notes, ${bells} bell one-shots, ${seconds.toFixed(2)}s -> ${outPath}`);
