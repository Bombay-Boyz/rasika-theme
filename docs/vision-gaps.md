# Vision → theme: what is covered, what is not

Source: [`docs/vision.md`](vision.md) (v0.4). ✅ done · 🟡 partial · ⬜ not built (needs a decision or is out of the theme's reach).

## 1. The renderer question (the vision leaves it open; the theme supports both)

| | vty ([`rasika-theme-vty`](../rasika-theme-vty/)) | own renderer on `Rasika.Terminal` |
|---|---|---|
| Input, resize, Unicode width, bracketed paste | ✅ provided | ⬜ you build or adopt |
| Diffed output | ✅ vty's own | ✅ `diff` / `spans` (law-tested) |
| Curly underline for holes | ⬜ impossible: vty `Style` has no underline shapes (straight underline instead) | ✅ where the terminal draws it |
| OSC (palette, background, cursor, hyperlinks) | ⬜ outside vty: wrap `mkVty`/`shutdown` | ✅ native |
| Colour depth | vty negotiates it (`capsFromColorMode`) | `detect` (pure) |
| Static binary (§5, §14) | ⬜ depends on C `libtinfo` via `terminfo`, plus ~15 Hackage packages | ✅ no C |
| "Minimal dependencies" (§10) | ⬜ | ✅ |

The theme core is identical either way. The vision lists static linking and terminal quirks as Stage-0 risks, so
this is a spike question, not a theme question: build the thin slice with vty, and measure the static link early

## 2. Requirement by requirement

| Vision | Status | Notes |
|---|---|---|
| Terminal-only, Linux, SSH, tmux (§5) | ✅ | depth detection, no-colour, curly only where known; tmux needs OSC passthrough for `enter` |
| Light/dark chosen automatically (§8.10) | ✅ | `Rasika.Terminal.Scheme`: OSC 11 reply → `modeOfBackground` (brand text contrast), `COLORFGBG`, default dark. The editor does the IO (query before `enter`, with a timeout) |
| No config language (§3, §9) | 🟡 | `RASIKA_THEME` / `RASIKA_CURLY` exist as diagnostic escape hatches for `rasika doctor`, not settings. Say so in the docs, or drop them |
| Syntax: tree-sitter then semantic tokens (§8.2) | 🟡 | `Syntax` classes ✅. Missing: a total map from LSP semantic token types/modifiers to `Syntax` (e.g. `deprecated` → strikethrough, which vty has) |
| Diagnostics, holes, hints (§7, §8.3) | 🟡 | error / warning / hole / info / success ✅ with a second cue each. Missing: **tip** (friendly, not a warning) |
| Tadka: labelled spans, expected-vs-actual divergence, error deltas, ranked fixes (§7) | ⬜ | scopes for primary/secondary span, divergence, broke/fixed delta, fix key. **Design point:** Tadka is a standalone library, so it must not import `rasika-theme`; give it a small style record that Rasika fills from `Meaning` |
| Error-code links (§7) | ⬜ | OSC 8 hyperlinks; `Attr` has no URL yet (vty has `withURL`) |
| Inferred signatures dimmed, inlay hints (§8.3, §8.2) | ⬜ | two scopes, both the guide's comment colour **without** italic (italic stays for comments) |
| Evaluate in place, property counterexamples, test results inline (§8.2, §8.5) | 🟡 | `Status*` ✅; eval result and counterexample scopes missing |
| Coverage gutter from HPC (§8.5) | ⬜ | covered / partial / uncovered; must not rely on red-vs-green alone |
| Git: hunks, blame, conflicts (§8.8) | 🟡 | diff added/removed/changed ✅; conflict ours/theirs/base and blame missing |
| Cabal file intelligence (§8.3) | ⬜ | sections, fields, version ranges are not Haskell grammar: a small second sum |
| Spell check (§8.8) | ⬜ | needs a *dotted* underline so it cannot be mistaken for a hole's wavy one |
| Multi-cursor (§8.1) | ⬜ | secondary-cursor scope |
| Multi-window panes, buttons, status, popups, leader menu (§5) | ✅ | `look r component state` gives body attributes and border colour for all 31 components × 12 states, tabulated once |
| Profiling flame graphs (§8.6) | ⬜ | needs a sequential ramp; the brand has none. Proposal: lightness steps of ONE hue (violet), which is also colourblind-safe |
| Core/STG panel (§8.6) | ⬜ | reuse Haskell classes; dim the unique-suffix noise |
| **Colourblind-safe and high-contrast themes (§8.10)** | ⬜ | the guide specifies neither. No meaning currently relies on colour alone (glyph, underline or label each), which is tested, but real variants need brand decisions |
| Icons in a terminal (§5) | ⬜ | the guide's icons are SVG. A terminal needs a Unicode fallback table, which must be width-tested across terminals (avoid emoji-presentation characters) |
| Private by default (§3) | ✅ | the library does no IO beyond reading the environment. The brand fonts are self-hosted ([`assets/fonts`](../assets/fonts/), decision B2); the gallery makes no third-party request |

## 3. Decisions needed (in the order I would take them)

1. **Renderer for the Stage-0 spike:** vty, or an own renderer? (Decides whether holes can be curly.)
2. **Tadka's interface:** does it already define a style type? If not, I will propose the small record above.
3. **Colourblind-safe and high-contrast:** do you want me to propose palettes (as inferred, adjustable decisions),
   given the guide is silent? Proposed approach: HC raises every text pair to 7:1 and doubles borders; CB drops
   red/green as the only success/error signal and separates them by lightness plus glyph.
4. **Heat ramp** for profiling views (proposal: violet lightness).
5. **Terminal icon glyphs:** a Unicode table, to be width-tested on the terminals you care about.
