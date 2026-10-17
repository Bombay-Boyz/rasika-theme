# Changelog

This project follows the PVP. The public surface is `Rasika`, the generated `--rasika-*` CSS variables and
`tokens/*.json`; everything under `Rasika.Core.*` and `Rasika.Adapter.*` may change in a minor release.

## Unreleased

- `withPortFds`: the whole acquisition sequence is now exception-safe. Signal handlers, the reader thread and the
  session modes are each released by their own `bracket`; a failure while entering the terminal (for example a first
  write to a dead terminal) used to leave SIGTERM/SIGHUP handlers installed and could hang the caller in cleanup.
- `setWinsize` returns `False` for dimensions outside `1 .. 65535` instead of wrapping them into a different size.
- Input limits (`Limits`, `escapeMicros`) are normalised at the boundary: values below 1 behave as 1, a negative escape
  timeout as 0 (it previously meant "wait forever", so a lone Escape was never delivered). Valid ranges are documented.
- `rasika-generate --check`: unreadable generated files are reported through the typed `cannot read PATH: ...` error
  (reads are forced inside the handler) instead of an unstructured exception.
- Packaging: `docs/generated/*.md` and `examples/website/index.html` are now in the source distribution; without them
  the unpacked package failed its own drift test and `rasika-generate --check`.
- CI: the vty adapter is a required job; HLint covers `port/`, `spike/` and `rasika-theme-vty/`; a new `sdist` job
  validates, unpacks and builds/tests the source distribution; `scripts/test-generate.sh` covers the generator's
  failure paths.
- New opt-in benchmark `rasika-theme-bench` (`cabal bench`): parser throughput and presenter output. Not a CI gate.

## 0.4.0.0

- New sub-library `rasika-theme:port` (POSIX): `Rasika.Terminal.Port` (`withPort`, `Port`, `PortEvent`),
  `Posix.Raw` (raw mode with restore), `Posix.Winsize` (the one foreign call, `ioctl(TIOCGWINSZ)`, via `capi`).
- New pure modules in the core: `Session` (mode enter/leave), `Clipboard` (OSC 52, base64), `Present` (frames to bytes,
  synchronized output, `invalidate`); `Input.awaitingTimeout`; `Input.Encode.encodeUtf8`.
- New executable `rasika-spike` and `docs/stage0.md`: the gate measurements for ADR 0001.
- New test suite `rasika-theme-port-test`: the real port on a pseudo-terminal (14 examples).
- Found by the pty tests and fixed: GHC's `hSetBuffering NoBuffering` on a terminal handle clears ICANON before the
  "original" attributes were saved (so they were restored wrongly); restoring attributes and closing handles on a
  hung-up terminal raise EIO and must not replace the body's result. Also found: a resize must invalidate the screen even
  when the size is unchanged (the first version of that test did not detect its mutant).
- Bumped to 0.4.0.0: `Port` is new API and `Rasika.Terminal.Input` exports one more name.

## 0.3.3.0

- `Rasika.Terminal.Input`: pure incremental input parser (`feed`, `flush`, `parseAll`) with `Event`, `Key`, `Mods`,
  `Phase`; understands UTF-8, xterm/VT keys, kitty keyboard protocol, SGR mouse, bracketed paste, focus events and
  probe replies (cursor position, OSC, device attributes). Bounded by `Limits`.
- `Rasika.Terminal.Input.Encode`: the exact inverse on canonical events, for tests and keystroke injection.
- Laws: round trip; chunk independence on arbitrary bytes; buffer bound; paste split at every position; mutation-tested.
- Found and resolved while writing the round-trip law: modified F3 as `CSI 1;m R` collides with a cursor report; the
  canonical form is `CSI 13;m ~`.
- New dependency: `bytestring` (a GHC boot library).

## 0.3.2.0

- `Rasika.Terminal.Frame`: cells, rows and frames whose invariants hold by construction (ADR 0001).
- `Rasika.Terminal.Diff`: `diffFrame` (minimal; rewrites any overlapped wide cell in full) and `encode`.
- `Rasika.Terminal.Model`: executable reference semantics of a screen, with `Garbled` modelling half-overwritten
  wide characters so no diff can silently depend on terminal repair behaviour.
- Tests: the screen-level law, the byte-level law through an independent emulator, resize, an independent
  "no unchanged cell rewritten" oracle, regressions, goldens, a 12,000-cell scale case; both laws mutation-tested.

## 0.3.1.0

- `Rasika.Terminal.Scheme`: automatic light/dark (OSC 11 reply parser, `COLORFGBG`, precedence, brand default).
- `Rasika.Terminal.look`: component visual contracts as terminal attributes plus border colour.
- `Rasika.themeOf :: Mode -> Theme`.
- `Rasika.Showcase.frame`: one demo frame rendered by both demos.
- New opt-in package `rasika-theme-vty` 0.1.0.0 (vty 5.38, verified against vty's own colour table).
- `docs/vision.md` and `docs/vision-gaps.md`.

## 0.3.0.0

### Terminal integration (breaking: `Rasika.Adapter.Ansi` is replaced by `Rasika.Terminal`)
- `Rasika.Terminal.Caps.detect`: pure capability detection (NO_COLOR, COLORTERM, TERM, known terminals,
  curly-underline support with `RASIKA_CURLY` override).
- `Rasika.Terminal.Attr`: cell attributes as data; `diff`/`apply` with the law
  `foldl (flip apply) a (diff a b) == b`; `spans` threads terminal state with `mapAccumL`.
- `Rasika.Terminal.resolve`: theme × capabilities tabulated once; graceful at 24-bit, 256, 16 and no colour.
- `enter` / `leave`: OSC 10/11/12/4 session start and OSC 104/110/111/112 restore.
- Demo is now a mini editor frame; `--depth`, `--curly`, `--osc` flags preview degradation.
- `Rasika.Core.Terminal` renamed `Rasika.Core.Palette16`.

## 0.2.1.0

- **Brand decisions, guide wins:** light-theme keyword/string/red keep the guide's values (8 text pairs waived).
  `semantic.current`, `editor.cursor` and `editor.active-tab-marker` are the guide's raw saffron `#F4B03E` in
  BOTH themes (previously the darker text tier in light) — a visible change in the light theme.
- Contrast waivers grow from 8 to 12 pairs: the four light-theme saffron marks (1.5–1.9:1, non-text).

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
