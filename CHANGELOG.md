# Changelog

This project follows the PVP. The public surface is `Rasika`, the generated `--rasika-*` CSS variables and
`tokens/*.json`; everything under `Rasika.Core.*` and `Rasika.Adapter.*` may change in a minor release.

## 0.6.0.0 - 2026-11-29

### Breaking

- **`Rasika.Terminal.Clipboard.osc52` is bounded and returns `Either ClipboardError ByteString`.** The default limit is 75,000
  raw bytes (exactly 100,000 base64 characters); `osc52With` takes your own. The unbounded entry point is removed. Migrate:
  `either report send (osc52 payload)`.
- **`Rasika.Terminal.Port`: `portClipboard` returns `IO (Either ClipboardError ())`**, and `Config` gains `clipboardLimit`.
- **`Rasika.Core.Token.Val` gains `VWeight`** (font weights; JSON output is unchanged). Exhaustive matches on `Val` need a case.
- **`Rasika.Adapter.Html`** now exports an escaping `Html` type and its helpers; call sites are rebuilt on it. Generated HTML
  changes (see below).
- `rasika-theme-vty` requires `rasika-theme >=0.6 && <0.7`, and its `vty6` flag is now opt-in (it was on by default).

### Added

- **Strict DTCG 2025.10 export** (`dtcg/rasika.{dark,light}.tokens.json`), validated against the specification's JSON Schema
  and read by Style Dictionary 5.8.0 in strict mode (`conformance/`). `docs/dtcg.md` says what is and is not expressible.
- **npm package manifest** (`package.json`, `@bombay-boyz/rasika-theme`): CSS, tokens, DTCG, fonts and icons; not the brand mark.
- **Transactional generator.** Changed files are staged under unique names and replaced atomically with backups; a failure
  rolls back and names anything it could not restore. Concurrent runs are serialised by a lock. Unchanged files are no longer
  rewritten. `--check` reports, and a write removes, obsolete generated files.
- **Public API snapshot** (`api/rasika-theme.api`, `scripts/check-api.sh`) and `docs/stability.md`.
- **Clean-room consumer** (`fixtures/haskell-consumer`, `scripts/test-consumer.sh`), run in CI from the packed archive.
- Tutorials (`docs/tutorials/`), `docs/troubleshooting.md`, `docs/releasing.md`, `scripts/make-source-archive.sh`.
- CI: shellcheck, API snapshot, website-server test, conformance job, Firefox and WebKit legs and a touch test (non-blocking
  until seen green), consumer fixture; `gen/` is linted.

### Changed

- **`run-website.sh` serves only the gallery** (a staged copy of `css/`, `assets/`, `examples/website/`) and binds to
  `127.0.0.1`. `scripts/stage-site.sh` is shared with the Pages workflow.
- **Generated gallery HTML:** tables have captions, `thead`/`tbody` and `scope`; decorative icons are `aria-hidden`; colour swatches
  have accessible names; scrolling regions are focusable and named. The theme toggle keeps one label and reports state with
  `aria-pressed`. The sprite is `aria-hidden`.
- **No contrast waivers.** The light theme's "you are here" marks (caret, active-tab marker, rail marker; the `current`
  meaning) now use a new swatch, `SaffronMark` (decision D4): saffron in Dark, `#B7770A` in Light, the closest colour to
  saffron by OKLab distance that is 3:1 on every light ground (3.07:1 worst; was 1.56). The brand `Saffron` is unchanged in both
  themes and still the fill and the logo. `semantic.current`, `editor.cursor` and `editor.active-tab-marker` change in the light
  files (CSS, JSON, DTCG); the 256-colour fallback of `current` in Light moves from index 215 to 136. To revert, see
  `docs/decisions.md` item 2. The accessibility report now says "None".
- **Stylesheet:** a `forced-colors: active` block restates focus, selection and error/warning/disabled cues with outlines and
  border styles. Nothing changes outside forced-colour mode.

### Added (review pass)

- **API documentation to 100% for every public module** (`Rasika`, `Rasika.Terminal*`; it was 40 to 60% on the facade and the
  terminal modules) and no broken Haddock references. `scripts/check-docs-coverage.sh` is a CI gate.
- **Tests for what coverage showed was untested:** the `Theme` helpers (`dark`, `light`, `withDensity`, `raw`, `groundRgb`,
  `syntaxRgb`), the waiver section of the report (now a pure function, `waiverSection`), the typed-hole row of the showcase, the
  module layering (with an exception list that cannot rot), import cycles, Core purity, and that every generated file is in a
  generated directory.
- **Repository hygiene:** `SECURITY.md`, `CODE_OF_CONDUCT.md`, `.github/CODEOWNERS`, a pull-request template, issue templates,
  `.editorconfig` and `scripts/check-style.sh` (whitespace, line endings, final newline; a CI gate).
- **Clickable documentation:** repository references in the docs are now links, and `conformance/check-docs.mjs` fails CI
  when a relative link or `#anchor` in any markdown file does not resolve.
- `docs/architecture.md` states the module layering the new test enforces.

### Changed (review pass)

- **Type sizes are `rem` in the generated CSS** (identical at the default 16px root: 14px is `0.875rem`) so text follows the user's
  own browser font-size setting; the base text properties moved from `html` to `body` so the root size is the user's. The JSON
  and DTCG tokens still say px. New value kind `VFontSize` (exhaustive matches on `Val` need a case). A browser check confirms
  14px at the default and 17.5px at a 125% root.
- The gallery's theme button has `type="button"`.
- `docs/robustness.md`, the README and `docs/releasing.md` no longer describe the Firefox, WebKit, touch and GHC 9.6 to 9.12
  jobs as non-blocking.

### Fixed (found on a Mac)

- `scripts/test-generate.sh` and `scripts/check-landing.sh` used GNU-only `sed -i`, `0,/re/` addresses, `touch -d`, `stat -c` and
  `sha256sum`; they now work with both GNU and BSD tools (macOS). The generator itself was not at fault.
- `conformance/check-package.mjs` crashed on npm 12, whose `npm pack --json` prints an object keyed by the package name where npm 10
  and 11 print a one-element array. It now accepts both and, if the output is neither, reports what it got and which npm printed it.
  The whole check passes under npm 12.2.3 with Node 24 (and under npm 10 with Node 22, which CI runs).
- The conformance tooling is updated (ajv 8.20.0, Style Dictionary 5.8.1): `npm audit` reports 0 vulnerabilities (it was 3
  moderate advisories, in test-only tooling that is never published), and Dependabot now watches `conformance/` too.
- CI gains a `macos` job running the build and the portable checks. It was seen green and is now required.

### Also in this release (previously unreleased)

These were non-breaking additions made before the changes above.

- **Output detection.** `detectOutput :: Bool -> [(String, String)] -> Maybe Caps` (pure) and
  `detectFor :: Handle -> IO (Maybe Caps)`: a pipe or file yields `Nothing`, so a program writes plain text with no
  escape sequences. Honours `FORCE_COLOR` and `CLICOLOR_FORCE` (non-empty and not `0`), and `CLICOLOR=0`. `NO_COLOR` still wins.
- **Palette scopes.** `PaletteScope`, `enterWith` and `leaveWith` change or reset only the chosen parts of the terminal's own
  configuration (foreground, background, cursor, the sixteen colours). `enter` and `leave` are now `enterWith` and
  `leaveWith` with every scope, with identical bytes. A program that prints into the user's scrollback should use none.
- **One source for the sixteen-colour map.** `Rasika.Core.Palette16.ansiSlot` replaces the private table in
  `Rasika.Terminal`. It is published as `degrade.ansi16.*` tokens in `tokens/terminal.json` and is not emitted as CSS.
- **Port conformance fixture.** `Rasika.Adapter.Conformance` generates `docs/generated/ansi-conformance.md`: the exact
  escape sequence for every meaning and syntax class, at four colour depths, in both modes. A port is conformant when it
  matches this table.
- **Reference program** `examples/cli` (`rasika-cli-demo`): how a command-line tool uses the theme correctly.
- **Tests** (`test/IntegrationSpec.hs`): output detection, palette scopes, the sixteen-colour map, canon uniqueness
  (entry names, no value-and-group clash), and the conformance fixture.
- **Documentation.** `docs/integration.md` (how to integrate: editor, CLI, website, other languages, known limits) and
  `CONTRIBUTING.md`.
- **CI.** A non-blocking compatibility job builds and tests on GHC 9.6, 9.8, 9.10 and 9.12, so that support for each is
  measured before it is claimed.

## 0.5.1.0 - 2026-11-26

Fixes from a read-only forensic audit. New exports: `Rasika.Terminal.withTheme`, `Rasika.Terminal.Input.isPasting` and
`abortPaste`, `Rasika.Terminal.Frame.maxDimension` / `clampDimension` / `parseDimension`, `Rasika.Adapter.Json.aliasProblems`,
`Rasika.Adapter.Html.markerNames` / `templateProblems`, `Rasika.Build.problems`; `Config` gains `pasteIdleMicros` (a record
field: construct it with `defaultConfig { … }`).

- **Generated CSS (the important one).** The hover condition is now wrapped in `:where()`, so it can never outrank a state
  hook, and `:active` is emitted only for things a pointer presses (buttons, tabs), not for containers, inputs and editors
  (it matches ancestors, so a held mouse button repainted whole panels and every code-editor drag selection). Any state
  that changes the fill now also states the text colour, so two states that apply together cannot leave one's fill under
  the other's text. Before: a hovered, pressed button was raised-grey with on-violet text (about 1.2:1), and so was a pressed
  and selected one. `test/CascadeSpec.hs` resolves the real cascade for every component under every state combination, and
  `smoke/states.mjs` checks it in a real browser with genuine mouse hover and press (the original stylesheet fails 34 of its
  64 checks, at 1.21:1 dark and 1.19:1 light; the fixed one passes all 64).
- **Input.** An over-long CSI or OSC is reported once and the rest of it is discarded up to its terminator, instead of
  leaking out as typed characters. An unterminated bracketed paste is abandoned by `abortPaste`; the port does so after
  `pasteIdleMicros` (default 2 s, `<= 0` disables), so a lost terminator can no longer freeze the keyboard. Kitty
  private-use key codes (keypad, media, lock keys) are `EUnknown`, never `KChar`.
- **Port.** End of input is a sticky state: every later `portNextEvent` returns `PClosed` (it used to block forever after
  the first), and the reader marks the input closed however it ends, including a non-I/O exception. Reported sizes are
  clamped to `maxDimension` (2048), and `COLUMNS` / `LINES` are parsed without `Int` overflow (a 20-digit value used to wrap to 1).
- **Frames.** `mkFrame` clamps both sizes to `maxDimension`; presenting a kernel-maximum 65535 x 65535 frame used to run for
  minutes. A cursor outside the frame is clamped (it used to emit `ESC[-4;4H`), and hidden for an empty frame.
- **Palette.** `withTheme` resets the terminal palette on every exit path (normal return, exception, SIGTERM); the documented
  `enter` ... `leave` pair did so only on the happy path. The editor demo and README use it.
- **Generator.** The template is validated before anything is written (missing, duplicated, misspelt or inline markers), line
  endings are normalised (a CRLF template used to leave every marker unexpanded and still report success), and every file is
  written to a temporary name and renamed into place (an invalid-UTF-8 template used to truncate `examples/website/index.html`
  and blame the write). `themeFile` is total: an alias cycle used to diverge. `aliasProblems` reports dangling and cyclic aliases.
- Build and CI: the POSIX-only `port` library, spike and port tests are `buildable: False` on Windows; `permissions:
  contents: read` in CI; Dependabot for actions and the smoke test's npm lockfile; `.gitattributes` pins LF; the smoke
  server answers a malformed percent-escape with 404 instead of an unhandled rejection.
- Documentation: README rewritten and shortened; `docs/decisions.md` restructured and brought in line with the code;
  stale version tags and cross-references removed from comments. Paste payloads are documented as untrusted bytes, and the
  Ansi16 contrast limit is stated. New `docs/robustness.md`: how to handle key phases (every key is a `Press` then a
  `Release` under the session's keyboard flags), what hostile input cannot do and which test proves it, and a dated
  verification table that separates what was run from what was not. CONTRIBUTING gains two rules (state fills, hostile input)
  and the browser-test commands.

## 0.5.0.0 - 2026-10-20

Breaking: `LineStrong` and `Boundary` are new constructors, `googleQuery` and `QuietUse` are removed, and several token
values change (see Contrast below). Callers that pattern-match exhaustively on `Swatch` or `Meaning` need new cases.

- `Rasika.Core.Mark.installedAsset :: IO FilePath` resolves the brand mark through Cabal `data-files` and `getDataFileName`, so a
  program can read it after installation and from any working directory. `asset` stays the canon's source-tree name.
- **Contrast (decision D3).** Light saffron ink, cardamom ink, string, chili and both comment colours move to the
  smallest values that reach AA on every backdrop (`Brand.departures` records the guide's values). Comments have no
  quiet tier any more (`QuietUse` removed). Only the four raw-saffron "you are here" pairs remain waived.
  **Visible change:** comments are close in tone to muted text; ANSI slots 7 and 8 are nearly equal.
- **Essential boundaries (decision C2).** New `Boundary` meaning and `LineStrong` swatch (token
  `border.colour-strong`); input, select, checkbox and radio use it (3:1), other borders stay decorative.
- **Fonts are self-hosted (decision B2).** `assets/fonts/*.woff2` with OFL licences and checksums; `googleQuery` is
  removed and the generated CSS no longer contacts Google. The gallery smoke test is hermetic.
- `controlGlyph` (decision A2) displays a control character as its Unicode control picture; `mkCell` stays strict.
- The landing page (`site/landing`) is self-hosted too: fonts are deployed beside `index.html` (upload `fonts/`),
  and `scripts/check-landing.sh` (run in CI) fails on any third-party request or checksum mismatch.
- CI: required jobs pin GHC 9.4.7 and cabal 3.12.1.0; a non-blocking GHC 9.14 canary is added; font checksums are verified.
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
- `mkCell` refuses clusters containing any control character (C0, DEL, C1: ESC, BEL, CR/LF, TAB, ...). The diff encoder
  writes clusters verbatim, so such a cell was an instruction to the terminal. Callers decide how to display control
  characters (replacement glyph, caret form, tab expansion) before building cells. **Behaviour change.**
- `portPresent` commits the presenter's new state only after the bytes are written; a failed (possibly partial) write
  invalidates it, so the next present repaints in full even if the caller caught the exception.
- `leaveBytes` now begins with `ESC [ ? 2026 l`: a frame write cut short can no longer leave the terminal buffering
  updates (synchronized output) while the restore bytes are written.
- JSON output escapes control characters (`\n`, `\t`, `\u00XX`, ...) instead of replacing them with spaces; decoding the
  output returns the input.
- `parseBackgroundReply` validates the whole reply: exactly `rgb:R/G/B` (1-4 hex digits each), an optional `ESC ] 11 ;`
  introducer and an optional `ESC \` / BEL terminator; trailing text, extra components and `rgba:` are rejected.
- `Rasika.Terminal.Attr`: `Ansi`/`Cube` indices outside their documented ranges encode as the default colour; they can
  no longer produce an invalid SGR parameter.
- `rasika-theme-vty` example: terminal palette and vty are released by brackets (exception-safe).
- Packaging: `assets/mark/*.png` is in the source distribution (the gallery loads it). `Mark.asset` is documented as a
  package-root-relative source-tree path, not an installed-resource lookup.
- Contracts documented and pinned by tests: `leave` is a palette RESET to terminal defaults, not a restore; the exact
  meaning of `flush` for each kind of incomplete input.
- `rasika-generate --check` prints `generated files are up to date` on success.
- New CI job `gallery` (and a step in `sdist`): a Playwright smoke test of the generated gallery in a real browser,
  served from the checkout and from the unpacked source distribution (`smoke/`, Node 22, dev tooling only).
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
