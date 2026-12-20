// The npm package (ECOSYS-02): what it contains, that its version is the Haskell package's, and that a real bundler can
// consume it from the packed tarball exactly as a user would (npm install <tarball>, then vite build).
//   cd conformance && npm ci && node check-package.mjs        (needs network for vite, as any bundler fixture does)
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, readdirSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const pkg = JSON.parse(readFileSync(path.join(root, 'package.json'), 'utf8'));
let failures = 0;
const check = (name, fn) => { try { fn(); console.log(`ok    ${name}`); } catch (e) { failures += 1; console.log(`FAIL  ${name}: ${e.message.split('\n').slice(0, 3).join(' ')}`); } };
const run = (cmd, args, cwd) => execFileSync(cmd, args, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });

check('the npm version is the first three components of the Cabal version', () => {
  const cabal = readFileSync(path.join(root, 'rasika-theme.cabal'), 'utf8').match(/^version:\s+(\S+)/m)[1];
  assert.equal(pkg.version, cabal.split('.').slice(0, 3).join('.'));
});

// `npm pack --json` prints a one-element ARRAY in npm 10 and 11, and an OBJECT keyed by the package name in npm 12 (found on a Mac with
// npm 12.2.3); both carry the same entry. Accept either, and when the output is neither say exactly what it was (and which npm) instead
// of crashing on `undefined`.
const npmVersion = run('npm', ['--version'], root).trim();
const packJson = (args, cwd = root) => {
  const raw = run('npm', ['pack', '--json', '--ignore-scripts', ...args], cwd);
  let parsed;
  try { parsed = JSON.parse(raw); } catch { throw new Error(`npm ${npmVersion}: "npm pack --json" did not print JSON; first 300 characters: ${JSON.stringify(raw.slice(0, 300))}`); }
  const entry = Array.isArray(parsed) ? parsed[0] : ('files' in parsed || 'filename' in parsed ? parsed : Object.values(parsed)[0]);
  if (!entry) throw new Error(`npm ${npmVersion}: "npm pack --json" printed no package entry: ${JSON.stringify(raw.slice(0, 300))}`);
  return entry;
};
const packed = packJson(['--dry-run']);
if (!Array.isArray(packed.files)) throw new Error(`npm ${npmVersion}: the pack entry has no file list; its keys are ${Object.keys(packed)}`);
const files = packed.files.map((f) => f.path);
const has = (p) => files.includes(p);
check('the package ships the CSS, both DTCG files, the Rasika JSON, the fonts with their licences, the icons and the licence', () => {
  for (const p of ['css/rasika.css', 'css/dark.css', 'css/light.css', 'dtcg/rasika.dark.tokens.json', 'dtcg/rasika.light.tokens.json', 'themes/dark.json', 'tokens/color.json',
    'assets/fonts/figtree-latin-400-normal.woff2', 'assets/fonts/OFL-figtree.txt', 'assets/icons/sprite.svg', 'LICENSE', 'package.json']) assert.ok(has(p), `${p} is missing`);
});
check('the package does NOT ship the brand mark (the licence excludes it), nor any source, test, script or VCS file', () => {
  const forbidden = files.filter((f) => /^assets\/mark\//.test(f) || /^(src|app|test|port|spike|smoke|scripts|site|brand|examples|docs|conformance|fixtures|\.git|\.github|dist-newstyle)\b/.test(f) || /\.(hs|cabal|sh|mjs)$/.test(f));
  assert.deepEqual(forbidden, []);
});
check('every font file the CSS names is in the package', () => {
  const css = readFileSync(path.join(root, 'css', 'rasika.css'), 'utf8');
  const urls = [...css.matchAll(/url\(["']?\.\.\/assets\/fonts\/([^"')]+)["']?\)/g)].map((m) => `assets/fonts/${m[1]}`);
  assert.ok(urls.length > 5, 'expected the CSS to reference the self-hosted fonts');
  assert.deepEqual(urls.filter((u) => !has(u)), []);
});
check(`the package is small (${packed.size} bytes packed)`, () => assert.ok(packed.size < 1_000_000));

// A real consumer: install the tarball into a scratch project and build it with Vite.
check('a Vite project that imports the package CSS builds, and emits the fonts it references', () => {
  const work = mkdtempSync(path.join(tmpdir(), 'rasika-vite-'));
  const tarball = path.join(work, packJson(['--pack-destination', work]).filename);
  const app = path.join(work, 'app');
  mkdirSync(app);
  writeFileSync(path.join(app, 'package.json'), JSON.stringify({ name: 'consumer', private: true, type: 'module' }));
  run('npm', ['install', '--no-audit', '--no-fund', '--silent', tarball, 'vite@6.3.5'], app);
  writeFileSync(path.join(app, 'index.html'), '<!doctype html><html data-theme="dark"><head><meta charset="utf-8"><title>t</title></head><body><button class="rk-button">Hello</button><script type="module" src="./main.js"></script></body></html>');
  writeFileSync(path.join(app, 'main.js'), "import '@bombay-boyz/rasika-theme/css/rasika.css';\n");
  run('npx', ['vite', 'build', '--logLevel', 'error'], app);
  const out = readdirSync(path.join(app, 'dist', 'assets'));
  assert.ok(out.some((f) => f.endsWith('.css')), 'no CSS emitted');
  assert.ok(out.filter((f) => f.endsWith('.woff2')).length >= 5, `fonts not emitted: ${out.join(', ')}`);
  const css = readFileSync(path.join(app, 'dist', 'assets', out.find((f) => f.endsWith('.css'))), 'utf8');
  assert.ok(!css.includes('../assets/fonts'), 'a font URL was left unresolved');
  assert.ok(css.includes('--rasika-'), 'the tokens are missing from the built CSS');
});
check('the exports map resolves the documented subpaths and refuses undocumented ones', () => {
  const work = mkdtempSync(path.join(tmpdir(), 'rasika-exports-'));
  const tgz = packJson(['--pack-destination', work]).filename;
  writeFileSync(path.join(work, 'package.json'), JSON.stringify({ name: 'c2', private: true, type: 'module' }));
  run('npm', ['install', '--no-audit', '--no-fund', '--silent', path.join(work, tgz)], work);
  writeFileSync(path.join(work, 't.mjs'), `import { createRequire } from 'node:module';
const r = createRequire(import.meta.url);
const ok = ['css/rasika.css','dtcg/rasika.dark.tokens.json','themes/light.json','assets/icons/sprite.svg'].map((p) => r.resolve('@bombay-boyz/rasika-theme/' + p));
let refused = false; try { r.resolve('@bombay-boyz/rasika-theme/src/Rasika.hs'); } catch { refused = true; }
console.log(JSON.stringify({ n: ok.length, refused }));`);
  const out = JSON.parse(run('node', ['t.mjs'], work));
  assert.deepEqual(out, { n: 4, refused: true });
});

if (failures) { console.error(`\n${failures} package check(s) failed`); process.exit(1); }
console.log('\nall package checks pass');
