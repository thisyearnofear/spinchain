#!/usr/bin/env node
// Saves the build that `rive <project> --serve` pushes to connected players.
// Serving is the CLI's own local preview channel and is not a publish, so this
// costs nothing from the Workspace's monthly allowance. The file it writes is
// the unsigned preview build (scripts carry fuel counters, so they run slower
// than a published build): use it to test behaviour in a browser, never to ship.
//
//   rive <project> --headless-serve --serve=9641 &
//   node rive/tools/riv-grab.mjs --port 9641 --out build/dev.riv [--watch]
//
// Wire format, one WebSocket message per frame:
//   "RVLK" | u16 version | u16 type | u32 length | u32 buildId | payload
// length counts buildId and payload. type 4 opens a build (u64 total size,
// u32 name length, name), type 5 carries a chunk of the .riv, type 6 closes it.
import { writeFileSync } from "node:fs";

const args = process.argv.slice(2);
const arg = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 && args[i + 1] ? args[i + 1] : fallback;
};
const port = Number(arg("port", "9640"));
const out = arg("out", "build/dev.riv");
const watch = args.includes("--watch");
const timeoutMs = Number(arg("timeout", "20000"));

let expected = 0;
let chunks = [];
const timer = watch ? null : setTimeout(() => {
  console.error(`riv-grab: no build arrived on port ${port} within ${timeoutMs} ms`);
  process.exit(1);
}, timeoutMs);

const ws = new WebSocket(`ws://127.0.0.1:${port}/`);
ws.binaryType = "arraybuffer";
ws.onerror = () => {
  console.error(`riv-grab: cannot connect to port ${port}; is \`rive <project> --serve=${port}\` running?`);
  process.exit(1);
};
ws.onmessage = (event) => {
  const frame = Buffer.from(event.data);
  if (frame.length < 16 || frame.toString("latin1", 0, 4) !== "RVLK") return;
  const type = frame.readUInt16LE(6);
  const payload = frame.subarray(16);
  if (type === 4) {
    expected = Number(payload.readBigUInt64LE(0));
    chunks = [];
  } else if (type === 5) {
    chunks.push(payload);
  } else if (type === 6) {
    const riv = Buffer.concat(chunks);
    if (riv.toString("latin1", 0, 4) !== "RIVE" || (expected && riv.length !== expected)) {
      console.error(`riv-grab: incomplete build (${riv.length} of ${expected} bytes); not written`);
      if (!watch) process.exit(1);
      return;
    }
    writeFileSync(out, riv);
    console.log(`riv-grab: wrote ${out} (${riv.length} bytes)`);
    if (!watch) {
      clearTimeout(timer);
      ws.close();
      process.exit(0);
    }
  }
};
