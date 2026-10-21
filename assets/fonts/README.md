# Self-hosted fonts

The brand's three typefaces, served from this repository so that rendering the brand needs no third-party request.

| Family | Weights | Role | Licence |
|---|---|---|---|
| Fraunces | 600 | brand, display | SIL OFL 1.1 (`OFL-fraunces.txt`) |
| Figtree | 400, 500, 600 | interface | SIL OFL 1.1 (`OFL-figtree.txt`) |
| JetBrains Mono | 400 | code | SIL OFL 1.1 (`OFL-jetbrains-mono.txt`) |

Each weight is two `woff2` files, `latin` and `latin-ext`, declared with `unicode-range` so a browser fetches a subset
only when a page uses it. File names and ranges are defined once in `Rasika.Core.Typography` (`fontFiles`, `fontPath`,
`unicodeRange`); `css/rasika.css` is generated from them, and a test checks every file exists and is a real `woff2`.

## Provenance and updates

The files are the unmodified Google Fonts distribution files as packaged by Fontsource (`@fontsource/fraunces`,
`@fontsource/figtree`, `@fontsource/jetbrains-mono`, 5.3.0, from npm). `SHA256SUMS` lists every file; CI runs
`sha256sum -c SHA256SUMS`.

To update: `npm pack --ignore-scripts @fontsource/<name>@<version>`, copy the `files/<name>-<subset>-<weight>-normal.woff2`
files and its `LICENSE` here, run `sha256sum *.woff2 OFL-*.txt > SHA256SUMS`, then run the tests. If an upstream
`unicode-range` changed, update `unicodeRange` and run `rasika-generate`.

## Using the stylesheet elsewhere

`css/rasika.css` addresses the files as `../assets/fonts/<file>`, so keep `css/` and `assets/` side by side or rewrite
the URLs. Without the files a page still renders in the stack's fallbacks (Georgia, system-ui, ui-monospace).

## Licence

SIL OFL 1.1. The `OFL-*.txt` files carry the text and copyright notices and must stay with the fonts. The repository's
MIT licence does not apply to these files.
