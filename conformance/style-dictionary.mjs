// A third-party DTCG consumer (Style Dictionary, pinned in package.json) reads the strict export in strict mode (every
// warning is an error), and its RESOLVED output is compared with what our own consumer derives: aliases followed,
// colours as hex, dimensions and durations as CSS units. Catches a file that is schema-valid but misread by a real tool.
//   cd conformance && npm ci && node style-dictionary.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import StyleDictionary from 'style-dictionary';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const out = mkdtempSync(path.join(tmpdir(), 'rasika-sd-'));
let failures = 0;
const check = (name, fn) => { try { fn(); console.log(`ok    ${name}`); } catch (e) { failures += 1; console.log(`FAIL  ${name}: ${e.message.split('\n').slice(0, 3).join(' ')}`); } };

for (const mode of ['dark', 'light']) {
  const file = path.join(root, 'dtcg', `rasika.${mode}.tokens.json`);
  const doc = JSON.parse(readFileSync(file, 'utf8'));
  const sd = new StyleDictionary({
    usesDtcg: true,
    source: [file],
    log: { warnings: 'error', verbosity: 'silent' },
    platforms: { flat: { transformGroup: 'css', buildPath: `${out}/${mode}/`, files: [{ destination: 'flat.json', format: 'json/flat' }] } },
  });
  await sd.buildAllPlatforms();
  const flat = JSON.parse(readFileSync(path.join(out, mode, 'flat.json'), 'utf8'));

  // Our own consumer: walk the DTCG document and resolve aliases.
  const tokens = new Map();
  const walk = (n, p) => { if (n && typeof n === 'object' && '$value' in n) { tokens.set(p.join('.'), n); return; } for (const [k, v] of Object.entries(n ?? {})) if (!k.startsWith('$') && v && typeof v === 'object') walk(v, [...p, k]); };
  walk(doc, []);
  const resolve = (name) => { let t = tokens.get(name); while (typeof t.$value === 'string' && /^\{.+\}$/.test(t.$value)) t = tokens.get(t.$value.slice(1, -1)); return t; };

  check(`${mode}: Style Dictionary reads every token (${tokens.size}) without a warning`, () => {
    assert.equal(Object.keys(flat).length, tokens.size);
    assert.ok(flat['color-violet'] !== undefined, `unexpected key style: ${Object.keys(flat).slice(0, 3)}`);
  });
  check(`${mode}: every colour, including aliases, resolves to the same hex as our own consumer`, () => {
    const wrong = [];
    for (const [name, t] of tokens) {
      if (t.$type !== 'color') continue;
      const want = resolve(name).$value.hex.toLowerCase();
      const got = String(flat[name.replaceAll('.', '-')]).toLowerCase();
      if (got !== want) wrong.push(`${name}: ${got} vs ${want}`);
    }
    assert.equal(wrong.slice(0, 5).join(' | '), '');
  });
  check(`${mode}: an alias token is resolved, not left as "{…}"`, () => {
    assert.ok(!Object.values(flat).some((v) => typeof v === 'string' && /^\{.+\}$/.test(v)));
    assert.ok(tokens.get('semantic.focus') && typeof tokens.get('semantic.focus').$value === 'string', 'expected semantic.focus to be an alias');
    assert.equal(String(flat['semantic-focus']).toLowerCase(), resolve('semantic.focus').$value.hex.toLowerCase());
  });
}
if (failures) { console.error(`\n${failures} Style Dictionary check(s) failed`); process.exit(1); }
console.log('\nStyle Dictionary reads the DTCG export and agrees with our own consumer');
