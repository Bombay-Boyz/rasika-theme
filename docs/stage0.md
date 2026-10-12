# Stage 0: measuring the terminal gates (ADR 0001)

`rasika-spike` runs the real stack (raw mode, the pure input parser, the frame diff, the presenter, OSC probes) on
your terminal and prints a report. Run it in each terminal you care about, over SSH and inside tmux too, and paste
the reports back; they settle the ADR with data instead of estimates.

```sh
cabal run rasika-spike           # Ctrl-Q quits and prints the report
```

| Key | What it measures |
|---|---|
| any key | logged with modifiers and phase: try **Tab vs Ctrl-I**, **Esc**, **Alt-keys**, arrows, F-keys, mouse, paste, focus (gate 4: unambiguous keys) |
| Ctrl-Y | OSC 52 clipboard: paste somewhere to see whether the terminal honoured it (gate 4: clipboard over SSH and tmux) |
| Ctrl-W | **display width of 15 awkward strings, measured by the terminal itself** (cursor position report): CJK, combining marks, ZWJ emoji, flags, ambiguous-width symbols (gate 3: Unicode width) |
| Ctrl-B | one-cell-edit and full-scroll frames through the real terminal (gate 2: latency and throughput) |
| Ctrl-T | switch dark/light |

Startup probes: OSC 11 (background colour, used for automatic light/dark), the kitty keyboard flags query, and
primary device attributes as a **sentinel**: every terminal answers it, so when it arrives every reply that will
ever come to the earlier queries has come.

## Gate 1: static linking (not yet measured)

The dependency set is deliberate: GHC boot libraries only (`base`, `bytestring`, `containers`, `array`, `stm`,
`unix`), and the single foreign call (`ioctl(TIOCGWINSZ)`, via `capi`) needs only libc. That is the precondition.
It has NOT been checked: the attempt on a Debian/glibc GHC fails inside the toolchain (position-independent
`crtbeginT.o`), which says nothing about the project. Check it where it is meant to work:

```sh
# Alpine (musl):  apk add ghc cabal musl-dev gmp-static
cabal build --enable-executable-static rasika-spike
ldd "$(cabal list-bin rasika-spike)"        # expect: not a dynamic executable
```

## What the numbers mean

Latency is "event read to `present` returning", i.e. our stack plus the kernel accepting the bytes; the terminal's
own render time is not visible to a program. The benchmark runs through the terminal's read speed, so it includes
backpressure. Compare terminals, not absolute numbers.
