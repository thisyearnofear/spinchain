#!/usr/bin/env node
// Turns a bar-by-bar score into music/songs/<id>.song.json.
//   node tools/compose.mjs music/scores/<id>.score.mjs
// A score lists bars as strings of 8 (eighth notes) or 16 (sixteenths) tokens:
// a note name (A4, C5, F#4), "-" to hold the previous note, "." for a rest.
// A "!" after a note name marks an accent. Phrases are two bars long.
// A "+" joins notes sounded together (a chord): "A4+E5", "C5+E5+G5"; the
// accent goes once at the end and a "-" hold extends every note in the chord.
// Chart builders expand a same-tick group into a chord (charts.mjs
// groupByTick/lanesForChord), and Core judges both lanes within 60 ms.
import { writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const NAMES = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
function midi(name) {
  const m = /^([A-G])(#|b)?(-?\d)$/.exec(name);
  if (!m) throw new Error(`bad note ${name}`);
  return 12 * (Number(m[3]) + 1) + NAMES[m[1]] + (m[2] === "#" ? 1 : m[2] === "b" ? -1 : 0);
}

const scorePath = resolve(process.argv[2]);
const { default: score } = await import(pathToFileURL(scorePath).href);
const ticksPerBar = 12 * 4;
const lead = [];
let bar = 0;
const sections = [];
for (const section of score.sections) {
  sections.push({ name: section.name, startBar: bar, bars: section.bars.length, terrain: section.terrain, gate: !!section.gate });
  for (const text of section.bars) {
    const tokens = text.trim().split(/\s+/);
    if (tokens.length !== 8 && tokens.length !== 16) throw new Error(`bar ${bar}: ${tokens.length} tokens (need 8 or 16)`);
    const step = ticksPerBar / tokens.length;
    let open = [];
    tokens.forEach((token, i) => {
      const t = bar * ticksPerBar + i * step;
      if (token === "-") {
        if (open.length === 0) throw new Error(`bar ${bar}: hold with nothing to hold`);
        for (const note of open) note.len += step;
        return;
      }
      open = [];
      if (token === ".") return;
      const accent = token.endsWith("!");
      const parts = (accent ? token.slice(0, -1) : token).split("+");
      for (const part of parts) {
        const note = { t, len: step, pitch: midi(part), phrase: Math.floor(bar / 2) + 1, accent: accent || i === 0 };
        lead.push(note);
        open.push(note);
      }
    });
    bar++;
  }
}
// A sounded note stops a little before the next one so repeated pitches re-attack.
// Notes at the same tick (a chord) share the next distinct tick, so a chord's
// notes keep their own length instead of collapsing onto each other.
const ticks = [...new Set(lead.map((note) => note.t))].sort((a, b) => a - b);
const nextTick = new Map();
for (let i = 0; i < ticks.length; i++) nextTick.set(ticks[i], i + 1 < ticks.length ? ticks[i + 1] : null);
for (const note of lead) {
  const next = nextTick.get(note.t);
  if (next != null && note.t + note.len >= next) note.len = Math.max(1, next - note.t - 1);
  else note.len = Math.max(1, note.len - 1);
}
const song = {
  id: score.id, title: score.title, bpm: score.bpm, beatsPerBar: 4, key: score.key, bars: bar,
  sections, lead, musicians: score.musicians, stems: score.stems,
};
const out = join(resolve(scorePath, "../.."), "songs", `${score.id}.song.json`);
writeFileSync(out, `${JSON.stringify(song, null, 1)}\n`);
console.log(`${score.id}: ${bar} bars, ${lead.length} lead notes -> ${out}`);
