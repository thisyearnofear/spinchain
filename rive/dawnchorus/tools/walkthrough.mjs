// Walkthrough capture producer/checker for the submission review film.
// Usage: `node tools/walkthrough.mjs > build/film/commands.txt` emits the
// --commands stream; `node tools/walkthrough.mjs --check [dir]` validates
// the checkpoint dumps afterward. See
// docs/handoffs/lead-to-owner-submission-review.md for the full recipe.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";

const checkpoints = [29, 59, 659, 1199, 2089, 2459, 2609, 2699];

function emit() {
  console.log("viewport 390x844");
  console.log("data autopilot=4");
  // Real taps: wake at 30, practice left at 45, practice right at 60 — the
  // second practice stroke starts the count-in on the same frame the old
  // single wake tap did. The pad taps are the only way through practice.
  const taps = { 30: "195,703", 45: "70,764", 60: "320,764", 2610: "319,677" };
  for (let frame = 0; frame < 2700; frame++) {
    const point = taps[frame];
    if (point) {
      console.log(`pointer down@${point}`);
      console.log(`pointer up@${point}`);
    }
    console.log("advance 2");
    console.log(`screenshot build/film/frames/${String(frame).padStart(4, "0")}.png`);
    if (checkpoints.includes(frame)) {
      console.log(`data-dump build/film/f${frame}.json`);
    }
  }
  console.log("quit");
}

function check(dir) {
  const [title, practice, early, mid, rise, late, results, routes] = checkpoints.map((frame) => {
    const dump = JSON.parse(readFileSync(join(dir, `f${frame}.json`), "utf8"));
    const state = Object.fromEntries(dump.viewModel.properties.map(({ name, value }) => [name, value]));
    assert.equal(state.skyOk, 1, `sky not ready at ${frame}`);
    return state;
  });
  // f29: the wake tap has not landed yet — still the title.
  assert.equal(title.screen, "title");
  // f59: the first pad stroke landed (step 2 waiting on the right pad); the
  // count-in has not started and nothing was scored.
  assert.equal(practice.screen, "ride");
  assert.equal(practice.practiceStep, 2);
  assert.equal(practice.started, false);
  assert.equal(practice.score, 0);
  for (const s of [early, mid, rise, late]) {
    assert.equal(s.screen, "ride");
    assert.equal(s.clockState, 1, "capture must use the audio processor");
    assert.equal(s.stalls, 0);
  }
  assert.equal(early.awake1, 0);
  assert.equal(mid.whaleWake, 1);
  assert.ok(mid.finale === 0 && rise.finale > 0 && late.finale > rise.finale);
  assert.equal(results.screen, "results");
  assert.equal(results.stalls, 0, "audio stalled between the last note and results");
  assert.equal(results.medals, 7);
  assert.equal(results.finale, 1);
  assert.equal(routes.screen, "routes");
  assert.equal(routes.unlocked2, 1);
  console.log("State checks passed. Inspect the actual rider, whale and sunrise frames and listen before release.");
}

if (process.argv[2] === "--check") {
  check(process.argv[3] ?? "build/film");
} else {
  emit();
}
