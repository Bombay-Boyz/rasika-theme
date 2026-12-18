# Rasika Theme — Architecture (v1: Haskell editor)

> **Superseded in part.** This is the design record as written before implementation. Where it differs from the code,
> [`docs/decisions.md`](decisions.md) and [`docs/generated/`](generated/) win. Known differences: the light-theme accents and both comment colours
> are now darkened to reach AA (decision D3; §7 and §10 row 4 describe the guide's original values); `Border` is
> decorative and `Boundary` is the essential edge (C2); the fonts are self-hosted, not loaded from Google (B2).
>
> Also superseded: **the module names** (`Rasika.Theme.*` in §5 and §8 are now `Rasika.Core.*`, `Rasika.Adapter.*` and
> `Rasika.Terminal*`; the current layering is the table under §3, enforced by a test) and **the GTK emitters** (`GtkCss`,
> `GtkSourceScheme`) with their golden files, which are not part of this repository: the GTK adapter was to live in the editor.
> The emitters that exist are CSS, JSON (Rasika's own and strict DTCG), SVG, Markdown, HTML and the terminal layer. What is
> implemented and what has been verified is in [`docs/stability.md`](stability.md).

Status: design draft, rev 2 · Scope: the Rasika editor only · Source of truth: *Rasika brand guidelines, first draft*

---

## 1. Purpose and scope

Rasika is an editor built only for Haskell. This document describes the **theme library** that gives the editor its look: colour, syntax highlighting, typography, spacing and shape, in both the dark and light variants.

**In scope for v1**

- Palette and the dark/light variants
- Syntax highlighting for Haskell and the GHCi panel
- Editor UI colours (panels, tabs, status chips, diagnostics, diff)
- Typography and geometry tokens
- Contrast validation of the whole theme

**Out of scope for v1** (see §10 for where each lives or when it arrives)

- Slides, website, documents, or any non-editor target
- The logo/mark artwork and icon artwork
- Voice and microcopy
- A general component or layout algebra

The design target is the smallest thing that makes the editor's theme correct, testable and easy to change, while leaving a clean seam for slides and the website later.

The editor, and therefore this library, is written entirely in Haskell. The editor's UI toolkit is GTK4 with GtkSourceView 5, used through the `haskell-gi` bindings (see §8 and §11).

---

## 2. Principles

1. **The brand is data; the type system is the guard.** Hex values live in exactly one module. Everything else refers to named swatches and scopes.
2. **Meaning before colour.** Code asks for "keyword" or "type hole", never for `#F4B03E`. The scheme decides which swatch that is.
3. **Total by construction.** Every scope has a style in both variants. This is enforced by exhaustive pattern matches and a function-typed palette, not by runtime lookups that can fail.
4. **Validate the brand, don't trust it.** Contrast is computed from the real values and checked in the test suite. The build fails if the theme regresses.
5. **Pure core, thin edges.** All theme logic is pure. Converting to a GUI toolkit's colour type, or writing a file, happens in adapters outside the core.
6. **Don't build what the brand doesn't have.** The guidelines say *no drop shadows*, so the theme has no shadow type. They define one border width, so there is no border scale. A feature that cannot be expressed cannot be misused.
7. **Portable core.** The theme packages depend only on `base`, `text` and `containers`, with no C libraries and no toolkit bindings. They therefore compile with GHC's native, JavaScript and WebAssembly backends, so the same theme can later drive a Haskell-built web UI.

---

## 3. Layers

```text
  Palette            Scheme                  Resolved theme        Consumers
  (brand data)       (policy)                (flat values)
  ───────────        ───────────────         ───────────────       ───────────────
  Swatch × Variant → Scope → Style       →   Scope → concrete  →   editor runtime
  Ink, Saffron …     Keyword → Saffron       Rgb / font / px       GTK adapter (editor)
                     Hole → Chili, wavy                            GTK CSS, GtkSource scheme,
                                                                   ANSI map (GHCi panel)
  Typography ─────────────────────────────────────┘
  Geometry   ─────────────────────────────────────┘
```

- **Palette** answers *what colours exist*. It is brand data and changes only when the brand does.
- **Scheme** answers *which colour does this thing use*. It is policy and changes when the editor's look is tuned.
- **Resolved theme** is the single value the editor consumes: concrete RGB, fonts and pixel sizes for one variant.
- **Consumers** are the editor's GTK adapter and the emitters (GTK CSS, GtkSourceView scheme, ANSI map). Nothing in the core knows about them.

### Module layering (enforced by [`test/ArchitectureSpec.hs`](../test/ArchitectureSpec.hs))

The Haskell modules sit in layers and may only depend downwards:

| Layer | Modules | May import |
|---|---|---|
| Core | `Rasika.Core.*` | Core only. Pure: no `System.*`, `IORef` or concurrency (the single data-file lookup is `Core.Mark`) |
| Adapters | `Rasika.Adapter.*` | Core and Adapters |
| Terminal | `Rasika.Terminal*` | Core and Terminal |
| Assembly | `Rasika` (the facade), `Rasika.Build`, `Rasika.Showcase` | anything |

Two cross-layer imports are allowed, each for a stated reason, and the test fails if either stops being used: `Adapter.Html`
imports `Showcase` (the gallery's syntax sample is the showcase's sample) and `Adapter.Conformance` imports `Terminal` (the ANSI
conformance table is rendered by the terminal layer itself). A new exception needs a line in the test and a reason here. The test
also fails on an import cycle, and checks that every generated file lives in a directory the generator treats as generated
(`Rasika.Build.generatedDirs`), so obsolete files are detected.

The swatch names in the brand guide are already semantic. Each has a job (Violet means "do this", Saffron means "you are here", Chili means "fix this"), so v1 has **no separate Role layer**. Scopes name swatches directly and never name hex values. When slides or the website arrive and need to remap meaning, a `Role` layer is introduced between Swatch and Scope (§10). Adding it later is a contained change.

---

## 4. How the brand guidelines map to code

| Guideline section | Becomes | Module |
|---|---|---|
| Colour: surfaces, brand, signals (12 swatches × 2 themes) | `Swatch`, `Palette`, `Variant` | `Palette` |
| Syntax colours | `SyntaxScope` and its styles | `Scope`, `Scheme` |
| Interface feel: violet / saffron / red semantics | `UiScope` and its styles | `Scope`, `Scheme` |
| Typography: Fraunces, Figtree, JetBrains Mono | `Family`, `TextRole`, `TextStyle` | `Typography` |
| Shape: 4 px spacing, 1 px Line border, radii 6 / 12 / 16, no shadows | `Step`, `Radius`, constants | `Geometry` |
| Icons: 24 px grid, 1.75 stroke, round caps | `iconGrid`, `iconStroke` constants | `Geometry` |
| "Text meets WCAG AA on every surface in both themes" | `validate` and the contrast test suite | `Validate` |
| Mark, wordmark, clear space | outside the theme library | see §10 |
| Voice | outside the theme library | see §10 |

---

## 5. Core types

The snippets below are sketches of the intended API, not final code.

### 5.1 Colour (`Rasika.Theme.Colour`)

```haskell
data Rgb = Rgb !Word8 !Word8 !Word8
  deriving (Eq, Show)

parseHex  :: Text -> Either ColourError Rgb   -- "#9B7BE0" or "9B7BE0"
renderHex :: Rgb -> Text

luminance :: Rgb -> Double                    -- WCAG relative luminance
contrast  :: Rgb -> Rgb -> Double             -- symmetric, in [1, 21]

newtype Amount = Amount Double                -- constructor not exported
amount :: Double -> Maybe Amount              -- only 0..1

mix :: Amount -> Rgb -> Rgb -> Rgb            -- flat result, never alpha
```

`mix` exists because the editor needs tints (selection, hover wash). Producing a flat `Rgb` rather than an RGBA value means every consumer, including terminals that have no alpha, receives the same colour.

`parseHex` is the only way to build an `Rgb` from text. Hex strings appear in `Palette` and in tests, nowhere else.

### 5.2 Palette (`Rasika.Theme.Palette`)

```haskell
data Variant = Dark | Light
  deriving (Eq, Ord, Show, Enum, Bounded)

defaultVariant :: Variant
defaultVariant = Dark                           -- Rasika opens in dark mode

data Swatch
  = Ink | Surface | Raised | Line | Text | Muted        -- surfaces and text
  | Violet | Saffron                                    -- brand
  | Cardamom | Chili | Indigo | Lotus                   -- signals
  deriving (Eq, Ord, Show, Enum, Bounded)

data Palette = Palette
  { ink, surface, raised, line, text, muted      :: Rgb
  , violet, saffron                              :: Rgb
  , cardamom, chili, indigo, lotus               :: Rgb
  }

swatch :: Palette -> Swatch -> Rgb               -- total

rasikaPalette :: Variant -> Palette              -- a function, so both variants must exist
```

Using a record guarantees that no swatch is missing, and a function from `Variant` guarantees that both themes are defined. Neither can be forgotten without a compile error.

Brand values (from the guidelines, dark / light):

| Swatch | Job | Dark | Light |
|---|---|---|---|
| Ink | Editor background | `#17111F` | `#F8F5FC` |
| Surface | Panels, sidebars | `#1F1829` | `#FFFFFF` |
| Raised | Hover, menus, current line | `#2A2138` | `#EFE9F7` |
| Line | Borders and dividers | `#3A2F4D` | `#DDD3EC` |
| Text | Primary text | `#EDE7F5` | `#231A33` |
| Muted | Secondary text, hints | `#9C90B3` | `#6B5F82` |
| Violet | Primary actions, focus, types | `#9B7BE0` | `#6A44B8` |
| Saffron | Logo, current position, keywords | `#F4B03E` | `#F4B03E` ⚠ see §7 |
| Cardamom | Passing, built, saved | `#7CC49A` | `#2F8A5B` |
| Chili | Errors and type holes | `#F0646E` | `#C93A45` |
| Indigo | Info, links, functions | `#6FB1E8` | `#2563B0` |
| Lotus | Numbers, pragmas, rare highlights | `#EE8FB5` | `#B93D74` |

### 5.3 Scopes and styles (`Rasika.Theme.Scope`)

A scope is a *thing in the editor that can be styled*. There are two families.

```haskell
data Scope = Syntax SyntaxScope | Ui UiScope

data SyntaxScope
  = Keyword          -- module, where, data, deriving, case, let
  | TypeName         -- Flavour, Maybe
  | Constructor      -- Sweet, Just, Nothing
  | TypeVariable     -- a, b, m
  | Function         -- savour, putStrLn
  | Operator         -- ::, ->, $, >>=
  | Punctuation      -- ( ) [ ] , ;
  | StringLit
  | NumberLit
  | Pragma           -- LANGUAGE LambdaCase
  | PragmaDelimiter  -- {-#  #-}
  | Comment
  | Hole             -- _, _name
  deriving (Eq, Ord, Show, Enum, Bounded)

data UiScope
  = EditorBackground | PanelBackground | CurrentLine | Selection
  | Border | LineNumber | ActiveLineNumber
  | Cursor | ActiveTabMarker | FocusRing
  | TextPrimary | TextSecondary | Link
  | DiagnosticError | DiagnosticInfo
  | DiffAdded | DiffRemoved | DiffChanged
  | StatusPassed | StatusBuilding | StatusHole | StatusFailed
  | GhciPrompt | GhciOutput | GhciError  -- REPL panel, see §5.4
  deriving (Eq, Ord, Show)
```

A `Style` says how a scope is painted. It refers to swatches and tints, never to `Rgb`:

```haskell
data Paint = Solid Swatch
           | Tint Amount Swatch Swatch      -- Tint a over b: a at a fraction over b

data Style = Style
  { foreground :: Maybe Paint
  , background :: Maybe Paint
  , italic     :: Bool
  , bold       :: Bool
  , underline  :: Maybe Underline
  }

data Underline = Straight Swatch | Wavy Swatch
```

### 5.4 The scheme: Rasika's policy (`Rasika.Theme.Scheme`)

The scheme is the one place that encodes the brand's meaning. It is a total function:

```haskell
syntaxStyle :: SyntaxScope -> Style
syntaxStyle = \case
  Keyword      -> fg Saffron
  TypeName     -> fg Violet
  Constructor  -> fg Violet
  TypeVariable -> (fg Violet) { italic = True }
  Function     -> fg Indigo
  Operator     -> fg Text
  Punctuation  -> fg Muted
  StringLit    -> fg Cardamom
  NumberLit    -> fg Lotus
  Pragma          -> fg Lotus
  PragmaDelimiter -> fg Muted
  Comment      -> (fg Muted) { italic = True }
  Hole         -> (fg Chili) { underline = Just (Wavy Chili) }
```

With `-Wincomplete-patterns -Werror`, adding a scope without styling it is a build error.

The editor never decides a colour on its own. If a new piece of UI needs a colour, it first gets a scope, then a line in the scheme.

**Keep meaning out of colour alone.** Chili marks both errors and holes, and the brand already pairs it with a wavy underline for holes. Diagnostics should keep a non-colour cue (underline style, gutter icon) so the theme stays readable for colour-blind users.

**Chosen values for the remaining scopes** (all existing swatches; no new colours):

| Scope | Style | Notes |
|---|---|---|
| Selection | `Tint` Violet over the editor background | Strength is tuned with the validator so tokens keep 4.5 : 1 on top of it |
| DiffAdded / DiffRemoved / DiffChanged | Cardamom / Chili / Indigo | Gutter bar plus a faint tint, with `+` / `−` marks so colour is never the only cue |
| StatusPassed / StatusBuilding / StatusHole / StatusFailed | Cardamom / Indigo / Chili / Chili | Saffron stays reserved for "you are here" |
| GhciPrompt / GhciOutput / GhciError | Saffron / Muted / Chili | Matches the sample in the guide |

**ANSI-16 (GHCi panel).** Defined by hand from the palette, not nearest-colour guessed, so it stays on-brand in both variants:

| ANSI slot | Paint |
|---|---|
| red / green / yellow / blue / magenta | Chili / Cardamom / Saffron / Indigo / Violet |
| cyan | `Tint 0.5 Indigo Cardamom` (the palette has no cyan, so it is derived) |
| bright variants | `Tint 0.25 Text` over the normal colour |
| black / white and their bright forms | from Raised / Muted / Text, ordered so normal output stays readable on the panel background in both variants |

### 5.5 Typography (`Rasika.Theme.Typography`)

```haskell
data Family = Fraunces | Figtree | JetBrainsMono

data TextRole = Display | Heading | Title | Body | Code

data TextStyle = TextStyle
  { family     :: Family
  , weights    :: [Weight]       -- weights the role may use
  , size       :: Px
  , lineHeight :: Double         -- multiplier
  , ligatures  :: Bool
  }

textStyle :: TextRole -> TextStyle
fallbacks :: Family -> [Text]    -- real fallback stack per family
```

| Role | Family | Size / line height | Notes |
|---|---|---|---|
| Display | Fraunces SemiBold 600 | 56 / 1.05 | brand surfaces, welcome screen |
| Heading | Fraunces SemiBold 600 | 32 / 1.15 | brand surfaces |
| Title | Figtree (proposed) | 18 / 1.3 | panel and dialog titles |
| Body | Figtree 400 / 500 / 600 | 14 / 1.5 | all interface text |
| Code | JetBrains Mono 400 | 13 / 1.75 | editor, GHCi, tooltips; ligatures on |

Practical notes:

- Code line height is `13 × 1.75 = 22.75 px`. The editor should round to a whole pixel (23) so the gutter and text rows stay aligned.
- Ligatures are a rendering feature, not just a font choice. In GTK, enable them through Pango font features on code text (JetBrains Mono's ligatures use the `calt` feature) so that `->`, `::`, `>>=` and similar appear as designed.
- The fonts are free (Google Fonts) but the editor must bundle or locate them, and fall back gracefully when they are absent.
- Fraunces appears in the editor chrome only for brand moments (welcome, about). Day-to-day editing uses Figtree and JetBrains Mono.

### 5.6 Geometry (`Rasika.Theme.Geometry`)

```haskell
newtype Step = Step Natural        -- constructor not exported; spacing in 4 px steps
step :: Natural -> Step
px   :: Step -> Int                -- 4 * n

data Radius = RadiusControl | RadiusPanel | RadiusDialog   -- 6, 12, 16 px
radiusPx :: Radius -> Int

borderWidthPx :: Int               -- 1, always Line colour
iconGridPx    :: Int               -- 24
iconStrokePx  :: Double            -- 1.75, round caps and joins
```

There is deliberately no shadow type and no border scale. Depth comes from surface choice: Ink for the editor, Surface for panels, Raised for hover, menus and the current line.

---

## 6. Pipeline

```text
rasikaTheme            (static data)
    │
    ▼
resolve :: Theme -> Variant -> ResolvedTheme        pure, total
    │
    ▼
validate :: ResolvedTheme -> [Violation]            pure; run in tests, optional in debug builds
    │
    ▼
editor runtime  ·  GTK adapter  ·  emitters (GTK CSS, GtkSource scheme, ANSI)
```

```haskell
data Theme = Theme
  { palette    :: Variant -> Palette
  , syntax     :: SyntaxScope -> Style
  , ui         :: UiScope -> Style
  , typography :: TextRole -> TextStyle
  }

data ResolvedTheme = ResolvedTheme
  { variant    :: Variant
  , styleOf    :: Scope -> ResolvedStyle     -- concrete Rgb, no swatch names left
  , textOf     :: TextRole -> TextStyle
  }

resolve  :: Theme -> Variant -> ResolvedTheme
validate :: ResolvedTheme -> [Violation]
```

The editor holds a `ResolvedTheme`. On first launch it resolves `defaultVariant`, which is **Dark**. The user can switch to Light with the theme toggle, which simply swaps which variant is held. Resolution is cheap, so both can be computed up front.

Only external input needs `Either`: parsing hex from text, or loading a user-supplied theme file if that is ever supported. The built-in theme is static data and cannot fail at runtime.

---

## 7. Validation

`validate` computes WCAG contrast for every scope against every surface it can appear on.

```haskell
data Requirement = BodyText     -- 4.5 : 1
                 | UiGlyph      -- 3.0 : 1  (cursor, focus ring, active-tab marker, icons)
                 | Decorative   -- exempt   (borders, dividers)

requirementOf :: Scope -> Requirement
placedOn      :: Scope -> [Surface]          -- Ink, Surface, Raised, Selection …

data Violation
  = LowContrast { scope :: Scope, surface :: Surface
                , ratio :: Double, required :: Double, variant :: Variant }
  | EmptyStyle  Scope                       -- scope resolves to no foreground
```

Syntax tokens sit on the editor background, **and on Raised** (the current line), **and on the selection tint**. Checking only against Ink misses real cases.

### What the current brand values measure

Contrast computed from the hex values in the guidelines:

**Dark variant: everything passes.** Lowest margin is Violet on Raised at 4.59, only 0.09 above the 4.5 threshold, so small tweaks to Violet or Raised can break it. Worth guarding with the test.

**Light variant: several swatches fail as text**

| Swatch (light) | On Ink | On Surface | On Raised | Result |
|---|---|---|---|---|
| Saffron `#F4B03E` | 1.75 | 1.89 | 1.59 | Fails text *and* the 3:1 glyph minimum |
| Cardamom `#2F8A5B` | 3.97 | 4.28 | 3.60 | Fails 4.5 on every surface |
| Chili `#C93A45` | 4.66 | 5.03 | 4.23 | Fails on Raised (current line) |
| Lotus `#B93D74` | 4.89 | 5.27 | 4.44 | Fails marginally on Raised |

The guidelines say *Text* meets AA on every surface, and that is true (Text and Muted both pass in both variants). The statement does not cover the accent colours used for syntax, which is where light-theme problems appear. The guide lists a single Saffron for both themes; the screenshot of the light theme in the same document shows darker keywords, so it is likely the listed value is the dark-theme one.

**Suggested light-variant adjustments** (hue preserved, darkened just enough to clear 4.5 on Ink, Surface and Raised; confirm visually before adopting):

| Swatch | Current → proposed | Min contrast |
|---|---|---|
| Saffron | `#F4B03E` → `#915E08` for text | 4.64 |
| Cardamom | `#2F8A5B` → `#29774E` | 4.60 |
| Chili | `#C93A45` → `#C33640` | 4.50 |
| Lotus | `#B93D74` → `#B73C73` | 4.52 |

Saffron needs the biggest change. If a single dark-brown-gold Saffron feels off-brand in the light variant, an alternative is to keep `#F4B03E` for non-text uses only (logo, large fills) and colour keywords with a different swatch in the light variant. For the cursor and active-tab marker, which only need 3:1, `#B7770A` (3.12) is an option. This is a brand decision, not an engineering one. The validator exists to make the consequence of each option visible immediately.

---

## 8. Module layout and dependencies

One package, `rasika-theme`. Modules are split only where a real boundary exists.

```text
rasika-theme/
├── src/Rasika/Theme.hs              -- public re-exports; `rasikaTheme`, `resolve`
├── src/Rasika/Theme/
│   ├── Colour.hs                    -- Rgb, parseHex, contrast, mix
│   ├── Palette.hs                   -- Variant, Swatch, Palette, rasikaPalette  (only place with hex)
│   ├── Scope.hs                     -- Scope, SyntaxScope, UiScope, Style, Paint
│   ├── Scheme.hs                    -- scope → style policy
│   ├── Typography.hs
│   ├── Geometry.hs
│   ├── Resolve.hs                   -- Theme → ResolvedTheme
│   ├── Validate.hs                  -- contrast rules, Violation
│   └── Emit/
│       ├── GtkCss.hs                -- ResolvedTheme → Text, loaded at runtime through a Gtk CssProvider
│       ├── GtkSourceScheme.hs       -- ResolvedTheme → style-scheme XML for GtkSourceView 5
│       └── Ansi.hs                  -- 16-colour map for the GHCi panel
└── test/
    ├── ContrastSpec.hs
    ├── PropertySpec.hs
    └── golden/                      -- emitted files, if any
```

Dependency direction (acyclic, no arrows pointing up):

```text
Colour ← Palette ← Scope ← Scheme ← Resolve ← Validate
                     ↑                ↑
              Typography, Geometry ───┘
                                      │
                    Emit.*  ──────────┘   (depends on Resolve, never the reverse)
```

External dependencies are kept minimal: `base`, `text`, `containers`, and no C libraries (principle 7). Tests add `hspec`/`tasty` and `hedgehog`.

**The GTK adapter lives in the editor, not in this package.** It turns `Rgb` into `Gdk.RGBA`, `TextStyle` into Pango font descriptions, and `Style` into text tags for highlighting. This keeps the theme library free of `haskell-gi` and any C dependency, so it stays portable to slides and the website later.

**How the two GTK emitters are used.** `GtkCss` returns CSS text for widget chrome (panels, tabs, buttons, radii, borders, fonts, and `box-shadow: none` everywhere), loaded at startup. `GtkSourceScheme` returns a style-scheme XML for the text view (background, current line, line numbers, cursor, selection, diff colours), which is written to the user data directory so GtkSourceView can find it.

**Highlighting precision.** GtkSourceView's built-in Haskell grammar is pattern-based, so it cannot reliably tell a type from a constructor from a function. For gold-standard highlighting, the editor should classify tokens itself (from the lexer, and from GHC where available) and apply tags by `SyntaxScope`. The scheme XML then covers chrome and acts as the fallback. The theme library is unaffected either way: it only answers "what does `Constructor` look like?".

---

## 9. Testing

Treat the brand guidelines as a specification and the tests as its executable form.

**Contrast (spec tests)**
- Every `(Scope, Surface)` pair meets its `Requirement` in both variants. This test fails today for the light variant (§7) until the brand decision is made.
- Text and Muted meet AA on Ink, Surface and Raised, matching the guideline's claim.

**Properties**
- `contrast a b == contrast b a`; `contrast x x == 1`; result is always in `[1, 21]`.
- `parseHex (renderHex c) == Right c`.
- `mix` at 0 and 1 returns the endpoints; the result is always a valid `Rgb`.
- Every `Variant` and every `Scope` resolves, with no empty or unresolved style.
- Within a variant, no two swatches are identical.

**Structural**
- Every `Swatch` is referenced by at least one scope or an explicit exemption list (catches unused or forgotten colours).
- The core packages build with GHC's JavaScript or WebAssembly backend. Keep the constraint from day one; the CI job can start when the web target does.
- Typography table matches the guide: sizes, line heights, weights, ligatures on for Code.

**Golden files** for each emitter (GTK CSS, GtkSource scheme XML, ANSI map), so an accidental change in output shows up in review.

**Visual check.** The brand guide shows a Haskell sample (`Taste.hs`). Render the same snippet in both variants as a manual review step. Contrast numbers cannot tell you whether the theme feels right.

---

## 10. Out of scope now, and the growth path

| Item | Where it lives for now | Becomes a theme concern when |
|---|---|---|
| Logo mark, wordmark, clear space (¼ of mark width; min 20 px mark, 24 px lockup) | editor assets, drawn directly | the mark is placed by generated artifacts (slides, web) |
| Icon artwork (16 glyphs) | editor assets; theme supplies grid and stroke only | icons are shared across targets |
| Voice and microcopy | editor strings | never; it is content, not theme |
| Component styling (buttons, chips, tooltips) | expressed as `UiScope` entries | a second target needs different component rules |
| Slides, website, documents | not built; if built, as Haskell compiled with GHC's JS/WASM backend | the editor theme is stable |

**When slides or the website are added**

1. Introduce `Role` between `Swatch` and `Scope`, so a new target can remap meaning (for example "Attention", "Action", "Danger") without touching the editor scheme.
2. Add a new scope family and scheme per target (`SlideScope`, `WebScope`), plus its emitter. For the web, that means a CSS-variable emitter and a Haskell UI compiled with GHC's JavaScript or WebAssembly backend (for example with Miso), which keeps the whole stack in Haskell.
3. Split `Colour`, `Palette`, `Typography` and `Geometry` into a shared `rasika-core` package, with `rasika-editor-theme` depending on it.

The editor theme should not be reshaped in anticipation of this. The dependency direction already points the right way: nothing in Colour, Palette, Typography or Geometry knows the editor exists.

Deliberately avoided in v1: GADT component algebras, capability-indexed types, a generic intermediate representation, and typeclasses for backends. None of them removes a class of bugs the editor theme can actually have.

---

## 11. Decisions

### Resolved

| # | Decision | Outcome | Rationale |
|---|---|---|---|
| 1 | UI technology | **GTK4 + GtkSourceView 5 through `haskell-gi`, all Haskell** | A code editor needs IME, bidirectional text, accessibility, soft wrap and large-file performance. GTK's text view provides these, so effort goes into the Haskell-specific experience (types, holes, REPL). GTK CSS covers the brand's radii, borders and fonts. Nothing in the repository is non-Haskell source. |
| 2 | Pragma colour | **Lotus**, with `{-#` and `#-}` in Muted | Saffron is meant to be the smallest slice of the screen, and every file starts with pragmas. One written rule beats a text/screenshot mismatch. |
| 3 | Colours the guide leaves open | As listed in §5.4 | Existing swatches only; calm first, structure still visible, colour never the only cue. |
| 4 | Default variant | **Dark** | The guide tunes the syntax colours to "sit quietly on Ink", and the dark variant passes every contrast check today (§7). Light remains fully supported and one toggle away. |

Alternatives considered for decision 1:

- **Terminal UI.** Cannot express the brand: one font, no radii, no custom icons.
- **Haskell compiled to JS/WASM with a web UI (for example Miso).** Viable and stays in Haskell, but there is no Haskell text-editing engine to build on, and wrapping a JavaScript editor would reintroduce JavaScript. It is the planned route for the website and slides, not the editor.
- **Monomer** (native Haskell GUI). To my knowledge it has no code-editor widget, so text editing would be built from scratch.

### Open

**Brand**
1. **Light-variant Saffron, Cardamom, Chili, Lotus.** Recommended: adopt the darker light-variant values in §7 and check them visually against the `Taste.hs` sample. If a darker Saffron looks off-brand, keep `#F4B03E` for non-text uses only and give light-mode keywords a different treatment. Because Dark is the default and already passes, Light can follow once these values are settled, but it should not ship with the failing ones.
2. **Title font.** Not stated in the guide; proposed as Figtree.

**Engineering**
3. **Target platforms.** GTK4 is strongest on Linux. macOS and Windows need a packaging and look-and-feel plan, which also affects font loading and ligature rendering.
4. **Binding coverage spike.** Before committing, confirm that the `haskell-gi` GtkSourceView 5 bindings cover what the editor needs: text tags, marks, completion popovers, current-line styling, and wavy underlines through Pango. The bindings (`gi-gtk` 4.0.12, `gi-gtksource` 5.0.2) are in Stackage LTS and have been unchanged since early 2025, which suggests stability but low churn.
5. **User-customisable themes.** If supported later, validation moves to load time and returns `Either [Violation]` to the user.
6. **Variant after first launch.** The default is Dark. Decide whether the editor remembers the user's last choice, follows the operating system's appearance setting, or lets the user pick between the two in preferences.
