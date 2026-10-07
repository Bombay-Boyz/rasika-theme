# Changelog

This project follows the PVP. The public surface is `Rasika`, the generated `--rasika-*` CSS variables and
`tokens/*.json`; everything under `Rasika.Core.*` and `Rasika.Adapter.*` may change in a minor release.

## 0.2.0.1

- Dark is now the default regardless of OS setting; `data-theme="auto"` opts in to following the OS.
- Portable across GHC 9.4–9.14 (no `foldl'`).

## 0.2.0.0

### Fidelity (brand guide HTML edition)
- Syntax now uses the guide's tuned per-theme tier (`syn-type`, `syn-function`, `syn-string`, `syn-number`,
  `syn-operator`, `syn-comment`) instead of the table swatches. **Dark syntax colours change.**
- Operators are the guide's quiet lilac, not the text colour; comments are the guide's dimmer `--s-com`.
- Added `on-violet` / `on-saffron` (text on fills). Primary button and status bar rest on solid violet.
- Status chips are pills (`radius.pill`, 999px).
- Warning is now brand-specified (saffron-text), not inferred.

### Editor
- New syntax classes `HsTypeVariable` (italic violet), `HsPunctuation`, `HsPragmaDelimiter` (muted).
- New `Rasika.Core.Editor`: selection tint, current line, line numbers, cursor, active tab, diff, status, REPL.
- New `Rasika.Core.Terminal` and `Rasika.Adapter.Ansi.setPalette`: sixteen semantic ANSI slots via OSC 4.
- `Rasika.uiColour`, `Rasika.UiScope` on the facade; `Colour.mix` (flat percent tints, clamped).

### Accessibility
- Audit now covers the selection wash and text-on-fill. Comments carry an explicit "quiet" 3:1 floor.
- Light-theme waivers are exactly the guide's own values on Raised and the selection wash (8 pairs, ≥4.04:1).

### Packaging
- Hackage-grade metadata, bounds, CI (build, tests, drift check, hlint), GitHub Pages gallery.
- hlint is clean with the Engineering Standard's ban list (`.hlint.yaml`).

## 0.1.0.0
- Phase 1: canon, Haskell API, ANSI, CSS, JSON tokens, SVG icons, generated docs, gallery.
