const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
const BASE = process.env.BASE_URL || 'http://127.0.0.1:8177';
(async () => {
  const srv = BASE.includes('127.0.0.1') ? spawn('node', [path.join(__dirname, 'server.cjs')], { stdio: 'ignore' }) : null;
  await new Promise(r => setTimeout(r, 900));
  const browser = await chromium.launch();
  const cases = [
    { name: 'd1', viewport: { width: 1280, height: 800 }, dpr: 1 },
    { name: 'd3', viewport: { width: 390, height: 844 }, dpr: 3 },
  ];
  for (const c of cases) {
    const page = await browser.newPage({ viewport: c.viewport, deviceScaleFactor: c.dpr });
    const logs = [];
    page.on('console', m => logs.push(m.type() + ': ' + m.text()));
    page.on('pageerror', e => logs.push('pageerror: ' + e.message));
    await page.goto(BASE + '/');
    await page.waitForTimeout(2500);
    const iso = await page.evaluate(() => self.crossOriginIsolated);
    const before = await page.evaluate(() => {
      const r = window.__riveInstance;
      return { loaded: window.__riveLoaded, err: window.__riveError, fr: r ? r.viewModelInstance.number('framesRendered').value : null };
    });
    await page.screenshot({ path: `s2-${c.name}-before.png` });
    await page.mouse.click(c.viewport.width / 2, c.viewport.height / 2);
    await page.waitForTimeout(2500);
    await page.screenshot({ path: `s2-${c.name}-tap1.png` });
    await page.waitForTimeout(250);
    await page.screenshot({ path: `s2-${c.name}-tap2.png` });
    await page.waitForTimeout(3750);
    await page.screenshot({ path: `s2-${c.name}-late.png` });
    const after = await page.evaluate(() => {
      const vm = window.__riveInstance.viewModelInstance;
      const g = n => vm.number(n).value;
      const s = n => vm.string(n).value;
      return { fr: g('framesRendered'), a: g('songTimeAudio'), f: g('songTimeFrame'), diff: g('diffMs'),
               l1: s('lineFrames'), l2: s('lineTime'), l3: s('lineDiff'), prompt: s('prompt') };
    });
    console.log(c.name, 'iso:', iso, 'before:', JSON.stringify(before), 'after:', JSON.stringify(after));
    console.log(c.name, 'logs:', JSON.stringify(logs.slice(0, 12)));
    await page.close();
  }
  await browser.close();
  if (srv) srv.kill();
})();
