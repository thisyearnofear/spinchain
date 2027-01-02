const { chromium } = require('playwright');
const fs = require('fs');

async function measure(page) {
  return page.evaluate(() => new Promise((resolve) => {
    let frames = 0;
    const start = performance.now();
    function tick() {
      frames++;
      const elapsed = performance.now() - start;
      if (elapsed >= 3000) resolve({ frames, elapsed, fps: frames / (elapsed / 1000) });
      else requestAnimationFrame(tick);
    }
    requestAnimationFrame(tick);
  }));
}

async function runCase(browser, spec) {
  const context = await browser.newContext({
    viewport: { width: spec.w, height: spec.h },
    deviceScaleFactor: spec.dpr,
    isMobile: !!spec.mobile,
    hasTouch: !!spec.mobile,
  });
  const page = await context.newPage();
  const logs = [];
  page.on('console', (msg) => logs.push(`${msg.type()}: ${msg.text()}`));
  page.on('pageerror', (err) => logs.push(`pageerror: ${err.message}`));
  page.on('requestfailed', (req) => logs.push(`requestfailed: ${req.url()} ${req.failure()?.errorText}`));
  await page.goto('http://127.0.0.1:8177/', { waitUntil: 'domcontentloaded' });
  await page.waitForTimeout(6500);
  const state = await page.evaluate(() => ({
    loaded: window.__riveLoaded,
    error: window.__riveError,
    events: window.__riveEvents,
    dpr: window.devicePixelRatio,
    webgl2: !!document.createElement('canvas').getContext('webgl2'),
    webgpu: !!navigator.gpu,
    canvas: [document.getElementById('rive').width, document.getElementById('rive').height],
  }));
  await page.screenshot({ path: `${spec.name}-base.png`, fullPage: false });
  await page.mouse.click(spec.w / 2, spec.h / 2);
  for (let i = 0; i < 36; i++) {
    await page.keyboard.press(i % 2 ? 'KeyD' : 'KeyA');
    await page.waitForTimeout(38);
  }
  await page.waitForTimeout(500);
  await page.screenshot({ path: `${spec.name}-input.png`, fullPage: false });
  const perf = await measure(page);
  const result = { spec, state, perf, logs: logs.slice(0, 80) };
  fs.writeFileSync(`${spec.name}-result.json`, JSON.stringify(result, null, 2));
  console.log(spec.name, JSON.stringify({ loaded: state.loaded, error: state.error, webgl2: state.webgl2, webgpu: state.webgpu, canvas: state.canvas, fps: perf.fps, logCount: logs.length }));
  await context.close();
}

(async () => {
  const browser = await chromium.launch({
    headless: true,
    args: [
      '--enable-unsafe-swiftshader',
      '--use-angle=swiftshader',
      '--ignore-gpu-blocklist',
      '--enable-webgl',
      '--disable-gpu-sandbox',
    ],
  });
  await runCase(browser, { name: 'desktop-dpr1', w: 1280, h: 800, dpr: 1 });
  await runCase(browser, { name: 'desktop-dpr2', w: 1280, h: 800, dpr: 2 });
  await runCase(browser, { name: 'mobile-dpr3', w: 390, h: 700, dpr: 3, mobile: true });
  await browser.close();
})().catch((error) => { console.error(error); process.exit(1); });
