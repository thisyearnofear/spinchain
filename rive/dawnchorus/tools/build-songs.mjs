#!/usr/bin/env node
// Build every music/songs/*.song.json into the three charts and music/songs.bin,
// then decode the blob and re-run every check on what the game will actually read.
// Exit code 1 on any failure. One command: node tools/build-songs.mjs

import { readFileSync, readdirSync, writeFileSync, mkdirSync } from "node:fs";
import { join, basename } from "node:path";
import assert from "node:assert/strict";

import {
  buildVirtuoso,
  reduceRhythm,
  reduceCruise,
  checkSong,
  densityFor,
  entriesLanes,
  songSeconds,
} from "./charts.mjs";
import { encodeSongpack, decodeSongpack, LEVEL_ORDER } from "./songpack.mjs";

const root = join(import.meta.dirname, "..");
const songsDir = process.argv[2]
  ? join(process.cwd(), process.argv[2])
  : join(root, "music", "songs");
const blobPath = join(root, "music", "songs.bin");
const chartsDir = join(root, "build", "tools", "charts");

// The engine reads the stem list positionally: index 0 is the always-on sky
// pad, index 1 is the lead, and index 2 + i is musician i's stem (the
// musicians array's own order). The score may list stems in any order; this
// reorders them into that contract and drops nothing.
function orderStems(song) {
  if (song.stems.length === 0) return;
  const musicianStemNames = song.musicians.map((musician) => musician.stem);
  const lead = song.stems.find((stem) => /lead/i.test(stem.name));
  const sky = song.stems.find(
    (stem) => stem !== lead && !musicianStemNames.includes(stem.name),
  );
  const ordered = [];
  for (const stem of [sky, lead]) if (stem) ordered.push(stem);
  for (const name of musicianStemNames) {
    const stem = song.stems.find((entry) => entry.name === name);
    if (!stem) throw new Error(`${song.id}: musician stem "${name}" is not in stems`);
    ordered.push(stem);
  }
  for (const stem of song.stems) if (!ordered.includes(stem)) ordered.push(stem);
  song.stems = ordered;
}

function loadSong(path) {
  const song = JSON.parse(readFileSync(path, "utf8"));
  song.sections ??= [];
  song.musicians ??= [];
  song.stems ??= [];
  orderStems(song);
  song.charts = {
    virtuoso: buildVirtuoso(song),
  };
  song.charts.rhythm = reduceRhythm(song, song.charts.virtuoso);
  song.charts.cruise = reduceCruise(song, song.charts.rhythm);
  return song;
}

function compare(label, actual, expected, problems) {
  try {
    assert.deepStrictEqual(actual, expected);
  } catch {
    problems.push(`${label}: decoded blob does not match the source`);
  }
}

function main() {
  const files = readdirSync(songsDir)
    .filter((name) => name.endsWith(".song.json"))
    .sort();
  if (files.length === 0) {
    console.error(`no *.song.json files in ${songsDir}`);
    process.exit(1);
  }

  const songs = files.map((name) => loadSong(join(songsDir, name)));
  const ids = new Set();
  const problems = [];
  for (const song of songs) {
    if (ids.has(song.id)) problems.push(`duplicate song id ${song.id}`);
    ids.add(song.id);
    problems.push(...checkSong(song, song.charts).map((error) => `${song.id}: ${error}`));
  }

  if (problems.length > 0) {
    console.error("song checks failed:");
    for (const problem of problems) console.error(`  ${problem}`);
    process.exit(1);
  }

  const blob = encodeSongpack(songs);
  const decoded = decodeSongpack(blob);
  if (decoded.length !== songs.length) problems.push("decoded song count differs");
  for (let i = 0; i < Math.min(decoded.length, songs.length); i++) {
    compare(`${songs[i].id}: song`, decoded[i], { ...songs[i], lead: [...songs[i].lead].sort((a, b) => a.t - b.t) }, problems);
    problems.push(...checkSong(decoded[i], decoded[i].charts).map((error) => `${songs[i].id} (decoded): ${error}`));
  }

  if (problems.length > 0) {
    console.error("blob round-trip failed:");
    for (const problem of problems) console.error(`  ${problem}`);
    process.exit(1);
  }

  mkdirSync(chartsDir, { recursive: true });
  for (const song of songs) {
    for (const level of LEVEL_ORDER) {
      const chart = song.charts[level];
      const path = join(chartsDir, `${song.id}.${level}.json`);
      writeFileSync(path, `${JSON.stringify({ lanes: chart.lanes, notes: chart.notes }, null, 2)}\n`);
    }
  }
  writeFileSync(blobPath, blob);

  const header = ["song", "bars", "bpm", "seconds"];
  for (const level of LEVEL_ORDER) header.push(`${level} notes`, `${level}/s`);
  console.log(header.join("\t"));
  for (const song of songs) {
    const row = [song.id, String(song.bars), String(song.bpm), songSeconds(song).toFixed(1)];
    for (const level of LEVEL_ORDER) {
      const chart = song.charts[level];
      const notes = chart.notes.reduce((sum, entry) => sum + entriesLanes(entry).length, 0);
      row.push(String(notes), densityFor(chart, song).toFixed(2));
    }
    console.log(row.join("\t"));
  }
  console.log(`\nwrote ${basename(blobPath)} (${blob.length} bytes) and ${songs.length * LEVEL_ORDER.length} chart files`);
}

main();
