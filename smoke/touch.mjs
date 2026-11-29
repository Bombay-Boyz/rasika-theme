// Touch and small-screen smoke test of the gallery: the page does not scroll sideways at phone width, the theme switch
// works by TAP (not only by click), keeps one accessible name while aria-pressed carries the state, is at least 24x24 CSS px
// (WCAG 2.2 SC 2.5.8), and every sideways-scrolling region is a named, keyboard-reachable region.
//
// NOTE: written where no browser could be installed, so it has not been run by its author; CI runs it in its own job that
// is non-blocking until it has been seen green once (the same rule `compat` follows). Fix the test or the page, then
// remove `continue-on-error` from the `touch` job.
//
//   npm ci && npx playwright install --with-deps chromium && node touch.mjs      (BROWSER=firefox|webkit also works)
import assert from 'node:assert/strict';
import { launchBrowser, startServer } from './server.mjs';

const { origin, close } = await startServer();
const browser = await launchBrowser();
let failures = 0;
const check = async (name, fn) => { try { await fn(); console.log(`ok    ${name}`); } catch (e) { failures += 1; console.log(`FAIL  ${name}: ${e.message.split('\n')[0]}`); } };

try {
  const context = await browser.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, deviceScaleFactor: 2 });
  const page = await context.newPage();
  await page.goto(`${origin}/examples/website/index.html`, { waitUntil: 'load' });

  await check('the page does not scroll sideways at 390px wide', async () => {
    const [scroll, inner] = await page.evaluate(() => [document.documentElement.scrollWidth, window.innerWidth]);
    assert.ok(scroll <= inner + 1, `scrollWidth ${scroll} > innerWidth ${inner}`);
  });
  await check('the theme switch is at least 24x24 CSS px', async () => {
    const box = await page.locator('#switch').boundingBox();
    assert.ok(box && box.width >= 24 && box.height >= 24, JSON.stringify(box));
  });
  await check('a TAP on the switch flips the theme and aria-pressed, and leaves the label alone', async () => {
    const read = () => page.evaluate(() => ({ theme: document.documentElement.dataset.theme, pressed: document.getElementById('switch').getAttribute('aria-pressed'), label: document.getElementById('switch').textContent }));
    const before = await read();
    await page.locator('#switch').tap();
    const after = await read();
    assert.notEqual(after.theme, before.theme);
    assert.notEqual(after.pressed, before.pressed);
    assert.equal(after.label, before.label);
  });
  await check('every sideways-scrolling region is a named region reachable by keyboard', async () => {
    const bad = await page.evaluate(() => [...document.querySelectorAll('.scroll, pre.rk-code-block')].filter((e) => e.getAttribute('tabindex') !== '0' || e.getAttribute('role') !== 'region' || !e.getAttribute('aria-label')).map((e) => e.className));
    assert.deepEqual(bad, []);
  });
} finally { await browser.close(); await close(); }
if (failures) { console.error(`\n${failures} touch check(s) failed`); process.exit(1); }
console.log('\nall touch checks passed');
