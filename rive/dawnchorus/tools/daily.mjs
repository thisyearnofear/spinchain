#!/usr/bin/env node
// Deterministic date-seeded daily chart (docs/RIVE-REALM.md §4 Dec 25 item,
// §5 Contract 2). Given a YYYY-MM-DD date and an existing route song, selects
// a subset of the song's composed phrases with a seeded PRNG, keeps those
// lead notes at their original ticks, and re-runs the existing chart
// reducers (charts.mjs) on the derived song. A candidate is only emitted
// after checkSong passes on it and every rhythm/cruise tick is verified
// against the route's virtuoso chart; failed candidates are redrawn from
// the same seeded stream, so the output is a pure function of (date, song).
//
// Usage:
//   node tools/daily.mjs <YYYY-MM-DD> <songId>            # chart JSON to stdout
//   node tools/daily.mjs <YYYY-MM-DD> <songId> --out f.json
// <songId> is a route id in music/songs/ (e.g. r1-first-light) or a path to a
// .song.json file. Exit 1 on a bad date, unknown song, or no passing chart.

import { readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

import {
  buildVirtuoso,
  reduceRhythm,
  reduceCruise,
  checkSong,
  densityFor,
  entriesLanes,
} from "./charts.mjs";

export const DAILY_PHRASE_FRACTION = 2 / 3;
export const MAX_ATTEMPTS = 64;

const DATE_RE = /^(\d{4})-(\d{2})-(\d{2})$/;

// Strict YYYY-MM-DD with a real calendar day (leap years included). Returns
// the normalized date; throws on anything else.
export function parseDailyDate(value) {
  const match = DATE_RE.exec(String(value));
  if (!match) throw new Error(`invalid date "${value}" (want YYYY-MM-DD)`);
  const [year, month, day] = [Number(match[1]), Number(match[2]), Number(match[3])];
  const probe = new Date(Date.UTC(year, month - 1, day));
  if (
    probe.getUTCFullYear() !== year ||
    probe.getUTCMonth() !== month - 1 ||
    probe.getUTCDate() !== day
  ) {
    throw new Error(`invalid date "${value}" (no such calendar day)`);
  }
  return `${match[1]}-${match[2]}-${match[3]}`;
}

// FNV-1a 32-bit over the UTF-8 bytes of "YYYY-MM-DD:<songId>". Pure integer
// arithmetic, identical on every platform and run.
export function seedForDate(date, songId) {
  let hash = 0x811c9dc5;
  for (const byte of new TextEncoder().encode(`${date}:${songId}`)) {
    hash ^= byte;
    hash = Math.imul(hash, 0x01000193) >>> 0;
  }
  return hash >>> 0;
}

// mulberry32: small deterministic PRNG; the stream depends only on the seed.
export function createRng(seed) {
  let state = seed >>> 0;
  return function next() {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// Fisher-Yates shuffle driven by the seeded stream. Does not mutate input.
export function shuffled(values, rng) {
  const out = [...values];
  for (let i = out.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

export function phraseIdsOf(song) {
  return [...new Set((song.lead || []).map((note) => note.phrase))].sort((a, b) => a - b);
}

// The derived daily song: the route song with only the selected phrases'
// lead notes, at their original ticks. Musician wake phrases are remapped to
// the earliest selected phrase at or after the original wake phrase (the
// chart checker requires every wakeAtPhrase to exist in the lead); musicians
// whose wake phrase has no selected phrase at/after it are dropped. Keeping
// whole phrases keeps each phrase's pitch->lane map identical to the route
// song's, so the daily virtuoso chart is an exact subset of the route one.
export function dailySongOf(song, selectedPhrases) {
  const selected = new Set(selectedPhrases);
  const lead = (song.lead || [])
    .filter((note) => selected.has(note.phrase))
    .sort((a, b) => a.t - b.t || a.pitch - b.pitch);
  const musicians = [];
  for (const musician of song.musicians || []) {
    const wake = selectedPhrases.find((phrase) => phrase >= musician.wakeAtPhrase);
    if (wake !== undefined) musicians.push({ ...musician, wakeAtPhrase: wake });
  }
  const daily = { ...song, lead, musicians };
  delete daily.charts;
  return daily;
}

export function buildDailyCharts(dailySong) {
  const virtuoso = buildVirtuoso(dailySong);
  const rhythm = reduceRhythm(dailySong, virtuoso);
  const cruise = reduceCruise(dailySong, rhythm);
  return { virtuoso, rhythm, cruise };
}

function lanesEqual(a, b) {
  return a.length === b.length && a.every((lane, i) => lane === b[i]);
}

// Generates the daily chart for (date, song). Deterministic: same inputs
// always produce a deep-equal output. Throws if no candidate within
// maxAttempts passes the chart checker and the route-subset verification.
export function generateDaily(song, dateValue, options = {}) {
  const date = parseDailyDate(dateValue);
  const maxAttempts = options.maxAttempts ?? MAX_ATTEMPTS;
  const phrases = phraseIdsOf(song);
  if (phrases.length === 0) throw new Error(`${song.id || "song"}: lead has no phrases`);
  const selectCount = Math.max(1, Math.ceil(phrases.length * DAILY_PHRASE_FRACTION));
  const seed = seedForDate(date, song.id || "");
  const rng = createRng(seed);

  const routeVirtuoso = buildVirtuoso(song);
  const routeByTick = new Map(routeVirtuoso.notes.map((entry) => [entry.t, entry]));

  let lastErrors = ["no attempts made"];
  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    const selectedPhrases = shuffled(phrases, rng)
      .slice(0, selectCount)
      .sort((a, b) => a - b);
    const dailySong = dailySongOf(song, selectedPhrases);
    const charts = buildDailyCharts(dailySong);
    const errors = checkSong(dailySong, charts);

    // Subset rule against the route's virtuoso chart (Contract 2 as the
    // checker enforces it: same tick; the two-lane side is the pedal
    // assignment from reduceRhythm/reduceCruise). Also requires the daily
    // virtuoso entries to be lane-for-lane identical to the route's at the
    // same tick, which whole-phrase selection guarantees.
    for (const entry of charts.virtuoso.notes) {
      const route = routeByTick.get(entry.t);
      if (!route) errors.push(`virtuoso @${entry.t}: not a route virtuoso tick`);
      else if (route.len !== entry.len || !lanesEqual(entriesLanes(route), entriesLanes(entry)))
        errors.push(`virtuoso @${entry.t}: differs from the route chart at tick ${entry.t}`);
    }
    for (const name of ["rhythm", "cruise"]) {
      for (const entry of charts[name].notes) {
        if (!routeByTick.has(entry.t)) errors.push(`${name} @${entry.t}: not a route virtuoso tick`);
      }
    }

    if (errors.length > 0) {
      lastErrors = errors;
      continue;
    }

    const round4 = (value) => Number(value.toFixed(4));
    return {
      version: 1,
      type: "dawn-chorus-daily",
      date,
      songId: song.id,
      seed,
      attempts: attempt,
      selectedPhrases,
      phraseCount: selectCount,
      totalPhrases: phrases.length,
      bars: song.bars,
      bpm: song.bpm,
      charts,
      densityPerSecond: {
        virtuoso: round4(densityFor(charts.virtuoso, dailySong)),
        rhythm: round4(densityFor(charts.rhythm, dailySong)),
        cruise: round4(densityFor(charts.cruise, dailySong)),
      },
      checks: { errors: [] },
    };
  }
  throw new Error(
    `no passing daily chart for ${date} (${song.id}) after ${maxAttempts} attempts: ${lastErrors.join("; ")}`,
  );
}

// Fixed key order comes from how generateDaily builds the object; notes keep
// the reducers' {t, lane, len, chord?} order. One trailing newline.
export function serializeDaily(output) {
  return `${JSON.stringify(output, null, 2)}\n`;
}

const root = join(import.meta.dirname, "..");

function resolveSongPath(songArg) {
  if (songArg.endsWith(".json") || songArg.includes("/")) {
    return resolve(process.cwd(), songArg);
  }
  return join(root, "music", "songs", `${songArg}.song.json`);
}

const USAGE = "usage: node tools/daily.mjs <YYYY-MM-DD> <songId> [--out <path>]";

function main(argv) {
  const positional = [];
  let outPath = null;
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (arg === "--out") {
      if (i + 1 >= argv.length) throw new Error(`--out needs a path\n${USAGE}`);
      outPath = argv[++i];
    } else if (arg.startsWith("--out=")) {
      outPath = arg.slice("--out=".length);
    } else if (arg === "-h" || arg === "--help") {
      console.log(USAGE);
      return;
    } else if (arg.startsWith("--")) {
      throw new Error(`unknown flag "${arg}"\n${USAGE}`);
    } else {
      positional.push(arg);
    }
  }
  if (positional.length !== 2) throw new Error(`${USAGE} (got ${positional.length} arguments)`);
  const [dateValue, songArg] = positional;
  parseDailyDate(dateValue); // fail fast before touching the filesystem

  const songPath = resolveSongPath(songArg);
  let song;
  try {
    song = JSON.parse(readFileSync(songPath, "utf8"));
  } catch (error) {
    throw new Error(`cannot read song "${songArg}" at ${songPath}: ${error.message}`);
  }
  song.sections ??= [];
  song.musicians ??= [];
  song.stems ??= [];

  const text = serializeDaily(generateDaily(song, dateValue));
  if (outPath) {
    writeFileSync(resolve(process.cwd(), outPath), text);
  } else {
    process.stdout.write(text);
  }
}

const isMain =
  process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href;
if (isMain) {
  try {
    main(process.argv.slice(2));
  } catch (error) {
    console.error(`daily: ${error.message}`);
    process.exit(1);
  }
}
