# Tutorial: a Haskell program

Goal: use the theme from a Haskell program that is not the Rasika editor. [`fixtures/haskell-consumer`](../../fixtures/haskell-consumer/) is a complete, minimal
project built in CI from the packed source archive; this tutorial walks through it. Larger references are
[`examples/cli/Main.hs`](../../examples/cli/Main.hs) (a command-line tool) and [`examples/editor/Main.hs`](../../examples/editor/Main.hs) (a full-screen program).

## 1. Depend on it

```cabal
build-depends: base, rasika-theme >=0.6 && <0.7
```

The package is not on Hackage yet ([`docs/releasing.md`](../releasing.md)). Until then, unpack the source archive next to your project and add a
`cabal.project` that lists both directories, as [`scripts/test-consumer.sh`](../../scripts/test-consumer.sh) does:

```
packages: ., ../rasika-theme-0.6.0.0
```

## 2. Ask for a meaning

```haskell
import Rasika (Meaning (..), Mode (..), colour, themeOf)
import Rasika.Core.Colour (hex)

main :: IO ()
main = putStrLn (hex (colour (themeOf Dark) Error))   -- the dark theme's error colour
```

Never write a colour literal in application code. Never configure the theme: the mode is the only choice
([`docs/integration.md`](../integration.md), "The rules").

## 3. Copy to the clipboard, safely

```haskell
import Rasika.Terminal.Clipboard (osc52, osc52With, describeClipboardError)

case osc52 payload of                       -- bounded: 75,000 bytes by default
  Left e    -> putStrLn (describeClipboardError e)   -- nothing was written
  Right esc -> BS.hPut stdout esc                    -- SENT, not necessarily copied: the terminal decides
```

`osc52With n` takes your own limit. In the POSIX port, `portClipboard` does the same and `Config.clipboardLimit` sets the limit.

## 4. Build and test

```sh
cabal build all && cabal test all
cabal run rasika-generate -- --check      # only if you changed the canon
```

## Not verified

GHC 9.4.7 on Linux only ([`docs/stability.md`](../stability.md)). macOS and Windows are untested.
