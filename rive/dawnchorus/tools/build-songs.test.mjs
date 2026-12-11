import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";

import {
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
    readFileSync(join(root, "music", "songs", "dc-test.song.json"), "utf8"),
  );
  song.charts = { virtuoso: buildVirtuoso(song) };
  song.charts.rhythm = reduceRhythm(song, song.charts.virtuoso);
  song.charts.cruise = reduceCruise(song, song.charts.rhythm);
  return song;
}

const song = loadTestSong();
const clone = (value) => JSON.parse(JSON.stringify(value));

test("a pitch always lands on the same lane; diatonic steps move one lane", () => {
  assert.equal(laneForPitch(69, "A minor"), laneForPitch(69, "A minor"));
  assert.equal(laneForPitch(57, "A minor"), laneForPitch(69, "A minor"));
  const a = laneForPitch(69, "A minor");
  assert.equal(laneForPitch(71, "A minor"), (a + 1) % 4);
  assert.equal(laneForPitch(72, "A minor"), (a + 2) % 4);
  assert.equal(laneForPitch(74, "A minor"), (a + 3) % 4);
  assert.equal(laneForPitch(76, "A minor"), a);
  assert.equal(laneForPitch(64, "A minor"), a);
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
  assert.deepEqual(chord.chord, [0, 2]);
  assert.equal(new Set(chord.chord).size, 2);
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
  future.writeUInt16LE(2, 4);
  assert.throws(() => decodeSongpack(future), /version 2/);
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
