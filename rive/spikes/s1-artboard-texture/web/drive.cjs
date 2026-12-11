const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
(async () => {
  const srv = spawn('node', [path.join(__dirname, 'server.cjs')], { stdio: 'ignore' });
  await new Promise(r => setTimeout(r, 700));
  const browser = await chromium.launch();
  const cases = [
    { name: 'dpr1', w: 1280, h: 800, dpr: 1 },
    { name: 'dpr3', w: 390, h: 844, dpr: 3 },
  ];
  for (const c of cases) {
    const page = await browser.newPage({ viewport: { width: c.w, height: c.h }, deviceScaleFactor: c.dpr });
    const logs = [];
    page.on('console', m => logs.push(m.type() + ': ' + m.text()));
    page.on('pageerror', e => logs.push('pageerror: ' + e.message));
    await page.goto('http://127.0.0.1:8177/');
    await page.waitForTimeout(5000);
    const st = await page.evaluate(() => {
      const r = { loaded: window.__riveLoaded, err: window.__riveError, ev: window.__riveEvents };
      try {
        const vm = window.__riveInstance && window.__riveInstance.viewModelInstance;
        if (vm) { r.texOk = vm.number('texOk').value; r.boards = vm.number('boardsMade').value; }
        else { r.vm = 'none'; }
      } catch (e) { r.vmErr = String(e); }
      return r;
    });
    await page.screenshot({ path: `s1-web-${c.name}.png` });
    console.log(c.name, JSON.stringify(st), 'logs:', JSON.stringify(logs.slice(0, 15)));
    await page.close();
  }
  await browser.close();
  srv.kill();
})();
