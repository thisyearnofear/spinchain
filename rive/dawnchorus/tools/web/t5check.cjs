const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
const fs = require('fs');

const PORT = '8311';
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
  page.on('pageerror', e => logs.push('pageerror: ' + e.message));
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
    return { screen: e('screen'), started: b('started'), clock: n('clockState'), score: n('score'), seconds: n('songSeconds'), hitSeq: n('hitSeq'), groove: n('groove'), timing: s('timing'), dawn: n('dawn'), speed: n('speed') };
  });
  const waitScreen = async (want, ms) => {
    const t0 = Date.now();
    while (Date.now() - t0 < ms) {
      const s = await vm();
      if (s.screen === want) return Date.now() - t0;
      await page.waitForTimeout(300);
    }
    return -1;
  };

  await page.goto('http://127.0.0.1:' + PORT + '/');
  for (let i = 0; i < 60; i++) {
    const ok = await page.evaluate(() => window.__riveLoaded === true).catch(() => false);
    if (ok) break;
    await page.waitForTimeout(500);
  }
  await page.waitForTimeout(800);
  console.log('boot', JSON.stringify(await page.evaluate(() => ({ iso: self.crossOriginIsolated, mode: window.__riveMode, err: window.__riveError }))));

  await tap(195, 420); await page.waitForTimeout(1000);
  console.log('after-title', JSON.stringify(await vm()));
  await tap(195, 334); // CRUISE
  await page.waitForTimeout(600);
  console.log('after-cruise', JSON.stringify(await vm()));

  for (let i = 0; i < 26; i++) {
    await tap(i % 2 === 0 ? 110 : 280, 640);
    await page.waitForTimeout(450);
    if (i % 4 === 3) { const s = await vm(); if (s.screen === 'calibrate') break; }
  }
  console.log('howto-end', JSON.stringify(await vm()));
  await page.screenshot({ path: path.join(OUT, 'signed-2-cal.png') });

  await page.waitForTimeout(1200);
  await tap(195, 790); // done
  const t = await waitScreen('ride', 6000);
  console.log('wait-ride', t, JSON.stringify(await vm()));
  await page.waitForTimeout(2600); // count-in
  console.log('countin', JSON.stringify(await vm()));
  for (let i = 0; i < 20; i++) { await tap(i % 2 === 0 ? 110 : 280, 640); await page.waitForTimeout(470); }
  console.log('ride', JSON.stringify(await vm()));
  await page.screenshot({ path: path.join(OUT, 'signed-3-ride.png') });
  console.log('shader errors:', JSON.stringify(logs.filter(l => /shader|signature/i.test(l))));
  console.log('transitions:', JSON.stringify(logs.filter(l => /screen /.test(l))));
  console.log('sky:', JSON.stringify(logs.filter(l => /sky3d/.test(l)).slice(-4)));
  await browser.close();
  srv.kill();
})();
