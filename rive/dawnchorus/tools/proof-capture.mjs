// Dev E proof-frame and responsive capture harness for Dawn Chorus.
// Usage:
//   node tools/proof-capture.mjs <mode> [outDir] > commands.txt
//   node tools/proof-capture.mjs --check <mode> <captureDir>
// Modes: proof, recovery, clean, landscape, wide, perf.
// Run the command stream with:
//   rive . --seed=1 --commands < commands.txt
// The results screen fades in over 1.2 s; capture it at iteration 2609, not
// 2550, or the screenshot still shows the ride under the fade.
// See docs/handoffs/dawn-chorus-dev-e-runbook.md for the full recipe.

import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const TAPS = { 30: "195,703", 45: "70,764", 60: "320,764", 2610: "319,677" };
const KEYS = {
  30: ["key 32:down", "key 32:up"],
  45: ["key 65:down", "key 65:up"],
  60: ["key 75:down", "key 75:up"],
};
const PROOF_FRAMES = [29, 225, 326, 540, 562, 940, 1400, 2505, 2609];
const RECOVERY_FRAMES = [450, 600, 700, 940, 1000, 1200, 1400, 2609];
const CLEAN_FRAMES = [600, 700, 1000, 1200, 2609];
const RESPONSIVE_FRAMES = [29, 300, 1400, 2609];
const CLEAN_MODE = 4;
const RECOVERY_MODE = 5;

function tag(frame) {
  return String(frame).padStart(4, "0");
}

function emitPortrait(mode, outDir, frames, autopilot) {
  const lines = ["viewport 390x844", `data autopilot=${autopilot}`];
  const dir = `${outDir}/${mode}`;
  for (let frame = 0; frame < 2700; frame++) {
    const point = TAPS[frame];
    if (point) {
      lines.push(`pointer down@${point}`, `pointer up@${point}`);
    }
    lines.push("advance 2");
    if (frames.includes(frame)) {
      lines.push(`screenshot ${dir}/f${tag(frame)}.png`);
      lines.push(`data-dump ${dir}/f${tag(frame)}.json`);
    }
  }
  lines.push("quit");
  console.log(lines.join("\n"));
}

function emitResponsive(profile, width, height, outDir) {
  const lines = [`viewport ${width}x${height}`, `data autopilot=${CLEAN_MODE}`];
  const dir = `${outDir}/${profile}`;
  for (let frame = 0; frame < 2700; frame++) {
    if (KEYS[frame]) {
      for (const key of KEYS[frame]) lines.push(key);
    }
    lines.push("advance 2");
    if (RESPONSIVE_FRAMES.includes(frame)) {
      lines.push(`screenshot ${dir}/${profile}-f${tag(frame)}.png`);
      lines.push(`data-dump ${dir}/${profile}-f${tag(frame)}.json`);
    }
  }
  lines.push("quit");
  console.log(lines.join("\n"));
}

function emitPerf(outDir) {
  // Start the ride with real taps, settle mid-song, then measure 120 frames.
  const lines = ["viewport 390x844", `data autopilot=${CLEAN_MODE}`];
  for (let frame = 0; frame < 2400; frame++) {
    const point = TAPS[frame];
    if (point) {
      lines.push(`pointer down@${point}`, `pointer up@${point}`);
    }
    lines.push("advance 2");
  }
  lines.push(`data-dump ${outDir}/perf/before.json`);
  lines.push("measure ride-perf 120");
  lines.push(`data-dump ${outDir}/perf/after.json`);
  lines.push("quit");
  console.log(lines.join("\n"));
}

function dumpPath(dir, mode, frame) {
  const names = [];
  if (mode === "landscape" || mode === "wide") {
    names.push(join(dir, `${mode}-f${tag(frame)}.json`));
  }
  names.push(join(dir, `f${tag(frame)}.json`));
  for (const name of names) {
    if (existsSync(name)) {
      const dump = JSON.parse(readFileSync(name, "utf8"));
      return Object.fromEntries(dump.viewModel.properties.map(({ name, value }) => [name, value]));
    }
  }
  assert.fail(`missing dump for ${mode} f${frame} in ${dir}`);
}

function checkCommon(state, frame, mode) {
  assert.equal(state.skyOk, 1, `${mode}: sky not ready at f${frame}`);
  assert.equal(state.stalls, 0, `${mode}: audio stalled at f${frame}`);
}

function check(mode, dir) {
  if (mode === "proof") {
    const frames = Object.fromEntries(
      PROOF_FRAMES.map((frame) => [frame, dumpPath(dir, mode, frame)]),
    );
    for (const frame of PROOF_FRAMES) checkCommon(frames[frame], frame, mode);
    const { 29: title, 225: hit, 326: wave, 940: whale, 1400: mid, 2505: finale, 2609: results } = frames;
    assert.equal(title.screen, "title");
    assert.equal(hit.screen, "ride");
    assert.ok(hit.hitSeq >= 1, "f225 should be the first scored hit");
    assert.equal(wave.screen, "ride");
    assert.ok(wave.waveSeq >= 1 && wave.cleanPhrases >= 1, "f326 should be the first clean wave");
    // A succeeding clean wave replaces the initial 2x wave even while First
    // Light is active, so the cast check accepts either of the paired
    // samples (event timing drifts a few frames between hosts).
    const cast = [frames[540], frames[562]].find(s => s.firstLightActive === 1 && s.wavePower >= 2 && s.waveAt === s.firstLightAt);
    assert.ok(cast && cast.firstLightSeq >= 1, "expected a power-2 First Light cast at f540 or f562");
    assert.equal(cast.screen, "ride");
    assert.equal(whale.screen, "ride");
    assert.ok(whale.whaleWake > 0.2, "f940 should be the whale's answer");
    assert.equal(mid.screen, "ride");
    assert.ok(mid.worldWoken > 60, "f1400 should be mid-run transformed world");
    assert.ok(mid.dawnGrade >= 1, "f1400 should be at least DAWN");
    assert.equal(finale.screen, "ride");
    assert.ok(finale.finale > 0.5, "f2505 should be the finale ride");
    assert.equal(results.screen, "results");
    assert.equal(results.finale, 1);
    assert.equal(results.medals, 7);
    assert.equal(results.dawnGrade, 3);
    assert.ok(results.worldWoken > 90, "results should show FIRST LIGHT dawn");
    assert.ok(results.cleanPhrases >= 15, "results should show clean phrases");
    assert.equal(results.musiciansAwake, 2);
    assert.ok(results.accuracy > 0.95, "proof run should be near-perfect");
    console.log("Proof state checks passed (title, hit, wave, First Light, whale, mid-run, finale, results).");
    return;
  }
  if (mode === "recovery") {
    const frames = {};
    for (const frame of RECOVERY_FRAMES) {
      frames[frame] = dumpPath(dir, mode, frame);
      checkCommon(frames[frame], frame, mode);
    }
    assert.ok(Math.max(frames[940].duskRelapse, frames[1000].duskRelapse) >= 0.25, "expected dusk relapse at f940 or f1000");
    assert.ok(frames[1200].duskRelapse <= 0.05, "f1200 should have recovered out of dusk relapse");
    assert.equal(frames[2609].screen, "results");
    assert.ok(frames[2609].worldWoken > 50, "recovery run should still wake the morning");
    assert.ok(frames[2609].dawnGrade <= 2, "recovery run should not earn FIRST LIGHT");
    console.log("Recovery state checks passed (relapse peak, recovery, SUNRISE results).");
    return;
  }
  if (mode === "clean") {
    const frames = {};
    for (const frame of CLEAN_FRAMES) {
      frames[frame] = dumpPath(dir, mode, frame);
      checkCommon(frames[frame], frame, mode);
    }
    assert.equal(frames[600].screen, "ride");
    assert.equal(frames[2609].screen, "results");
    assert.equal(frames[2609].dawnGrade, 3);
    assert.equal(frames[2609].medals, 7);
    assert.ok(frames[2609].worldWoken > 90);
    console.log("Clean state checks passed (full FIRST LIGHT results).");
    return;
  }
  if (mode === "landscape" || mode === "wide") {
    const frames = {};
    for (const frame of RESPONSIVE_FRAMES) {
      frames[frame] = dumpPath(dir, mode, frame);
      checkCommon(frames[frame], frame, mode);
    }
    assert.equal(frames[29].screen, "title");
    assert.equal(frames[1400].screen, "ride");
    assert.equal(frames[2609].screen, "results");
    assert.equal(frames[2609].dawnGrade, 3);
    assert.equal(frames[2609].medals, 7);
    console.log(`${mode} state checks passed (keyboard start through results).`);
    return;
  }
  assert.fail(`unknown check mode: ${mode}`);
}

const [mode, dirArg, checkDir] = process.argv.slice(2);
const outDir = dirArg ?? "build/dev-e-capture";
if (mode === "--check") {
  const target = checkDir ?? join("build/dev-e-capture", dirArg ?? "proof");
  check(dirArg, target);
} else if (mode === "proof") {
  emitPortrait("proof", outDir, PROOF_FRAMES, CLEAN_MODE);
} else if (mode === "recovery") {
  emitPortrait("recovery", outDir, RECOVERY_FRAMES, RECOVERY_MODE);
} else if (mode === "clean") {
  emitPortrait("clean", outDir, CLEAN_FRAMES, CLEAN_MODE);
} else if (mode === "landscape") {
  emitResponsive("landscape", 844, 390, outDir);
} else if (mode === "wide") {
  emitResponsive("wide", 1600, 700, outDir);
} else if (mode === "perf") {
  emitPerf(outDir);
} else {
  console.error("usage: node tools/proof-capture.mjs <proof|recovery|clean|landscape|wide|perf> [outDir]");
  console.error("       node tools/proof-capture.mjs --check <mode> <captureDir>");
  process.exit(2);
}
