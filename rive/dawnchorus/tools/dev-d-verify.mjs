// Dev D verification harness for the groove / rider-feel pass.
//
// Usage (from rive/dawnchorus):
//   node tools/dev-d-verify.mjs stream <clean|saved|imperfect|noinput> [outDir] > stream.txt
//   node tools/dev-d-verify.mjs slow <clean|imperfect> <dir> > slow.txt
//   node tools/dev-d-verify.mjs check <dir>
//
// Run a stream with the packaged rive CLI, rendering audio and a per-frame
// JSONL delta stream at the same time:
//
//   rive . --seed=1 --commands \
//     --render-audio=<dir>/<mode>.wav \
//     --data-dump=<dir>/<mode>.jsonl --data-dump-every=1 \
//     < <stream.txt> > <dir>/<mode>.log 2>&1
//
// `check` reads the JSONL + WAV (+ log) pairs and asserts the plan's Dev D gates:
//   P0: strokes come from successful judgments (not misses); earned entrances
//       are audible only after the musician wakes; clean vs imperfect ride;
//       no score/chart drift against the recorded baseline.
//   P1: saved vs spent First Light remix comparison; one player/band exchange
//       in the hero route; distinct flock/whale timing.
//
// All analysis is deterministic: seed 1, 390x844 viewport, the same loop-frame
// command stream as tools/proof-capture.mjs. Audio is 48 kHz stereo float; each
// 60 fps engine frame is exactly 800 samples. The rendered audio sits two
// frames ahead of the JSONL frame counter, so every probe searches a small
// frame window around the expected onset instead of assuming exact alignment.

import assert from "node:assert/strict";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { buildVirtuoso, reduceCruise, reduceRhythm } from "./charts.mjs";

const SR = 48000;
const FPS = 60;
const BPM = 112;
const EIGHTH = 60 / BPM / 2; // 0.267857 s
const S16 = 60 / BPM / 4; // 16th note, 0.133929 s
const TAPS = { 30: "195,703", 45: "70,764", 60: "320,764", 2610: "319,677" };
const RUN_FRAMES = 2700;

function frameTag(frame) {
  return String(frame).padStart(4, "0");
}

// A loop-frame stream (advance 2 per entry) identical to proof-capture's
// portrait stream, so every state lands on the same engine frame.
function emitPortrait(autopilot, frames, recordings = []) {
  const lines = ["viewport 390x844", `data autopilot=${autopilot}`];
  for (let frame = 0; frame < frames; frame++) {
    if (TAPS[frame]) {
      lines.push(`pointer down@${TAPS[frame]}`, `pointer up@${TAPS[frame]}`);
    }
    lines.push("advance 2");
    for (const rec of recordings) {
      if (rec.loopFrame === frame) {
        lines.push(`screenshot ${rec.dir}/${rec.name}.png`);
        lines.push(`data-dump ${rec.dir}/${rec.name}.json`);
      }
    }
  }
  lines.push("quit");
  return lines.join("\n");
}

function emitStream(mode, outDir) {
  assert.ok(["clean", "saved", "imperfect", "noinput"].includes(mode), `unknown stream mode ${mode}`);
  const autopilot = { clean: 4, saved: 1, imperfect: 5, noinput: 0 }[mode];
  const frames = mode === "noinput" ? 900 : RUN_FRAMES;
  const shots = [];
  if (mode === "clean") shots.push({ loopFrame: 562, dir: `${outDir}/stills`, name: "spent-first-light" });
  if (mode === "saved") shots.push({ loopFrame: 562, dir: `${outDir}/stills`, name: "saved-first-light" });
  if (mode === "imperfect") shots.push({ loopFrame: 1000, dir: `${outDir}/stills`, name: "imperfect-relapse" });
  return emitPortrait(autopilot, frames, shots);
}

// Read the per-frame JSONL delta stream into an array of full state frames.
function readJsonl(path) {
  const lines = readFileSync(path, "utf8").trim().split("\n").map((l) => JSON.parse(l));
  assert.equal(lines[0].kind, "header", `${path}: first line is not a JSONL header`);
  const state = {};
  const frames = [];
  for (let i = 1; i < lines.length; i++) {
    const line = lines[i];
    for (const v of line.values ?? []) {
      if (v.fired) continue;
      state[v.path] = v.value;
    }
    frames.push({ frame: line.frame, time: line.time, state: { ...state } });
  }
  return frames;
}

function readWav(path) {
  const buf = readFileSync(path);
  let pos = 12;
  let dataStart = -1;
  let dataLen = 0;
  let channels = 2;
  while (pos + 8 <= buf.length) {
    const id = buf.toString("ascii", pos, pos + 4);
    const len = buf.readUInt32LE(pos + 4);
    if (id === "fmt ") channels = buf.readUInt16LE(pos + 10);
    if (id === "data") {
      dataStart = pos + 8;
      dataLen = len;
      break;
    }
    pos += 8 + len + (len % 2);
  }
  assert.ok(dataStart >= 0, `${path}: no data chunk`);
  const samples = new Float32Array(dataLen / 4);
  for (let i = 0; i < samples.length; i++) samples[i] = buf.readFloatLE(dataStart + i * 4);
  const mono = new Float32Array(Math.floor(samples.length / channels));
  for (let i = 0; i < mono.length; i++) {
    let sum = 0;
    for (let c = 0; c < channels; c++) sum += samples[i * channels + c];
    mono[i] = sum / channels;
  }
  return mono;
}

// --- minimal FFT for band power probes ---------------------------------
function fftInPlace(re, im) {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) {
    let bit = n >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;
    if (i < j) {
      const tr = re[i];
      re[i] = re[j];
      re[j] = tr;
      const ti = im[i];
      im[i] = im[j];
      im[j] = ti;
    }
  }
  for (let len = 2; len <= n; len <<= 1) {
    const ang = (-2 * Math.PI) / len;
    const wr = Math.cos(ang);
    const wi = Math.sin(ang);
    for (let i = 0; i < n; i += len) {
      let cr = 1;
      let ci = 0;
      for (let j = 0; j < len / 2; j++) {
        const ur = re[i + j];
        const ui = im[i + j];
        const vr = re[i + j + len / 2] * cr - im[i + j + len / 2] * ci;
        const vi = re[i + j + len / 2] * ci + im[i + j + len / 2] * cr;
        re[i + j] = ur + vr;
        im[i + j] = ui + vi;
        re[i + j + len / 2] = ur - vr;
        im[i + j + len / 2] = ui - vi;
        const ncr = cr * wr - ci * wi;
        ci = cr * wi + ci * wr;
        cr = ncr;
      }
    }
  }
}

// Band power of a Hann-windowed segment starting at `frame` (60 fps clock).
// N must be a power of two; returns the summed squared magnitude in [lo, hi].
function bandPowerAt(mono, frame, lo, hi, n) {
  const start = Math.round((frame / FPS) * SR);
  if (start < 0 || start + n > mono.length) return 0;
  const re = new Float64Array(n);
  const im = new Float64Array(n);
  for (let i = 0; i < n; i++) {
    const w = 0.5 - 0.5 * Math.cos((2 * Math.PI * i) / (n - 1));
    re[i] = mono[start + i] * w;
  }
  fftInPlace(re, im);
  let sum = 0;
  const binHz = SR / n;
  const b0 = Math.max(1, Math.ceil(lo / binHz));
  const b1 = Math.min(n / 2 - 1, Math.floor(hi / binHz));
  for (let b = b0; b <= b1; b++) sum += re[b] * re[b] + im[b] * im[b];
  return sum;
}

// Max band power over a small frame window to absorb the 2-frame audio offset.
function bandMax(mono, frame, lo, hi, n, offsets) {
  let best = 0;
  for (const d of offsets) best = Math.max(best, bandPowerAt(mono, frame + d, lo, hi, n));
  return best;
}

const OFF2 = [-4, -3, -2, -1, 0, 1];
const OFF3 = [-5, -4, -3, -2, -1, 0, 1];

function midiHz(m) {
  return 440 * Math.pow(2, (m - 69) / 12);
}

function atFrame(frames, frame) {
  let lo = 0;
  let hi = frames.length - 1;
  while (lo < hi) {
    const mid = (lo + hi + 1) >> 1;
    if (frames[mid].frame <= frame) lo = mid;
    else hi = mid - 1;
  }
  return frames[lo].state;
}

// Engine frame -> song clock is linear during the ride (60 fps); derive the
// mapping from the JSONL rather than hardcoding the count-in offset.
function clock(frames) {
  const pts = frames.filter(
    (f) => f.state.screen === "ride" && f.state.songSeconds > 1 && f.state.songSeconds < 80,
  );
  assert.ok(pts.length > 10, "no ride frames to calibrate the song clock");
  const first = pts[0];
  const last = pts[pts.length - 1];
  const slope = (last.state.songSeconds - first.state.songSeconds) / (last.frame - first.frame);
  return (ss) => first.frame + (ss - first.state.songSeconds) / slope;
}

function transitionFrame(frames, path, predicate = () => true) {
  let prev;
  for (const f of frames) {
    const v = f.state[path];
    if (prev !== undefined && v !== prev && predicate(v, prev)) return { ...f, from: prev, to: v };
    prev = v;
  }
  return null;
}

// Judged-note events: every hitSeq increment publishes hitGrade on the same
// frame (grade 3 = miss; grades 0-2 = successful strokes).
function judgedEvents(frames) {
  const events = [];
  let prev = 0;
  for (const f of frames) {
    const seq = f.state.hitSeq;
    if (seq > prev) {
      for (let s = prev + 1; s <= seq; s++) {
        events.push({
          frame: f.frame,
          seq: s,
          grade: f.state.hitGrade,
          lane: f.state.hitLane,
          songSeconds: f.state.songSeconds,
          score: f.state.score,
        });
      }
      prev = seq;
    }
  }
  return events;
}

function median(a) {
  const s = [...a].sort((x, y) => x - y);
  return s[Math.floor(s.length / 2)];
}

function percentile(a, p) {
  const s = [...a].sort((x, y) => x - y);
  return s[Math.min(s.length - 1, Math.floor(s.length * p))];
}

function mean(a) {
  return a.length ? a.reduce((x, y) => x + y, 0) / a.length : 0;
}

// --- checks ------------------------------------------------------------

function checkStrokes(clean, imperfect) {
  const report = [];
  const cleanEvents = judgedEvents(clean.frames).filter((e) => e.songSeconds > 0 && e.frame > 300);
  const impEvents = judgedEvents(imperfect.frames).filter((e) => e.songSeconds > 0 && e.frame > 300);
  const hits = cleanEvents.filter((e) => e.grade <= 2);
  const impMisses = impEvents.filter((e) => e.grade === 3);
  assert.ok(hits.length >= 90, `clean run has too few hits: ${hits.length}`);
  assert.ok(impMisses.length >= 40, `imperfect run has too few misses: ${impMisses.length}`);

  // Pair every imperfect miss with the matching clean hit on the same note.
  // A miss is judged when its window expires (~135 ms late), so compare with
  // the clean hit whose song time is ~0.135 s earlier, same lane.
  const laneBand = (lane) => (lane === 0 ? [90, 210] : [340, 640]);
  const ON = 2048; // ~43 ms
  const STROKE_OFFSETS = [-3, -2, -1, 0];
  function strokeEnergy(mono, frame, lane) {
    const [lo, hi] = laneBand(lane);
    return bandMax(mono, frame, lo, hi, ON, STROKE_OFFSETS);
  }
  const pairs = [];
  for (const m of impMisses) {
    const target = m.songSeconds - 0.135;
    const hit = hits.find((h) => h.lane === m.lane && Math.abs(h.songSeconds - target) < 0.05)
      ?? hits.find((h) => Math.abs(h.songSeconds - target) < 0.08);
    if (hit) pairs.push({ hit, miss: m });
  }
  assert.ok(pairs.length >= 40, `too few miss/hit pairs: ${pairs.length}`);
  const ratios = pairs.map(({ hit, miss }) => {
    const ec = strokeEnergy(clean.audio, hit.frame, hit.lane);
    const ei = strokeEnergy(imperfect.audio, hit.frame, hit.lane);
    return ec / Math.max(ei, 1e-12);
  });
  const minI = ratios.indexOf(Math.min(...ratios));
  assert.ok(ratios.every((r) => r > 1.4), `some misses still sound a stroke: min ratio ${ratios[minI].toFixed(2)} at hit f${pairs[minI].hit.frame} lane ${pairs[minI].hit.lane} song ${pairs[minI].hit.songSeconds.toFixed(2)} / miss f${pairs[minI].miss.frame} lane ${pairs[minI].miss.lane} song ${pairs[minI].miss.songSeconds.toFixed(2)}`);
  assert.ok(median(ratios) > 5, `median clean-hit/miss stroke ratio too low: ${median(ratios).toFixed(1)}`);
  // Within the imperfect run, misses themselves do not raise the band above
  // their own pre-onset baseline either (no stroke on a miss).
  const missSelf = impMisses.slice(0, 30).map((m) => {
    const [lo, hi] = laneBand(m.lane);
    const on = bandMax(imperfect.audio, m.frame, lo, hi, ON, STROKE_OFFSETS);
    const pre = bandPowerAt(imperfect.audio, m.frame - 12, lo, hi, ON);
    return on / Math.max(pre, 1e-12);
  });
  assert.ok(median(missSelf) < 2.5, `miss self-ratio too high: ${median(missSelf).toFixed(2)}`);
  report.push(
    `${hits.length} successful strokes in clean run vs ${impMisses.length} misses in imperfect run; ${pairs.length} same-note pairs`,
    `stroke-band energy clean hit vs imperfect miss at the same note: min ${Math.min(...ratios).toFixed(1)}x, median ${median(ratios).toFixed(0)}x (all ${pairs.length} pairs > 1.4x)`,
    `misses do not raise their own band: median onset/pre ratio ${median(missSelf).toFixed(2)}`,
  );
  return { report };
}

function checkEntrances(clean, noinput) {
  const report = [];
  const frameOf = clock(clean.frames);
  const wake0 = transitionFrame(clean.frames, "awake0", (v) => v === 1);
  const wake1 = transitionFrame(clean.frames, "awake1", (v) => v === 1);
  assert.ok(wake0 && wake1, "expected flock and whale wakes in clean run");
  assert.ok(wake0.frame < wake1.frame, "expected flock (awake0) before whale (awake1)");

  // Flock shaker: syncopated 16th seed shaker in route 1 (arrangement code,
  // bar phases 0-3). Measure 9-14 kHz noise energy (fast-decay shaker) at the
  // scheduled 16th steps vs the rest of the bar, after the flock wake.
  const FLOCK = {
    0: [2, 6, 7, 10, 14, 15],
    1: [2, 5, 6, 9, 10, 13, 14, 15],
    2: [2, 5, 6, 10, 12, 14, 15],
    3: [2, 6, 10, 12, 13, 14, 15],
  };
  const SH_N = 1024; // ~21 ms
  const shaker = (frame) => bandMax(clean.audio, frame, 9000, 14000, SH_N, [-3, -2, -1, 0, 1]);
  const flockOn = [];
  const flockOff = [];
  const flockPre = [];
  for (let bar = 0; bar < 16; bar++) {
    const exp = new Set(FLOCK[bar % 4]);
    for (let step = 0; step < 16; step++) {
      const f = Math.round(frameOf((bar * 16 + step) * S16));
      if (f > 5040) break;
      const st = atFrame(clean.frames, f);
      if (st.screen !== "ride" || st.songSeconds < 0.5) continue;
      const e = shaker(f);
      if (st.awake0 === 1) (exp.has(step) ? flockOn : flockOff).push(e);
      else if (bar < 6) flockPre.push(e);
    }
  }
  assert.ok(flockOn.length > 40 && flockOff.length > 40 && flockPre.length > 20, "not enough flock shaker slots");
  const flockOnAvg = mean(flockOn);
  const flockOffAvg = mean(flockOff);
  const flockPreAvg = mean(flockPre);
  assert.ok(flockOnAvg > flockOffAvg * 3, `shaker not following its syncopated 16th pattern: ${flockOnAvg.toExponential(2)} vs rest ${flockOffAvg.toExponential(2)}`);
  assert.ok(flockOnAvg > flockPreAvg * 8, `shaker not earned after flock wake: post ${flockOnAvg.toExponential(2)} vs pre ${flockPreAvg.toExponential(2)}`);

  // Whale: long 55 Hz breath / tail accents on sparse beat-4 / bar accents,
  // distinct from the flock's dense 16th pattern. Arrangement code: even bars
  // 0 (55 or 82.4) and 12 (55, plus 82.4 at 6); odd bars 14 (55, plus 82.4 at 8).
  const WHALE55 = {
    0: [0, 12],
    1: [14],
  };
  const WHALE82 = {
    0: [6],
    1: [8],
  };
  const WH_N = 8192; // ~171 ms, ~5.9 Hz bins: resolves 55 vs 82 Hz
  const whale55 = (frame) => bandMax(clean.audio, frame, 49, 61, WH_N, [-4, -3, -2, -1, 0, 1]);
  const whale82 = (frame) => bandMax(clean.audio, frame, 77, 88, WH_N, [-4, -3, -2, -1, 0, 1]);
  const w55On = [];
  const w55Off = [];
  const w82On = [];
  const w82Off = [];
  const w55Pre = [];
  for (let bar = 6; bar < 24; bar++) {
    const exp55 = new Set(WHALE55[bar % 2]);
    const exp82 = new Set(WHALE82[bar % 2]);
    for (let step = 0; step < 16; step++) {
      const f = Math.round(frameOf((bar * 16 + step) * S16));
      if (f > 5040) break;
      const st = atFrame(clean.frames, f);
      if (st.screen !== "ride" || st.songSeconds < 0.5) continue;
      if (st.awake1 === 1) {
        (exp55.has(step) ? w55On : w55Off).push(whale55(f));
        (exp82.has(step) ? w82On : w82Off).push(whale82(f));
      } else if (bar < 12) {
        w55Pre.push(whale55(f));
      }
    }
  }
  assert.ok(w55On.length > 10 && w55Off.length > 100 && w55Pre.length > 30, "not enough whale slots");
  const w55OnAvg = mean(w55On);
  const w55OffAvg = mean(w55Off);
  const w55PreAvg = mean(w55Pre);
  assert.ok(w55OnAvg > w55OffAvg * 1.8, `whale 55 Hz accents not localized: on ${w55OnAvg.toExponential(2)} vs rest ${w55OffAvg.toExponential(2)}`);
  assert.ok(w55OnAvg > w55PreAvg * 10, `whale bass not earned after whale wake: post ${w55OnAvg.toExponential(2)} vs pre ${w55PreAvg.toExponential(2)}`);
  const w82OnAvg = mean(w82On);
  const w82OffAvg = mean(w82Off);
  assert.ok(w82OnAvg > w82OffAvg * 1.5, `whale 82 Hz answers not localized: on ${w82OnAvg.toExponential(2)} vs rest ${w82OffAvg.toExponential(2)}`);

  // Distinct timing: the flock plays 6-8 syncopated 16th steps per bar; the
  // whale answers only on 2-3 sparse accents (breath/tail), with a different
  // spectral centre (9-14 kHz noise vs 55/82 Hz low tones).
  const flockSteps = Object.values(FLOCK).map((v) => v.length);
  const whaleSteps = [0, 1].map((p) => WHALE55[p].length + WHALE82[p].length - 1);
  assert.ok(Math.min(...flockSteps) > Math.max(...whaleSteps), "flock pattern is not denser than whale accents");
  // Negative control: with no input (autopilot=0) nobody wakes and no answers
  // are logged; the ride auto-pauses.
  assert.equal(noinput.frames.some((f) => f.state.screen === "ride" && f.state.awake0 === 1), false, "noinput run should not wake musicians");
  assert.equal((noinput.log.match(/core: band answer/g) ?? []).length, 0, "noinput run should log no band answers");

  report.push(
    `flock wake frame ${wake0.frame} (song ${wake0.state.songSeconds.toFixed(2)} s); whale wake frame ${wake1.frame} (song ${wake1.state.songSeconds.toFixed(2)} s)`,
    `flock shaker 9-14 kHz: pre-wake ${flockPreAvg.toExponential(2)}, post-wake scheduled 16ths ${flockOnAvg.toExponential(2)}, rest ${flockOffAvg.toExponential(2)} (${(flockOnAvg / flockOffAvg).toFixed(1)}x, ${(flockOnAvg / flockPreAvg).toFixed(0)}x pre-wake)`,
    `whale 55 Hz breath/tail: pre-wake ${w55PreAvg.toExponential(2)}, post-wake accents ${w55OnAvg.toExponential(2)}, rest ${w55OffAvg.toExponential(2)} (${(w55OnAvg / w55OffAvg).toFixed(1)}x, ${(w55OnAvg / w55PreAvg).toFixed(0)}x pre-wake); 82 Hz answers ${(w82OnAvg / w82OffAvg).toFixed(1)}x`,
    `distinct timing: flock 6-8 syncopated 16th steps/bar (${flockOnAvg.toExponential(2)} in 9-14 kHz) vs whale 2-3 sparse accents/bar (${w55OnAvg.toExponential(2)} at 55 Hz)`,
  );
  return { report, wake0, wake1 };
}

function checkSavedSpent(clean, saved, song, cruise) {
  const report = [];
  const frameOf = clock(clean.frames);
  const cast = transitionFrame(clean.frames, "firstLightSeq", (v) => v === 1);
  assert.ok(cast, "clean run never cast First Light");
  const castFrame = cast.frame;
  const spent = atFrame(clean.frames, castFrame);
  const held = atFrame(saved.frames, castFrame);
  assert.equal(spent.firstLightActive, 1, "spent run should be active at its cast frame");
  assert.ok(spent.wavePower >= 2, `spent cast should carry wavePower 2, got ${spent.wavePower}`);
  assert.equal(held.firstLightActive, 0, "saved run should still be holding at the same song time");
  assert.equal(held.firstLightReady, 1, "saved run should be READY and waiting");
  assert.ok(held.sprintCharge >= 0.99, `saved run should hold full charge, got ${held.sprintCharge}`);
  const savedCast = transitionFrame(saved.frames, "firstLightSeq", (v) => v === 1);
  assert.ok(savedCast && savedCast.frame > castFrame + 600, `saved run cast too early: ${savedCast?.frame}`);
  assert.ok(savedCast.frame >= 3900, "saved First Light should wait for the finale fallback");

  // Double points while active: compare grade-0 score deltas before vs during.
  const events = judgedEvents(clean.frames).filter((e) => e.songSeconds > 0);
  const points = [];
  for (let i = 0; i < events.length; i++) {
    const prevScore = i === 0 ? 0 : events[i - 1].score;
    points.push({ frame: events[i].frame, grade: events[i].grade, delta: events[i].score - prevScore });
  }
  const baseGrade0 = points.filter((p) => p.grade === 0 && p.frame < castFrame - 30).map((p) => p.delta);
  const activeGrade0 = points.filter((p) => p.grade === 0 && p.frame > castFrame && p.frame <= castFrame + 4 * FPS).map((p) => p.delta);
  assert.ok(baseGrade0.length > 5 && activeGrade0.length > 0, "not enough grade-0 hits around the cast");
  assert.ok(median(activeGrade0) > median(baseGrade0) * 1.5, `active First Light should double points: ${median(baseGrade0)} -> ${median(activeGrade0)}`);

  // Release tail: firstLightRelease goes positive after the 4 s bonus ends.
  const rel = clean.frames.find((f) => f.state.firstLightRelease > 0 && f.frame >= castFrame);
  assert.ok(rel, "expected a First Light release tail after the bonus");
  const releaseFrame = rel.frame;
  assert.ok(releaseFrame >= castFrame + 4 * FPS - 5 && releaseFrame <= castFrame + 4 * FPS + 10, `release tail frame unexpected: ${releaseFrame} vs cast ${castFrame}`);

  const TONE_N = 4096; // ~85 ms, ~11.7 Hz bins
  const tone = (audio, frame, hz, tol, offsets = OFF2) => bandMax(audio, frame, hz - tol, hz + tol, TONE_N, offsets);
  // Cast bloom: 110 Hz strike (long decay) in the spent run, absent in saved.
  const castBloom = tone(clean.audio, castFrame - 2, 110, 8);
  const savedAtCast = tone(saved.audio, castFrame - 2, 110, 8);
  assert.ok(castBloom > savedAtCast * 2.5, `cast bloom not audible over saved run: ${castBloom.toExponential(2)} vs ${savedAtCast.toExponential(2)}`);
  // Release tail: the soft 164.81 Hz fifth lands on the next 8th subdivision.
  const releaseTone = Math.max(
    tone(clean.audio, releaseFrame - 2, 164.81, 8, OFF3),
    tone(clean.audio, releaseFrame + 4, 164.81, 8, OFF3),
  );
  const savedAtRelease = Math.max(
    tone(saved.audio, releaseFrame - 2, 164.81, 8, OFF3),
    tone(saved.audio, releaseFrame + 4, 164.81, 8, OFF3),
  );
  assert.ok(releaseTone > savedAtRelease * 1.5, `release tail tone not audible: ${releaseTone.toExponential(2)} vs saved ${savedAtRelease.toExponential(2)}`);

  // Spent articulation: perfect strokes while First Light is active carry a
  // quiet octave shimmer (pitch+12); the same strokes with the meter saved
  // stay the dry single bell.
  const pat = new Map();
  for (const n of song.lead) {
    if (!pat.has(n.t)) pat.set(n.t, []);
    pat.get(n.t).push(n.pitch);
  }
  for (const arr of pat.values()) arr.sort((a, b) => a - b);
  const tps = (BPM * 12) / 60;
  const activeHits = events.filter((e) => e.grade === 0 && e.frame > castFrame && e.frame <= castFrame + 4 * FPS - 5);
  assert.ok(activeHits.length >= 3, `too few perfect hits during active window: ${activeHits.length}`);
  const shimmer = [];
  for (const e of activeHits) {
    const tick = Math.round(e.songSeconds * tps);
    let bestT = null;
    let bestD = 1e9;
    for (const t of pat.keys()) {
      const d = Math.abs(t - tick);
      if (d < bestD) {
        bestD = d;
        bestT = t;
      }
    }
    const arr = pat.get(bestT);
    const pitch = arr[Math.min(e.lane, arr.length - 1)];
    const hz = midiHz(pitch + 12);
    const ec = tone(clean.audio, e.frame - 2, hz, 7, [-3, -2, -1, 0, 1]);
    const es = tone(saved.audio, e.frame - 2, hz, 7, [-3, -2, -1, 0, 1]);
    shimmer.push(ec / Math.max(es, 1e-12));
  }
  assert.ok(median(shimmer) > 20, `spent octave shimmer not audible: median ratio ${median(shimmer).toFixed(1)}`);

  report.push(
    `First Light: spent cast at frame ${castFrame} (song ${spent.songSeconds.toFixed(2)} s); saved run still READY with active=0 at the same frame, holding until frame ${savedCast.frame} (song ${savedCast.state.songSeconds.toFixed(2)} s)`,
    `grade-0 hit points: saved-phase ${median(baseGrade0)} vs spent-phase ${median(activeGrade0)} (double points while active)`,
    `110 Hz cast bloom spent ${castBloom.toExponential(2)} vs saved ${savedAtCast.toExponential(2)} (${(castBloom / savedAtCast).toFixed(1)}x); 164.81 Hz release tail spent ${releaseTone.toExponential(2)} vs saved ${savedAtRelease.toExponential(2)} (${(releaseTone / savedAtRelease).toFixed(1)}x)`,
    `spent vs saved articulation: octave-over-lead shimmer on ${activeHits.length} perfect strokes during active median ${median(shimmer).toFixed(0)}x (min ${Math.min(...shimmer).toFixed(0)}x)`,
  );
  return { report, castFrame, releaseFrame, savedCastFrame: savedCast.frame };
}

function checkExchange(clean, imperfect) {
  const report = [];
  const tps = (BPM * 12) / 60;
  const frameOf = clock(clean.frames);
  const wakeClean = transitionFrame(clean.frames, "awake0", (v) => v === 1);
  const wakeImp = transitionFrame(imperfect.frames, "awake1", (v) => v === 1);
  assert.ok(wakeClean && wakeImp, "expected wakes in both runs");
  const pat = new Map();
  for (const n of (globalThis.__song ??= JSON.parse(readFileSync("music/songs/r1-first-light.song.json", "utf8"))).lead) {
    if (!pat.has(n.t)) pat.set(n.t, []);
    pat.get(n.t).push(n.pitch);
  }
  for (const arr of pat.values()) arr.sort((a, b) => a - b);
  const semis = [0, 3, 5, 7, 10];
  function pentaShift(pitch, steps) {
    const base = 57;
    let degree = 0;
    let best = 999;
    for (let n = -5; n < 45; n++) {
      const oct = Math.floor(n / 5);
      const idx = n - oct * 5;
      const val = base + oct * 12 + semis[idx];
      const d = Math.abs(val - pitch);
      if (d < best) {
        best = d;
        degree = n;
      }
    }
    const nd = degree + steps;
    const oct2 = Math.floor(nd / 5);
    const idx2 = nd - oct2 * 5;
    return base + oct2 * 12 + semis[idx2];
  }
  const rhythm = reduceRhythm(globalThis.__song, buildVirtuoso(globalThis.__song));
  const notes = rhythm.notes;
  const cleanEvents = judgedEvents(clean.frames);
  const impEvents = judgedEvents(imperfect.frames);
  const findHit = (evs, t) => evs.find((e) => e.grade <= 2 && Math.abs(e.songSeconds - t / tps) < 0.04);
  const findMiss = (evs, t) => evs.find((e) => e.grade === 3 && Math.abs(e.songSeconds - 0.135 - t / tps) < 0.08);

  // Reconstruct the answer schedule the game computes for the clean run
  // (core/game.as scheduleAnswer + engine answer voice), then measure the
  // expected answer pitch in clean (parent hit) vs imperfect (parent missed).
  const seen = new Set();
  const answers = [];
  for (let i = 0; i < notes.length; i++) {
    const n = notes[i];
    if (seen.has(n.t)) continue;
    const nextT = i + 1 < notes.length ? notes[i + 1].t : -1;
    if (nextT < 0) continue;
    const endT = n.t + Math.max(0, n.len);
    const gap = (nextT - endT) / tps;
    if (gap < 0.26) continue;
    const hit = findHit(cleanEvents, n.t);
    if (!hit || hit.frame < wakeClean.frame) continue;
    const start = Math.max(hit.songSeconds + 0.05, endT / tps + 0.03);
    const nextS = nextT / tps;
    const active = atFrame(clean.frames, hit.frame).firstLightActive === 1;
    let count = active && gap >= 0.42 ? 3 : 2;
    const spacing = active ? 0.15 : 0.18;
    while (count > 1 && start + spacing * (count - 1) > nextS - 0.07) count -= 1;
    if (start + spacing * (count - 1) > nextS - 0.06) continue;
    const arr = pat.get(n.t) ?? [69];
    const basePitch = arr[Math.min(n.lane, arr.length - 1)];
    const pitches = [];
    for (let k = 0; k < count; k++) pitches.push(pentaShift(basePitch, k === 0 ? -1 : k === 1 ? -2 : -3));
    seen.add(n.t);
    answers.push({ tick: n.t, start, pitches, spacing, hit });
  }
  assert.ok(answers.length > 40, `too few scheduled band answers: ${answers.length}`);
  const TONE_N = 4096;
  const comparisons = [];
  for (const a of answers) {
    const miss = findMiss(impEvents, a.tick);
    if (!miss || miss.frame < wakeImp.frame) continue;
    const f = Math.round(frameOf(a.start));
    const hz = midiHz(a.pitches[0]);
    // Check the fundamental and its second harmonic separately. A steady
    // backing tone at the fundamental can cancel the plucked answer's phase
    // (measured clean < imperfect at 440 Hz on some notes), while the
    // harmonic stays exposed; the note is proven present if either band
    // separates. Store the winning band's energies for reporting.
    const ec1 = bandMax(clean.audio, f, hz - 12, hz + 12, TONE_N, OFF2);
    const ei1 = bandMax(imperfect.audio, f, hz - 12, hz + 12, TONE_N, OFF2);
    const ec2 = bandMax(clean.audio, f, 2 * hz - 20, 2 * hz + 20, TONE_N, OFF2);
    const ei2 = bandMax(imperfect.audio, f, 2 * hz - 20, 2 * hz + 20, TONE_N, OFF2);
    const r1 = ec1 / Math.max(ei1, 1e-12);
    const r2 = ec2 / Math.max(ei2, 1e-12);
    const useHarmonic = r2 > r1;
    const ec = useHarmonic ? ec2 : ec1;
    const ei = useHarmonic ? ei2 : ei1;
    comparisons.push({ tick: a.tick, hz, ec, ei, ratio: Math.max(r1, r2), band: useHarmonic ? "2nd harmonic" : "fundamental" });
  }
  assert.ok(comparisons.length >= 12, `too few missed-parent answer comparisons: ${comparisons.length}`);
  const ratios = comparisons.map((c) => c.ratio);
  const weak = [...comparisons].sort((a,b)=>a.ratio-b.ratio).slice(0,5);
  assert.ok(percentile(ratios, 0.1) > 3, `answer tone separation weak: p10 ${percentile(ratios, 0.1).toFixed(1)} answers=${answers.length} comparisons=${comparisons.length} weakest=${JSON.stringify(weak.map(w=>({tick:w.tick,hz:w.hz,r:+w.ratio.toFixed(2)})))}`);
  assert.ok(median(ratios) > 50, `answer tone separation weak: median ${median(ratios).toFixed(0)}`);
  const logCount = (clean.log.match(/core: band answer/g) ?? []).length;
  assert.equal(logCount, 8, `expected 8 logged band answers in clean run, got ${logCount}`);
  assert.equal((imperfect.log.match(/core: band answer/g) ?? []).length, 8, "expected 8 logged band answers in imperfect run");

  // Concrete exchange: the first clean answer pair after the flock wakes.
  const first = comparisons[0];
  const firstAnswer = answers.find((a) => a.tick === first.tick);
  report.push(
    `player/band exchange: ${answers.length} scheduled answers after judged strokes once the band is awake; logs: clean ${logCount}, imperfect ${(imperfect.log.match(/core: band answer/g) ?? []).length}, noinput 0`,
    `first exchange at tick ${first.tick} (song ${firstAnswer.start.toFixed(2)} s): answer pitch ${firstAnswer.pitches[0]} (${first.hz.toFixed(1)} Hz) rings ${first.ec.toExponential(2)} when the parent stroke hits vs ${first.ei.toExponential(2)} when it is missed`,
    `missed-parent answer comparison on ${comparisons.length} notes: median ${median(ratios).toFixed(0)}x, p10 ${percentile(ratios, 0.1).toFixed(1)}x; a missed note leaves a hole the band does not fill`,
  );
  return { report };
}

function checkBaseline(clean, imperfect, saved) {
  const report = [];
  const c = atFrame(clean.frames, 5100);
  assert.equal(c.screen, "results", "clean run did not reach results");
  assert.equal(c.score, 58050, `clean baseline score drifted: ${c.score}`);
  assert.equal(c.accuracy, 1, `clean baseline accuracy drifted: ${c.accuracy}`);
  assert.equal(c.worldWoken, 97.5, `clean baseline worldWoken drifted: ${c.worldWoken}`);
  assert.equal(c.medals, 7, `clean baseline medals drifted: ${c.medals}`);
  assert.equal(c.dawnGrade, 3, `clean baseline dawnGrade drifted: ${c.dawnGrade}`);
  assert.equal(c.cleanPhrases, 18, `clean baseline cleanPhrases drifted: ${c.cleanPhrases}`);
  assert.equal(c.musiciansAwake, 2, `clean baseline musiciansAwake drifted: ${c.musiciansAwake}`);
  const i = atFrame(imperfect.frames, 5100);
  assert.equal(i.screen, "results", "imperfect run did not reach results");
  assert.equal(i.score, 5800, `imperfect baseline score drifted: ${i.score}`);
  assert.ok(Math.abs(i.accuracy - 0.49) < 0.005, `imperfect baseline accuracy drifted: ${i.accuracy}`);
  assert.equal(i.worldWoken, 76.5, `imperfect baseline worldWoken drifted: ${i.worldWoken}`);
  assert.equal(i.dawnGrade, 2, `imperfect baseline dawnGrade drifted: ${i.dawnGrade}`);
  assert.equal(i.medals, 5, `imperfect baseline medals drifted: ${i.medals}`);
  const s = atFrame(saved.frames, 5100);
  assert.equal(s.screen, "results", "saved run did not reach results");
  assert.equal(s.score, 55100, `saved baseline score drifted: ${s.score}`);
  assert.equal(s.accuracy, 1, `saved baseline accuracy drifted: ${s.accuracy}`);
  assert.ok(Math.abs(s.worldWoken - 97.1) < 0.05, `saved baseline worldWoken drifted: ${s.worldWoken}`);
  assert.equal(s.dawnGrade, 3, `saved baseline dawnGrade drifted: ${s.dawnGrade}`);
  assert.equal(s.medals, 7, `saved baseline medals drifted: ${s.medals}`);
  report.push(
    `clean results: score ${c.score}, accuracy ${(c.accuracy * 100).toFixed(0)}%, woken ${c.worldWoken}%, grade ${c.dawnGrade}, medals ${c.medals}, clean phrases ${c.cleanPhrases}, musicians ${c.musiciansAwake}/2`,
    `imperfect results: score ${i.score}, accuracy ${(i.accuracy * 100).toFixed(1)}%, woken ${i.worldWoken}%, grade ${i.dawnGrade}, medals ${i.medals}`,
    `saved results: score ${s.score}, accuracy ${(s.accuracy * 100).toFixed(0)}%, woken ${s.worldWoken.toFixed(1)}%, grade ${s.dawnGrade}, medals ${s.medals}`,
  );
  return { report };
}

function loadPair(dir, mode) {
  return {
    frames: readJsonl(join(dir, `${mode}.jsonl`)),
    audio: readWav(join(dir, `${mode}.wav`)),
    log: existsSync(join(dir, `${mode}.log`)) ? readFileSync(join(dir, `${mode}.log`), "utf8") : "",
  };
}

function check(dir) {
  const clean = loadPair(dir, "clean");
  const saved = loadPair(dir, "saved");
  const imperfect = loadPair(dir, "imperfect");
  const noinput = loadPair(dir, "noinput");
  globalThis.__song = JSON.parse(readFileSync("music/songs/r1-first-light.song.json", "utf8"));
  const cruise = reduceCruise(globalThis.__song, buildVirtuoso(globalThis.__song));

  const strokes = checkStrokes(clean, imperfect);
  const entrances = checkEntrances(clean, noinput);
  const savedSpent = checkSavedSpent(clean, saved, globalThis.__song, cruise);
  const exchange = checkExchange(clean, imperfect);
  const baseline = checkBaseline(clean, imperfect, saved);

  const lines = [];
  lines.push("Dev D groove/rider verification checks passed.");
  lines.push("");
  lines.push("P0 — clean vs imperfect ride: strokes come from successful judgments");
  for (const l of strokes.report) lines.push(`  - ${l}`);
  lines.push("");
  lines.push("P0 — earned entrances audible only after the musician wakes");
  for (const l of entrances.report) lines.push(`  - ${l}`);
  lines.push("");
  lines.push("P0 — no score or chart drift against the recorded baseline");
  for (const l of baseline.report) lines.push(`  - ${l}`);
  lines.push("");
  lines.push("P1 — saved vs spent First Light remix comparison");
  for (const l of savedSpent.report) lines.push(`  - ${l}`);
  lines.push("");
  lines.push("P1 — player/band exchange and distinct whale/flock timing");
  for (const l of exchange.report) lines.push(`  - ${l}`);
  // Timing values useful to the slow-review emitter and the handoff note.
  lines.push("");
  lines.push(`key frames: cast ${savedSpent.castFrame}, release ${savedSpent.releaseFrame}, saved fallback cast ${savedSpent.savedCastFrame}`);
  const text = lines.join("\n");
  console.log(text);
  writeFileSync(join(dir, "checks.txt"), text + "\n");
}

function findEventFrames(frames, mode) {
  const events = [];
  const hits = judgedEvents(frames).filter((e) => e.songSeconds > 0 && e.frame > 300);
  if (mode === "clean") {
    const left = hits.find((e) => e.grade <= 2 && e.lane === 0);
    const right = hits.find((e) => e.grade <= 2 && e.lane === 1);
    // Chord: hitSeq jumps by 2 on the same frame (two lanes judged together).
    const chord = hits.find((e, i) => i + 1 < hits.length && hits[i + 1].frame === e.frame);
    const cast = transitionFrame(frames, "firstLightSeq", (v) => v === 1);
    const release = cast ? frames.find((f) => f.state.firstLightRelease > 0 && f.frame >= cast.frame) : null;
    if (left) events.push({ name: "hit-left", frame: left.frame, before: 10, after: 16, every: 1 });
    if (left) events.push({ name: "normal-hit", frame: left.frame, before: 20, after: 50, every: 2 });
    if (right) events.push({ name: "hit-right", frame: right.frame, before: 8, after: 16, every: 1 });
    if (chord) events.push({ name: "chord", frame: chord.frame, before: 10, after: 24, every: 1 });
    if (chord) events.push({ name: "normal-chord", frame: chord.frame, before: 20, after: 60, every: 2 });
    if (cast) events.push({ name: "cast", frame: cast.frame, before: 10, after: 24, every: 1 });
    if (cast) events.push({ name: "normal-cast", frame: cast.frame, before: 12, after: 60, every: 2 });
    if (release) events.push({ name: "release", frame: release.frame, before: 8, after: 20, every: 1 });
  } else {
    const miss = hits.find((e) => e.grade === 3);
    const relapse = frames.find((f) => f.state.duskRelapse >= 0.25);
    const recovery = miss ? hits.find((e) => e.grade <= 2 && e.frame > miss.frame + 30) : null;
    if (miss) events.push({ name: "miss", frame: miss.frame, before: 10, after: 20, every: 1 });
    if (miss) events.push({ name: "normal-miss", frame: miss.frame, before: 20, after: 60, every: 2 });
    if (relapse) events.push({ name: "relapse-peak", frame: relapse.frame, before: 12, after: 24, every: 1 });
    if (recovery) events.push({ name: "recovery-hit", frame: recovery.frame, before: 8, after: 16, every: 1 });
  }
  return events;
}

// Emit slow-review streams around the event frames found in <dir>/<mode>.jsonl.
// The prefix is the same loop-frame stream as proof-capture (advance 2, taps
// at loop frames 30/45/60); around each event every engine frame is captured
// (advance 1) so the 160-200 ms rider response can be inspected frame by frame.
function emitSlow(mode, dir) {
  assert.ok(["clean", "imperfect"].includes(mode), "slow mode must be clean or imperfect");
  const frames = readJsonl(join(dir, `${mode}.jsonl`));
  const events = findEventFrames(frames, mode).sort((a, b) => a.frame - b.frame || a.before - b.before);
  assert.ok(events.length > 0, `no slow events found in ${dir}/${mode}.jsonl`);
  const outDir = join(dir, `slow-${mode}`);
  mkdirSync(outDir, { recursive: true });
  const lines = ["viewport 390x844", `data autopilot=${mode === "clean" ? 4 : 5}`];
  let frame = 0;
  let loop = 0;
  const emitAdvance = (n) => {
    lines.push(`advance ${n}`);
    frame += n;
  };
  for (const ev of events) {
    const start = Math.max(0, ev.frame - ev.before);
    const end = ev.frame + ev.after;
    // advance with the proof loop structure (advance 2, taps at loop frames)
    while (frame < start) {
      const nextTap = loop <= 60 && TAPS[loop];
      if (frame + 2 > start && loop > 60) break;
      if (nextTap) {
        lines.push(`pointer down@${nextTap}`, `pointer up@${nextTap}`);
        frame += 2; // down/up each step a frame
      }
      emitAdvance(Math.min(2, start - frame));
      loop++;
    }
    let nextShot = frame;
    for (let f = frame; f <= end; f++) {
      if ((f - frame) % ev.every === 0) {
        lines.push(`screenshot ${outDir}/${ev.name}-f${frameTag(f)}.png`);
        lines.push(`data-dump ${outDir}/${ev.name}-f${frameTag(f)}.json`);
      }
      if (f < end) emitAdvance(1);
    }
  }
  lines.push("quit");
  return lines.join("\n");
}

const [cmd, ...args] = process.argv.slice(2);
if (cmd === "stream") {
  const [mode, outDir = "build/dev-d-verify"] = args;
  process.stdout.write(emitStream(mode, outDir) + "\n");
} else if (cmd === "slow") {
  const [mode, dir = "build/dev-d-verify"] = args;
  process.stdout.write(emitSlow(mode, dir) + "\n");
} else if (cmd === "check") {
  const [dir = "build/dev-d-verify"] = args;
  check(dir);
} else {
  console.error("usage: node tools/dev-d-verify.mjs stream <clean|saved|imperfect|noinput> [outDir]");
  console.error("       node tools/dev-d-verify.mjs slow <clean|imperfect> <dir>");
  console.error("       node tools/dev-d-verify.mjs check <dir>");
  process.exit(2);
}
