# rasika-theme

*Haskell, savoured.* The Rasika design language as one typed canon with thin, pure adapters. The theme answers "how
should this look?"; the application answers "what does this do?"

From the canon the package generates the CSS variables and component classes, strict DTCG tokens (and Rasika's own JSON), SVG icons, ANSI
and OSC escapes for terminals, and its own reference docs. Colour literals exist in one module only (`Rasika.Core.Brand`).

## Pick your path

| You are building | Start here |
|---|---|
| A website or web app | `docs/tutorials/web.md`: `css/rasika.css` through npm or a plain link |
| Something in another language, or a design tool | `docs/tutorials/any-language.md`: strict DTCG tokens in `dtcg/` |
| A Haskell program | `docs/tutorials/haskell.md` |
| A terminal tool or editor | `docs/integration.md`, `examples/cli`, `examples/editor` |
| A contribution to Rasika itself | `CONTRIBUTING.md` |

What is stable, what has been verified, and what has not: `docs/stability.md`. Something not working: `docs/troubleshooting.md`.

## Try it

```sh
./run-terminal.sh        # editor frame; also: light, --depth=256|16|none, --curly=off, --osc
./run-website.sh         # then open http://127.0.0.1:8000/examples/website/index.html (loopback only)
cabal test all
cabal run rasika-generate -- --check    # generated files must equal the canon
```

## Use it

**Haskell (any UI)**: `import qualified Rasika as R`, then `R.colour R.dark R.Error`, `R.uiColour`, `R.syntaxStyle R.HsHole`.
No RGB literals in application code.

**Terminal**: `Rasika.Terminal` resolves a theme once against what the terminal can do, then gives O(1) attribute lookups.

```haskell
caps <- detectEnv                       -- $NO_COLOR, $COLORTERM, $TERM
let r = resolve caps R.dark
syntaxAttr r R.HsHole                   -- fg, bg and underline for a hole
withTheme putStr caps R.dark (… your session …)   -- palette in; reset out on EVERY exit path, even a crash
```

Colour degrades by meaning, not by nearest match: 24-bit, then xterm-256, then one ANSI slot per meaning, then none
(italic and underline still mark comments and holes). Beyond colour the package carries a pure input parser, a frame
diff and presenter, and a POSIX port (`rasika-theme:port`: raw mode, resize, clipboard) for a terminal editor that owns
its screen; `rasika-theme-vty` adapts the same attributes to vty. See `docs/adr/` and `docs/vision-gaps.md`.

**Web**: link `css/rasika.css` (fonts are self-hosted), set `data-theme="dark|light|auto"` and optionally
`data-density="compact"`, then use `var(--rasika-*)` and the generated classes (`.rk-button`, `.hs-keyword`, …).
`css/dark.css` and `css/light.css` are fixed-theme variants.

## Guarantees

- **One source.** Every generated file is a pure function of the canon; `rasika-generate --check` and the test suite fail on drift.
- **Contrast is tested.** Text meets WCAG AA (4.5:1) and non-text marks 3:1 on every backdrop, except named
  waivers (today: the light-theme saffron "you are here" marks, 1.56-1.89:1; listed with their compensating cue at the top of
  `docs/generated/accessibility.md`). The audit pins `failures == waivers`, and a test confines a waiver to that one mark.
- **Totality.** Closed sums (`Swatch`, `Meaning`, `Syntax`, `Component`, …): a new case is a compile error everywhere it matters.
- **Brand-safe.** Changing saffron or violet's meaning, gradients, shadows and off-grid spacing have no representation
  in `Theme`, and the generated CSS is tested for shadows and gradients.
- **No third-party requests.** Fonts are self-hosted (`assets/fonts`, OFL) and the gallery smoke test fails on any external fetch.
- **States stay legible.** The stylesheet's cascade is tested by computation and in a real browser with real mouse input
  (hover, pressed, selected, held down): a fill and its text colour always come from the same pairing.
- **Hostile input is contained.** The parser, presenter and port have bounded buffers and sizes, a paste that never ends
  cannot freeze the keyboard, and the palette is reset on every exit path. What is guaranteed, how it is tested, and
  what has not been exercised: `docs/robustness.md`.

Where the implementation departs from the brand guide, and why: `docs/decisions.md`. Using the theme from a program that is
not the editor (a CLI, another language, a website): `docs/integration.md`. Changing it: `CONTRIBUTING.md`.

## Architecture

```
Rasika.Core.Brand      the only colour literals; Meaning -> Swatch
Rasika.Core.*          canon: Scale, Typography, Syntax, Editor, Component, Icon, Mark, Diagnostic, ...
Rasika.Core.Canon      one manifest of Entry{name, value, provenance}
Rasika.Adapter.*       Json, Css, Svg, Markdown, Html: pure, total   |   Rasika.Terminal.*: caps, Attr, diff, input, session
Rasika.Build           artifacts :: path -> contents; app/Generate.hs only writes or checks
```

Dependencies point at the core, never back. A new output target is `[Entry] -> [(FilePath, String)]` plus one line in
`Rasika.Build.artifacts`.

## Repository

| Path | Contents |
|---|---|
| `src/`, `port/`, `rasika-theme-vty/` | library, POSIX port (sub-library), opt-in vty adapter (`cabal.project.vty`) |
| `app/`, `examples/`, `spike/`, `bench/` | generator, editor and website examples, terminal-gate spike, benchmark (`cabal bench`) |
| `css/ tokens/ themes/ dtcg/ assets/ docs/generated/` | generated output and brand assets; do not edit by hand |
| `gen/`, `conformance/`, `fixtures/`, `scripts/`, `smoke/`, `api/` | generator filesystem layer, DTCG and npm conformance, clean-room consumer, tooling, browser tests, API snapshot |
| `brand/`, `site/landing/` | the brand guide and the launch page (deployed separately) |
| `docs/` | `decisions.md`, `architecture.md`, `adr/`, `vision*.md`; `design-brief.md` is historical |

## Versioning

PVP; the npm package tracks the first three components. The public surface is `Rasika`, `Rasika.Terminal*`, the generated
`--rasika-*` variables, `dtcg/*.tokens.json` and `tokens/*.json`; everything under `Rasika.Core.*` and `Rasika.Adapter.*` may
change in a minor release. `api/rasika-theme.api` snapshots the exported API and CI compares it. See `docs/stability.md` and `CHANGELOG.md`.

## Engineering notes

`-Werror` is on in `cabal.project` and CI but off for consumers (a future GHC's new warnings must not break them).
CI pins GHC 9.4.7 and runs hlint, shellcheck, the vty adapter, the browser tests of the gallery in Chromium (that it loads, and
that every state resolves legibly), DTCG and npm conformance, a clean-room consumer and a source-distribution round trip; the other
compilers, Firefox, WebKit and the touch test are non-blocking jobs until seen green. The mark (`assets/mark/rasika-mark.png`) is used unmodified: minimum
20px (lockup 24px), clear space 25% of its width; `Rasika.Core.Mark.installedAsset` locates it after installation.

MIT licence. Fonts: SIL OFL 1.1 (`assets/fonts`).
