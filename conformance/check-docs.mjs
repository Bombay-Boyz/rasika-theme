// Documentation links: every relative link and #anchor in every tracked markdown file must resolve. A broken link in a
// reference project is a broken promise, and links rot silently when files move.
//   node check-docs.mjs      (from conformance/; uses git to list the tracked files)
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, statSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const tracked = execFileSync('git', ['ls-files', '*.md'], { cwd: root, encoding: 'utf8' }).split('\n').filter(Boolean)
  .filter((f) => !f.startsWith('conformance/schemas/') && !f.includes('node_modules'));

// GitHub's heading anchors: lower-case, markup and punctuation dropped, spaces to hyphens, duplicates numbered.
const slug = (h) => h.trim().toLowerCase().replace(/[`*_]/g, '').replace(/[^\p{L}\p{N}\- ]/gu, '').replace(/ /g, '-');
const anchorsOf = (text) => {
  const seen = new Map(), out = new Set();
  for (const m of text.replace(/```[\s\S]*?```/g, '').matchAll(/^#{1,6}\s+(.+)$/gm)) {
    const base = slug(m[1]); const n = seen.get(base) ?? 0; seen.set(base, n + 1);
    out.add(n === 0 ? base : `${base}-${n}`);
  }
  return out;
};

const texts = new Map(tracked.map((f) => [f, readFileSync(path.join(root, f), 'utf8')]));
const anchors = new Map([...texts].map(([f, t]) => [f, anchorsOf(t)]));
const problems = [];
let links = 0;
for (const [file, text] of texts) {
  const prose = text.replace(/```[\s\S]*?```/g, ''); // links inside code fences are examples
  for (const m of prose.matchAll(/\]\(([^)\s]+)\)/g)) {
    const target = m[1];
    if (/^(https?:|mailto:)/.test(target)) continue;
    links += 1;
    const [p, frag] = target.split('#');
    const resolved = p ? path.normalize(path.join(path.dirname(file), p)) : file;
    if (p && !existsSync(path.join(root, resolved))) { problems.push(`${file}: ${target} -> no such file`); continue; }
    if (frag && (!p || resolved.endsWith('.md')) && statSync(path.join(root, resolved)).isFile() && !anchors.get(resolved)?.has(frag)) problems.push(`${file}: ${target} -> no such heading`);
  }
}
assert.ok(tracked.length > 15 && links > 100, `suspiciously little checked: ${tracked.length} files, ${links} links`);
assert.deepEqual(problems, []);
console.log(`all ${links} relative links and anchors in ${tracked.length} markdown files resolve`);
