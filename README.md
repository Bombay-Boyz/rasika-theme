# rasika-theme 0.2.0 — Phase 1

*Haskell, savoured.* A design **language**, not a UI kit: one typed canon, thin adapters. Phase 1 consumers: the
Rasika Haskell editor (Haskell API + ANSI) and the Rasika Haskell website (CSS).

> The theme answers "how should this look?" The application answers "what does this do?"

## Quick start

```sh
git clone https://github.com/Bombay-Boyz/rasika-theme && cd rasika-theme
./run-terminal.sh          # a mini editor frame; try: light, --depth=256|16|none, --curly=off, --osc
./run-website.sh           # then open http://localhost:8000/examples/website/index.html
cabal test                 # needs hspec + QuickCheck (cabal fetches them)
```

The gallery is also published by CI to GitHub Pages (Settings → Pages → Source: GitHub Actions).

## Terminal integration (`Rasika.Terminal`)

The primary consumer is a terminal editor, so the integration layer is part of the package and depends on no TUI
library. Three small pieces, each with a stated law:

```haskell
import Rasika.Terminal
import qualified Rasika as R

caps <- detectEnv                          -- pure `detect` over $NO_COLOR $COLORTERM $TERM …; curly underline only where known
let r = resolve caps R.dark                -- theme × capabilities, tabulated ONCE: one array read per lookup

syntaxAttr r R.HsHole                      -- Attr {fg = Direct …, bg = floor, under = Curly}
uiBg r R.Selection                         -- Colour; Default where the terminal cannot paint planes
-- render loop: keep the terminal's current Attr `cur`; to paint a cell with `a`, emit  sgr (diff cur a)
-- law: foldl (flip apply) a (diff a b) == b      and      diff a a == []
spans cur [(attr, "text"), …]              -- (escape stream, new state) in one mapAccumL
putStr (enter caps R.dark)  …  putStr (leave caps)   -- OSC 10/11/12/4 in, 104/110/111/112 out
```

Degradation keeps the grammar: 24-bit exact → nearest xterm-256 → one distinct ANSI slot per *meaning* (planes
left to the terminal) → no colour (italic and underline still mark comments and holes). Every deviation is a
pure function you can test. An adapter for a TUI library is `Attr -> TheirAttr`, one case per `Colour`
constructor; nothing else in the theme changes. Sanitise buffer text (control characters, ESC) in the editor:
the theme only styles.

**vision-driven additions.** `Rasika.Terminal.Scheme` picks light or dark automatically (pure parsers for the
terminal's OSC 11 reply and `COLORFGBG`; the editor does the IO). `look r component state` gives the body
attributes and border colour of any of the 31 component contracts. `rasika-theme-vty/` is an opt-in vty adapter
(`cabal build --project-file=cabal.project.vty all`); see `docs/vision-gaps.md` for what vty can and cannot draw
and for every vision requirement that the theme does not yet cover.

## Where the colours come from

Three tiers, all in `Rasika.Core.Brand` (the only module allowed colour literals; a test enforces it):

1. **Table swatches** — PDF pp.3–4, exact: ink, surface, raised, line, text, muted, violet, saffron, cardamom,
   chili, indigo, lotus.
2. **Tuned tier** — the brand guide's *HTML edition* defines `--saffron-text`, `--on-violet`, `--on-saffron` and
   `--s-kw/type/fn/str/num/op/com`, chosen per theme for legibility (e.g. the table's saffron is 1.75:1 as
   light-theme text). These drive syntax, warnings and text on fills. `brand/` holds both editions.
3. **Meanings** (`Rasika.Core.Meaning`) — the grammar every consumer uses: `Action`, `Focus`, `Current`, `Error`, …

Brand sources: `brand/`. Design notes: `docs/architecture.md` (your v1 editor design) and `docs/decisions.md`.

## Relationship to `docs/architecture.md`

Adopted: scopes-not-colours, one hex module, total schemes, contrast validated in tests, no shadow type, pragma
= lotus with muted delimiters, italic violet type variables, muted punctuation, flat `mix` tints, selection wash
audited against text, hand-defined ANSI-16, default Dark. Differences: this package is the shared canon for the
terminal editor *and* the website (the GTK emitters `GtkCss` / `GtkSourceScheme` are not built; they are one pure
function each over `tokens/*.json` or `canonical`), `Role` is `Meaning` from day one, and the light-theme
accent darkenings proposed in §7 are **not** applied: the light accents and comment colours are darkened by the smallest
move that reaches AA (decision D3, recorded in `Brand.departures`); only the saffron marks remain as pinned waivers (see `docs/generated/accessibility.md`).

## Architecture

```
Brand (12 table + 16 tuned swatches)   Rasika.Core.Brand      only file with colour literals
   │  meaning :: Meaning -> Swatch     Rasika.Core.Meaning    the semantic grammar (mode-independent)
   ▼
Domain canon: Scale · Typography · Syntax · Editor · Terminal · Icon · Mark · Diagnostic · Component
   │
   ▼  flatten                          Rasika.Core.Canon      ONE manifest of Entry{name,value,provenance}
Adapters (pure, total)                 Json · Css · Svg · Markdown · Html      Terminal (caps · Attr diff · session)
   │
   ▼  Rasika.Build.artifacts           pure path ↦ contents; app/Generate.hs only writes / --check
tokens/*.json  themes/*.json  css/*.css  assets/icons/*.svg  docs/generated/*  examples/website/index.html
```

Dependency direction is acyclic and points at the core; adapters import the core, never the reverse.

**Extension discipline (0.2).** Closed sums (compiler-guided): `Swatch`, `Meaning`, `Syntax`, `Component`, `State`,
`Icon`, `Severity`, `Role`. Adding a case is a compile error at every site that must learn it. The one open axis is
*adapters*: a Phase 2 target is a function `[Entry] -> [(FilePath, String)]`, added to `Rasika.Build`.

## Use it

Editor (Haskell): see **Terminal integration** below. For semantic lookups: `import qualified Rasika as R` →
`R.colour R.dark R.Error`, `R.uiColour R.dark R.Cursor`, `R.syntaxStyle R.HsHole`,
`Rasika.Adapter.Ansi.render term theme style text`. See `examples/editor/Main.hs` (no RGB literals).
Website: `<link rel="stylesheet" href="css/rasika.css">`, set `data-theme="dark|light"` (default: dark; `auto` follows the OS) and
`data-density="compact"`. Use `var(--rasika-semantic-*)`; use generated classes `.rk-button`, `.hs-keyword`, …
Component states bind to `:hover`, `:focus-visible`, `[aria-selected]`, `[aria-current]`, `[aria-invalid]`,
`:disabled`, or `data-state="…"`.

Build and verify: `cabal run rasika-generate` (writes) · `cabal run rasika-generate -- --check` · `cabal test`.

## Overrides

Safe: density (`withDensity`, `data-density`), layout, component dimensions, *new* application semantic roles.
Brand-breaking, and **unrepresentable** in `Theme` (no field exists): changing saffron or violet's meaning, replacing
Fraunces, adding gradients or shadows, leaving the 4px grid, recolouring the mark. CSS consumers can still write
bad CSS; the generated stylesheet never does, and `test` greps it for `box-shadow` / `gradient`.

## Mark

`assets/mark/rasika-mark.png` is the supplied brush asset, extracted from the PDF (image + soft mask → RGBA) and
used unmodified. Minimum 20px (lockup 24px); clear space 25% of width on every side.

## Versioning

PVP/SemVer. Public surface: `Rasika`, the generated `--rasika-*` variables, and `tokens/*.json`. Anything else
(`Rasika.Core.*` internals included) may change in a minor release. Breaking changes to token names bump MAJOR.

## Phase 2

Add `Rasika.Adapter.X :: [Entry] -> [(FilePath,String)]` and one line in `Rasika.Build.artifacts`. No core change.

## Deviations from the Engineering Standard (ADR, 5.9)

| Rule | Status | Why |
|---|---|---|
| 5.1 `-Werror` | behind flag `werror` | `cabal check` rejects `-Werror` as a default: a future GHC's new warnings would break consumers. `cabal.project` and CI turn it on, so development is unchanged. |
| 5.1/5.3 ormolu, weeder | not in CI yet | hlint runs in CI with the 5.2 ban list and is clean. Run `ormolu --mode inplace $(git ls-files '*.hs')` once, then add the job. |
| 5.6 criterion benchmarks | not done | generators are one-shot build steps, not per-request paths; revisit if used at runtime |
| 2.15 dedicated error module | partial | the only failures are I/O in `app/Generate.hs` (`GenerateError`, closed, path-bearing); the core is total |
| 5.7 prior-art bug log | not done | no third-party parser/renderer is implemented |
| 2.12 freeze file | not done | add `cabal.project.freeze` on the first online build |
| Contrast (AA everywhere) | 4 pinned waivers | the light raw-saffron caret and markers (1.5-1.9:1) follow the guide; every text colour meets AA on every backdrop, and the guide's values that had to move are recorded in `Brand.departures`. See `docs/decisions.md`. |
