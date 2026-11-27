// Browser-level smoke test of the generated gallery (examples/website/index.html).
//
// The generator's drift check proves the checked-in files equal the canon's rendering. It cannot prove that a
// browser can actually LOAD the page: that every local asset resolves, that the stylesheet applies, and that the
// theme switch works. This test does, against a static server laid out exactly like the GitHub Pages deployment
// (.github/workflows/pages.yml): only /css, /assets and /examples/website exist, so anything the page needs from
// elsewhere in the repository is a 404 here, as it would be live.
//
//   npm ci && npx playwright install --with-deps chromium && node gallery.mjs
//
// CHROMIUM_PATH selects an existing browser binary instead of Playwright's own download; GALLERY_ROOT serves another tree.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

// GALLERY_ROOT points the server at another package root, e.g. an unpacked source distribution.
const root = path.resolve(process.env.GALLERY_ROOT ?? path.join(path.dirname(fileURLToPath(import.meta.url)), '..'));
const deployed = ['css', 'assets', 'examples/website'];
const types = { '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.png': 'image/png', '.woff2': 'font/woff2', '.svg': 'image/svg+xml', '.ico': 'image/x-icon', '.json': 'application/json', '.js': 'text/javascript; charset=utf-8' };

const server = http.createServer(async (req, res) => {
  try {
    // Everything that can throw is inside the try: a malformed percent-escape is a 404, never an unhandled rejection.
    const rel = decodeURIComponent(new URL(req.url, 'http://x').pathname).replace(/^\/+/, '');
    const file = path.resolve(root, rel);
    const allowed = deployed.some((d) => file.startsWith(path.resolve(root, d) + path.sep));
    if (!allowed) throw new Error('not deployed');
    const body = await readFile(file);
    res.writeHead(200, { 'content-type': types[path.extname(file)] ?? 'application/octet-stream' }).end(body);
  } catch {
    res.writeHead(404).end('not found');
  }
});
await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
const origin = `http://127.0.0.1:${server.address().port}`;

const launch = { headless: true };
if (process.env.CHROMIUM_PATH) launch.executablePath = process.env.CHROMIUM_PATH;
if (process.getuid?.() === 0) launch.args = ['--no-sandbox'];       // containers run as root
const browser = await chromium.launch(launch);

// The brand typefaces are self-hosted (assets/fonts, decision B2). Nothing may leave the origin: every external request is
// aborted, so the run is hermetic, and the test fails if the page tried to make even one.
const families = ['Fraunces', 'Figtree', 'JetBrains Mono'];

const problems = [];
let checks = 0;
const check = (name, fn) => { checks += 1; try { fn(); console.log(`ok    ${name}`); } catch (e) { problems.push(`${name}: ${e.message.split('\n')[0]}`); console.log(`FAIL  ${name}`); } };

try {
  const page = await browser.newPage();
  const requests = [], failed = [], errors = [], external = [];
  await page.route((url) => url.origin !== origin, (route) => { external.push(new URL(route.request().url()).hostname); return route.abort(); });
  page.on('response', (r) => { if (!r.url().endsWith('/favicon.ico')) requests.push({ url: r.url(), status: r.status(), type: r.headers()['content-type'] }); });
  page.on('requestfailed', (r) => { if (new URL(r.url()).origin === origin) failed.push(`${r.url()} (${r.failure()?.errorText})`); });
  page.on('pageerror', (e) => errors.push(String(e)));
  // Failed network loads are asserted above from the response/requestfailed lists; the console copy of them is noise.
  page.on('console', (m) => { if (m.type() === 'error' && !/Failed to load resource/.test(m.text())) errors.push(m.text()); });

  const response = await page.goto(`${origin}/examples/website/index.html`, { waitUntil: 'networkidle' });

  check('the page loads', () => { assert.equal(response.status(), 200); });
  const title = await page.title();
  check('it has its title', () => { assert.match(title, /Rasika/); });
  check('the stylesheet and the brand mark were requested, and every request succeeded', () => {
    const urls = requests.map((r) => r.url);
    assert.ok(urls.some((u) => u.endsWith('/css/rasika.css')), 'rasika.css not requested');
    assert.ok(urls.some((u) => u.endsWith('/assets/mark/rasika-mark.png')), 'brand mark not requested');
    assert.deepEqual(requests.filter((r) => r.status >= 400), []);
    assert.deepEqual(failed, []);
  });
  check('the page makes no third-party request at all', () => {
    assert.deepEqual([...new Set(external)], []);
  });
  check('the self-hosted font files were requested, served as font/woff2, and every one succeeded', () => {
    const fontRequests = requests.filter((r) => r.url.endsWith('.woff2'));
    assert.ok(fontRequests.length >= families.length, `only ${fontRequests.length} font file(s) requested`);
    assert.deepEqual(fontRequests.filter((r) => r.status !== 200 || r.type !== 'font/woff2'), []);
  });
  check('no script or console errors', () => { assert.deepEqual(errors, []); });

  const images = await page.$$eval('img', (els) => els.map((e) => ({ src: e.getAttribute('src'), ok: e.complete && e.naturalWidth > 0 })));
  check('every image decoded, including the brand mark', () => {
    assert.ok(images.some((i) => i.src?.endsWith('rasika-mark.png')), 'no brand mark image');
    assert.deepEqual(images.filter((i) => !i.ok), []);
  });

  const faces = await page.evaluate(async () => {
    await document.fonts.ready;
    return [...document.fonts].map((f) => ({ family: f.family.replace(/["']/g, ''), weight: f.weight, status: f.status }));
  });
  check('each of the three brand families has a face that loaded (not merely declared), so no fallback font is standing in', () => {
    assert.deepEqual(families.filter((fam) => !faces.some((f) => f.family === fam && f.status === 'loaded')), []);
  });
  check('every declared face is either loaded or unused (never errored)', () => {
    assert.deepEqual(faces.filter((f) => f.status === 'error'), []);
  });

  const state = () => page.evaluate(() => ({
    theme: document.documentElement.dataset.theme,
    ink: getComputedStyle(document.documentElement).getPropertyValue('--rasika-color-ink').trim(),
    bg: getComputedStyle(document.documentElement).backgroundColor,    // rasika.css paints the page on <html>
    pressed: document.getElementById('switch').getAttribute('aria-pressed'),
    label: document.getElementById('switch').textContent,
  }));
  const dark = await state();
  check('the stylesheet applies: the dark theme defines its colours and paints the page', () => {
    assert.equal(dark.theme, 'dark');
    assert.match(dark.ink, /^#[0-9a-f]{6}$/i);
    assert.notEqual(dark.bg, 'rgba(0, 0, 0, 0)');
  });

  await page.click('#switch');
  const light = await state();
  check('the switch flips to light: data-theme, aria-pressed, label, colours and page background all change', () => {
    assert.equal(light.theme, 'light');
    assert.equal(light.pressed, 'true');
    assert.notEqual(light.label, dark.label);
    assert.notEqual(light.ink, dark.ink);
    assert.notEqual(light.bg, dark.bg);
  });

  await page.click('#switch');
  const again = await state();
  check('and back to dark, restoring exactly the original state', () => { assert.deepEqual(again, dark); });
} finally {
  await browser.close();
  server.close();
}

if (problems.length) {
  console.error(`\n${problems.length} of ${checks} checks failed:\n  ${problems.join('\n  ')}`);
  process.exit(1);
}
console.log(`\nall ${checks} gallery checks passed`);
