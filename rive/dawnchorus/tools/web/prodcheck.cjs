const { chromium } = require('playwright');
const path = require('path');

const BASE = process.env.BASE_URL || 'https://dawn-chorus-emkl4k3uv07.qoder.website';
const OUT = process.env.OUT_DIR || path.join(__dirname, '../../build/lead');

async function run(mode, sw) {
  const browser = await chromium.launch({ channel: 'chrome', headless: true });
  const ctx = await browser.newContext({
    viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true,
    serviceWorkers: sw ? 'allow' : 'block',
  });
  const page = await ctx.newPage();
  const logs = [];
  page.on('console', m => logs.push(m.type() + ': ' + m.text()));
  page.on('pageerror', e => logs.push('pageerror: ' + e.message));
  await page.goto(BASE + '/');
  await page.waitForTimeout(6000);
  const st = await page.evaluate(() => ({
    iso: self.crossOriginIsolated, mode: window.__riveMode, loaded: window.__riveLoaded,
    err: window.__riveError, sw: !!navigator.serviceWorker.controller,
  }));
  let vmState = null;
  if (st.loaded) {
    const cdp = await ctx.newCDPSession(page);
    const tap = async (x, y) => {
      await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
      await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    };
    await page.screenshot({ path: path.join(OUT, `prod-${mode}-title.png`) });
    await tap(195, 400);
    await page.waitForTimeout(4400);
    for (let i = 0; i < 12; i++) { await tap(i % 2 === 0 ? 110 : 280, 640); await page.waitForTimeout(500); }
    vmState = await page.evaluate(() => {
      const vm = window.__riveInstance && window.__riveInstance.viewModelInstance;
      if (!vm) return { noVm: true };
      const n = k => { try { const p = vm.number(k); return p ? p.value : null; } catch (e) { return 'e'; } };
      const b = k => { try { const p = vm.boolean(k); return p ? p.value : null; } catch (e) { return 'e'; } };
      return { started: b('started'), score: n('score'), clock: n('clockState'), seconds: n('songSeconds'), hitSeq: n('hitSeq') };
    });
    await page.screenshot({ path: path.join(OUT, `prod-${mode}-ride.png`) });
  }
  console.log(mode, 'state:', JSON.stringify(st), '\n vm:', JSON.stringify(vmState));
  console.log(mode, 'logs:', JSON.stringify(logs.filter(l => !l.startsWith('warning')).slice(-8)));
  await browser.close();
  return !!vmState && vmState.started === true;
}

(async () => {
  const a = await run('sw', true);
  const b = await run('nosw', false);
  console.log('RESULT sw:', a, 'nosw:', b);
})();
