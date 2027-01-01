#!/usr/bin/env node
// Rescue-trailer editor for Dawn Chorus.
//
// Runs on the capture sandbox (or anywhere with the film assets). Cuts the
// per-route capture mp4s into the submission trailer with frame-exact video
// and sample-aligned game audio, then measures the result.
//
// Usage:
//   node tools/trailer-edit.mjs [filmDir] [output.mp4] [--social]
//
// Assets expected in filmDir (default build/film):
//   enc/r1.mp4 .. enc/r5.mp4, enc/rec.mp4   390x844 30fps capture intermediates
//   chain.wav                               continuous chain audio; film frame
//                                           N of a route block is wav time
//                                           (chainOffset[route] + N) / 30
//   recovery.wav                            recovery capture audio, frame/30
//   r4-perf.wav, r5-perf.wav                reconstructed fallback performances
//                                           for the Audio.play routes, starting
//                                           at route block frame 0
//
// Chain offsets in film frames, from the stream structure in
// tools/film-capture.mjs: each route block is 2700 frames, route selection
// costs 4 advances, results-to-routes navigation 90.

import { spawnSync } from "node:child_process";
import { join } from "node:path";

const CHAIN_OFFSET = { r1: 0, r2: 2764, r3: 5558, r4: 8352, r5: 11146 };
const INPUTS = ["r1", "r2", "r3", "r4", "r5", "rec"];

// Audio source per route: chain.wav for the processor routes, the recovery
// wav for the relapse capture, reconstructed performances for the fallback
// routes. Offsets in film frames within that wav's own timeline.
const AUDIO = {
  r1: { input: "chain", offset: 0 },
  r2: { input: "chain", offset: CHAIN_OFFSET.r2 },
  r3: { input: "chain", offset: CHAIN_OFFSET.r3 },
  r4: { input: "r4perf", offset: 0 },
  r5: { input: "r5perf", offset: 0 },
  rec: { input: "recovery", offset: 0 },
};

// The cut. Frames are local to each route's capture mp4 at 30 fps.
// Event map from the chain dumps: first wave ~f300, First Light cast ~f450-560,
// whale wake f600-940, finale f2100-2500, results f2550. Recovery capture:
// relapse builds f600-1000, recovered by f1200.
const MAIN_SHOTS = [
  // title hero over the sleeping lagoon, wordmark settled (hero held 3 s)
  { route: "r1", from: 5, to: 88 },
  // wake taps: blue then gold practice strokes
  { route: "r1", from: 88, to: 162 },
  // count-in clicks, road rolls, first notes struck
  { route: "r1", from: 162, to: 312 },
  // first clean phrase casts the first Dawnwave (fires ~386)
  { route: "r1", from: 348, to: 412, caption: "every clean phrase casts a dawnwave" },
  // the world answers: veins lit, dawn rising
  { route: "r1", from: 480, to: 546 },
  // First Light charged, cast by the player (~622), double points
  { route: "r1", from: 576, to: 666, caption: "first light — cast when you choose" },
  // the sky whale wakes and answers (whaleWake .29 -> .91)
  { route: "r1", from: 946, to: 1026 },
  // transformed mid-run: whale aloft, dawn bloom, lit causeway
  { route: "r1", from: 1410, to: 1560 },
  // dusk pushes back: misses cool the world
  { route: "rec", from: 860, to: 1010, caption: "misses push the dusk back in" },
  // a clean phrase recovers the morning
  { route: "rec", from: 1090, to: 1240 },
  // biome montage finales: neon cyan, neon violet, garden day, garden dusk
  { route: "r2", from: 2246, to: 2376, caption: "five routes · three biomes" },
  { route: "r3", from: 2246, to: 2376 },
  { route: "r4", from: 2246, to: 2376 },
  { route: "r5", from: 2246, to: 2376 },
  // finale: the ride into sunrise
  { route: "r1", from: 2440, to: 2566 },
  // results: Dawn Portrait, medals settle, "You woke the morning"
  { route: "r1", from: 2610, to: 2702, audioFrom: 2440 },
  // epilogue: the five route cards
  { route: "r1", from: 2702, to: 2759, endcard: true, audioFrom: 2532 },
];

// 35 s social cut: same grammar, tighter.
const SOCIAL_SHOTS = [
  { route: "r1", from: 5, to: 80 },
  { route: "r1", from: 162, to: 276 },
  { route: "r1", from: 348, to: 412 },
  { route: "r1", from: 570, to: 672 },
  { route: "r1", from: 946, to: 1026 },
  { route: "rec", from: 900, to: 1010 },
  { route: "rec", from: 1110, to: 1220 },
  { route: "r2", from: 2265, to: 2355 },
  { route: "r4", from: 2265, to: 2355 },
  { route: "r1", from: 2450, to: 2566 },
  { route: "r1", from: 2608, to: 2710, endcard: true, audioFrom: 2460 },
];

function escapeText(text) {
  return text.replace(/\\/g, "\\\\").replace(/:/g, "\\:").replace(/'/g, "'\\''");
}

function build(filmDir, output, shots) {
  const inputs = [];
  for (const route of INPUTS) inputs.push("-i", join(filmDir, `enc/${route}.mp4`));
  inputs.push("-i", join(filmDir, "chain.wav"));
  inputs.push("-i", join(filmDir, "recovery.wav"));
  inputs.push("-i", join(filmDir, "r4-perf.wav"));
  inputs.push("-i", join(filmDir, "r5-perf.wav"));
  const audioIndex = { chain: 6, recovery: 7, r4perf: 8, r5perf: 9 };

  const graph = [];
  const pairs = [];
  shots.forEach((shot, i) => {
    const vi = INPUTS.indexOf(shot.route);
    const hold = shot.endcard ? 1.6 : 0;
    const vtail = hold ? `,tpad=stop_mode=clone:stop=${hold}` : "";
    graph.push(`[${vi}:v]trim=start_frame=${shot.from}:end_frame=${shot.to}${vtail},setpts=N/(30*TB)[v${i}]`);
    const a = AUDIO[shot.route];
    const aFrom = shot.audioFrom ?? shot.from;
    const t0 = (a.offset + aFrom) / 30;
    const t1 = t0 + (shot.to - shot.from) / 30;
    const dur = t1 - t0;
    const fade = Math.min(0.09, dur / 4);
    const apad = hold ? `,apad=whole_dur=${(dur + hold).toFixed(3)}` : "";
    graph.push(
      `[${audioIndex[a.input]}:a]atrim=start=${t0.toFixed(5)}:end=${t1.toFixed(5)},asetpts=N/SR/TB${apad}` +
      `,afade=t=in:st=0:d=${fade.toFixed(3)},afade=t=out:st=${(dur + hold - fade * 3).toFixed(3)}:d=${(fade * 3).toFixed(3)}[a${i}]`,
    );
    pairs.push(`[v${i}][a${i}]`);
  });
  graph.push(`${pairs.join("")}concat=n=${shots.length}:v=1:a=1[cut][mix]`);

  // Captions and the end card draw over the concatenated video.
  let label = "cut";
  let chain = "";
  const font = `fontfile=${join(filmDir, "Inter.ttf")}`;
  shots.forEach((shot, i) => {
    if (!shot.caption && !shot.endcard) return;
    const start = shots.slice(0, i).reduce((acc, s) => acc + (s.to - s.from) / 30, 0);
    const dur = (shot.to - shot.from) / 30;
    const enable = `enable='between(t,${start.toFixed(2)},${(start + dur + (shot.endcard ? 1.45 : -0.15)).toFixed(2)})'`;
    const next = `vtxt${i}`;
    if (shot.caption) {
      chain += `[${label}]drawtext=${font}:text='${escapeText(shot.caption)}':fontsize=21:fontcolor=FFF3D9` +
        `:x=(w-text_w)/2:y=206:borderw=2:bordercolor=2a1c3ac0:${enable}[${next}];`;
    } else {
      chain += `[${label}]drawtext=${font}:text='Dawn Chorus':fontsize=34:fontcolor=FFE9B8` +
        `:x=(w-text_w)/2:y=290:box=1:boxcolor=1d1330c8:boxborderw=14:${enable}[${next}T];` +
        `[${next}T]drawtext=${font}:text='a rhythm ride you play as an instrument':fontsize=17:fontcolor=FFF3D9` +
        `:x=(w-text_w)/2:y=352:box=1:boxcolor=1d1330c8:boxborderw=10:${enable}[${next}];`;
    }
    label = next;
  });
  if (chain) {
    graph.push(chain + `[${label}]setpts=N/(30*TB)[v]`);
  } else {
    graph.push("[cut]setpts=N/(30*TB)[v]");
  }
  graph.push("[mix]asetpts=N/SR/TB,volume=-2.2dB[a]");

  const args = [
    "-y", "-v", "error", ...inputs,
    "-filter_complex", graph.join(";"),
    "-map", "[v]", "-map", "[a]",
    "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-pix_fmt", "yuv420p",
    "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", output,
  ];
  const result = spawnSync("ffmpeg", args, { stdio: "inherit" });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`ffmpeg exited ${result.status}`);
}

const [filmDir = "build/film", output] = process.argv.slice(2).filter((a) => !a.startsWith("--"));
const social = process.argv.includes("--social");
const out = output ?? join(filmDir, social ? "dawn-chorus-social.mp4" : "dawn-chorus-trailer.mp4");
build(filmDir, out, social ? SOCIAL_SHOTS : MAIN_SHOTS);

const probe = spawnSync("ffprobe", ["-v", "error", "-show_entries", "format=duration,size", "-of", "default=noprint_wrappers=1", out]);
console.log(probe.stdout.toString());
const vol = spawnSync("ffmpeg", ["-i", out, "-af", "volumedetect", "-f", "null", "-"], { encoding: "utf8" });
console.log((vol.stderr.toString().match(/(mean|max)_volume.*/g) || []).join("\n"));
