# rasika-theme

*Haskell, savoured.* The Rasika design language as one typed canon with thin, pure adapters. The theme answers "how
should this look?"; the application answers "what does this do?"

From the canon the package generates the CSS variables and component classes, strict DTCG tokens (and Rasika's own JSON), SVG icons, ANSI
and OSC escapes for terminals, and its own reference docs. Colour literals exist in one module only (`Rasika.Core.Brand`).

## Pick your path

| You are building | Start here |
|---|---|
| A website or web app | [`docs/tutorials/web.md`](docs/tutorials/web.md): [`css/rasika.css`](css/rasika.css) through npm or a plain link |
| Something in another language, or a design tool | [`docs/tutorials/any-language.md`](docs/tutorials/any-language.md): strict DTCG tokens in [`dtcg/`](dtcg/) |
| A Haskell program | [`docs/tutorials/haskell.md`](docs/tutorials/haskell.md) |
| A terminal tool or editor | [`docs/integration.md`](docs/integration.md), [`examples/cli`](examples/cli/), [`examples/editor`](examples/editor/) |
| A contribution to Rasika itself | [`CONTRIBUTING.md`](CONTRIBUTING.md) |

What is stable, what has been verified, and what has not: [`docs/stability.md`](docs/stability.md). Something not working: [`docs/troubleshooting.md`](docs/troubleshooting.md).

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
its screen; [`rasika-theme-vty`](rasika-theme-vty/) adapts the same attributes to vty. See [`docs/adr/`](docs/adr/) and [`docs/vision-gaps.md`](docs/vision-gaps.md).

**Web**: link [`css/rasika.css`](css/rasika.css) (fonts are self-hosted), set `data-theme="dark|light|auto"` and optionally
`data-density="compact"`, then use `var(--rasika-*)` and the generated classes (`.rk-button`, `.hs-keyword`, …).
[`css/dark.css`](css/dark.css) and [`css/light.css`](css/light.css) are fixed-theme variants.

## Guarantees

- **One source.** Every generated file is a pure function of the canon; `rasika-generate --check` and the test suite fail on drift.
- **Contrast is tested.** Text meets WCAG AA (4.5:1) and non-text marks 3:1 on every backdrop, with no waivers
  (the light theme's "you are here" marks use a deeper saffron, `SaffronMark`; the brand saffron is unchanged). The audit pins
  `failures == waivers`, so any future exception must be added by name.
- **Totality.** Closed sums (`Swatch`, `Meaning`, `Syntax`, `Component`, …): a new case is a compile error everywhere it matters.
- **Brand-safe.** Changing saffron or violet's meaning, gradients, shadows and off-grid spacing have no representation
  in `Theme`, and the generated CSS is tested for shadows and gradients.
- **No third-party requests.** Fonts are self-hosted ([`assets/fonts`](assets/fonts/), OFL) and the gallery smoke test fails on any external fetch.
- **States stay legible.** The stylesheet's cascade is tested by computation and in a real browser with real mouse input
  (hover, pressed, selected, held down): a fill and its text colour always come from the same pairing.
- **Hostile input is contained.** The parser, presenter and port have bounded buffers and sizes, a paste that never ends
  cannot freeze the keyboard, and the palette is reset on every exit path. What is guaranteed, how it is tested, and
  what has not been exercised: [`docs/robustness.md`](docs/robustness.md).

Where the implementation departs from the brand guide, and why: [`docs/decisions.md`](docs/decisions.md). Using the theme from a program that is
not the editor (a CLI, another language, a website): [`docs/integration.md`](docs/integration.md). Changing it: [`CONTRIBUTING.md`](CONTRIBUTING.md).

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
| [`src/`](src/), [`port/`](port/), [`rasika-theme-vty/`](rasika-theme-vty/) | library, POSIX port (sub-library), opt-in vty adapter (`cabal.project.vty`) |
| [`app/`](app/), [`examples/`](examples/), [`spike/`](spike/), [`bench/`](bench/) | generator, editor and website examples, terminal-gate spike, benchmark (`cabal bench`) |
| `css/ tokens/ themes/ dtcg/ assets/ docs/generated/` | generated output and brand assets; do not edit by hand |
| [`gen/`](gen/), [`conformance/`](conformance/), [`fixtures/`](fixtures/), [`scripts/`](scripts/), [`smoke/`](smoke/), [`api/`](api/) | generator filesystem layer, DTCG and npm conformance, clean-room consumer, tooling, browser tests, API snapshot |
| [`brand/`](brand/), [`site/landing/`](site/landing/) | the brand guide and the launch page (deployed separately) |
| [`docs/`](docs/) | `decisions.md`, `architecture.md`, `adr/`, `vision*.md`; `design-brief.md` is historical |

## Versioning

PVP; the npm package tracks the first three components. The public surface is `Rasika`, `Rasika.Terminal*`, the generated
`--rasika-*` variables, `dtcg/*.tokens.json` and `tokens/*.json`; everything under `Rasika.Core.*` and `Rasika.Adapter.*` may
change in a minor release. [`api/rasika-theme.api`](api/rasika-theme.api) snapshots the exported API and CI compares it. See [`docs/stability.md`](docs/stability.md) and [`CHANGELOG.md`](CHANGELOG.md).

## Engineering notes

`-Werror` is on in `cabal.project` and CI but off for consumers (a future GHC's new warnings must not break them).
CI pins GHC 9.4.7 and runs hlint, shellcheck, the vty adapter, the browser tests of the gallery in Chromium, Firefox and WebKit (that it loads, and
that every state resolves legibly), DTCG and npm conformance, a clean-room consumer and a source-distribution round trip, a phone-width touch test, GHC 9.6 to 9.12 and macOS; a GHC 9.14 canary is the only non-blocking job. The mark (`assets/mark/rasika-mark.png`) is used unmodified: minimum
20px (lockup 24px), clear space 25% of its width; `Rasika.Core.Mark.installedAsset` locates it after installation.

MIT licence. Fonts: SIL OFL 1.1 ([`assets/fonts`](assets/fonts/)).
