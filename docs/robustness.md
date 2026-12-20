# Robustness and verification

What the terminal layer, the generated stylesheet and the generator promise when their input is hostile or broken, how
each promise is tested, and, kept separate on purpose, what has **not** been exercised. The numbers below are the
library's defaults; each is a value in the code, not a convention.

## Handling key events

The port asks the terminal for the kitty keyboard protocol with flags 1 (disambiguate) and 2 (report event types)
(`Session.hs`). A terminal that supports it then reports **every key twice**: a `Press`, then a `Release`, and a `Repeat`
for each auto-repeat while the key is held. `rasika-spike` shows this plainly. A text editor handles `Press` and `Repeat`
and ignores `Release`, or it acts on every keystroke twice:

```haskell
case ev of
  PInput (EKey _ _ Release) -> pure ()                    -- key-up: ignore unless you want it
  PInput (EKey key mods _)  -> handleKey key mods         -- Press and Repeat
  PInput (EPaste bytes)     -> insertPaste (sanitise bytes)
  PInput (EUnknown _)       -> pure ()                    -- a sequence the parser does not model: skip it
  PResize cols rows         -> relayout cols rows
  PClosed                   -> saveAndExit                -- sticky: every later read returns it again
  _                         -> pure ()
```

On a terminal without the protocol, keys arrive as plain `Press` events and nothing else changes.

## What hostile input cannot do

| Input | Contract | Where it is tested |
|---|---|---|
| A CSI longer than `maxSequence` (256) or an OSC longer than `maxOsc` (4096) | one `EUnknown` for the first bytes; the rest is discarded up to its terminator, never delivered as typed characters. An ST split across reads is recognised. A stalled discard ends when the escape timeout fires. | `RobustSpec` (hostile streams at the smallest limits, 3000 cases; 2 MB of over-long sequences; the port flood test) |
| Any byte stream, cut into reads at any position | the same events as the whole stream; at most a bounded number of bytes held back (`pendingBytes`) | `InputSpec`, `RobustSpec` (chunk independence, 3000 and 1500 cases) |
| A bracketed paste whose terminator never arrives | held (up to `maxPaste`, 4 MiB, then delivered in pieces). The port abandons it after `pasteIdleMicros` (2 s by default; `<= 0` disables) and delivers what arrived. A slow paste that keeps sending is not cut. | `RobustSpec` (`abortPaste`, no payload byte lost under any chunking), `PortSpec` (idle abort; slow paste) |
| A kitty private-use key code (keypad, media, lock keys: U+E000 to U+F8FF) | `EUnknown`, never `KChar` | `RobustSpec` (the block and its edges; 2000 random codes) |
| A terminal size, or `COLUMNS` / `LINES` | clamped to `maxDimension` (2048). Environment text is plain positive decimal digits, at most five, so it cannot overflow `Int`. | `RobustSpec` (`parseDimension`, 5000 cases; the largest frame presents promptly), `PortSpec` (a 60000 x 50000 pty) |
| A cursor outside the frame | clamped into it, or hidden for an empty frame; never a malformed sequence | `RobustSpec` (3000 random cursors) |
| End of input, or the reader dying | `PClosed` is a state: every later `portNextEvent` returns it, after the queued input. The reader marks the input closed however it ends. | `PortSpec` |
| The process told to stop, an exception, or a closed pipe during a session | `withTheme` / `withThemeWith` reset the palette on every path; a failed reset write cannot replace the real exception | `RobustSpec` |

## Untrusted data you must still handle

- **`EPaste` is raw bytes.** A pasted `ESC[201~` ends the paste early (the protocol cannot prevent it; most terminals strip
  it) and the rest arrives as keys. Treat the payload as untrusted text: strip control characters before inserting it.
- **`EUnknown` carries the raw sequence** that was not understood. Log it, do not interpret it.
- **`osc52` is bounded, and success means "sent".** The default limit is 75,000 raw bytes (100,000 base64 characters); a larger payload
  is refused with a typed error and nothing is written (`osc52With` and `Config.clipboardLimit` change the limit). Whether the terminal
  honours OSC 52, and how much it accepts, is its own configuration: the limit is a compatibility policy, not a guarantee.
- **`mkCell` accepts any non-control character**, including bidirectional overrides, and lone surrogates (`Char` can hold
  them). Filter what you draw if the source is untrusted.

## The generated stylesheet

A state rule may change a component's fill and its text colour together (a pressed button is violet with its on-violet text),
so correctness is what the browser **resolves** after specificity and source order. Three rules in `Adapter/Css.hs` keep
every pair legible; each is enforced by a test that fails without it:

1. The hover condition sits in `:where()`, so it weighs nothing and can never outrank a pressed or selected state.
2. `:active` is emitted only for things a pointer presses (buttons and tabs). It matches an element **and its ancestors**,
   so on a container it repaints the whole container while the mouse is held; those keep `[aria-pressed]` and `data-state`.
3. A state that changes the fill also states the text colour, so two states that apply together cannot leave one state's fill
   under the other's text.

Tested by computation ([`test/CascadeSpec.hs`](../test/CascadeSpec.hs): the cascade resolved for every component under every state combination) and
in an engine ([`smoke/states.mjs`](../smoke/states.mjs): real mouse hover and press, checking contrast of what the browser computes). Run
`BROWSER=firefox node states.mjs` to test another engine.

## The generator

`rasika-generate` validates the template (every marker present, none repeated, none misspelt or inline), normalises line
endings (a CRLF template renders like an LF one), evaluates every artifact before touching the disk, and writes each file to a
unique temporary name and renames it into place after a backup; if any replacement fails, those already made are rolled back
and anything that could not be restored is named, so a failure never silently leaves a mix (no ordinary filesystem offers a
multi-file atomic rename, so the rollback is best effort, and there is no `fsync`). Unchanged files are not touched, concurrent
runs are serialised by a lock the operating system releases on exit, and obsolete generated files are reported and removed.
[`gen/Rasika/Generate.hs`](../gen/Rasika/Generate.hs) states the guarantee exactly and [`test/GenerateSpec.hs`](../test/GenerateSpec.hs) injects every failure. `Json.themeFile` is total;
`aliasProblems` reports dangling and cyclic aliases and the build refuses to generate from one. [`scripts/test-generate.sh`](../scripts/test-generate.sh)
tests the failure paths in both modes.

## Verification status

What was run, on what, and what was not. Dated 2026-11-27, at 0.5.1.0; the Compilers, Generated CSS, Contrast and CI rows were updated for 0.6.0.0 on 2026-12-06.

| Area | Verified | Not exercised |
|---|---|---|
| Compilers | GHC 9.4.7 (the pinned version): build with `-Werror`, both test suites; GHC 9.6, 9.8, 9.10 and 9.12: build and tests pass in CI (warnings tolerated; required jobs); GHC 9.14.1 was verified at 0.5.1.0; macOS: build and tests pass in CI (GitHub's macOS runner) and on a Mac (macOS Tahoe, Apple silicon) | GHC 9.14 at 0.6.0.0 (a non-blocking canary); Windows (the POSIX-only parts are `buildable: False` there) |
| Parser, frame, presenter, port | the Haskell test suites, including the stress properties above; the port over a real pty | terminals other than kitty |
| Real terminal | kitty with the keyboard protocol active (flags 1 and 2): ordinary keys arrive as `Press` then `Release`; focus events; keystroke-to-frame about 1.5 ms median | **Keypad keys.** The parser is tested with private-use codes across the block, including the keypad range, but no keypad key was pressed on real hardware (the keys tried sent ordinary codes), so what kitty sends for them under these flags is unobserved. Other terminals' behaviour is unobserved. |
| Generated CSS | the cascade by computation; Chromium 156 and 158 and Firefox, with real mouse input (the browser state test: all 64 checks in each); at 0.6.0.0 the gallery smoke and state tests run in CI in Chromium, Firefox and WebKit, and a phone-width touch test passes | real iOS Safari, real touch hardware, screen readers, and how forced-colour mode renders (the block parses; nobody has seen it) |
| Contrast | the WCAG audit at 24 bits, with no waivers (decision D4) | **Sixteen colours:** the slots are the user's terminal palette, which no library can audit (ANSI 8 can be nearly invisible in some popular schemes). `enter` / `withTheme` set the sixteen slots where the terminal honours OSC 4. |
| CI | the full workflow is green on GitHub Actions at 0.6.0.0 (28 checks on PR #7), and the gallery deploys to Pages (one transient GitHub-side failure at "Found 0 artifact(s)", then green) | the GHC 9.14 canary (non-blocking); the Actions page, not this table, is the record of current state |
| Tests that prove themselves | the CSS cascade test and the browser state test were run against the **original** stylesheet and fail there (34 of 64 browser checks) | a mutation-testing harness: the older changelog entries that say "mutation-tested" describe manual checks, not a tool in this repository |

## Not guaranteed

The API surface under `Rasika.Core.*` and `Rasika.Adapter.*` may change in a minor release (see [`README.md`](../README.md)). `tokens/*.json` follows the shape of the W3C design-tokens format but carries a `$provenance` key,
per-mode objects and no `$type`, so it is not strict DTCG (the conformance suite checks that a strict validator rejects it).
For strict DTCG 2025.10 use `dtcg/*.tokens.json` ([`docs/dtcg.md`](dtcg.md)).
