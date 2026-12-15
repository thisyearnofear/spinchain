const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
const fs = require('fs');

const PORT = '8312';
const OUT = path.join(__dirname, '../../build/t5');
fs.mkdirSync(OUT, { recursive: true });

(async () => {
  const srv = spawn('node', [path.join(__dirname, 'server.cjs')], { stdio: 'ignore', env: { ...process.env, PORT } });
  await new Promise(r => setTimeout(r, 700));
  const browser = await chromium.launch({ channel: 'chrome', headless: true });
  const ctx = await browser.newContext({
    viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true,
  });
  const page = await ctx.newPage();
  const logs = [];
  page.on('console', m => logs.push(m.type() + ': ' + m.text()));
  const cdp = await ctx.newCDPSession(page);
  const tap = async (x, y) => {
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  };
  const vm = () => page.evaluate(() => {
    const v = window.__riveInstance && window.__riveInstance.viewModelInstance;
    if (!v) return { noVm: true };
    const n = k => { try { const p = v.number(k); return p ? p.value : null; } catch (e) { return 'e'; } };
    const b = k => { try { const p = v.boolean(k); return p ? p.value : null; } catch (e) { return 'e'; } };
    const e = k => { try { const p = v.enum(k); return p ? (p.value ?? null) : null; } catch (err) { return 'e'; } };
    const s = k => { try { const p = v.string(k); return p ? p.value : null; } catch (e) { return 'e'; } };
    return { screen: e('screen'), seconds: n('songSeconds'), score: n('score'), groove: n('groove'),
      timing: s('timing'), result: s('resultLine'), acc: n('accuracy'), dawn: n('dawn') };
  });

  await page.goto('http://127.0.0.1:' + PORT + '/');
  for (let i = 0; i < 60; i++) {
    const ok = await page.evaluate(() => window.__riveLoaded === true).catch(() => false);
    if (ok) break;
    await page.waitForTimeout(500);
  }
  await page.waitForTimeout(1000);

  let sawTiming = '';
  let sawEarly = false;
  let sawLate = false;
  let rideShot = false;
  let side = 0;
  const t0 = Date.now();
  while (Date.now() - t0 < 170000) {
    const s = await vm();
    if (s.screen === 'results') {
      console.log('results at', Math.round((Date.now() - t0) / 1000) + 's', JSON.stringify(s));
      break;
    }
    if (s.screen === 'title') {
      await tap(195, 420);
    } else if (s.screen === 'routes') {
      await tap(108, 547); // how to play
    } else if (s.screen === 'howto') {
      side = 1 - side; await tap(side === 0 ? 110 : 280, 640);
    } else if (s.screen === 'calibrate') {
      await tap(195, 790); // done
    } else if (s.screen === 'pause') {
      await tap(195, 417); // resume
    } else if (s.screen === 'ride') {
      if (s.seconds > 4 && !rideShot) {
        rideShot = true;
        await page.screenshot({ path: path.join(OUT, 'signed-3-ride.png') });
        console.log('mid-ride', JSON.stringify(s));
      }
      side = 1 - side; await tap(side === 0 ? 110 : 280, 640);
    }
    if (s.timing === 'early') sawEarly = true;
    if (s.timing === 'late') sawLate = true;
    if (s.timing) sawTiming = s.timing;
    await page.waitForTimeout(380);
  }
  const done = await vm();
  console.log('final', JSON.stringify(done));
  console.log('timing-seen', JSON.stringify({ sawEarly, sawLate, sawTiming }));
  await page.waitForTimeout(1200);
  await page.screenshot({ path: path.join(OUT, 'signed-4-results.png') });
  console.log('screen-after', JSON.stringify(await vm()));
  console.log('errors', JSON.stringify(logs.filter(l => /shader|signature|pageerror/i.test(l))));
  await browser.close();
  srv.kill();
})();
