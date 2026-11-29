// Conformance of the strict DTCG export (dtcg/*.tokens.json), run from a program that shares no code with the Haskell
// generator:
//   1. every file validates against the specification's OWN JSON Schema (2025.10, vendored in schemas/);
//   2. the rules a JSON Schema cannot state, checked from the specification text: names, aliases resolve to tokens of
//      the same type, no cycles, every token has a type;
//   3. the export agrees with Rasika's own JSON (themes/*.json, tokens/*.json) value for value;
//   4. the validator is live: it REJECTS mutated copies, and it rejects the legacy tokens/*.json (which says in
//      docs/robustness.md that it is not strict DTCG: that claim is executed here, not just written).
//
//   cd conformance && npm ci && npm test            (run from anywhere inside the repository checkout or a source archive)
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import Ajv from 'ajv';
import addFormats from 'ajv-formats';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const read = (...p) => JSON.parse(readFileSync(path.join(root, ...p), 'utf8'));
const SPEC = '2025.10';
const FORMAT_ID = `https://www.designtokens.org/schemas/${SPEC}/format.json`;

// --- the specification's schema ------------------------------------------------------------------------------------------
const ajv = new Ajv({ strict: false, allErrors: true });
addFormats(ajv);
const walkFiles = (d) => readdirSync(d).flatMap((n) => (statSync(path.join(d, n)).isDirectory() ? walkFiles(path.join(d, n)) : [path.join(d, n)]));
for (const f of walkFiles(path.join(here, 'schemas', SPEC)).filter((f) => f.endsWith('.json'))) ajv.addSchema(JSON.parse(readFileSync(f, 'utf8')));
const validate = ajv.getSchema(FORMAT_ID);
assert.ok(validate, `schema ${FORMAT_ID} not registered`);

let checks = 0;
const failures = [];
const check = (name, fn) => { checks += 1; try { fn(); console.log(`ok    ${name}`); } catch (e) { failures.push(`${name}: ${e.message.split('\n').slice(0, 4).join(' ')}`); console.log(`FAIL  ${name}: ${e.message.split('\n').slice(0, 4).join(' ')}`); } };
const errorsOf = (doc) => (validate(doc) ? [] : validate.errors.slice(0, 3).map((e) => `${e.instancePath || '(root)'} ${e.message}`));

// --- tokens of a document --------------------------------------------------------------------------------------------------
const tokens = (doc) => {
  const out = new Map();
  const walk = (node, p) => {
    if (node && typeof node === 'object' && '$value' in node) { out.set(p.join('.'), node); return; }
    for (const [k, v] of Object.entries(node ?? {})) if (!k.startsWith('$') && v && typeof v === 'object') walk(v, [...p, k]);
  };
  walk(doc, []);
  return out;
};
const names = (doc) => {
  const bad = [];
  const walk = (node, p) => { for (const [k, v] of Object.entries(node)) { if (k.startsWith('$')) continue; if (/[{}.]/.test(k)) bad.push([...p, k].join('/')); if (v && typeof v === 'object' && !('$value' in v)) walk(v, [...p, k]); } };
  walk(doc, []);
  return bad;
};
const ref = (v) => (typeof v === 'string' && /^\{[^{}]+\}$/.test(v) ? v.slice(1, -1) : null);
const byte = (c) => Math.round(c * 255);
const hexOf = (c) => `#${c.components.map((x) => byte(x).toString(16).padStart(2, '0')).join('')}`.toUpperCase();

const docs = Object.fromEntries(['dark', 'light'].map((m) => [m, read('dtcg', `rasika.${m}.tokens.json`)]));

for (const [mode, doc] of Object.entries(docs)) {
  check(`${mode}: validates against the DTCG ${SPEC} schema`, () => assert.deepEqual(errorsOf(doc), []));
  const all = tokens(doc);
  check(`${mode}: ${all.size} tokens, none without a type, no forbidden characters in any name`, () => {
    assert.ok(all.size > 100);
    assert.deepEqual([...all].filter(([, t]) => typeof t.$type !== 'string').map(([n]) => n), []);
    assert.deepEqual(names(doc), []);
  });
  check(`${mode}: every alias resolves to a token of the same type, with no cycle`, () => {
    const problems = [];
    for (const [name, t] of all) {
      let target = ref(t.$value), seen = new Set([name]);
      while (target) {
        if (seen.has(target)) { problems.push(`cycle at ${name}`); break; }
        seen.add(target);
        const next = all.get(target);
        if (!next) { problems.push(`${name} -> ${target} is not a token`); break; }
        if (next.$type !== t.$type) problems.push(`${name} is ${t.$type}, ${target} is ${next.$type}`);
        target = ref(next.$value);
      }
    }
    assert.deepEqual(problems, []);
  });
  check(`${mode}: colour components convert back to exactly the stated hex (no rounding drift)`, () => {
    const bad = [...all].filter(([, t]) => t.$type === 'color' && typeof t.$value === 'object' && hexOf(t.$value) !== t.$value.hex.toUpperCase()).map(([n]) => n);
    assert.deepEqual(bad, []);
  });
  check(`${mode}: Rasika's own data is only in the reserved extension space`, () => {
    const stray = [...all].filter(([, t]) => Object.keys(t).some((k) => k.startsWith('$') && !['$type', '$value', '$description', '$extensions'].includes(k))).map(([n]) => n);
    assert.deepEqual(stray, []);
    assert.ok(Object.keys(all.get('color.violet').$extensions).every((k) => k.includes('.')), 'extension keys must be reverse-domain');
  });
}

check('dark and light define the same tokens with the same types', () => {
  const [d, l] = [tokens(docs.dark), tokens(docs.light)];
  assert.deepEqual([...d.keys()], [...l.keys()]);
  assert.deepEqual([...d].filter(([n, t]) => l.get(n).$type !== t.$type).map(([n]) => n), []);
});

// --- agreement with Rasika's own JSON ----------------------------------------------------------------------------------------
check('every colour agrees with tokens/*.json (per mode), every dimension and duration too', () => {
  const problems = [];
  const legacy = new Map(readdirSync(path.join(root, 'tokens')).filter((f) => f.endsWith('.json')).flatMap((f) => [...tokens(read('tokens', f))]));
  let colours = 0, others = 0;
  for (const mode of ['dark', 'light']) {
    for (const [name, t] of tokens(docs[mode])) {
      const want = legacy.get(name)?.$value;
      if (t.$type === 'color' && typeof t.$value === 'object') {
        colours += 1;
        const hex = typeof want === 'object' ? want[mode] : want;
        if (String(hex).toUpperCase() !== t.$value.hex.toUpperCase()) problems.push(`${mode} ${name}: ${t.$value.hex} vs ${JSON.stringify(want)}`);
      } else if ((t.$type === 'dimension' || t.$type === 'duration') && typeof t.$value === 'object') {
        others += 1;
        if (want !== `${t.$value.value}${t.$value.unit}`) problems.push(`${name}: ${t.$value.value}${t.$value.unit} vs ${want}`);
      }
    }
  }
  assert.ok(colours > 40 && others > 10, `too little compared (${colours} colours, ${others} dimensions/durations)`);
  assert.equal(problems.slice(0, 6).join(' | '), '');
});
check('the omitted list plus the typed tokens account for every token in tokens/*.json', () => {
  const legacy = new Set(readdirSync(path.join(root, 'tokens')).filter((f) => f.endsWith('.json')).flatMap((f) => [...tokens(read('tokens', f)).keys()]));
  for (const mode of ['dark', 'light']) {
    const typed = new Set(tokens(docs[mode]).keys());
    const omitted = new Set(Object.keys(docs[mode].$extensions['dev.rasika'].omitted));
    assert.deepEqual([...legacy].filter((n) => !typed.has(n) && !omitted.has(n)), [], `${mode}: tokens neither exported nor listed as omitted`);
    assert.deepEqual([...omitted].filter((n) => typed.has(n)), [], `${mode}: a token is both exported and omitted`);
  }
});

// --- the validator is live ---------------------------------------------------------------------------------------------------
const clone = (o) => structuredClone(o);
const mutate = (fn) => { const d = clone(docs.dark); fn(d); return errorsOf(d).length > 0; };
check('mutation: a stray $provenance property is rejected', () => assert.ok(mutate((d) => { d.color.violet.$provenance = 'specified'; })));
check('mutation: a malformed colour is rejected', () => assert.ok(mutate((d) => { d.color.violet.$value = '#8B5CF6'; })));
check('mutation: a dimension with an unknown unit is rejected', () => assert.ok(mutate((d) => { d.space['1'].$value.unit = 'furlong'; })));
check('mutation: a font weight out of range is rejected', () => assert.ok(mutate((d) => { d.type.body.weight.$value = 5000; })));
check('the legacy tokens/*.json is NOT strict DTCG (docs/robustness.md says so; this proves it)', () => {
  const legacy = read('tokens', 'color.json');
  assert.ok(errorsOf(legacy).length > 0 || [...tokens(legacy)].every(([, t]) => t.$type === undefined), 'legacy unexpectedly validates with types');
  assert.ok([...tokens(legacy)].every(([, t]) => t.$type === undefined && '$provenance' in t));
});

if (failures.length) { console.error(`\n${failures.length} of ${checks} checks failed:\n  ${failures.join('\n  ')}`); process.exit(1); }
console.log(`\nall ${checks} DTCG conformance checks passed (spec ${SPEC})`);
