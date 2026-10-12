# 0001 — The terminal layer is a port; the destination is an owned terminal layer

Status: proposed · Supersedes: the open "vty or own renderer?" question in `docs/vision-gaps.md`

## Context

`docs/vision.md` makes the terminal a first-class product surface: latency is a feature (§5), a single static
binary with minimal dependencies (§5, §10), clipboard over SSH (§8.1), modal editing that needs unambiguous keys
(§8.1), and Unicode correctness named as a Stage-0 risk. The theme already provides `Caps`, the `Attr`
algebra (law: `foldl (flip apply) a (diff a b) == b`), `resolve`, `look` and `enter`/`leave`.

## Decision in one paragraph (read this first)

Decide the BOUNDARY now and the BACKEND by measurement. Nothing here asks you to write a terminal library
before the product exists. Stage 0 may use vty behind the port (the adapter already exists and costs about a
hundred lines), because that produces evidence cheaply; the gates below then say whether to keep it. My
prediction, with moderate confidence and no measurement behind it, is that the static-binary, dependency and
escape-sequence requirements will eventually favour an owned layer. If you value shipping the thin slice
sooner and the gates pass with vty, keeping vty is equally gold standard: the standard is the boundary, not
the library.

## Progress

The pure core named in the decision exists: `Rasika.Terminal.{Frame,Diff,Model}` (0.3.2.0). The input half exists too:
`Rasika.Terminal.Input` (0.3.3.0), a pure incremental parser with the chunk-independence law. The effectful port exists too
(`rasika-theme:port`, 0.4.0.0), tested on a real pseudo-terminal, and `rasika-spike` produces the gate measurements
(`docs/stage0.md`). Still open: gate measurements on real terminals (yours), the static-link check on musl, and the
width authority (ADR 0002 item 5).

## Decision

1. **The editor core never imports a terminal library.** It is pure: `view :: Model -> Frame`,
   `diffFrame :: Frame -> Frame -> [Op]`, with `Frame` a grid of cells (grapheme, `Attr`, width 1 or 2).
   Effects live behind one small record, the only impure boundary:

   ```haskell
   data Port = Port { present :: Frame -> IO (), events :: IO [Event], size :: IO (Int, Int)
                    , clipboard :: String -> IO (), caps :: Caps }
   ```
   `Event` and `Attr` are Rasika's own types. vty, or any other backend, is an adapter outside the core.
2. **The destination is an owned terminal layer** (input parser, output encoder, raw mode), not vty.
3. **Terminal protocol knowledge and colour decisions stay in separate packages** (dependency points down):

   ```
   rasika-editor  ─▶ rasika-term (Caps, Attr/Sgr algebra, Frame, diff, encode, input parse, Port)
        │       └──▶ rasika-theme (canon, meanings, resolve, look)  ─▶ rasika-term (for Attr)
        └──────────▶ tadka (diagnostic layout, independent)  — see ADR 0002
   ```
   Today `Rasika.Terminal.{Caps,Attr}` are already protocol-only and `Rasika.Terminal` is theme-aware; the split is a
   file move, deferred until the editor repository consumes it (YAGNI until then).

## Why own, rather than vty (reasons verified in this repository's work)

| Fact | Evidence |
|---|---|
| vty's `Style` has no underline shapes and no underline colour | read from vty 5.38's exported API |
| vty requires C `libtinfo` via `terminfo`, plus ~15 Hackage packages | `apt-cache depends` on 5.38 |
| vty offers no escape passthrough (OSC 52, 8, 10/11/12, 4, synchronized output) | API; the adapter must wrap `mkVty` |
| an owned layer needs only GHC boot packages: `unix` (termios, signals), `bytestring`, `text` | `ghc-pkg list` |

Assumed, NOT verified: vty's support for the kitty keyboard protocol, synchronized output and mouse modes in the
versions you would use. Verify before leaning on this row.

## Honest costs

An owned layer is real work: a pure input parser (CSI, SS3, CSI-u, SGR mouse, bracketed paste, focus), an encoder,
resize handling (SIGWINCH plus a size query, since `unix` has no winsize call), and an emulator model for tests.
Estimate (unmeasured): 3–5k lines with tests. Mitigation: parser and encoder are pure and can be fuzzed; a screen
model gives the frame-level law `interpret (diffFrame a b) (render a) == render b`.

## Stage-0 gates (decide on measurement, time-boxed)

Run the same thin slice on the owned layer and, if useful, behind `rasika-theme-vty`:

1. musl static link succeeds with no C library beyond libc;
2. keystroke-to-bytes-written p99 within the budget you set before the spike (e.g. one 60 Hz frame);
3. width correct on a corpus (CJK, ZWJ emoji, combining marks, ambiguous width) in kitty, wezterm, foot, xterm, tmux;
4. OSC 52 works through tmux and SSH; modifiers distinguish Esc/Alt and Ctrl-I/Tab.

## What would change this decision

If the owned layer misses gate 3 or 4 by a margin that costs more than adopting vty plus accepting straight
underlines and wrapped OSC, switch the default backend to vty. The `Port` makes that a one-module change, which is
the point of the decision.
