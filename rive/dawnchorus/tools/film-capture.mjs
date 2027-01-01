// Rescue-trailer film capture producer for Dawn Chorus.
//
// Usage:
//   node tools/film-capture.mjs chain [framesDir] > commands.txt
//   node tools/film-capture.mjs recovery [framesDir] > commands.txt
//   rive . --seed=1 --commands --render-audio=film.wav < commands.txt
//
// `chain` is one continuous headless process: the route-1 master run with a
// screenshot on every film frame (title -> practice -> First Light ride ->
// results), then routes 2-5 navigated with real pointer input and each
// captured fully, so the edit can slice any beat. Unlock state is in-memory,
// so the chain must complete each route to open the next — exactly what
// autopilot=4 does. One `advance 2` per film frame keeps the render-audio
// wav frame-exact: film frame N is wav time N/30 seconds, continuous across
// the whole chain (including navigation).
//
// `recovery` is a separate autopilot=5 process capturing the relapse and
// recovery arc (frames 0-1599, duskRelapse peaks near f1000).
//
// Audio honesty: the wav carries what the scripts' audio processors render.
// Routes 4-5 play their backing through Audio.play, which --render-audio
// cannot record; their edit audio is reconstructed with
// tools/render-fallback-performance.mjs, as documented in the runbook.

// Wake/practice taps sit 60 frames later than the proof streams so the film
// holds three seconds of title hero before interaction. The route-1 run is
// correspondingly longer; results tap moves with it.
const TAP_SHIFT = 60;
const TAPS = { [30 + TAP_SHIFT]: "195,703", [45 + TAP_SHIFT]: "70,764", [60 + TAP_SHIFT]: "320,764", [2610 + TAP_SHIFT]: "319,677" };
const RESULTS_LEVELS = "316,681";
const ROUTE_CARDS = { 2: "195,233", 3: "305,233", 4: "112,305", 5: "277,305" };
const CRUISE = "195,389";
const ROUTE1_END = 2700 + TAP_SHIFT;
const ROUTE_RUN = 2700;
const NAV_SETTLE = 90;
const RECOVERY_END = 1600;
// Route-1 checkpoints mirror tools/proof-capture.mjs so the edit can find
// the exact wave / First Light / whale / finale frames from the dumps.
const R1_DUMPS = new Set([29, 225, 326, 562, 940, 1400, 2505, 2609]);

function emitChain(framesDir) {
  const lines = ["viewport 390x844", "data autopilot=4"];
  const click = (xy) => {
    lines.push(`pointer down@${xy}`, `pointer up@${xy}`);
  };
  const shot = (route, frame) => {
    lines.push(`screenshot ${framesDir}/r${route}/${String(frame).padStart(4, "0")}.png`);
  };
  const dump = (route, frame) => {
    lines.push(`data-dump ${framesDir}/r${route}/dump-${String(frame).padStart(4, "0")}.json`);
  };

  // Route 1 master: title, practice, full ride, results, routes epilogue.
  for (let frame = 0; frame < ROUTE1_END; frame++) {
    if (TAPS[frame]) click(TAPS[frame]);
    lines.push("advance 2");
    shot(1, frame);
    if (R1_DUMPS.has(frame) || frame % 150 === 0) dump(1, frame);
  }

  // Routes 2-5: select the card, pick cruise, capture the whole run.
  for (let route = 2; route <= 5; route++) {
    click(ROUTE_CARDS[route]);
    for (let i = 0; i < 4; i++) lines.push("advance 2");
    click(CRUISE);
    for (let frame = 0; frame < ROUTE_RUN; frame++) {
      lines.push("advance 2");
      shot(route, frame);
      if (frame % 150 === 0) dump(route, frame);
    }
    click(RESULTS_LEVELS);
    for (let i = 0; i < NAV_SETTLE; i++) lines.push("advance 2");
  }
  lines.push("quit");
  console.log(lines.join("\n"));
}

function emitRecovery(framesDir) {
  const lines = ["viewport 390x844", "data autopilot=5"];
  const click = (xy) => {
    lines.push(`pointer down@${xy}`, `pointer up@${xy}`);
  };
  for (let frame = 0; frame < RECOVERY_END; frame++) {
    if (TAPS[frame] && frame < 100) click(TAPS[frame]);
    lines.push("advance 2");
    lines.push(`screenshot ${framesDir}/rec/${String(frame).padStart(4, "0")}.png`);
    if (frame % 150 === 0 || [450, 600, 700, 1000, 1200, 1400].includes(frame)) {
      lines.push(`data-dump ${framesDir}/rec/dump-${String(frame).padStart(4, "0")}.json`);
    }
  }
  lines.push("quit");
  console.log(lines.join("\n"));
}

const mode = process.argv[2] ?? "chain";
const framesDir = process.argv[3] ?? "build/film/frames";
if (mode === "chain") {
  emitChain(framesDir);
} else if (mode === "recovery") {
  emitRecovery(framesDir);
} else {
  console.error("usage: film-capture.mjs chain|recovery [framesDir]");
  process.exit(2);
}
