#!/usr/bin/env node
// Turns a bar-by-bar score into music/songs/<id>.song.json.
//   node tools/compose.mjs music/scores/<id>.score.mjs
// A score lists bars as strings of 8 (eighth notes) or 16 (sixteenths) tokens:
// a note name (A4, C5, F#4), "-" to hold the previous note, "." for a rest.
// A "!" after a note name marks an accent. Phrases are two bars long.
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
    let open = null;
    tokens.forEach((token, i) => {
      const t = bar * ticksPerBar + i * step;
      if (token === "-") {
        if (!open) throw new Error(`bar ${bar}: hold with nothing to hold`);
        open.len += step;
        return;
      }
      open = null;
      if (token === ".") return;
      const accent = token.endsWith("!");
      const note = { t, len: step, pitch: midi(accent ? token.slice(0, -1) : token), phrase: Math.floor(bar / 2) + 1, accent: accent || i === 0 };
      lead.push(note);
      open = note;
    });
    bar++;
  }
}
// A sounded note stops a little before the next one so repeated pitches re-attack.
for (let i = 0; i < lead.length; i++) {
  const next = lead[i + 1];
  if (next && lead[i].t + lead[i].len >= next.t) lead[i].len = Math.max(1, next.t - lead[i].t - 1);
  else lead[i].len = Math.max(1, lead[i].len - 1);
}
const song = {
  id: score.id, title: score.title, bpm: score.bpm, beatsPerBar: 4, key: score.key, bars: bar,
  sections, lead, musicians: score.musicians, stems: score.stems,
};
const out = join(resolve(scorePath, "../.."), "songs", `${score.id}.song.json`);
writeFileSync(out, `${JSON.stringify(song, null, 1)}\n`);
console.log(`${score.id}: ${bar} bars, ${lead.length} lead notes -> ${out}`);
