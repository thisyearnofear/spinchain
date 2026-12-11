const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
(async () => {
  const srv = spawn('node', [path.join(__dirname, 'server.cjs')], { stdio: 'ignore' });
  await new Promise(r => setTimeout(r, 700));
  const browser = await chromium.launch();
  const cases = [
    { name: 'd1', viewport: { width: 1280, height: 800 } },
    { name: 'd3', viewport: { width: 390, height: 844 }, deviceScaleFactor: 3 },
  ];
  for (const c of cases) {
    const page = await browser.newPage({ viewport: c.viewport, deviceScaleFactor: c.deviceScaleFactor || 1 });
    const logs = [];
    page.on('console', m => logs.push(m.type() + ': ' + m.text()));
    page.on('pageerror', e => logs.push('pageerror: ' + e.message));
    await page.goto('http://127.0.0.1:8177/');
    await page.waitForTimeout(2500);
    const before = await page.evaluate(() => {
      const vm = window.__riveInstance && window.__riveInstance.viewModelInstance;
      return vm ? vm.number('framesRendered').value : 'no-instance';
    });
    await page.screenshot({ path: `s2-${c.name}-before.png` });
    await page.mouse.click(c.viewport.width / 2, c.viewport.height / 2);
    await page.waitForTimeout(3000);
    const mid = await page.evaluate(() => {
      const vm = window.__riveInstance.viewModelInstance;
      const g = n => vm.number(n).value;
      return { fr: g('framesRendered'), a: g('songTimeAudio'), f: g('songTimeFrame'),
               diff: g('diffMs'), prompt: window.__riveInstance.viewModelInstance.string ? undefined : undefined };
    });
    await page.screenshot({ path: `s2-${c.name}-after.png` });
    await page.waitForTimeout(1500);
    const late = await page.evaluate(() => {
      const vm = window.__riveInstance.viewModelInstance;
      return { fr: vm.number('framesRendered').value, a: vm.number('songTimeAudio').value };
    });
    console.log(c.name, 'before.fr:', before, 'mid:', JSON.stringify(mid), 'late:', JSON.stringify(late));
    console.log(c.name, 'logs:', JSON.stringify(logs.slice(0, 12)));
    await page.close();
  }
  await browser.close();
  srv.kill();
})();
