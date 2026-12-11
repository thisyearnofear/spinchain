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

const build = path.join(web, '../../build/tools/web/dawnchorus.riv');
if (fs.existsSync(build)) {
  copy(path.relative(web, build), 'dawnchorus.riv');
} else {
  console.log('no preview build at ' + build + ' (grab it with rive/tools/riv-grab.mjs)');
}
