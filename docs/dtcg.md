# The strict DTCG export

[`dtcg/rasika.dark.tokens.json`](../dtcg/rasika.dark.tokens.json) and [`dtcg/rasika.light.tokens.json`](../dtcg/rasika.light.tokens.json) are the Rasika tokens in the
[Design Tokens Community Group format](https://www.designtokens.org/), specification **2025.10**: one self-contained file
per mode, with every alias resolved inside its own file. Use them with any tool that reads that format (Style Dictionary,
Tokens Studio, Figma imports, your own code). They are generated, never hand-edited.

## Which JSON file do I want?

| File | Use it when | Strict DTCG? |
|---|---|---|
| `dtcg/rasika.<mode>.tokens.json` | a tool or language that understands the DTCG standard | **yes**, validated against the specification's JSON Schema |
| `tokens/*.json`, `themes/*.json` | Rasika's own interchange: provenance, both modes in one value, text-valued tokens | no (see below) |

`tokens/*.json` carries a `$provenance` key and `{dark, light}` value objects, and it has no `$type`. The specification
rejects unknown `$` properties, so those files are not DTCG, and the conformance suite proves that (it checks they are
rejected). They remain the complete record; the DTCG files are the standard-conforming subset.

## What is in it, and what is not

Every token in the canon is either exported with a type or listed under `$extensions."dev.rasika".omitted` in the same file
(with its Rasika value). Nothing is dropped silently: a test checks that the typed tokens and the omitted list together account for every token in the canon (at the time of writing, 199 typed and 55 omitted).

| Rasika value | DTCG `$type` | `$value` |
|---|---|---|
| colour (per mode) | `color` | `{"colorSpace": "srgb", "components": [r, g, b], "hex": "#RRGGBB"}`, components in [0, 1] with six decimals |
| reference to another token | the target's type | the alias `"{group.token}"` |
| pixels | `dimension` | `{"value": 4, "unit": "px"}` |
| milliseconds | `duration` | `{"value": 120, "unit": "ms"}` |
| unitless numbers (line height, balance, slot index) | `number` | a JSON number |
| font weight | `fontWeight` | a number from 1 to 1000 |
| font stack | `fontFamily` | an array of names |
| a CSS easing keyword (`ease-out`, …) | `cubicBezier` | the keyword's published control points |
| any other text (`italic`, `no-line`, asset paths, `-0.02em`) | *none exists* | listed in `omitted`, not exported |

The 55 omitted tokens are the 24 syntax classes' `slant` and 24 `line` values (italic or upright; underline style) and seven
others: `degrade.ansi16.foreground`, `type.code.ligatures`, `elevation.shadow`, `icon.linecap`, `icon.linejoin`,
`mark.wordmark-tracking` and `mark.asset`. The standard has no string type to carry them. If you need them, read `tokens/*.json`.

Rasika-only data (`provenance`, the mode, the omitted list) lives under `$extensions` with the reverse-domain key
`dev.rasika`, as the specification asks vendors to do.

## Using it

```js
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
const file = createRequire(import.meta.url).resolve('@bombay-boyz/rasika-theme/dtcg/rasika.dark.tokens.json');
const dark = JSON.parse(readFileSync(file, 'utf8'));
dark.color.violet.$value.hex;                 // "#9B7BE0" in dark mode
dark.semantic.focus.$value;                   // an alias such as "{color.violet}": resolve it within the same file
```

Any language: parse the JSON, walk objects that have `$value`, and resolve `{a.b}` aliases by looking the path up in the
same document. [`conformance/validate-dtcg.mjs`](../conformance/validate-dtcg.mjs) is about 150 lines of Node that does exactly this and shares no code with the
Haskell generator, so it is also a worked example.

## How it is checked

`cd conformance && npm ci && npm test` validates both files against the specification's own JSON Schema (vendored in
[`conformance/schemas/`](../conformance/schemas/), with the upstream commit and licence recorded there), checks the rules a schema cannot express
(aliases resolve to a token of the same type, no cycles, every token has a type, names contain no `.`, `{` or `}`), compares every
colour and dimension with `tokens/*.json`, and confirms the validator rejects deliberately broken copies. A second check ([`conformance/style-dictionary.mjs`](../conformance/style-dictionary.mjs)) feeds both files to
**Style Dictionary 5.8.0** in strict mode (every warning an error) and confirms that its resolved output agrees with our own
consumer: every token read, aliases resolved, every colour the same hex, dimensions as CSS units.

## Not covered

Only one third-party DTCG tool has been run against these files: Style Dictionary 5.8.0. Others (Tokens Studio, Figma imports and
so on) have not. Composite types (`typography`, `shadow`, `border`) are not emitted. The 2025.10 Resolver
specification (which would tie the two mode files into one theme with a modifier) is not implemented.
