# Implementation Decisions

The authoritative, machine-generated list is `docs/generated/decisions.md` (every non-"specified" `Entry`).
Highlights, newest first.

## Brand sources and what they specify

| Source | Specifies |
|---|---|
| PDF | 12-swatch table, typography scale, 4px spacing, 1px Line borders, no shadows, radii 6/12/16, icon contract, mark rules |
| HTML guide (`brand/`) | everything above **plus** the tuned tier: `--saffron-text`, `--on-violet`, `--on-saffron`, `--s-kw/type/fn/str/num/op/com`; pill chips (999); violet status bar; wavy hole underline 4px offset; diagnostic block with 3px red left edge |

Version 0.1 used the table swatches for syntax and treated the HTML tier as a "sampled" approximation. 0.2 reads
the HTML tier directly; dark syntax colours therefore changed, and `Sampled` provenance no longer exists.

## Still ours (inferred, adjustable)

| Decision | Value | Reason |
|---|---|---|
| `radius.small`, `radius.flush` | 4px, 0 | badges and editor surfaces need two more than the guide names |
| Focus ring | 2px, offset 4px, violet | WCAG 2.4.11; the PDF says focus is violet (the HTML page's own chrome uses saffron — treated as documentation styling) |
| Motion | 100/160/240ms, ease-out | the guide sets none; calm, no bounce |
| `Label`, `Caption` roles | 14/500/1.3, 12/400/1.5 | derived from the guide's scale |
| Wordmark tracking | −0.02em | guide says "tight" |
| Selection wash | violet over ink, 15% dark / 8% light | strongest at which text keeps contrast, per mode (audited) |
| Cursor, active tab, active line number | saffron-text | "you are here" in its legible tier |
| Diff and status colours | cardamom / chili / indigo | architecture doc §5.4; colour is never the only cue |
| ANSI-16 | semantic slots | see `Rasika.Core.Terminal` |
| 16-colour fallback | by meaning | violet→35, indigo→34, saffron→33, cardamom→32, chili→31, lotus→95 |
| Icon glyph geometry | authored | the guide shows icons as pictures; 16 paths drawn to its contract |
| Mark colour | asset, `#FE8B01`-ish | the supplied artwork is orange, not `#F4B03E`; used untouched |

## Terminal decisions

| Decision | Value | Reason |
|---|---|---|
| Integration is library-agnostic | `Attr`/`Colour` data | an adapter per TUI library is one function; no dependency enters the core |
| NO_COLOR | colour off, attributes kept | no-color.org is about colour; italic/underline remain the second cue |
| Curly underline | only for known terminals; else straight | an unsupported `4:3` degrades unpredictably; a straight underline always shows |
| Planes on 16-colour terminals | not painted | the terminal's own background is the only reliable plane at that depth |
| Underline colour | not modelled | every brand underline takes its text colour |
| Session | OSC 10/11/12/4 and resets | makes the whole terminal on-brand, including programs that only know "red" |

## Brand decisions (resolved: the guide wins)

1. **Light-theme accents follow the guide exactly.** Keyword/warning `#A85F00` (4.11:1 on Raised), string/success
   `#2A7D52` (4.25) and red `#C93A45` (4.23) stay as the guide specifies; the 8 resulting text pairs on the light
   Raised plane and selection wash are pinned as waivers (`Rasika.Core.Contrast.waivers`). Alternatives considered
   and *not* adopted: `#915E08`, `#29774E`, `#C33640` (architecture doc §7). Adopting any is a one-line change in
   `Brand.hs` plus deleting its waiver entry; the tests say if you miss one.
2. **"You are here" marks are raw saffron in both themes**, as the guide paints its caret (`.caret`), active-tab
   marker (`.tab.on`) and rail marker (`.rail .b.on`). `semantic.current`, `editor.cursor` and
   `editor.active-tab-marker` therefore resolve to `#F4B03E` in light too. That is 1.5–1.9:1 against light
   surfaces, below WCAG 1.4.11's 3:1 for non-text marks; four more pinned waivers. Position is also carried by the
   current-line plane, the tab's raised surface and its text colour. Alternative not adopted: `#B7770A` (3.12:1).
   Saffron TEXT (keywords, warnings, REPL prompt, active line number) keeps the guide's `--saffron-text`.
3. **Comments are below AA by design** (3.1–4.2:1) and held to a 3:1 "quiet" floor.
