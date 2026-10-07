# Implementation Decisions (where the PDF is silent or ambiguous)

The authoritative, machine-generated list is `docs/generated/decisions.md` (every non-"specified" `Entry`).
Human-readable highlights:

| Decision | Value | Status | Reason |
|---|---|---|---|
| `SaffronInk` (light) | `#A85F00` | sampled from PDF p.5 render | PDF's own light syntax sample draws keywords this colour; table saffron is 1.75:1 as text. Dark = saffron. Table saffron stays exact for fills/mark/cursor. |
| `CardamomInk` (light) | `#2A7D52` | sampled | Same: table cardamom is 3.97:1 as text; PDF sample uses this. |
| Light `Raised` waiver | SaffronInk, CardamomInk, Chili, Lotus on `#EFE9F7` = 4.11–4.44:1 | **brand decision needed** | PDF claims AA on every surface; four accents miss by ≤0.4 on one light surface. Not altered; encoded redundantly (underline, glyph, label). Tests pin this list exactly. |
| `Warning` → saffron | | inferred | Task state-map says so; PDF silent. |
| `radius.small` 4px, `radius.flush` 0 | | inferred | PDF gives 6/12/16 only; indicators and editor surfaces need two more. |
| Focus ring 2px, offset 4px | | inferred | WCAG 2.4.11. |
| Motion 100/160/240ms, ease-out | | inferred | PDF sets none; calm, no bounce. |
| `Label`, `Caption` roles | 14/500/1.3, 12/400/1.5 | derived | From the PDF scale. |
| Wordmark tracking | −0.02em | inferred | PDF says "tight". |
| Icon glyph geometry | | authored | PDF shows icons only as a picture; 16 outline paths drawn to its contract (24/1.75/round). Catalogue hues are in `catalogueHue`. |
| 16-colour fallback | by meaning | inferred | Violet→35, indigo→34, saffron→33, cardamom→32, chili→31, lotus→95, muted→90. |
| Mark file colour | `#FE8B01`-ish | asset | The supplied artwork is orange, not the `#F4B03E` token; used untouched as the guide forbids recolouring. |
