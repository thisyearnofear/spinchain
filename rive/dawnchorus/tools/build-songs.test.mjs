import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";

import {
  phraseLaneMap,
  phraseLaneMaps,
  laneForPitch,
  buildVirtuoso,
  reduceRhythm,
  reduceCruise,
  checkSong,
  entriesLanes,
  densityFor,
} from "./charts.mjs";
import { encodeSongpack, decodeSongpack } from "./songpack.mjs";

const root = join(import.meta.dirname, "..");

function loadTestSong() {
  const song = JSON.parse(
    readFileSync(join(root, "tools", "fixtures", "dc-test.song.json"), "utf8"),
  );
  song.charts = { virtuoso: buildVirtuoso(song) };
  song.charts.rhythm = reduceRhythm(song, song.charts.virtuoso);
  song.charts.cruise = reduceCruise(song, song.charts.rhythm);
  return song;
}

const song = loadTestSong();
const clone = (value) => JSON.parse(JSON.stringify(value));

const notesOf = (...pitches) => pitches.map((pitch) => ({ pitch }));

test("phrase lane maps spread pitches over lanes by count", () => {
  assert.equal(laneForPitch(69, phraseLaneMap(notesOf(69))), 1);
  const two = phraseLaneMap(notesOf(69, 72));
  assert.deepEqual([laneForPitch(69, two), laneForPitch(72, two)], [1, 2]);
  const three = phraseLaneMap(notesOf(60, 62, 67)); // big upper gap
  assert.deepEqual([...three.values()].sort(), [0, 1, 3]);
  const split = phraseLaneMap(notesOf(60, 69, 71)); // big lower gap
  assert.deepEqual([...split.values()].sort(), [0, 2, 3]);
  const four = phraseLaneMap(notesOf(60, 62, 64, 67));
  assert.deepEqual([...four.values()], [0, 1, 2, 3]);
  const wide = phraseLaneMap(notesOf(48, 55, 60, 64, 72));
  for (const pitch of [48, 55, 60, 64, 72]) {
    const lane = laneForPitch(pitch, wide);
    assert.ok(lane >= 0 && lane <= 3);
  }
  assert.equal(laneForPitch(48, wide), 0);
  assert.equal(laneForPitch(72, wide), 3);
});

test("a pitch always lands on the same lane within its phrase", () => {
  const byTick = new Map(song.charts.virtuoso.notes.map((entry) => [entry.t, entry]));
  const seen = new Map();
  for (const note of song.lead) {
    const entry = byTick.get(note.t);
    const group = song.lead.filter((other) => other.t === note.t);
    const rank = [...group].sort((a, b) => a.pitch - b.pitch).indexOf(note);
    const lane = entriesLanes(entry)[rank];
    const key = `${note.phrase}:${note.pitch}`;
    if (seen.has(key)) assert.equal(seen.get(key), lane, `phrase ${note.phrase} pitch ${note.pitch}`);
    seen.set(key, lane);
  }
});

test("a repeated phrase lands on the same lanes and chords get distinct lanes", () => {
  const byTick = new Map(song.charts.virtuoso.notes.map((entry) => [entry.t, entry]));
  for (const [t, entry] of byTick) {
    if (t >= 192) continue;
    const repeat = byTick.get(t + 384);
    assert.ok(repeat, `phrase 3 is missing tick ${t + 384}`);
    assert.deepEqual(entriesLanes(repeat), entriesLanes(entry));
  }
  const chord = song.charts.virtuoso.notes.find((entry) => entry.t === 576);
  assert.equal(chord.chord.length, 2);
  assert.equal(new Set(chord.chord).size, 2);
  for (const lane of chord.chord) assert.ok(lane >= 0 && lane <= 3);
});

test("holds keep their length through the reduction", () => {
  const hold = song.charts.virtuoso.notes.find((entry) => entry.t === 168);
  assert.equal(hold.len, 18);
  assert.equal(song.charts.rhythm.notes.find((entry) => entry.t === 168).len, 18);
});

test("the test song passes every chart check", () => {
  assert.deepEqual(checkSong(song, song.charts), []);
});

test("rhythm keeps about 80% of the lane notes and density rises", () => {
  const lanes = (chart) => chart.notes.reduce((sum, entry) => sum + entriesLanes(entry).length, 0);
  const ratio = lanes(song.charts.rhythm) / lanes(song.charts.virtuoso);
  assert.ok(ratio > 0.75 && ratio < 0.85, `rhythm ratio ${ratio.toFixed(3)}`);
  const densities = ["virtuoso", "rhythm", "cruise"].map((name) => densityFor(song.charts[name], song));
  assert.ok(densities[0] > densities[1] && densities[1] > densities[2], densities.join(" > "));
});

test("the blob round-trips every field and chart", () => {
  const blob = encodeSongpack([song]);
  assert.deepEqual(decodeSongpack(blob), [song]);
});

test("the decoder rejects a foreign file and an unknown version", () => {
  const blob = encodeSongpack([song]);
  const foreign = Buffer.from(blob);
  foreign.writeUInt32LE(0xdeadbeef, 0);
  assert.throws(() => decodeSongpack(foreign), /bad magic/);
  const future = Buffer.from(blob);
  future.writeUInt16LE(3, 4);
  assert.throws(() => decodeSongpack(future), /version 3/);
});

test("a rhythm note that is not in virtuoso is reported", () => {
  const broken = clone(song);
  broken.charts.virtuoso.notes = broken.charts.virtuoso.notes.filter((entry) => entry.t !== 12);
  const errors = checkSong(broken, broken.charts);
  assert.ok(errors.some((error) => error.includes("rhythm @12")), errors.join("\n"));
});

test("a note too close to its neighbour is reported", () => {
  const broken = clone(song);
  const notes = broken.charts.rhythm.notes;
  const index = notes.findIndex((entry) => entry.t === 12);
  notes.splice(index + 1, 0, { t: 13, lane: notes[index].lane, len: 1 });
  const errors = checkSong(broken, broken.charts);
  assert.ok(errors.some((error) => error.includes("hand gate")), errors.join("\n"));
});

test("an unreadable key is reported", () => {
  const broken = clone(song);
  broken.key = "H dorian";
  assert.throws(() => checkSong(broken, broken.charts), /unreadable key/);
});

test("the shipped routes carry chords that survive every level", () => {
  // Cruise keeps a chord only when both lanes survive its reduction.
  const expected = {
    "r1-first-light": { virtuoso: 4, rhythm: 4, cruise: 4 },
    "r2-tailwind": { virtuoso: 4, rhythm: 4, cruise: 3 },
    "r3-stormbreak": { virtuoso: 5, rhythm: 5, cruise: 4 },
  };
  for (const [id, counts] of Object.entries(expected)) {
    const song = JSON.parse(readFileSync(join(root, "music", "songs", `${id}.song.json`), "utf8"));
    song.charts = { virtuoso: buildVirtuoso(song) };
    song.charts.rhythm = reduceRhythm(song, song.charts.virtuoso);
    song.charts.cruise = reduceCruise(song, song.charts.rhythm);
    assert.deepEqual(checkSong(song, song.charts), [], id);
    for (const level of ["virtuoso", "rhythm", "cruise"]) {
      const chords = song.charts[level].notes.filter((entry) => entry.chord);
      assert.equal(chords.length, counts[level], `${id} ${level}: ${counts[level]} chords`);
      for (const entry of chords) {
        assert.equal(entry.chord.length, 2, `${id} ${level} @${entry.t}`);
        assert.equal(new Set(entry.chord).size, 2, `${id} ${level} @${entry.t}: distinct lanes`);
      }
    }
  }
});
