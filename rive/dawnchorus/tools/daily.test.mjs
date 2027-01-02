import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

import {
  buildVirtuoso,
  checkSong,
  entriesLanes,
  densityFor,
} from "./charts.mjs";
import {
  parseDailyDate,
  seedForDate,
  phraseIdsOf,
  dailySongOf,
  buildDailyCharts,
  generateDaily,
  serializeDaily,
} from "./daily.mjs";

const root = join(import.meta.dirname, "..");

function loadSong(relativePath) {
  const song = JSON.parse(readFileSync(join(root, relativePath), "utf8"));
  song.sections ??= [];
  song.musicians ??= [];
  song.stems ??= [];
  return song;
}

const fixture = loadSong(join("tools", "fixtures", "dc-test.song.json"));
const route = loadSong(join("music", "songs", "r1-first-light.song.json"));

test("date parsing accepts real YYYY-MM-DD days and rejects everything else", () => {
  assert.equal(parseDailyDate("2026-12-25"), "2026-12-25");
  assert.equal(parseDailyDate("2024-02-29"), "2024-02-29"); // leap day
  for (const bad of [
    "2026-02-29", // 2026 is not a leap year
    "2026-02-30",
    "2026-13-01",
    "2026-00-10",
    "2026-12-00",
    "2026-1-01",
    "2026-12-1",
    "20261225",
    "2026/12/25",
    "2026-12-25T00:00:00Z",
    "",
    "daily",
  ]) {
    assert.throws(() => parseDailyDate(bad), /invalid date/, bad);
  }
});

test("seeds are deterministic and change with date and song", () => {
  assert.equal(seedForDate("2026-12-25", "r1-first-light"), seedForDate("2026-12-25", "r1-first-light"));
  assert.notEqual(seedForDate("2026-12-25", "r1-first-light"), seedForDate("2026-12-26", "r1-first-light"));
  assert.notEqual(seedForDate("2026-12-25", "r1-first-light"), seedForDate("2026-12-25", "r2-tailwind"));
  const seed = seedForDate("2026-12-25", "r1-first-light");
  assert.ok(Number.isInteger(seed) && seed >= 0 && seed <= 0xffffffff);
});

test("the daily chart passes every chart check (fixture and route song)", () => {
  for (const song of [fixture, route]) {
    const output = generateDaily(song, "2026-12-25");
    assert.equal(output.date, "2026-12-25");
    assert.equal(output.songId, song.id);
    assert.deepEqual(output.checks.errors, []);
    // Rebuild the derived song from the emitted selection and re-check with
    // the same checker the song builder uses.
    const dailySong = dailySongOf(song, output.selectedPhrases);
    assert.deepEqual(buildDailyCharts(dailySong), output.charts);
    assert.deepEqual(checkSong(dailySong, output.charts), []);
    // Density rises by level and cruise stays under the Contract 2 cap.
    const densities = ["virtuoso", "rhythm", "cruise"].map((name) =>
      densityFor(output.charts[name], dailySong),
    );
    assert.ok(densities[0] > densities[1] && densities[1] > densities[2], densities.join(" > "));
    assert.ok(densities[2] <= 2.6, `cruise density ${densities[2]}`);
  }
});

test("selection keeps whole phrases, about two thirds of them, in timeline order", () => {
  const output = generateDaily(route, "2026-12-25");
  const phrases = phraseIdsOf(route);
  assert.equal(output.totalPhrases, phrases.length);
  assert.equal(output.phraseCount, Math.ceil((phrases.length * 2) / 3));
  assert.equal(output.selectedPhrases.length, output.phraseCount);
  assert.deepEqual(output.selectedPhrases, [...output.selectedPhrases].sort((a, b) => a - b));
  for (const phrase of output.selectedPhrases) assert.ok(phrases.includes(phrase));
  // Every lead note of a selected phrase is kept; no other phrase leaks in.
  const dailySong = dailySongOf(route, output.selectedPhrases);
  const kept = new Set(dailySong.lead.map((note) => `${note.t}:${note.pitch}:${note.phrase}`));
  for (const note of route.lead) {
    const key = `${note.t}:${note.pitch}:${note.phrase}`;
    if (output.selectedPhrases.includes(note.phrase)) assert.ok(kept.has(key), key);
    else assert.ok(!kept.has(key), key);
  }
});

test("every daily note is a route virtuoso note at the same tick", () => {
  const output = generateDaily(route, "2026-12-25");
  const routeByTick = new Map(buildVirtuoso(route).notes.map((entry) => [entry.t, entry]));
  for (const name of ["virtuoso", "rhythm", "cruise"]) {
    for (const entry of output.charts[name].notes) {
      assert.ok(routeByTick.has(entry.t), `${name} @${entry.t}`);
    }
  }
  // The daily virtuoso entries are lane-for-lane identical to the route's.
  for (const entry of output.charts.virtuoso.notes) {
    const routeEntry = routeByTick.get(entry.t);
    assert.equal(entry.len, routeEntry.len);
    assert.deepEqual(entriesLanes(entry), entriesLanes(routeEntry));
  }
});

test("generation is byte-identical across runs and changes with the date", () => {
  const first = generateDaily(fixture, "2026-12-25");
  const second = generateDaily(fixture, "2026-12-25");
  assert.deepEqual(second, first);
  assert.equal(serializeDaily(second), serializeDaily(first));

  const nextDay = generateDaily(fixture, "2026-12-26");
  assert.notDeepEqual(nextDay.selectedPhrases, first.selectedPhrases);
  assert.notEqual(serializeDaily(nextDay), serializeDaily(first));

  const routeNextDay = generateDaily(route, "2026-12-26");
  assert.notEqual(serializeDaily(routeNextDay), serializeDaily(generateDaily(route, "2026-12-25")));
});

test("an unreadable song fails instead of emitting an unchecked chart", () => {
  const broken = JSON.parse(JSON.stringify(fixture));
  broken.lead = [];
  assert.throws(() => generateDaily(broken, "2026-12-25"), /no phrases/);
  assert.throws(() => generateDaily(fixture, "2026-02-30"), /invalid date/);
  assert.throws(() => generateDaily(fixture, "2026-12-25", { maxAttempts: 0 }), /no passing daily chart/);
});

test("the CLI prints the same bytes twice and writes them with --out", () => {
  const cli = join(root, "tools", "daily.mjs");
  const run = (args) =>
    spawnSync(process.execPath, [cli, ...args], { cwd: root, encoding: "utf8" });

  const a = run(["2026-12-25", "r1-first-light"]);
  const b = run(["2026-12-25", "r1-first-light"]);
  assert.equal(a.status, 0, a.stderr);
  assert.equal(b.status, 0, b.stderr);
  assert.equal(a.stdout, b.stdout);
  assert.ok(a.stdout.endsWith("\n"));
  const parsed = JSON.parse(a.stdout);
  assert.equal(parsed.date, "2026-12-25");
  assert.equal(parsed.songId, "r1-first-light");
  assert.deepEqual(parsed.checks.errors, []);

  const dir = mkdtempSync(join(tmpdir(), "dc-daily-"));
  try {
    const outPath = join(dir, "daily.json");
    const written = run(["2026-12-25", "r1-first-light", "--out", outPath]);
    assert.equal(written.status, 0, written.stderr);
    assert.equal(readFileSync(outPath, "utf8"), a.stdout);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("the CLI rejects a bad date and an unknown song", () => {
  const cli = join(root, "tools", "daily.mjs");
  const run = (args) =>
    spawnSync(process.execPath, [cli, ...args], { cwd: root, encoding: "utf8" });
  const badDate = run(["2026-02-30", "r1-first-light"]);
  assert.notEqual(badDate.status, 0);
  assert.match(badDate.stderr, /invalid date/);
  const unknown = run(["2026-12-25", "r9-no-such-song"]);
  assert.notEqual(unknown.status, 0);
  assert.match(unknown.stderr, /cannot read song/);
});
