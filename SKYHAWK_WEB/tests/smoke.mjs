import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { chromium } from 'playwright';

const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8');
const moduleSource = html.match(/<script>([\s\S]*?)<\/script>/)?.[1];
assert.ok(moduleSource, 'browser script is present');
const syntaxFile = join(tmpdir(), 'skyhawk-browser-module.mjs');
writeFileSync(syntaxFile, moduleSource);

const targetUrl = process.env.SKYHAWK_URL;
const server = targetUrl ? null : createServer((req, res) => {
  if (req.url === '/' || req.url === '/index.html') {
    res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
    res.end(html);
  } else {
    res.writeHead(404);
    res.end('not found');
  }
});
if (server) await new Promise(resolve => server.listen(4173, '127.0.0.1', resolve));

const browser = await chromium.launch({
  headless: true,
  args: [
    '--enable-webgl',
    '--ignore-gpu-blocklist',
    '--use-gl=angle',
    '--use-angle=swiftshader',
    '--enable-unsafe-swiftshader'
  ]
});

try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  const errors = [];
  page.on('pageerror', error => errors.push('PAGE ERROR: ' + error.message));
  page.on('requestfailed', request => {
    const failure = request.failure()?.errorText || 'unknown';
    // Some free static hosts inject optional ads/analytics that may be blocked.
    // These do not affect the game's code, renderer or gameplay.
    const optionalHost = /carbonads|googlesyndication|doubleclick|google-analytics/i.test(request.url());
    if (!optionalHost && failure !== 'net::ERR_ABORTED') {
      errors.push('REQUEST FAILED: ' + request.url() + ' :: ' + failure);
    }
  });
  page.on('response', response => {
    if (response.status() >= 400) errors.push('HTTP ' + response.status() + ': ' + response.url());
  });
  page.on('console', message => {
    if (message.type() === 'error') errors.push('CONSOLE ERROR: ' + message.text());
  });

  const response = await page.goto(targetUrl || 'http://127.0.0.1:4173/', { waitUntil: 'domcontentloaded' });
  assert.equal(response.status(), 200, 'game page responds');
  if (targetUrl && (await page.title()).includes('External Content Notice')) {
    const continueLink = page.getByText('Open the page', { exact: true });
    assert.equal(await continueLink.count(), 1, 'raw-host safety notice offers its continue link');
    await continueLink.click();
    await page.waitForLoadState('domcontentloaded');
  }
  let gameFrame = page.mainFrame();
  try {
    await page.waitForFunction(() => document.querySelectorAll('iframe').length > 0, undefined, { timeout: 10000 }).catch(() => {});
    const childFrames = page.frames().filter(frame => frame !== page.mainFrame());
    gameFrame = childFrames.find(frame => frame.url().includes('SKYHAWK_WEB/index.html')) || childFrames[0] || page.mainFrame();
    await gameFrame.waitForFunction(() => window.__SKYHAWK_READY__ === true, { timeout: 15000 });
  } catch (error) {
    console.error('Browser initialization diagnostics:', JSON.stringify({
      url: page.url(),
      title: await page.title(),
      frames: page.frames().map(frame => frame.url()),
      text: (await gameFrame.locator('body').innerText().catch(() => '')).slice(0, 1200),
      errors
    }, null, 2));
    throw error;
  }

  let state = await gameFrame.evaluate(() => window.__SKYHAWK__.getState());
  assert.equal(state.renderer, '188', 'pinned Three.js version loads');
  assert.equal(state.running, false, 'game opens at the launch screen');
  assert.ok(await gameFrame.locator('#world').count(), 'WebGL canvas exists');

  await gameFrame.locator('#primary').click();
  await gameFrame.waitForFunction(() => window.__SKYHAWK__.getState().running === true);
  await gameFrame.evaluate(() => window.__SKYHAWK__.setControls({ throttle: 1, pitch: 0.35 }));
  await page.waitForTimeout(2400);

  state = await gameFrame.evaluate(() => window.__SKYHAWK__.getState());
  assert.ok(state.airspeed > 5, 'throttle creates forward airspeed');
  assert.ok(state.position[2] < 400, 'aircraft advances down the runway');
  assert.ok(state.running, 'flight remains active during takeoff roll');

  const gearToggle = await gameFrame.evaluate(() => {
    window.__SKYHAWK__.toggleGear();
    const retracted = window.__SKYHAWK__.getState().gearDown === false;
    window.__SKYHAWK__.toggleGear();
    return { retracted, extended: window.__SKYHAWK__.getState().gearDown };
  });
  assert.equal(gearToggle.retracted, true, 'landing gear retracts');
  assert.equal(gearToggle.extended, true, 'landing gear extends again');

  await gameFrame.evaluate(() => window.__SKYHAWK__.toggleFlaps());
  state = await gameFrame.evaluate(() => window.__SKYHAWK__.getState());
  assert.equal(state.gearDown, true, 'landing gear can be extended again');
  assert.equal(state.flaps, 0.5, 'flaps cycle to takeoff setting');

  await page.setViewportSize({ width: 412, height: 915 });
  await page.waitForTimeout(200);
  const controlBounds = await gameFrame.locator('#stick').evaluate(el => {
    const r = el.getBoundingClientRect();
    return { left: r.left, right: r.right, bottom: r.bottom, width: r.width };
  });
  assert.ok(controlBounds.left >= 0 && controlBounds.right <= 412, 'touch stick fits a narrow mobile viewport');
  assert.ok(controlBounds.width >= 95, 'touch stick remains usable on a phone');

  assert.deepEqual(errors, [], 'browser emitted no JavaScript or console errors');
  console.log('SKYHAWK BROWSER SMOKE TEST: passed');
  console.log('Verified: WebGL startup, pinned renderer, launch screen, throttle acceleration, aircraft movement, landing gear, flaps, phone viewport, no browser errors.');
} finally {
  await browser.close();
  if (server) await new Promise(resolve => server.close(resolve));
}
