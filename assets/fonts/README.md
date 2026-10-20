# Self-hosted fonts

The brand's three typefaces, served from this repository so that no page, stylesheet or consumer needs a third-party
network request to render the brand typography.

| Family | Weights used | Role | Licence |
|---|---|---|---|
| Fraunces | 600 | brand / display | SIL OFL 1.1 (`OFL-fraunces.txt`) |
| Figtree | 400, 500, 600 | interface | SIL OFL 1.1 (`OFL-figtree.txt`) |
| JetBrains Mono | 400 | code | SIL OFL 1.1 (`OFL-jetbrains-mono.txt`) |

Each weight ships as two `woff2` files, the `latin` and `latin-ext` subsets. `css/rasika.css` declares them with
`unicode-range`, so a browser downloads a file only when a page uses characters from its subset. The list of files, their
names and the ranges are defined once, in `Rasika.Core.Typography` (`fontFiles`, `fontPath`, `unicodeRange`); the
stylesheet is generated from it and a test checks that every file exists and is a real `woff2`.

## Provenance

The files are the unmodified Google Fonts distribution files, as packaged by the Fontsource project
(`@fontsource/fraunces`, `@fontsource/figtree`, `@fontsource/jetbrains-mono`, version 5.3.0, from the npm registry).
`SHA256SUMS` records the checksum of every file here; CI runs `sha256sum -c SHA256SUMS`, so a corrupted or swapped file
fails the build.

To update a font: download the new package version (`npm pack --ignore-scripts @fontsource/<name>@<version>`), copy the
`files/<name>-<subset>-<weight>-normal.woff2` files and its `LICENSE` over the ones here, regenerate the checksums
(`cd assets/fonts && sha256sum *.woff2 OFL-*.txt > SHA256SUMS`), and re-run the tests. If the `unicode-range` of a
subset changed upstream, update `unicodeRange` in `Rasika.Core.Typography` and run `rasika-generate`.

## Using the stylesheet elsewhere

`css/rasika.css` refers to these files as `../assets/fonts/<file>.woff2`, relative to the stylesheet. Keep `css/` and
`assets/` side by side (the gallery deployment does), or serve the fonts from another path by rewriting those URLs. A
page that loses the files still renders, in the fallback fonts of each stack (Georgia, system-ui, ui-monospace).

## Licence notes

The fonts are licensed under the SIL Open Font License, Version 1.1; the full text and each copyright notice are in the
`OFL-*.txt` files, which must stay with the fonts. The licence permits bundling and redistribution with software; the
fonts may not be sold on their own. This repository's own MIT licence does not apply to these files.
