> **Historical.** This is the original brief the project started from. It is kept for provenance and is not the current
> specification: see [`docs/decisions.md`](decisions.md) (where the implementation departs from it, and why) and [`docs/generated/`](generated/).
> Items such as "quiet" comments and "quiet borders" are superseded by decisions D3 and C2.

 Build the Rasika Universal Theme Library

You are an expert design-system architect, UI engineer, typography specialist, and frontend/tooling engineer.

I am giving you a PDF called **Rasika Brand Guidelines**.

Your task is to turn those brand guidelines into a **real, reusable, technology-independent theme/design-system library** called **Rasika Theme**.

The goal is NOT merely to produce a colour palette.

The goal is to create a coherent Rasika design system specifically for **Phase 1**:

1. the Rasika Haskell editor
2. the Rasika Haskell website

Do NOT build adapters or integrations for unrelated technologies in Phase 1.

The architecture must remain clean enough that additional platforms can be added later without redesigning the core theme, but those future adapters are explicitly out of scope now.

The Phase 1 system must provide the Rasika visual identity through:

- colours
- typography
- spacing
- borders
- radii
- states
- semantic colours
- icon treatment
- syntax highlighting
- surface hierarchy
- interaction semantics
- visual motifs
- brand mark usage
- light/dark themes
- accessibility rules
- component styling
- terminal/editor styling where applicable

A project consuming this library should look recognisably like Rasika without having to manually recreate the brand system.

---

# 1. SOURCE OF TRUTH

Treat the supplied **Rasika Brand Guidelines PDF as the primary and authoritative source**.

Do not redesign the brand.

Do not "improve" the colours.

Do not substitute another design system.

Do not introduce fashionable UI conventions merely because they are common.

Do not invent additional brand colours unless absolutely necessary for a technical requirement.

Where the PDF specifies an exact value, use that exact value.

Where the PDF specifies a semantic meaning, preserve that meaning.

Where the PDF specifies typography, preserve it.

Where the PDF specifies spacing, stroke widths, shapes, or proportions, preserve them.

Where something is not specified, make the smallest possible neutral implementation decision and clearly document that it is an implementation decision rather than a brand guideline.

If the PDF and your general design knowledge disagree, the PDF wins.

---

# 2. BRAND PHILOSOPHY

The library must embody these principles from the guidelines:

- warm
- unhurried
- exact
- calm
- pure
- restrained
- Haskell-native
- human rather than corporate
- precise without being sterile
- minimal without being empty

The central concept is:

> Haskell, savoured.

The product philosophy is analogous to a rasika — someone who notices detail and appreciates the structure and flavour of a thing.

Therefore it must NOT feel:

- noisy
- hyperactive
- gamified
- overly colourful
- gradient-heavy
- glossy
- corporate
- dashboard-like
- excessively rounded
- filled with unnecessary decoration
- dependent on shadows for hierarchy

The visual system should feel deliberate and composed.

---

# 3. COLOUR SYSTEM

Implement the exact colour system from the PDF.

## Dark theme

### Surfaces

Ink:

```text
#17111F
```

Editor background.

Surface:

```text
#1F1829
```

Panels and sidebars.

Raised:

```text
#2A2138
```

Hover, menus, current line.

Line:

```text
#3A2F4D
```

Borders and dividers.

### Text

Text:

```text
#EDE7F5
```

Primary text.

Muted:

```text
#9C90B3
```

Secondary text and hints.

### Brand/semantic colours

Rasa Violet:

```text
#9B7BE0
```

Primary actions, focus, and types.

Saffron:

```text
#F4B03E
```

Logo, current position, and keywords.

Cardamom:

```text
#7CC49A
```

Passing, built, saved.

Chili:

```text
#F0646E
```

Errors and type holes.

Indigo:

```text
#6FB1E8
```

Information, links, functions.

Lotus:

```text
#EE8FB5
```

Numbers, pragmas, rare highlights.

---

# 4. LIGHT THEME

Implement the exact light-theme values from the PDF.

Ink/background:

```text
#F8F5FC
```

Surface:

```text
#FFFFFF
```

Raised:

```text
#EFE9F7
```

Line:

```text
#DDD3EC
```

Text:

```text
#231A33
```

Muted:

```text
#6B5F82
```

Rasa Violet:

```text
#6A44B8
```

Saffron:

```text
#F4B03E
```

Cardamom:

```text
#2F8A5B
```

Chili:

```text
#C93A45
```

Indigo:

```text
#2563B0
```

Lotus:

```text
#B93D74
```

Do not create a second arbitrary palette.

Dark and light are two manifestations of the same Rasika design language.

---

# 5. COLOUR SEMANTICS ARE MORE IMPORTANT THAN COLOUR NAMES

Do not expose only raw variables such as:

```text
purple500
orange500
green500
```

That is insufficient.

The system must expose semantic tokens.

For example:

```text
color.action
color.focus
color.current
color.error
color.warning
color.success
color.info
color.type
color.function
color.keyword
color.hole
color.comment
color.surface
color.raised
color.border
color.text
color.muted
```

The semantic layer should map these to the Rasika palette.

For example:

```text
type       -> violet
focus      -> violet
action     -> violet

current    -> saffron
keyword    -> saffron

success    -> cardamom

error      -> chili
typeHole   -> chili

info       -> indigo
link       -> indigo
function   -> indigo

number     -> lotus
pragma     -> lotus
```

This semantic layer is critical because it allows the theme to be reused across completely different applications.

---

# 6. VISUAL HIERARCHY

Preserve the balance specified in the guidelines:

```text
Surfaces   ~60%
Text       ~25%
Violet     remainder
```

Saffron is deliberately a small visual slice.

Do NOT allow saffron to become a general-purpose accent colour.

Saffron means:

> You are here.

Therefore use saffron for things such as:

- cursor
- current position
- current location
- active contextual position
- keywords where appropriate
- brand mark
- highly specific attention states

Do not use saffron for every button.

Violet means:

> Do this.

Therefore use violet for:

- actions
- focus
- active controls
- primary actions
- types
- selected interactive elements

Chili means:

> Fix this.

Cardamom means:

> This succeeded.

Indigo means:

> Information / reference / function.

This semantic grammar must be encoded into the library.

---

# 7. TYPOGRAPHY

The PDF specifies three typefaces.

## Brand and headings

Use:

**Fraunces**

Weight:

```text
600 / SemiBold
```

Use for:

- brand
- major headings
- display typography
- marketing surfaces
- major editorial content

The brand wordmark is specifically Fraunces SemiBold, sentence case, with tight tracking.

---

## Interface

Use:

**Figtree**

Weights:

```text
400
500
600
```

Use for:

- menus
- buttons
- labels
- dialogs
- tooltips
- status messages
- navigation
- UI text

Labels should remain:

- short
- clear
- sentence case

---

## Code

Use:

**JetBrains Mono**

Weight:

```text
400
```

Enable ligatures.

Use for:

- source code
- terminal output where appropriate
- code snippets
- type signatures
- identifiers
- REPL
- technical information

---

# 8. TYPOGRAPHIC SCALE

The PDF specifies:

```text
Display: 56 / 1.05
Heading: 32 / 1.15
Title:   18 / 1.3
Body:    14 / 1.5
Code:    13 / 1.75
```

Implement these as reusable typography tokens.

Do not hard-code typography independently in individual components.

Create semantic roles such as:

```text
type.display
type.heading
type.title
type.body
type.code
type.caption
type.label
```

Where the PDF does not specify a value for an additional role, derive it conservatively from the existing scale and document the derivation.

---

# 9. SPACING SYSTEM

The guidelines specify:

> Spacing in steps of 4 px.

Therefore establish a 4px base unit.

Example:

```text
space.1 = 4px
space.2 = 8px
space.3 = 12px
space.4 = 16px
space.5 = 20px
space.6 = 24px
space.8 = 32px
space.10 = 40px
space.12 = 48px
space.16 = 64px
```

Do not randomly introduce values such as 13px, 17px, 19px, 27px, or 31px unless a platform-specific constraint makes them unavoidable.

---

# 10. BORDERS AND DEPTH

The guidelines explicitly state:

- borders are 1px
- border colour is Line
- no drop shadows
- depth comes from Surface and Raised

Therefore do not introduce box shadows as a normal component primitive.

The theme should derive depth from:

- surface changes
- raised surfaces
- borders
- spacing

rather than shadows.

---

# 11. SHAPE LANGUAGE

The guidelines specify a restrained shape system.

Do not make everything heavily rounded.

Implement shape tokens.

For example:

```text
radius.control
radius.panel
radius.dialog
radius.small
radius.pill
```

Use the values implied by the guidelines and visual examples.

Where exact values are not explicitly stated in the PDF, inspect the visual examples and choose conservative values.

Document those values as inferred implementation values.

The overall shape language should be:

- restrained
- quiet
- geometric
- approachable
- not bubbly

---

# 12. ICONOGRAPHY

The guidelines specify:

- outline icons
- 24px grid
- 1.75px stroke
- round caps
- round joins
- one idea per icon

Implement icon tokens:

```text
icon.size = 24px
icon.stroke = 1.75px
icon.linecap = round
icon.linejoin = round
```

Icons must communicate one idea.

Avoid:

- filled generic icons
- excessive detail
- inconsistent stroke widths
- mixed icon families

Haskell-specific actions should have their own glyphs where appropriate.

The PDF specifically shows concepts such as:

- Files
- Search
- Module
- GHCi
- Packages
- Build
- Run
- Tests
- Type info
- Type hole
- Docs
- Problems
- Refactor
- Format
- Git
- Settings

The theme library should provide either these icons or an icon contract capable of supporting them.

---

# 13. RASIKA MARK / MOTIF

The brand mark is a hand-painted lambda drawn in one brush sweep.

It has:

- a long lambda stroke
- a short closing stroke
- a soft tail
- human brush character
- saffron-orange colour

The mark should be treated as a first-class theme asset.

Provide:

```text
mark
mark.small
mark.large
mark.onLight
mark.onDark
mark.monochrome
```

Do not redraw or approximate it if the actual asset is supplied.

The guidelines explicitly prohibit:

- recolouring the brush
- stretching the lambda
- outlining it
- placing it on a busy background
- adding gradients
- using Haskell's official logo

Respect the clear-space rule:

```text
minimum clear space = 25% of mark width on every side
```

Minimum sizes:

```text
mark:   20px wide
lockup: 24px
```

---

# 14. MOTIF SYSTEM

Do not interpret "motif" as adding decorative Indian patterns everywhere.

The Rasika motif should remain subtle.

The core motifs are:

1. hand-painted lambda
2. saffron brush gesture
3. aubergine/lavender surface system
4. restrained serif/sans/mono typography
5. Haskell operators and type notation
6. semantic use of saffron/violet/chili
7. generous negative space
8. quiet borders
9. code as the visual centre

The system should feel like Rasika through its composition and semantics, not through decoration.

---

# 15. HASKELL SYNTAX THEME

The syntax system is particularly important because Rasika is an editor for Haskell.

Create a dedicated syntax theme.

At minimum support:

```text
keyword
type
constructor
function
variable
parameter
pattern
operator
typeOperator
string
character
number
boolean
comment
pragma
module
import
qualified
annotation
hole
error
```

The PDF's semantic intent must be preserved:

```text
Types         -> Violet
Constructors  -> Violet

Functions     -> Indigo

Keywords      -> Saffron

Strings       -> Cardamom

Numbers       -> Lotus
Pragmas       -> Lotus

Comments      -> Muted + italic

Type holes    -> Chili + wavy underline

Operators     -> restrained / primarily text colour
```

Do not make every syntax class a different colour.

The user should be able to visually understand the grammar rather than see a rainbow.

---

# 16. TYPE HOLES ARE SPECIAL

Type holes are one of Rasika's defining concepts.

A hole should therefore have a dedicated visual treatment.

Use:

```text
Chili
```

plus a wavy underline or equivalent terminal/editor decoration.

A hole should visually communicate:

> There is something here that needs attention.

But it should not cause the entire screen to become red.

The diagnostic must be local and precise.

---

# 17. EDITOR STATE SEMANTICS

Define reusable states.

At minimum:

```text
normal
hover
focus
active
selected
disabled
current
modified
error
warning
success
information
```

Map them semantically rather than allowing arbitrary component-specific colours.

Example:

```text
focus    -> violet
current  -> saffron
error    -> chili
warning  -> saffron
success  -> cardamom
info     -> indigo
```

---

# 18. COMPONENT SYSTEM

Create generic themeable components/tokens for:

```text
Button
IconButton
Input
Select
Checkbox
Radio
Tabs
Tab
Panel
Card
Dialog
Tooltip
Menu
ContextMenu
StatusBar
StatusChip
Badge
Toast
Notification
Sidebar
Toolbar
CommandPalette
Tree
List
Table
CodeBlock
CodeEditor
Terminal
Diff
Diagnostic
TypeTooltip
```

The theme library should not own application logic.

It should own visual identity.

---

# 19. THEME VS UI — ARCHITECTURAL INVARIANT

This distinction is mandatory and must not be blurred during implementation.

**This project is a design system/theme library, not a UI framework and not an implementation of the Rasika editor.**

The theme defines:

- visual identity
- colours
- semantic colours
- typography
- spacing
- borders
- radii
- icon treatment
- syntax highlighting
- diagnostic appearance
- editor states
- visual hierarchy
- brand motifs
- light/dark mappings
- accessibility rules
- visual contracts for components

The consuming application defines:

- application state
- business/application logic
- editor behaviour
- document model
- cursor movement
- selection
- keyboard handling
- commands
- GHC integration
- layout management
- window/pane management
- file operations
- diagnostics computation
- interaction behaviour
- navigation
- application-specific component implementation

The relationship is:

```text
                 RASIKA DESIGN SYSTEM
                         │
             ┌───────────┴───────────┐
             │                       │
       defines appearance       defines semantics
             │                       │
             └───────────┬───────────┘
                         ▼
                 THEME / TOKEN API
                         │
              ┌──────────┴──────────┐
              ▼                     ▼
       Rasika Haskell         Rasika Website
          Editor                 Application
              │                     │
       owns behaviour        owns behaviour
       owns state             owns state
       owns layout            owns layout
```

A useful rule is:

> **The theme answers "How should this look?" The application answers "What does this do?"**

For example, the theme may define:

```text
type hole → Chili + wavy underline
focus     → Violet
current   → Saffron
success   → Cardamom
error     → Chili
```

The editor is responsible for deciding:

```text
there is a type hole here
this source span is focused
this build succeeded
this diagnostic is an error
```

The theme must not implement that application logic.

## Component boundary

Reusable component *visual specifications* are allowed.

For example:

```text
Button
    background
    foreground
    border
    focus treatment
    hover treatment
    disabled treatment
```

is appropriate.

A complete interactive Button implementation containing event handling, state management, layout logic, and application behaviour is **not** part of this theme library unless it is explicitly required as a minimal demonstration.

Likewise:

```text
CommandPalette styling
Diagnostic styling
Sidebar styling
Code editor styling
Terminal styling
```

are in scope.

But:

```text
CommandPalette implementation
Diagnostic engine
Sidebar implementation
Editor implementation
Terminal emulator
```

are not.

## Hard architectural rule

**Do not allow the theme project to grow into a UI framework.**

If a feature can be expressed as:

```text
token
semantic token
visual contract
style
mapping
asset
```

prefer that approach.

Only introduce executable UI/component code when it is genuinely necessary for the theme adapter or showcase.

If uncertain, choose the smaller design-system abstraction and document the decision.

This rule exists specifically to keep Phase 1 small, reusable, and compatible with the existing Rasika editor architecture.

---

# 21. PHASE 1 SCOPE

This project has a deliberately narrow first phase.

The theme must work for exactly these two consumers:

```text
Rasika Theme
     │
     ├── Rasika Haskell Editor
     │      ├── terminal rendering
     │      ├── editor UI
     │      ├── Haskell syntax
     │      ├── diagnostics
     │      └── editor states
     │
     └── Rasika Haskell Website
            ├── typography
            ├── colour system
            ├── brand
            ├── code examples
            ├── documentation
            └── UI elements
```

### In scope

- Haskell theme API
- terminal/ANSI representation
- Haskell syntax highlighting
- editor semantic states
- editor diagnostics
- CSS custom properties
- website typography
- website colour system
- website components/tokens
- Rasika logo/mark assets
- dark theme
- light theme
- accessibility validation
- canonical design tokens
- automated tests
- documentation
- theme showcase

### Explicitly out of scope for Phase 1

Do NOT implement adapters for:

- Rust
- Python
- Swift
- Qt
- GTK
- Electron
- Tauri
- React-specific component libraries
- Tailwind-specific packages
- VS Code
- arbitrary desktop applications
- arbitrary third-party software

Do not build a generic multi-platform UI framework.

Do not over-engineer the system for hypothetical future consumers.

The architecture should be extensible, but Phase 1 should remain small and focused.

Future platforms may be added in Phase 2 or later by implementing adapters against the canonical theme/token layer.

# 21. USE A PLATFORM-INDEPENDENT SOURCE OF TRUTH

Create a canonical design-token representation.

Prefer a structure such as:

```text
tokens/
    color.json
    typography.json
    spacing.json
    shape.json
    icon.json
    motion.json
    semantic.json
```

or an equivalent strongly typed representation if you have a compelling reason.

The important requirement is:

**There must be exactly one canonical source of truth.**

Do not independently maintain CSS colours, TypeScript colours, Haskell colours, terminal colours, Tailwind colours, or documentation colours because they will drift.

Generate adapters from the canonical tokens.

---

# 22. PHASE 1 OUTPUT FORMATS

Implement only the formats required by the two Phase 1 consumers.

### Required

```text
Canonical design tokens
Haskell theme API
Terminal/ANSI theme
CSS custom properties
Website theme stylesheet
Haskell syntax theme
```

### Not required in Phase 1

Do NOT generate:

```text
TypeScript/JavaScript constants
Rust adapters
Python adapters
Swift adapters
Qt adapters
GTK adapters
Electron adapters
Tauri adapters
Tailwind packages
React component packages
```

The canonical token representation must nevertheless be technology-independent enough that future adapters can be generated from it.

Do not build those future adapters now.

# 23. CSS API

Create a clean API such as:

```css
var(--rasika-color-bg)
var(--rasika-color-surface)
var(--rasika-color-raised)

var(--rasika-color-text)
var(--rasika-color-muted)

var(--rasika-color-violet)
var(--rasika-color-saffron)
var(--rasika-color-cardamom)
var(--rasika-color-chili)
var(--rasika-color-indigo)
var(--rasika-color-lotus)
```

But also expose semantic tokens:

```css
var(--rasika-semantic-action)
var(--rasika-semantic-focus)
var(--rasika-semantic-current)
var(--rasika-semantic-success)
var(--rasika-semantic-error)
var(--rasika-semantic-warning)
var(--rasika-semantic-info)
var(--rasika-semantic-type)
var(--rasika-semantic-function)
var(--rasika-semantic-hole)
```

Prefer semantic tokens in components.

---

# 24. LIGHT/DARK API

The consumer should be able to write something conceptually equivalent to:

```text
theme = Rasika.dark
```

or:

```text
theme = Rasika.light
```

and have the complete theme change.

Do not require consumers to individually change colours.

The theme switch should cover:

- surfaces
- text
- borders
- semantic colours
- syntax
- diagnostics
- controls
- focus
- selection
- cursor
- typography
- icons where necessary

---

# 25. ACCESSIBILITY

The PDF states that text meets WCAG AA contrast requirements.

Verify this programmatically.

Do not simply assume it.

Build a contrast-validation test covering:

```text
primary text on background
primary text on surface
primary text on raised
muted text on background
muted text on surface
violet on relevant surfaces
indigo on relevant surfaces
cardamom on relevant surfaces
chili on relevant surfaces
lotus on relevant surfaces
```

Where a colour is intended primarily as a non-text accent, distinguish that from normal text usage.

Generate a report showing:

```text
foreground
background
contrast ratio
WCAG requirement
pass/fail
```

Do not alter the brand colours merely to make a test pass.

If the exact brand colours fail for a particular use, change the usage rather than silently changing the brand palette.

---

# 26. TERMINAL SUPPORT

Rasika itself is a terminal editor.

Therefore create a terminal representation of the theme.

Support, where the terminal permits:

```text
24-bit true colour
256 colour fallback
ANSI fallback
bold
italic
underline
wavy underline if supported
```

The fallback should preserve semantic hierarchy as far as technically possible.

Do not create an unrelated terminal palette.

---

# 27. HASKELL API

Provide a clean Haskell API.

Conceptually:

```haskell
data Theme
data Palette
data Typography
data Syntax
data Diagnostics
data Ui
```

Expose:

```haskell
dark  :: Theme
light :: Theme
```

Prefer semantic accessors:

```haskell
action
focus
current
success
warning
error
info

typeName
constructor
function
keyword
string
number
pragma
comment
hole
```

rather than forcing consumers to access raw RGB values everywhere.

---

# 28. NO MAGIC COLOURS

The following is prohibited:

```haskell
RGB 173 42 91
```

appearing randomly inside UI code.

Instead:

```haskell
theme.syntax.hole
theme.ui.current
theme.semantic.error
```

or equivalent.

The theme library must centralise visual decisions.

---

# 29. MOTION

The brand is calm and unhurried.

Do not introduce excessive animation.

If motion tokens are necessary, make them restrained.

For example:

```text
motion.fast
motion.normal
motion.slow
```

Use motion only when it improves state comprehension.

Avoid:

- bouncing
- pulsing
- flashy transitions
- decorative animation

A terminal implementation may reasonably use almost no motion.

---

# 30. DOCUMENTATION

Produce documentation explaining:

1. Brand philosophy
2. Colour system
3. Semantic colour system
4. Light/dark themes
5. Typography
6. Spacing
7. Shape
8. Borders
9. Icons
10. Syntax highlighting
11. Diagnostics
12. Accessibility
13. Terminal use
14. Haskell API
15. CSS API
16. How to consume the theme from another project
17. How to create an adapter for a new technology
18. What must never be overridden

Include examples.

---

# 31. DEMONSTRATION APPLICATION

Build a small demonstration application/site that consumes ONLY the theme library.

Do not hand-style the demonstration.

It should demonstrate:

```text
navigation
sidebar
buttons
tabs
cards
forms
dialogs
status chips
errors
warnings
success
code
Haskell syntax
type information
type holes
terminal
```

The point of this demonstration is to prove that the design tokens are sufficiently expressive.

---

# 32. CREATE A THEME SHOWCASE

Build a visual "Rasika Theme Gallery".

It should display:

### Brand

- Rasika mark
- wordmark
- lockup
- clear-space example

### Colours

All colour tokens with:

```text
name
hex
semantic role
light/dark usage
```

### Typography

Show:

```text
Fraunces
Figtree
JetBrains Mono
```

at the defined sizes and weights.

### Components

Show every major component in:

```text
normal
hover
focus
active
disabled
error
success
```

where relevant.

### Syntax

Show a realistic Haskell source file with all semantic syntax classes.

### Diagnostics

Show:

- error
- warning
- hole
- success
- information

### Dark/light

Provide a complete theme switch.

---

# 33. TESTING

Create automated tests for:

## Token consistency

Every semantic token must resolve to an existing base token.

## Theme completeness

Dark and light themes must implement exactly the same semantic roles.

## No accidental colours

Search source code for raw colour literals outside the token definitions.

## Typography

Verify every defined typography role resolves to a known font family and weight.

## Spacing

Verify spacing tokens conform to the 4px base grid.

## Iconography

Verify icon metadata conforms to:

```text
24px grid
1.75px stroke
round caps
round joins
```

## Accessibility

Run contrast checks.

## Build

The entire library must build from a clean checkout.

## Example consumers

At least two independent example consumers must use the theme.

One should be web-oriented.

One should be terminal/Haskell-oriented.

---

# 34. ARCHITECTURE REQUIREMENT

Separate:

```text
brand tokens
       ↓
semantic tokens
       ↓
component/editor tokens
       ↓
Phase 1 adapters
       ↓
Rasika editor + Rasika website
```

Do not invert this relationship.

Conceptually:

```text
                 RASIKA BRAND
                      │
                      ▼
              Canonical Tokens
                      │
          ┌───────────┴───────────┐
          ▼                       ▼
    Semantic Tokens         Typography/Motifs
          │                       │
          └───────────┬───────────┘
                      ▼
                 Theme API
                      │
             ┌────────┴────────┐
             ▼                 ▼
          Haskell             CSS
             │                 │
             ▼                 ▼
       Rasika Editor      Rasika Website
             │
             ▼
       Terminal / ANSI
```

The canonical theme is the source of truth.

The Haskell editor and website must consume the same semantic design language.

Do not duplicate brand decisions between the editor and website.

For example, do not independently define:

```text
editor violet
website violet
```

Instead both must resolve:

```text
semantic.action
semantic.focus
semantic.type
```

from the same canonical Rasika token system.

The architecture is intentionally extensible for future phases, but no future adapter should be implemented merely for architectural completeness.

# 35. DO NOT CREATE A RASIKA "UI KIT" ONLY

This distinction is important.

I am not asking for:

```text
RasikaButton
RasikaCard
RasikaDialog
```

as the primary abstraction.

I am asking for a **design language** from which applications can construct their own components.

The theme should therefore be useful even when an application does not use the supplied component implementations.

Tokens and semantic rules are the foundation.

Components are an optional layer.

---

# 36. OVERRIDE POLICY

Make it possible for a consumer to override implementation details, but make brand overrides explicit.

For example:

```text
Rasika defaults
       ↓
project theme configuration
       ↓
component
```

Do not allow accidental overrides.

Document:

### Safe overrides

Examples:

- density
- layout
- component dimensions
- application-specific semantic roles

### Brand-breaking overrides

Examples:

- changing saffron
- changing the violet semantic
- replacing Fraunces
- replacing the Rasika mark
- introducing gradients
- adding shadows
- replacing the 4px spacing system
- turning every state into a different colour

The library should make the correct path easy and the incorrect path obvious.

---

# 37. VERSIONING

Treat the theme as an independent package.

Use semantic versioning.

For example:

```text
rasika-theme
```

with:

```text
MAJOR
MINOR
PATCH
```

Document changes to:

- tokens
- semantics
- typography
- components
- adapters

Do not allow applications to depend on undocumented internal token names.

---

# 38. DELIVERABLE STRUCTURE

Produce something approximately like:

```text
rasika-theme/
│
├── README.md
├── LICENSE
│
├── tokens/
│   ├── color.*
│   ├── typography.*
│   ├── spacing.*
│   ├── shape.*
│   ├── icon.*
│   └── semantic.*
│
├── themes/
│   ├── dark.*
│   └── light.*
│
├── assets/
│   ├── mark/
│   └── icons/
│
├── haskell/
│   ├── Rasika/
│   │   ├── Theme.*
│   │   ├── Color.*
│   │   ├── Typography.*
│   │   ├── Syntax.*
│   │   ├── Diagnostic.*
│   │   ├── Editor.*
│   │   └── Terminal.*
│   └── test/
│
├── css/
│   ├── rasika.css
│   ├── dark.css
│   └── light.css
│
├── examples/
│   ├── editor/
│   └── website/
│
├── tests/
│
└── docs/
    ├── brand.md
    ├── colours.md
    ├── typography.md
    ├── semantics.md
    ├── accessibility.md
    └── usage.md
```

You may change the exact directory structure if your chosen technology requires it, but preserve the architectural separation.

The important point is that Phase 1 contains only the Haskell/terminal and CSS/web consumers.

---

# 39. DO NOT INVENT MISSING BRAND INFORMATION

When the PDF does not specify something, do not silently pretend it does.

Create a section in the documentation called:

```text
Implementation Decisions
```

For every inferred value, record:

```text
Decision
Reason
Source inspiration
Whether it is normative or adjustable
```

For example:

```text
Token: radius.control
Value: 6px
Status: inferred
Reason: derived from visual examples in the supplied brand guide
```

This allows the brand system to evolve without confusing implementation decisions with actual brand rules.

---

# 40. PHASE 1 SIZE CONSTRAINT

Keep the implementation deliberately small.

Target:

> **Approximately 1,200–1,800 lines of authored code, excluding generated token files, SVG/image assets, documentation, and the showcase application's content.**

A modest deviation is acceptable if justified, but do not expand the project merely to make the architecture more generic.

The preferred priority is:

```text
correct design system
        >
clean semantic architecture
        >
excellent Haskell API
        >
excellent terminal representation
        >
excellent website/CSS integration
        >
future extensibility
```

Do not spend Phase 1 LOC implementing future adapters.

The theme is a design-system library, not a UI framework.

# 41. FINAL QUALITY BAR

Before declaring the work complete, perform a final audit against the PDF.

Ask:

### Brand

- Does it feel like Rasika?
- Is the lambda mark treated correctly?
- Is saffron restrained?
- Is violet the primary action/focus colour?
- Is chili reserved for problems?
- Is the visual language calm?

### Typography

- Fraunces?
- Figtree?
- JetBrains Mono?
- Correct weights?
- Correct scale?

### Colour

- Exact hexadecimal values?
- Correct dark/light mappings?
- Correct semantic meanings?
- No accidental colours?

### Geometry

- 4px spacing system?
- 1px borders?
- No shadows?
- restrained radii?

### Icons

- 24px grid?
- 1.75px stroke?
- round caps?
- round joins?
- outline style?

### Haskell

- types visually prominent?
- functions distinguishable?
- keywords distinguishable?
- holes unmistakable?
- comments quiet?
- syntax not rainbow-like?

### Architecture

- one canonical source of truth?
- platform adapters?
- semantic tokens?
- reusable?
- independent of Rasika itself?
- suitable for unrelated projects?

### Accessibility

- contrast tested?
- dark and light tested?
- semantic meaning not dependent exclusively on colour?

If any answer is no, fix it before finishing.

---

# 42. MOST IMPORTANT REQUIREMENT

Do not merely tell me how I could build this.

**Build the theme library.**

Inspect the supplied PDF carefully, including its rendered pages and visual examples.

Extract the actual design rules.

Implement the canonical tokens.

Implement the semantic layer.

Implement dark and light themes.

Implement the typography system.

Implement the motif/brand asset system.

Implement the Haskell syntax mapping.

Implement the terminal representation.

Implement the Haskell adapter.

Implement the CSS/web adapter.

Build the editor-oriented showcase.

Build the website-oriented showcase.

Build the tests.

Run the tests.

Then provide:

1. the complete Phase 1 implementation
2. the final directory tree
3. an explanation of the architecture
4. a table of all canonical tokens
5. a table of all semantic tokens
6. the exact mapping from the PDF to the implementation
7. all implementation decisions where the PDF was silent
8. instructions for applying the theme to the Rasika Haskell editor
9. instructions for applying the theme to the Rasika Haskell website
10. the test results
11. a final compliance audit against the supplied PDF
12. a short note describing how a future Phase 2 adapter could be added without changing the core theme

Do not stop at a conceptual design.

The objective is a **production-quality Phase 1 Rasika design-system/theme library for the Rasika Haskell editor and Rasika Haskell website, with a clean foundation for future expansion but no unnecessary Phase 2 implementation**.
