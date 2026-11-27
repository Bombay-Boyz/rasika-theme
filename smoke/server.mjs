// Static server laid out exactly like the GitHub Pages deployment (.github/workflows/pages.yml): only /css, /assets and
// /examples/website exist, so anything the page needs from elsewhere in the repository is a 404 here, as it would be live.
// Shared by the browser tests (gallery.mjs, states.mjs).
import { readFile } from 'node:fs/promises';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

// GALLERY_ROOT points the server at another package root, e.g. an unpacked source distribution.
export const root = path.resolve(process.env.GALLERY_ROOT ?? path.join(path.dirname(fileURLToPath(import.meta.url)), '..'));
const deployed = ['css', 'assets', 'examples/website'];
const types = { '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.png': 'image/png', '.woff2': 'font/woff2', '.svg': 'image/svg+xml', '.ico': 'image/x-icon', '.json': 'application/json', '.js': 'text/javascript; charset=utf-8' };

/** Start the server on a free loopback port. Resolves to the origin and a function that stops it. */
export async function startServer() {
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
  return { origin: `http://127.0.0.1:${server.address().port}`, close: () => server.close() };
}

/** Launch the browser named by BROWSER (chromium by default; firefox and webkit also work). */
export async function launchBrowser() {
  const { chromium, firefox, webkit } = await import('playwright');
  const kind = { chromium, firefox, webkit }[process.env.BROWSER ?? 'chromium'];
  if (!kind) throw new Error(`BROWSER must be chromium, firefox or webkit (got ${process.env.BROWSER})`);
  const launch = { headless: true };
  if (process.env.CHROMIUM_PATH) launch.executablePath = process.env.CHROMIUM_PATH;
  if (process.getuid?.() === 0 && kind === chromium) launch.args = ['--no-sandbox'];       // containers run as root
  return kind.launch(launch);
}
