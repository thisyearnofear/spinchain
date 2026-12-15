const { chromium } = require('playwright');
const path = require('path');
const fs = require('fs');

const BASE = process.env.BASE_URL || 'https://dawn-chorus-emkl4k3uv07.qoder.website';
const OUT = path.join(__dirname, '../../build/t5');
fs.mkdirSync(OUT, { recursive: true });

(async () => {
  const browser = await chromium.launch({ channel: 'chrome', headless: true });
  const ctx = await browser.newContext({
    viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true,
    serviceWorkers: process.env.SW === 'block' ? 'block' : 'allow',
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
    return { screen: e('screen'), clock: n('clockState'), score: n('score'), seconds: n('songSeconds'),
      hitSeq: n('hitSeq'), groove: n('groove'), timing: s('timing'), dawn: n('dawn') };
  });

  await page.goto(BASE + '/');
  for (let i = 0; i < 90; i++) {
    const ok = await page.evaluate(() => window.__riveLoaded === true).catch(() => false);
    if (ok) break;
    await page.waitForTimeout(500);
  }
  await page.waitForTimeout(1200);
  console.log('boot', JSON.stringify(await page.evaluate(() => ({ iso: self.crossOriginIsolated, mode: window.__riveMode, loaded: window.__riveLoaded, err: window.__riveError, sw: !!navigator.serviceWorker.controller }))));

  let side = 0;
  let reached = false;
  const t0 = Date.now();
  while (Date.now() - t0 < 60000) {
    const s = await vm();
    if (s.screen === 'ride' && s.seconds > 5) { reached = true; break; }
    if (s.screen === 'ride') { await page.waitForTimeout(400); continue; }
    if (s.screen === 'title') {
      await tap(195, 420);
    } else if (s.screen === 'routes') {
      await tap(195, 395); // RHYTHM row: first visit chains how-to -> calibrate -> ride
    } else if (s.screen === 'howto') {
      side = 1 - side; await tap(side === 0 ? 110 : 280, 640);
    } else if (s.screen === 'calibrate') {
      await tap(195, 790); // done
    }
    await page.waitForTimeout(380);
  }
  for (let i = 0; i < 12; i++) { side = 1 - side; await tap(side === 0 ? 110 : 280, 640); await page.waitForTimeout(450); }
  console.log('ride', reached, JSON.stringify(await vm()));
  await page.screenshot({ path: path.join(OUT, 'live-ride.png') });
  console.log('shader errors:', JSON.stringify(logs.filter(l => /shader|signature/i.test(l))));
  console.log('transitions:', JSON.stringify(logs.filter(l => /screen /.test(l))));
  console.log('sky:', JSON.stringify(logs.filter(l => /sky3d/.test(l)).slice(-3)));
  await browser.close();
})();
