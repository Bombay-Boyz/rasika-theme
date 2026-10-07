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

## Open brand decisions

1. **Light-theme accents on Raised and the selection wash.** Keyword/warning `#A85F00` (4.11), string/success
   `#2A7D52` (4.25) and red `#C93A45` (4.23) miss AA by ≤0.4. Options: darken (architecture doc §7:
   `#915E08`, `#29774E`, `#C33640`) or accept and keep redundant cues. Changing one line in `Brand.hs` and
   deleting the matching `waivers` entry is the whole migration; the tests tell you if you missed one.
2. **Comments are below AA by design** (3.1–4.2:1). The audit holds them to a 3:1 "quiet" floor.
3. **Light cursor.** `#A85F00` is legible but brown; the doc suggests `#B7770A` (3.12:1) for 3:1-only glyphs.
