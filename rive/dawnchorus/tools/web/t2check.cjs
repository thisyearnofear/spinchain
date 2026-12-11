// T2 music evidence: runs the unsigned served build on both runtimes.
// Case "threads" (default port): threaded runtime -> engine clock (clockState 1).
// Case "single" (port+1, NO_ISOLATION=1): single-threaded runtime -> the
//   audio processor cannot run -> fallback mix + sound.time() clock (clockState 2).
// Autopilot rides the song; judges prove the clock drives the chart.
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
const PORT = Number(process.env.PORT || 8191);
const OUT = process.env.OUT_DIR || __dirname;
const RIDE_SECONDS = Number(process.env.RIDE_SECONDS || 95);

function startServer(port, noIsolation) {
  const srv = spawn('node', [path.join(__dirname, 'server.cjs')], {
    stdio: 'ignore',
    env: { ...process.env, PORT: String(port), NO_ISOLATION: noIsolation ? '1' : '0' },
  });
  return srv;
}

const readVm = () => {
  const vm = window.__riveInstance && window.__riveInstance.viewModelInstance;
  if (!vm) return { noVm: true };
  const n = k => { try { const p = vm.number(k); return p ? p.value : null; } catch (e) { return 'e:' + e.message; } };
  const b = k => { try { const p = vm.boolean(k); return p ? p.value : null; } catch (e) { return 'e:' + e.message; } };
  const s = k => { try { const p = vm.string(k); return p ? p.value : null; } catch (e) { return 'e:' + e.message; } };
  return {
    seconds: n('songSeconds'), clock: n('clockState'), stalls: n('stalls'),
    score: n('score'), acc: n('accuracy'), hitSeq: n('hitSeq'),
    phraseSeq: n('phraseSeq'), phraseClean: b('phraseClean'),
    awake0: n('awake0'), awake1: n('awake1'), medals: n('medals'),
    started: b('started'), finished: b('finished'), line: s('resultLine'),
    dawn: n('dawn'), progress: n('progress'),
  };
};

(async () => {
  const only = process.env.ONLY;
  const cases = [
    { name: 'threads', port: PORT, noIsolation: false },
    // Service workers blocked -> coi-serviceworker cannot inject COOP/COEP,
    // NO_ISOLATION keeps the headers off -> single-threaded runtime.
    { name: 'single', port: PORT + 1, noIsolation: true, blockSw: true },
  ].filter(c => !only || c.name === only);
  const servers = cases.map(c => startServer(c.port, c.noIsolation));
  await new Promise(r => setTimeout(r, 900));
  const browser = await chromium.launch();
  for (const c of cases) {
    const context = c.blockSw
      ? await browser.newContext({ serviceWorkers: 'block', viewport: { width: 390, height: 844 }, deviceScaleFactor: 3 })
      : null;
    const page = context
      ? await context.newPage()
      : await browser.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 3 });
    const logs = [];
    page.on('console', m => logs.push(m.type() + ': ' + m.text()));
    page.on('pageerror', e => logs.push('pageerror: ' + e.message));
    await page.goto(`http://127.0.0.1:${c.port}/`);
    await page.waitForTimeout(3500);
    const iso = await page.evaluate(() => self.crossOriginIsolated);
    const mode = await page.evaluate(() => window.__riveMode);
    const loaded = await page.evaluate(() => ({ loaded: window.__riveLoaded, err: window.__riveError }));
    // Hand the run to the autopilot, then tap to start audio.
    await page.evaluate(() => {
      const vm = window.__riveInstance && window.__riveInstance.viewModelInstance;
      if (vm) { const p = vm.number('autopilot'); if (p) p.value = 1; }
    });
    await page.mouse.click(195, 422);
    const samples = [];
    const t0 = Date.now();
    while (Date.now() - t0 < RIDE_SECONDS * 1000) {
      await page.waitForTimeout(15000);
      const s = await page.evaluate(readVm);
      s.elapsed = ((Date.now() - t0) / 1000).toFixed(0);
      samples.push(s);
      if (s.finished) break;
    }
    const after = await page.evaluate(readVm);
    await page.screenshot({ path: path.join(OUT, `dc-t2-${c.name}-end.png`) });
    console.log(c.name, 'iso:', iso, 'mode:', mode, 'load:', JSON.stringify(loaded));
    for (const s of samples) console.log(c.name, 'sample:', JSON.stringify(s));
    console.log(c.name, 'after:', JSON.stringify(after));
    console.log(c.name, 'logs:', JSON.stringify(logs.slice(0, 16)));
    await page.close();
  }
  await browser.close();
  for (const s of servers) s.kill();
})();
