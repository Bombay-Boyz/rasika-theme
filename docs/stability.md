# Stability and support

What this project promises to keep, what may change, and what has actually been verified. Read this before depending on it.

## Versioning

The Haskell package follows the [PVP](https://pvp.haskell.org/): `A.B.C.D`, where a change in `A.B` may break you. The npm
package `@bombay-boyz/rasika-theme` uses the **first three components** of the same number (`0.6.0.0` is `0.6.0`; a fourth
component bump is a documentation or test change that needs no npm release). A script checks they agree
(`conformance/check-package.mjs`).

## What is public

| Surface | Stability |
|---|---|
| Module `Rasika` and the `Rasika.Terminal*` modules | **public.** Breaking changes only in `A.B`, listed in `CHANGELOG.md` |
| The generated `--rasika-*` CSS variables and `.rk-*` / `.hs-*` classes | **public** |
| `dtcg/*.tokens.json` (DTCG 2025.10) | **public**, versioned with the specification; a spec upgrade is a breaking change |
| `tokens/*.json`, `themes/*.json` | **public** (Rasika's own format) |
| `Rasika.Core.*`, `Rasika.Adapter.*` | **provisional**: may change in any `A.B` release |
| `rasika-theme:port`, `rasika-theme-vty` | public, separate packages, versioned on their own |
| `rasika-theme:generate`, `gen/`, `scripts/`, `smoke/`, `conformance/` | internal tooling |

`api/rasika-theme.api` is a snapshot of every exported name and type of the main library. CI compares it
(`scripts/check-api.sh`), so any change to the public surface is a visible diff in review. The snapshot is produced by GHC
9.4.7 and is only compared under that compiler.

## Support matrix: claimed versus measured

"Verified" means a command was run and passed on a stated date. "Not verified" means it is expected to work and nobody has
checked. This table is updated when evidence changes, never because time passed.

| Area | Verified (2026-11-29, 0.6.0.0) | Not verified |
|---|---|---|
| GHC | 9.4.7: build with `-Werror`, both test suites, hlint, `cabal check`, source-archive round trip, clean-room consumer | 9.6 to 9.12 and 9.14 (non-blocking CI jobs measure them); the `base` upper bound is `<5` for convenience, not a tested claim |
| OS | Linux (Ubuntu 24.04) | macOS; Windows (the POSIX port is `buildable: False` there) |
| Vty adapter | vty 5.38: build and tests | vty 6 (opt-in flag `vty6`, never compiled) |
| DTCG export | specification 2025.10 JSON Schema; own consumer | any third-party DTCG tool |
| npm package | `npm pack` contents; install of the tarball into a scratch project; a Vite 6 production build; the exports map | an actual publish; bundlers other than Vite; Node versions other than 22 |
| Browsers | Chromium (earlier runs, see `docs/robustness.md`) | Firefox, WebKit, touch devices: CI jobs exist and are non-blocking until seen green |
| Forced colours (Windows High Contrast) | the stylesheet parses | how it renders: no forced-colour browser was available |
| GitHub Actions | the workflow files parse as YAML and the commands they run were run locally | a full Actions run of this tree: check the Actions page |

## Accessibility exceptions

The contrast audit passes everywhere except named waivers: the saffron "you are here" mark on the light theme (ratios 1.56 to
1.89:1 against the 3:1 non-text minimum). The current list, ratios and the compensating cue are printed at the top of
`docs/generated/accessibility.md`; a test confines a waiver to that one mark and never to text. A darker saffron (`#B7770A`,
3.07:1) would remove the exception at the cost of the brand colour on light backgrounds; that is a brand decision, not an engineering one:
`docs/decisions.md` records that the "you are here" marks stay raw saffron in both themes.

## Deprecation

Public names are deprecated for at least one `A.B` release before removal, with a `{-# DEPRECATED #-}` pragma and a changelog
entry. Pre-1.0 this is a goal rather than a guarantee: the 0.6.0.0 release made breaking changes without a deprecation period
because nothing depended on the old names yet. From 1.0 it is a rule.
