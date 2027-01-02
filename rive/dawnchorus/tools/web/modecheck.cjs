const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
const fs = require('fs');

const PORTS = { A: '8301', B: '8302', C: '8303' };
const OUT = path.join(__dirname, '../../build/t5');
fs.mkdirSync(OUT, { recursive: true });

async function run(mode) {
  const port = PORTS[mode];
  const env = { ...process.env, PORT: port };
  if (mode !== 'A') env.NO_ISOLATION = '1';
  const srv = spawn('node', [path.join(__dirname, 'server.cjs')], { stdio: 'ignore', env });
  await new Promise(r => setTimeout(r, 700));
  const browser = await chromium.launch({ channel: 'chrome', headless: true });
  const ctx = await browser.newContext({
    viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true,
    serviceWorkers: mode === 'C' ? 'block' : 'allow',
  });
  const page = await ctx.newPage();
  const logs = [];
  page.on('console', m => logs.push(m.type() + ': ' + m.text()));
  page.on('pageerror', e => logs.push('pageerror: ' + e.message));
  await page.goto('http://127.0.0.1:' + port + '/');
  await page.waitForTimeout(400);
  let first = null;
  try { first = await page.evaluate(() => ({ iso: self.crossOriginIsolated, mode: window.__riveMode })); } catch (e) { first = 'ctx-destroyed'; }
  await page.waitForTimeout(4500);
  let st = null;
  try {
    st = await page.evaluate(() => ({
      iso: self.crossOriginIsolated, mode: window.__riveMode, loaded: window.__riveLoaded,
      err: window.__riveError, sw: !!navigator.serviceWorker.controller,
    }));
  } catch (e) { st = 'ctx-destroyed'; }
  let vmState = null;
  if (st && st.loaded) {
    const cdp = await ctx.newCDPSession(page);
    const tap = async (x, y) => {
      await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
      await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    };
    await tap(195, 400);
    await page.waitForTimeout(4600);
    for (let i = 0; i < 10; i++) { await tap(i % 2 === 0 ? 110 : 280, 640); await page.waitForTimeout(500); }
    vmState = await page.evaluate(() => {
      const vm = window.__riveInstance && window.__riveInstance.viewModelInstance;
      if (!vm) return { noVm: true };
      const n = k => { try { const p = vm.number(k); return p ? p.value : null; } catch (e) { return 'e'; } };
      const b = k => { try { const p = vm.boolean(k); return p ? p.value : null; } catch (e) { return 'e'; } };
      return { started: b('started'), score: n('score'), clock: n('clockState'), seconds: n('songSeconds'), hitSeq: n('hitSeq') };
    });
  }
  await page.screenshot({ path: path.join(OUT, `modecheck-${mode}.png`) });
  console.log(mode, 'first:', JSON.stringify(first), '\n state:', JSON.stringify(st), '\n vm:', JSON.stringify(vmState));
  console.log(mode, 'logs:', JSON.stringify(logs.filter(l => !l.startsWith('warning')).slice(0, 10)));
  await browser.close();
  srv.kill();
}

(async () => {
  const modes = process.argv.slice(2).length ? process.argv.slice(2) : ['A', 'B', 'C'];
  for (const m of modes) { try { await run(m); } catch (e) { console.log(m, 'FAILED', e.message); } }
})();
