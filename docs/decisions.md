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

## Brand decisions (resolved: hybrid palette)

1. **Text colours meet AA on every backdrop; the guide's value is kept wherever it already did.** Each departure is the
   smallest move from the guide's value (towards black for accents, towards body text for comments) that reaches at
   least 4.55:1 on every ground, the selection wash and `OnFill`. Light: saffron ink `#9C5800` (guide `#A85F00`),
   cardamom ink and string `#28764D` (`#2A7D52`), chili `#BE3741` (`#C93A45`), comment `#6E6483` (`#8A7FA0`). Dark:
   comment `#9388A7` (`#7F7396`). The guide's values are recorded in `Brand.departures`, shown in the generated
   swatch provenance, and the tests accept no other difference. The previously recorded alternative `#C33640` for
   chili measured only 4.43:1 worst-case, so a computed value is used.
2. **"You are here" marks stay raw saffron in both themes** (the guide's caret, active tab and rail marker). On light
   surfaces that is 1.5-1.9:1, below WCAG 1.4.11's 3:1 for non-text marks: a named waiver
   (`Rasika.Core.Contrast.waivers`, four pairs). Position is also carried by the current-line plane, the tab's raised
   surface and its text colour.
3. **Comments are text like any other** (AA, no quiet tier). Consequence: a comment is now nearly the same tone as
   muted text (light `#6E6483` vs `#6B5F82`; dark `#9388A7` vs `#9C90B3`), so ANSI slots 7 and 8 are close. Comments
   are still distinguished by italics.
4. **Essential vs decorative borders.** `Border` is a decorative hairline (exempt from WCAG 1.4.11). `Boundary`
   (`LineStrong`, at least 3:1 on every ground) draws the edge of input, select, checkbox and radio, where the edge is
   what identifies the control (`Component.essentialBoundary`). Disabled components return to the hairline.

## Other decisions

- **`brand/` is a reference snapshot, not shipped output.** `brand/Rasika - Brand Guidelines (open mark).html` still
  loads Google Fonts (including Noto Serif Devanagari, which the library does not use) when opened online. It is the
  design document the canon was derived from; it is left as authored.
- **Installed assets.** `Mark.asset` is the canon's source-tree name (it appears in the tokens and CSS); `Mark.installedAsset`
  is the run-time lookup through Cabal `data-files`, tested from another working directory.
- **Terminal control characters.** `mkCell` stays strict (rejects control characters); `controlGlyph` maps a character
  to its Unicode control picture (`U+2400`..., `U+2421` for DEL, U+FFFD for C1) for callers that must display one.
- **Fonts are self-hosted** (`assets/fonts`, OFL-1.1, checksummed, with provenance and an update procedure in its
  README). The generated CSS makes no third-party request; the gallery smoke test fails on any external request.
- **Compiler baseline.** Required CI jobs pin GHC 9.4.7 and cabal 3.12.1.0. A GHC 9.14 job is a non-blocking canary
  (bounds solve, then a build with `--allow-newer`); a failure there is information, not a gate.
