const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
(async () => {
  const srv = spawn('node', [path.join(__dirname, 'server.cjs')], { stdio: 'ignore' });
  await new Promise(r => setTimeout(r, 700));
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
  const logs = [];
  page.on('console', m => logs.push(m.type() + ': ' + m.text()));
  page.on('pageerror', e => logs.push('pageerror: ' + e.message));
  await page.goto('http://127.0.0.1:8177/');
  await page.waitForTimeout(2500);
  // real click to unlock audio, then sample framesRendered over 10 s
  await page.mouse.click(640, 400);
  const samples = [];
  for (let i = 0; i < 20; i++) {
    await page.waitForTimeout(500);
    const s = await page.evaluate(() => {
      const vm = window.__riveInstance.viewModelInstance;
      const g = n => vm.number(n).value;
      return { fr: g('framesRendered'), a: g('songTimeAudio'), f: g('songTimeFrame'),
               diff: g('diffMs'), blocks: g('blocks'), maxF: g('maxFrames'),
               psr: g('sampleRate'), ar: g('audioRate'), presses: g('presses'), pst: g('lastPointerStamp') };
    });
    s.t = i * 0.5; samples.push(s);
  }
  await page.screenshot({ path: 's2-web.png' });
  console.log('samples:', JSON.stringify(samples));
  console.log('logs:', JSON.stringify(logs.slice(0, 20)));
  await browser.close();
  srv.kill();
})();
