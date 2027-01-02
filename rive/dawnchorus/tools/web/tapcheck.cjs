const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
const PORT = process.env.PORT || '8191';
const BASE = process.env.BASE_URL || ('http://127.0.0.1:' + PORT);
(async () => {
  const srv = BASE.includes('127.0.0.1') ? spawn('node', [path.join(__dirname, 'server.cjs')], { stdio: 'ignore', env: { ...process.env, PORT } }) : null;
  await new Promise(r => setTimeout(r, 900));
  const browser = await chromium.launch();
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 3, hasTouch: true, isMobile: true });
  const page = await ctx.newPage();
  const logs = [];
  page.on('console', m => logs.push(m.type() + ': ' + m.text()));
  await page.goto(BASE + '/');
  await page.waitForTimeout(2500);
  const cdp = await ctx.newCDPSession(page);
  const tap = async (x, y) => {
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  };
  await tap(195, 400);            // start
  await page.waitForTimeout(4600); // count-in
  for (let i = 0; i < 16; i++) {
    await tap(i % 2 === 0 ? 110 : 280, 640);
    await page.waitForTimeout(500);
  }
  const st = await page.evaluate(() => {
    const vm = window.__riveInstance.viewModelInstance;
    const n = k => { const p = vm.number(k); return p ? p.value : null; };
    const b = k => { const p = vm.boolean(k); return p ? p.value : null; };
    return { started: b('started'), score: n('score'), acc: n('accuracy'), streak: n('streak'), hitSeq: n('hitSeq'), seconds: n('songSeconds') };
  });
  console.log('tapcheck:', JSON.stringify(st));
  console.log('logs:', JSON.stringify(logs.filter(l => !l.startsWith('warning')).slice(0, 8)));
  await page.screenshot({ path: path.join(__dirname, 'dc-tapcheck.png') });
  await browser.close();
  if (srv) srv.kill();
})();
