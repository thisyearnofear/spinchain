const fs = require('fs');
const path = require('path');

const web = __dirname;
const copy = (from, to) => {
  fs.mkdirSync(path.dirname(path.join(web, to)), { recursive: true });
  fs.copyFileSync(path.join(web, from), path.join(web, to));
  console.log(to);
};

fs.mkdirSync(path.join(web, 'runtime'), { recursive: true });
copy('node_modules/@rive-app/webgl2-threads/rive.js', 'runtime/rive-threads.js');
copy('node_modules/@rive-app/webgl2/rive.js', 'runtime/rive-single.js');
copy('node_modules/@rive-app/webgl2/rive.wasm', 'runtime/rive.wasm');
copy('node_modules/@rive-app/webgl2-threads/rive_threads.wasm', 'runtime/rive_threads.wasm');
copy('node_modules/@rive-app/webgl2-threads/rive_fallback.wasm', 'runtime/rive_fallback.wasm');
copy('node_modules/coi-serviceworker/coi-serviceworker.min.js', 'coi-serviceworker.min.js');

const candidates = [
  process.env.RIV,
  // The canonical signed output of `rive . --publish`. build/t5 is scratch
  // evidence and can be older than the canonical build, so never prefer it.
  path.join(web, '../../build/dawnchorus.riv'),
  path.join(web, '../../build/tools/web/dawnchorus.riv'),
].filter(Boolean);
const build = candidates.find((file) => fs.existsSync(file));
if (build && path.resolve(build) !== path.join(web, 'dawnchorus.riv')) {
  copy(path.relative(web, build), 'dawnchorus.riv');
} else if (!build) {
  console.log('no preview build (set RIV=<path> or grab one with rive/tools/riv-grab.mjs)');
}
