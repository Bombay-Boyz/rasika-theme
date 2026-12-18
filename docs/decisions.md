# Decisions

Where the implementation chooses, infers or departs from the brand guide, and why. The machine-generated list of every
inferred value is [`docs/generated/decisions.md`](generated/decisions.md); this file holds the reasoning.

## Brand sources

| Source | Specifies |
|---|---|
| PDF guide | the 12 table swatches, type scale, 4px spacing, 1px borders, no shadows, radii 6/12/16, icon contract, mark rules |
| HTML guide ([`brand/`](../brand/)) | all of the above plus the tuned tier: `--saffron-text`, `--on-violet`, `--on-saffron`, `--s-kw/type/fn/str/num/op/com`, pill chips, violet status bar, wavy hole underline, diagnostic block |

The tuned tier drives syntax, warnings and text on fills; the table swatches drive surfaces and marks.

## Palette and accessibility

1. **Text meets AA on every backdrop.** Where the guide's value already did, it is kept. Where not, the value moves by
   the smallest step (towards black for accents, towards body text for comments) that reaches 4.55:1 on every ground,
   the selection wash and `OnFill`. Light: saffron ink `#9C5800` (guide `#A85F00`), cardamom ink and string `#28764D`
   (`#2A7D52`), chili `#BE3741` (`#C93A45`), comment `#6E6483` (`#8A7FA0`). Dark: comment `#9388A7` (`#7F7396`).
   `Brand.departures` records the guide's values, the generated provenance shows them, and the tests accept no other
   difference. The earlier candidate `#C33640` for chili measured 4.43:1, so a computed value is used.
2. **"You are here" marks use `SaffronMark`** (cursor, active-tab marker, rail marker; decision D4, 0.6.0.0). The guide
   paints them with raw saffron in both themes; on light surfaces that is 1.5-1.9:1, below WCAG 1.4.11's 3:1, and until
   0.6.0.0 this was four named waivers. The brand colour itself is unchanged: `Saffron` is still `#F4B03E` in both modes
   and still the fill, the logo and the accent. `SaffronMark` is saffron in Dark, and in Light `#B7770A`: the closest
   colour to saffron by perceptual distance (OKLab; searched over all of sRGB) that is at least 3.05:1 on every light
   ground and the selection wash (3.07:1 on the worst). Its hue is saffron's to within 0.3 degrees; it is deeper and more
   saturated. Candidates compared: `#C07300` (2% closer, but fully saturated and 1.7 degrees toward orange) and `#AD7C2C`
   (plain darkening: duller, farther). Never use it as a fill: dark text on it is 4.51:1, barely AA. There are now no
   waivers (`Contrast.waivers` is empty and pinned). To revert: point `Current` and the two editor marks back at
   `Saffron` and restore the four waiver entries.
3. **Comments are ordinary text**: AA, no quieter tier. They are now close to muted text (light `#6E6483` vs `#6B5F82`,
   dark `#9388A7` vs `#9C90B3`) and ANSI slots 7 and 8 nearly coincide; italics still set comments apart.
4. **Essential and decorative borders.** `Border` is a decorative hairline, exempt from 1.4.11. `Boundary`
   (`LineStrong`, at least 3:1 on every ground) is the edge of input, select, checkbox and radio, where the edge
   identifies the control (`Component.essentialBoundary`). A disabled control returns to the hairline.
5. **Selection wash**: violet over ink, 15% dark and 8% light, the strongest at which every text meaning keeps AA (audited).

## Inferred values (the guide is silent)

| Decision | Value | Reason |
|---|---|---|
| Radii `small`, `flush` | 4px, 0 | badges and editor surfaces need two more than the guide names |
| Focus ring | 2px, offset 4px, violet | WCAG 2.4.11; the PDF says focus is violet |
| Motion | 100/160/240ms, ease-out | the guide sets none; calm, no bounce |
| `Label`, `Caption` | 14/500/1.3, 12/400/1.5 | derived from the type scale |
| Wordmark tracking | -0.02em | the guide says "tight" |
| Diff and status colours | cardamom, chili, indigo | colour is never the only cue |
| Icon geometry | 16 authored paths | the guide shows pictures, not geometry |
| Mark colour | the asset's own orange | used unmodified; it is not `#F4B03E` |

## Terminal

| Decision | Value | Reason |
|---|---|---|
| Library-agnostic | `Attr` and `Colour` data | an adapter for a TUI library is one function |
| `NO_COLOR` | colour off, attributes kept | italic and underline remain the second cue |
| Curly underline | known terminals only | an unsupported `4:3` degrades unpredictably; a straight line always shows |
| 16-colour planes | not painted | the terminal's own background is the only reliable plane |
| 16-colour slots | by meaning | violet 35, indigo 34, saffron 33, cardamom 32, chili 31, lotus 95 (`Rasika.Core.Palette16`) |
| Underline colour | not modelled | every brand underline takes its text colour |
| Session | OSC 10/11/12/4 in, 104/110/111/112 out | a reset to the terminal's defaults, not a restore of earlier custom colours |
| Session scopes | `enterWith` / `leaveWith` take `PaletteScope`s; `enter` / `leave` use all | a program that prints into scrollback must not repaint the user's terminal |
| Output detection | `detectOutput isTty env`: a pipe or file is `Nothing` (no escapes) unless `FORCE_COLOR` or `CLICOLOR_FORCE` | `Caps` cannot say "no attributes", so "not a terminal" is a separate answer |
| `FORCE_COLOR=0` | not a force | `0` and empty mean "unset", as most tools read them |
| Sixteen-colour map | `Palette16.ansiSlot`, published as `degrade.ansi16.*` | one source for the terminal, the tokens and ports |
| Cells | `mkCell` rejects control characters | `controlGlyph` gives callers a safe display form (`U+2400` pictures, `U+FFFD` for C1) |

## Robustness

| Decision | Value | Reason |
|---|---|---|
| Over-long CSI / OSC | one `EUnknown`, then the tail is discarded to its terminator | the tail used to re-enter as typed characters |
| Unterminated paste | `abortPaste` after `pasteIdleMicros`, default 2 s (`<= 0` disables) | a lost terminator froze the keyboard; generous, so a slow paste is not cut |
| Kitty private-use codes (U+E000 to U+F8FF) | `EUnknown`, never `KChar` | they name keys without a character (keypad, media, lock) and would be inserted as text |
| `maxDimension` | 2048 in each direction; `COLUMNS` / `LINES` at most five digits | presenting a frame costs its area; a kernel-maximum size ran for minutes, and `reads` at `Int` wraps |
| End of input | a sticky state (`PClosed` on every later read) | a one-shot event left the next read blocked forever |
| Key phases | the port requests press, repeat and release; consumers ignore `Release` | release events are useful to some programs; filtering is one line ([`docs/robustness.md`](robustness.md)) |
| Palette | `withTheme` / `withThemeWith` bracket `enter` / `leave` | the pair alone reset the terminal only on the happy path |
| Hover specificity | the hover condition sits in `:where()`; `:active` only on buttons and tabs | a bare hover outranked pressed and selected states, and `:active` matches ancestors |
| State fills | a state that changes the fill also states the text colour | two states that apply together must not mix one's fill with the other's text |
| Generator | template validated first, CRLF normalised, atomic per-file writes | a bad template used to truncate a tracked file, or silently leave markers unexpanded |

## Packaging and tooling

- **Fonts are self-hosted** ([`assets/fonts`](../assets/fonts/), OFL, checksummed; provenance and update steps in its README). The CSS makes
  no third-party request and the gallery smoke test fails on any. The landing page does the same ([`scripts/check-landing.sh`](../scripts/check-landing.sh)).
- **`Mark.asset`** is the canon's source-tree name (it appears in tokens and CSS); **`Mark.installedAsset`** is the run-time
  lookup through Cabal `data-files`.
- **[`brand/`](../brand/)** is the reference snapshot the canon was derived from, left as authored; its HTML loads Google Fonts online.
- **Compiler baseline**: required CI jobs pin GHC 9.4.7 and cabal 3.12.1.0. A GHC 9.14 job is a non-blocking canary.
