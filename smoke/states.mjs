// Browser-level test of the generated stylesheet's STATE rules, driven by real mouse input.
//
// A state rule may change a component's fill and its text colour together (a pressed button is violet with its on-violet
// text), so what matters is what the browser RESOLVES after specificity and source order, under the states that really
// occur together: hovered, pressed (aria-pressed), selected, and held down by the mouse. gallery.mjs proves the page loads;
// test/CascadeSpec.hs proves the cascade by computation; this proves it in an actual engine, with genuine :hover and :active.
//
// It fails on the stylesheet as first generated: a hovered, pressed button took Hover's background with Active's text colour
// (about 1.2:1), and so did a pressed-and-selected one; and a held mouse button repainted whole panels violet.
//
//   npm ci && npx playwright install --with-deps chromium && node states.mjs
//
// BROWSER=firefox|webkit, CHROMIUM_PATH and GALLERY_ROOT behave as in gallery.mjs.
import { launchBrowser, startServer } from './server.mjs';

const MIN_TEXT_CONTRAST = 4.5;      // WCAG AA for normal text, the standard the canon's own audit holds itself to

const { origin, close } = await startServer();
const browser = await launchBrowser();

const failures = [];
let checks = 0;
const expect = (ok, name, detail) => { checks += 1; if (ok) return; failures.push(`${name}: ${detail}`); console.log(`FAIL  ${name}: ${detail}`); };

// Measured inside the page, where the engine's own computed colours are: text colour, the first opaque background up the
// tree, their WCAG contrast ratio, and whether that background is the theme's violet "action" fill.
const measure = (page, selector) => page.evaluate((sel) => {
  const el = document.querySelector(sel);
  const rgba = (c) => { const n = c.match(/[\d.]+/g).map(Number); return { r: n[0], g: n[1], b: n[2], a: n.length > 3 ? n[3] : 1 }; };
  const lin = (v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; };
  const lum = (c) => 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
  let bgNode = el, bg = rgba(getComputedStyle(bgNode).backgroundColor);
  while (bg.a === 0 && bgNode.parentElement) { bgNode = bgNode.parentElement; bg = rgba(getComputedStyle(bgNode).backgroundColor); }
  const fg = rgba(getComputedStyle(el).color);
  const probe = document.createElement('i');
  probe.style.background = 'var(--rasika-semantic-action)';
  document.documentElement.append(probe);
  const action = rgba(getComputedStyle(probe).backgroundColor);
  probe.remove();
  const hi = Math.max(lum(fg), lum(bg)), lo = Math.min(lum(fg), lum(bg));
  return { fg: `rgb(${fg.r}, ${fg.g}, ${fg.b})`, bg: `rgb(${bg.r}, ${bg.g}, ${bg.b})`, ratio: (hi + 0.05) / (lo + 0.05),
           violet: bg.r === action.r && bg.g === action.g && bg.b === action.b };
}, selector);

// Transitions would make a measurement catch a colour half way; wait until none is running.
const settle = (page) => page.evaluate(() => Promise.all(document.getAnimations().map((a) => a.finished.catch(() => {}))));

/** Put the pointer in the state asked for, measure, then release the mouse away from the element (so nothing is clicked). */
async function inState(page, selector, { hover = false, down = false }) {
  if (hover) await page.hover(selector); else await page.mouse.move(1, 1);
  if (down) await page.mouse.down();
  await settle(page);
  const m = await measure(page, selector);
  if (down) { await page.mouse.move(1, 1); await page.mouse.up(); }
  return m;
}

try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
  await page.goto(`${origin}/examples/website/index.html`, { waitUntil: 'networkidle' });

  for (const mode of ['dark', 'light']) {
    await page.evaluate((m) => { document.documentElement.dataset.theme = m; }, mode);
    const tag = (s) => `${mode}: ${s}`;

    // ---- A real button (the gallery's theme switch). aria-pressed and aria-selected are set directly: the page's own
    // click handler would also change the theme, and nothing here may click.
    const sw = '#switch';
    const setup = (pressed, selected) => page.evaluate(([p, s]) => {
      const b = document.getElementById('switch');
      b.setAttribute('aria-pressed', String(p));
      if (s) b.setAttribute('aria-selected', 'true'); else b.removeAttribute('aria-selected');
    }, [pressed, selected]);
    const legible = (m, name) => expect(m.ratio >= MIN_TEXT_CONTRAST, tag(name), `text ${m.fg} on ${m.bg} is ${m.ratio.toFixed(2)}:1 (need ${MIN_TEXT_CONTRAST})`);
    const violet = (m, name, want = true) => expect(m.violet === want, tag(name), `background ${m.bg} is ${m.violet ? '' : 'not '}the action violet (expected ${want ? 'violet' : 'not violet'})`);

    await setup(false, false);
    legible(await inState(page, sw, {}), 'button at rest is legible');
    const hovered = await inState(page, sw, { hover: true });
    legible(hovered, 'hovered button is legible'); violet(hovered, 'hovered (not pressed) button is not violet', false);
    const held = await inState(page, sw, { hover: true, down: true });
    legible(held, 'a button held down with the mouse is legible'); violet(held, 'a button held down with the mouse is violet');

    await setup(true, false);
    const p0 = await inState(page, sw, {});
    legible(p0, 'pressed (aria-pressed) button is legible'); violet(p0, 'pressed button is violet');
    const p1 = await inState(page, sw, { hover: true });
    legible(p1, 'pressed AND hovered button is legible (the original defect)'); violet(p1, 'pressed AND hovered button stays violet');
    const p2 = await inState(page, sw, { hover: true, down: true });
    legible(p2, 'pressed, hovered and held down is legible'); violet(p2, 'pressed, hovered and held down stays violet');

    await setup(true, true);
    for (const [label, s] of [['at rest', {}], ['hovered', { hover: true }], ['held down', { hover: true, down: true }]]) {
      legible(await inState(page, sw, s), `pressed AND selected button ${label} is legible (the second defect)`);
    }
    await setup(false, false);

    // ---- Every pointer-pressed component in the matrix behaves like the button.
    for (const c of ['rk-button', 'rk-tab']) {
      const sel = `.${c}[data-state="normal"]`;
      legible(await inState(page, sel, { hover: true }), `${c}: hovered is legible`);
      const h = await inState(page, sel, { hover: true, down: true });
      legible(h, `${c}: held down is legible`); violet(h, `${c}: held down is violet`);
    }

    // ---- Containers, inputs and editors are never repainted by a held mouse button, whose :active also matches the
    // ancestors of whatever is pressed: a click-drag inside a code editor must not turn the editor violet or hide its text.
    for (const c of ['rk-code-editor', 'rk-panel', 'rk-card', 'rk-input']) {
      const sel = `.${c}[data-state="normal"]`;
      const h = await inState(page, sel, { hover: true });
      legible(h, `${c}: hovered is legible`);
      const d = await inState(page, sel, { hover: true, down: true });
      legible(d, `${c}: with the mouse held down inside it, is legible`); violet(d, `${c}: with the mouse held down inside it, is not repainted violet`, false);
    }
  }
} finally {
  await browser.close();
  close();
}

if (failures.length) {
  console.error(`\n${failures.length} of ${checks} state checks failed.`);
  process.exit(1);
}
console.log(`all ${checks} state checks passed`);
