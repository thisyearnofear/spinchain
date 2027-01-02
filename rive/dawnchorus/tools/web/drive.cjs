const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
const PORT = process.env.PORT || '8191';
const BASE = process.env.BASE_URL || ('http://127.0.0.1:' + PORT);
const OUT = process.env.OUT_DIR || __dirname;
(async () => {
  const srv = BASE.includes('127.0.0.1') ? spawn('node', [path.join(__dirname, 'server.cjs')], { stdio: 'ignore', env: { ...process.env, PORT } }) : null;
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
    await page.waitForTimeout(3000);
    const iso = await page.evaluate(() => self.crossOriginIsolated);
    const before = await page.evaluate(() => ({ loaded: window.__riveLoaded, err: window.__riveError }));
    await page.screenshot({ path: path.join(OUT, `dc-${c.name}-title.png`) });
    await page.mouse.click(c.viewport.width / 2, c.viewport.height / 2);
    await page.waitForTimeout(1500);
    await page.screenshot({ path: path.join(OUT, `dc-${c.name}-countin.png`) });
    await page.waitForTimeout(4000);
    await page.screenshot({ path: path.join(OUT, `dc-${c.name}-ride.png`) });
    const mid = await page.evaluate(() => {
      const vm = window.__riveInstance.viewModelInstance;
      if (!vm) return { noVm: true };
      const n = k => { try { const p = vm.number(k); return p ? p.value : null; } catch (e) { return 'e:' + e.message; } };
      const b = k => { try { const p = vm.boolean(k); return p ? p.value : null; } catch (e) { return 'e:' + e.message; } };
      return { started: b('started'), seconds: n('songSeconds'), clock: n('clockState'), score: n('score'),
               acc: n('accuracy'), countIn: n('countInSeconds') };
    });
    await page.waitForTimeout(42000);
    await page.screenshot({ path: path.join(OUT, `dc-${c.name}-results.png`) });
    const after = await page.evaluate(() => {
      const vm = window.__riveInstance.viewModelInstance;
      if (!vm) return { noVm: true };
      const n = k => { try { const p = vm.number(k); return p ? p.value : null; } catch (e) { return 'e:' + e.message; } };
      const b = k => { try { const p = vm.boolean(k); return p ? p.value : null; } catch (e) { return 'e:' + e.message; } };
      const s = k => { try { const p = vm.string(k); return p ? p.value : null; } catch (e) { return 'e:' + e.message; } };
      return { finished: b('finished'), score: n('score'), acc: n('accuracy'), line: s('resultLine'), clock: n('clockState') };
    });
    console.log(c.name, 'iso:', iso, 'before:', JSON.stringify(before));
    console.log(c.name, 'mid:', JSON.stringify(mid));
    console.log(c.name, 'after:', JSON.stringify(after));
    console.log(c.name, 'logs:', JSON.stringify(logs.slice(0, 14)));
    await page.close();
  }
  await browser.close();
  if (srv) srv.kill();
})();
