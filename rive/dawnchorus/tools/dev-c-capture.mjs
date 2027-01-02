// Dev C artboard evidence capture for Dawn Chorus.
//
// Usage:
//   node tools/dev-c-capture.mjs routes [outDir] > commands.txt
//   rive . --seed=1 --commands < commands.txt
//   node tools/dev-c-capture.mjs --check routes <captureDir>
//
// The stream plays First Light (capturing title, sigil idle/casting/ready,
// results), then completes routes 2-4 with autopilot=4 so the in-memory
// unlock flags open Highwater and First Sun, captures both vector route cards
// selected in portrait, then switches to 844x390 landscape for the route
// screen. It uses only real input commands (pointer/key) and deterministic
// autopilot play — no test-only state overrides. The route unlock state is
// in-memory per process, so all of this happens in one run.
//
// For the relapse sigil state, run `node tools/proof-capture.mjs recovery`
// and inspect f1000 (duskRelapse peak).

import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const TAPS = { 30: "195,703", 45: "70,764", 60: "320,764" };
const KEYS = {
  30: ["key 32:down", "key 32:up"],
  45: ["key 65:down", "key 65:up"],
  60: ["key 75:down", "key 75:up"],
};
const ROUTE1_END = 2620;
const ROUTE_RUN = 2700;
// Portrait 390x844 layout constants under test (drawn by core/ui).
const RESULTS_LEVELS = "316,681";
const ROUTE2_CARD = "195,233";
const ROUTE3_CARD = "305,233";
const CRUISE = "195,389";
const ROUTE4_CARD = "112,305";
const ROUTE5_CARD = "277,305";

function emit(outDir) {
  const dir = `${outDir}/dev-c`;
  const lines = ["viewport 390x844", "data autopilot=4"];
  const shot = (name) => {
    lines.push(`screenshot ${dir}/${name}.png`);
    lines.push(`data-dump ${dir}/${name}.json`);
  };
  const click = (xy) => {
    lines.push(`pointer down@${xy}`, `pointer up@${xy}`);
  };
  const advance = (n) => {
    for (let i = 0; i < n; i++) lines.push("advance 2");
  };
  for (let frame = 0; frame < ROUTE1_END; frame++) {
    if (KEYS[frame]) lines.push(...KEYS[frame]);
    if (TAPS[frame]) click(TAPS[frame]);
    lines.push("advance 2");
    if (frame === 29) shot("title");
    if (frame === 225) shot("sigil-idle");
    if (frame === 562) shot("sigil-casting");
    if (frame === 1400) shot("sigil-ready");
    if (frame === 2609) shot("results");
  }
  click(RESULTS_LEVELS);
  advance(90);

  // Route 2.
  click(ROUTE2_CARD);
  advance(4);
  click(CRUISE);
  advance(ROUTE_RUN);
  click(RESULTS_LEVELS);
  advance(90);

  // Route 3.
  click(ROUTE3_CARD);
  advance(4);
  click(CRUISE);
  advance(ROUTE_RUN);
  click(RESULTS_LEVELS);
  advance(90);

  // Route 4 (completing it unlocks route 5).
  click(ROUTE4_CARD);
  advance(4);
  click(CRUISE);
  advance(ROUTE_RUN);
  click(RESULTS_LEVELS);
  advance(90);

  shot("routes-unlocked");
  click(ROUTE4_CARD);
  advance(90);
  shot("route4-highwater");
  click(ROUTE5_CARD);
  advance(90);
  shot("route5-first-sun");
  lines.push("viewport 844x390");
  advance(8);
  shot("routes-landscape");
  lines.push("quit");
  console.log(lines.join("\n"));
}

function load(dir, name) {
  const path = join(dir, `${name}.json`);
  assert.ok(existsSync(path), `missing dump ${path}`);
  assert.ok(existsSync(join(dir, `${name}.png`)), `missing screenshot ${name}.png`);
  const dump = JSON.parse(readFileSync(path, "utf8"));
  return Object.fromEntries(dump.viewModel.properties.map(({ name: key, value }) => [key, value]));
}

function check(dir) {
  const title = load(dir, "title");
  const idle = load(dir, "sigil-idle");
  const casting = load(dir, "sigil-casting");
  const ready = load(dir, "sigil-ready");
  const results = load(dir, "results");
  const routes = load(dir, "routes-unlocked");
  const route4 = load(dir, "route4-highwater");
  const route5 = load(dir, "route5-first-sun");
  const landscape = load(dir, "routes-landscape");

  assert.equal(title.screen, "title");
  assert.equal(title.skyOk, 1);
  assert.equal(title.stalls, 0);

  assert.equal(idle.screen, "ride");
  assert.equal(idle.skyOk, 1);
  assert.equal(idle.stalls, 0);
  assert.ok(idle.sprintCharge < 0.5, "sigil-idle should be early in the charge");
  assert.ok(idle.artSigil > 0.9, "sigil art should be visible on the ride");
  const boilSum = (p) => p.artSigilBoil1 + p.artSigilBoil2 + p.artSigilBoil3;
  assert.equal(boilSum(idle), 1, "exactly one boiling ink-ring variant should show");
  assert.equal(boilSum(casting), 1, "boil should keep stepping while casting");
  assert.equal(boilSum(ready), 1, "boil should keep stepping while ready");

  assert.equal(casting.screen, "ride");
  assert.equal(casting.firstLightActive, 1);
  assert.ok(casting.artSigilActive > 0.3, "active sigil layer should be rising at the cast");
  assert.ok(casting.artSigilCore > 0.3, "sigil core should be lit at the cast");

  assert.equal(ready.screen, "ride");
  assert.equal(ready.firstLightReady, 1);
  assert.ok(ready.artSigilReady > 0.9, "READY sigil layer should be lit");
  assert.ok(ready.artSigil > 0.9);

  assert.equal(results.screen, "results");
  assert.equal(results.medals, 7);
  assert.equal(results.dawnGrade, 3);
  assert.ok(Math.abs(results.artMedal1SX - 1) < 0.01, "medallion spring should settle at 1");
  assert.ok(Math.abs(results.artMedal1Rot) < 1e-4, "medallion tilt should settle to 0");
  assert.ok(Math.abs(results.artMedal2Rot) < 1e-4);
  assert.ok(Math.abs(results.artMedal3Rot) < 1e-4);

  assert.equal(routes.screen, "routes");
  assert.equal(boilSum(routes), 0, "sigil boil rings should hide off the ride");
  assert.equal(routes.unlocked4, 1, "Highwater should be unlocked after route 3");
  assert.equal(routes.unlocked5, 1, "First Sun should be unlocked after route 4");
  assert.equal(routes.artCards2, 1, "route 4-5 card art layer should be visible");
  assert.equal(route4.screen, "routes");
  assert.equal(route4.routeId, 4);
  assert.equal(route4.artCard4, 1);
  assert.equal(route5.screen, "routes");
  assert.equal(route5.routeId, 5);
  assert.equal(route5.artCard5, 1);
  assert.equal(landscape.screen, "routes");
  assert.equal(landscape.routeId, 5);
  assert.equal(landscape.unlocked5, 1);
  assert.equal(landscape.artCards2, 1);

  console.log("Dev C evidence checks passed (title, sigil idle/casting/ready, results, unlocked route 4/5 cards, landscape).");
}

const [mode, dirArg, checkDir] = process.argv.slice(2);
if (mode === "--check") {
  check(checkDir ?? join("build/dev-c-capture", "dev-c"));
} else if (mode === "routes") {
  emit(dirArg ?? "build/dev-c-capture");
} else {
  console.error("usage: node tools/dev-c-capture.mjs routes [outDir]");
  console.error("       node tools/dev-c-capture.mjs --check routes <captureDir>");
  process.exit(2);
}
