# Integrating Rasika

How to use the theme from a program that is not the Rasika editor: a command-line tool, a build tool, another editor,
a website, or a program in another language. The theme answers "how should this look?"; your program answers "what does
this do?". Everything here is checked by the test suite or by a program in [`examples/`](../examples/) that is built in CI.

## The rules

1. **Ask for a meaning, never a colour.** `colour theme Error`, not `#F0646E`. No RGB literal belongs in application
   code (a test in this repository enforces it for the repository's own code).
2. **Do not configure the theme.** There is no setting for saffron, shadows or gradients, and no way to add one. The
   only choices are the mode (dark or light) and, for components, the density.
3. **Never carry meaning by colour alone.** Every severity also has a word, a glyph or an underline style
   (`Rasika.Core.Diagnostic.appearance`). Keep them: they are what a colour-blind user, a monochrome terminal and
   `NO_COLOR` rely on.
4. **Degrade by meaning.** At 256 colours the nearest cube entry is used. At sixteen colours each meaning has one ANSI
   slot. With no colour, italic and underline remain. Do not write your own fallback.

## Which entry point?

| You are writing | Use | Start from |
|---|---|---|
| A command-line or build tool that prints into the user's scrollback | `Rasika`, `Rasika.Terminal` | [`examples/cli/Main.hs`](../examples/cli/Main.hs) |
| A full-screen terminal program that owns the screen | `Rasika.Terminal`, `rasika-theme:port` | [`examples/editor/Main.hs`](../examples/editor/Main.hs) |
| A website | [`css/rasika.css`](../css/rasika.css) and `data-theme` | [`examples/website/`](../examples/website/) |
| A program in another language | `dtcg/*.tokens.json` (strict DTCG) or `tokens/*.json`, and the conformance fixture | [`docs/tutorials/any-language.md`](tutorials/any-language.md) |
| Another editor or UI toolkit | [`themes/dark.json`](../themes/dark.json), [`themes/light.json`](../themes/light.json) | the section below |

## A command-line or build tool

[`examples/cli/Main.hs`](../examples/cli/Main.hs) is the reference, in about 50 lines. The four things it does:

- **Detect the output handle.** `detectFor stdout` returns `Nothing` for a pipe or a file, and you then write plain text
  with no escape sequences at all. It returns `Just caps` on a terminal, or when the user sets `FORCE_COLOR` or
  `CLICOLOR_FORCE` (anything non-empty except `0`). `NO_COLOR` removes colour but keeps italic and underline,
  which carry meaning. `TERM=dumb` removes colour and italics. `CLICOLOR=0` removes colour on a terminal unless it is forced. The decision itself is
  the pure `detectOutput isTty env`, so you can test your own program without a terminal.
- **Choose the mode from the environment.** `chooseMode env Nothing` uses `RASIKA_THEME`, then `COLORFGBG`, then dark. If
  your program can query the terminal (OSC 11) it passes the reply as the second argument. Query before drawing, only on
  an interactive terminal, and with a timeout.
- **Paint the foreground only.** The user's terminal owns the background, so set `bg = Default` on every attribute you
  use. Do not call `enter` or `enterWith`: they change the user's palette and are for programs that own the screen.
- **Write the meaning in words.** `error`, `warning`, `hole` and `ok` are printed whatever the colour depth.

## A full-screen terminal program

`Rasika.Terminal.resolve` turns a theme and the detected capabilities into O(1) attribute lookups
(`syntaxAttr`, `meaningAttr`, `severityAttr`, `look`). `rasika-theme:port` owns raw mode, resize, the session modes and
clipboard. `enterWith` chooses which parts of the terminal's own configuration to change, and `leaveWith` resets the same
parts:

| Scope | Changes | Reset |
|---|---|---|
| `ScopeForeground` | the default foreground (OSC 10) | OSC 110 |
| `ScopeBackground` | the default background (OSC 11) | OSC 111 |
| `ScopeCursor` | the cursor colour (OSC 12) | OSC 112 |
| `ScopeAnsi16` | the sixteen ANSI colours (OSC 4) | OSC 104 |

`enter` and `leave` use every scope. The reset restores the terminal's configured defaults, not the previous values.

**Handle key events by phase.** The port turns on the kitty keyboard protocol, so a terminal that supports it reports every
key as a `Press` and then a `Release` (and a `Repeat` while held). Act on `Press` and `Repeat`, and ignore `Release`, or each
keystroke is handled twice. Treat `EPaste` bytes as untrusted text, and treat `PClosed` as final (it is sticky). The full
event-handling skeleton, and what hostile input can and cannot do, is in [`docs/robustness.md`](robustness.md).

Prefer `withTheme` (every scope) or `withThemeWith` (the scopes you choose) to calling the pair yourself: they write the
reset on every exit path, including an exception or SIGTERM, so a crash cannot leave the user's terminal recoloured.

## A website

Link [`css/rasika.css`](../css/rasika.css), set `data-theme="dark|light|auto"` (and optionally `data-density="compact"`), and use
`var(--rasika-*)` and the generated classes. Do not re-declare a colour variable. Fonts are self-hosted and the page
makes no third-party request; keep it that way.

## Another language, or another UI toolkit

Everything a port needs is generated from the canon, so a port reads data and never re-derives the grammar:

| File | Contents |
|---|---|
| [`tokens/color.json`](../tokens/color.json), [`tokens/semantic.json`](../tokens/semantic.json) | every swatch, and every meaning mapped to a swatch |
| [`tokens/syntax.json`](../tokens/syntax.json), [`tokens/editor.json`](../tokens/editor.json) | Haskell token classes and editor surfaces |
| [`tokens/terminal.json`](../tokens/terminal.json) | the sixteen ANSI colours, and `degrade.ansi16.*`: the ANSI slot for each meaning |
| [`themes/dark.json`](../themes/dark.json), [`themes/light.json`](../themes/light.json) | the same, with every alias resolved to a literal for one mode |
| [`docs/generated/ansi-conformance.md`](generated/ansi-conformance.md) | the exact escape sequence for every meaning and syntax class, at every colour depth, in both modes |
| [`docs/generated/accessibility.md`](generated/accessibility.md) | the contrast audit (no waivers) |

**A port is conformant when it produces the same attributes as `ansi-conformance.md` for the same meaning.** That table is
generated from the code and checked in CI, so it cannot drift from the Haskell implementation.

Every token records whether the brand guide specified it or this project inferred it (`$provenance`). Treat
`inferred` values as adjustable by the maintainers, not as brand law.

## Choosing dark or light

In order: `RASIKA_THEME=dark|light` (a diagnostic escape hatch, not a setting), then the terminal's own background (an OSC
11 reply, judged by which brand text colour reads better on it), then `COLORFGBG`, then dark. On the web, use
`data-theme="auto"` to follow the operating system.

## Known limits

These are real, listed so that you do not discover them late. Each is tracked in [`docs/vision-gaps.md`](vision-gaps.md) or is a brand
decision.

- **Cell attributes** are foreground, background, italic and an underline shape. There is no bold, strikethrough or
  hyperlink (OSC 8). Whether the brand allows bold is undecided: JetBrains Mono is licensed at weight 400 only.
- **Text width** is not decided here. `mkCell` trusts the width you give it, so use one Unicode-width implementation
  everywhere you build cells (ADR 0002).
- **`rasika-theme:port` is POSIX only.** The rest of the library is portable.
- **Light mode, the "you are here" marks.** They use `SaffronMark`, a deeper saffron that is 3:1 or better on light surfaces
  (decision D4); the brand `Saffron` is unchanged and remains the fill. Never use `SaffronMark` as a fill.
- **Sixteen colours.** Several meanings share a slot by design. [`docs/generated/ansi-conformance.md`](generated/ansi-conformance.md) shows which. Where two
  meanings share a slot, keep the word or the underline that tells them apart.
- **The brand mark and brand guidelines are not licensed for reuse** (see `LICENSE`). The terminal layer never draws the
  mark.
