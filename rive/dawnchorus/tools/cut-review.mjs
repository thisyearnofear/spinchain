// Pacing-study editor for the owner voiceover review. Cuts the existing
// build/film walkthrough MP4 + its own 48 kHz WAV into a ~62 s timing reel.
// Usage: `node tools/cut-review.mjs [build/film] [output.mp4]` — accepts any
// 390x844@30fps capture with the same frame clock and its matched WAV.

import { spawnSync } from "node:child_process";
import { join } from "node:path";

const [source = "build/film", output = "build/film/dawn-chorus-timing.mp4"] = process.argv.slice(2);

// Frame-exact selects from the 112 bpm First Light capture. The final second
// reprises the title hero over the last held note instead of silent
// navigation — 1850 frames / 61.667 s total.
const shots = [
  [2429, 2493], // the awake whale breaches through the chorus as a cold open
  [0, 141], // title hero phases, then the practice gate arriving
  [191, 448], // first four bars, strike timing
  [705, 1219], // flock then whale
  [1734, 2578], // climb, full chorus, sunrise and results
  [0, 30, 2441], // one second of title over the last held note
];

const graph = [];
const pairs = [];
for (const [i, [start, end, audio = start]] of shots.entries()) {
  const samples = (end - start) * 1600;
  graph.push(`[0:v]trim=start_frame=${start}:end_frame=${end},setpts=N/(30*TB)[v${i}]`);
  const fade = i === shots.length - 1 ? 24000 : 480;
  graph.push(`[1:a]atrim=start_sample=${audio * 1600}:end_sample=${audio * 1600 + samples},asetpts=N/SR/TB,afade=t=in:ss=0:ns=192,afade=t=out:ss=${samples - fade}:ns=${fade}[a${i}]`);
  pairs.push(`[v${i}][a${i}]`);
}
graph.push(`${pairs.join("")}concat=n=${shots.length}:v=1:a=1[cut][mix]`);
graph.push("[cut]setpts=N/(30*TB)[v]");
graph.push("[mix]asetpts=N/SR/TB,volume=-1.5dB[a]");

const result = spawnSync("ffmpeg", ["-n", "-v", "error", "-i", join(source, "dawn-chorus-review.mp4"), "-i", join(source, "live.wav"), "-filter_complex", graph.join(";"), "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-threads", "3", "-preset", "fast", "-crf", "16", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", output], { stdio: "inherit" });
if (result.error) throw result.error;
process.exitCode = result.status ?? 1;
