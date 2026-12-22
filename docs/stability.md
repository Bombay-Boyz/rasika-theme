# Stability and support

What this project promises to keep, what may change, and what has actually been verified. Read this before depending on it.

## Versioning

The Haskell package follows the [PVP](https://pvp.haskell.org/): `A.B.C.D`, where a change in `A.B` may break you. The npm
package `@bombay-boyz/rasika-theme` uses the **first three components** of the same number (`0.6.0.0` is `0.6.0`; a fourth
component bump is a documentation or test change that needs no npm release). A script checks they agree
([`conformance/check-package.mjs`](../conformance/check-package.mjs)).

## What is public

| Surface | Stability |
|---|---|
| Module `Rasika` and the `Rasika.Terminal*` modules | **public.** Breaking changes only in `A.B`, listed in [`CHANGELOG.md`](../CHANGELOG.md) |
| The generated `--rasika-*` CSS variables and `.rk-*` / `.hs-*` classes | **public** |
| `dtcg/*.tokens.json` (DTCG 2025.10) | **public**, versioned with the specification; a spec upgrade is a breaking change |
| `tokens/*.json`, `themes/*.json` | **public** (Rasika's own format) |
| `Rasika.Core.*`, `Rasika.Adapter.*` | **provisional**: may change in any `A.B` release |
| `rasika-theme:port`, [`rasika-theme-vty`](../rasika-theme-vty/) | public, separate packages, versioned on their own |
| `rasika-theme:generate`, [`gen/`](../gen/), [`scripts/`](../scripts/), [`smoke/`](../smoke/), [`conformance/`](../conformance/) | internal tooling |

[`api/rasika-theme.api`](../api/rasika-theme.api) is a snapshot of every exported name and type of the main library. CI compares it
([`scripts/check-api.sh`](../scripts/check-api.sh)), so any change to the public surface is a visible diff in review. The snapshot is produced by GHC
9.4.7 and is only compared under that compiler.

## Support matrix: claimed versus measured

"Verified" means a command was run and passed on a stated date. "Not verified" means it is expected to work and nobody has
checked. This table is updated when evidence changes, never because time passed.

| Area | Verified (2026-12-01, 0.6.0.0) | Not verified |
|---|---|---|
| GHC | 9.4.7: build with `-Werror`, both test suites, hlint, `cabal check`, source-archive round trip, clean-room consumer. 9.6, 9.8, 9.10 and 9.12: build and test pass in CI with warnings tolerated (PR #7; required jobs) | 9.14 (non-blocking canary); `-Werror` cleanliness on anything but 9.4.7; the `base` upper bound is `<5` for convenience, not a tested claim; `tested-with` still lists only 9.4.7 |
| OS | Linux (Ubuntu 24.04). macOS: a required CI job on GitHub's macOS runner (build, tests, generated-file drift, the generator and server scripts, style, landing page, conformance), and a local run on a Mac (macOS Tahoe, Apple silicon) of the build, the tests and the conformance suite. The maintainer also looked at the gallery and the terminal demo on that Mac and judged both right (an informal check: no screenshots, and which browsers and terminals were used was not recorded) | Windows (the POSIX port is `buildable: False` there) |
| Vty adapter | vty 5.38: build and tests | vty 6 (opt-in flag `vty6`, never compiled) |
| DTCG export | specification 2025.10 JSON Schema; own consumer; Style Dictionary 5.8.1 in strict mode (CI) | other DTCG tools (Tokens Studio, Figma) |
| npm package | `npm pack` contents; install of the tarball into a scratch project; a Vite 6 production build; the exports map. CI runs Node 22 with npm 10; the same check was also run under Node 24 with npm 12.2.3 | an actual publish; bundlers other than Vite; other Node and npm versions |
| Browsers | Chromium, Firefox and WebKit run the gallery smoke tests in CI, and a phone-width touch test passes (all green on PR #7; required jobs) | real devices, other browser versions, assistive technology |
| Forced colours (Windows High Contrast) | the stylesheet parses | how it renders: no forced-colour browser was available |
| GitHub Actions | full run of this tree green on PR #7 (28 checks) | the deployed gallery has not been inspected by the author. The Pages deploy from the staged site failed once at GitHub's deploy step ("Found 0 artifact(s)" although the upload step reported success) and succeeded on the next run |

## Accessibility exceptions

The contrast audit passes everywhere: there are no waivers (since 0.6.0.0). The light theme's "you are here" marks (caret,
active-tab marker, rail marker) use `SaffronMark`, `#B7770A`, 3.07:1 on the worst ground, instead of the guide's raw saffron at
1.56 to 1.89:1; the brand `Saffron` `#F4B03E` is unchanged in both themes (decision D4 in [`docs/decisions.md`](decisions.md)). The waiver list
is kept, empty and pinned by a test, so any future exception has to be added by name. The audit is a calculation: nobody has
yet judged the new colour by eye in a real editor.

## Known limits

Things that are true of 0.6.0.0 and are deliberately not hidden. None of them is a known defect; each is something not done or
not measured.

- **Formatting is consistent by convention, not enforced.** `scripts/check-style.sh` gates whitespace, line endings and final
  newlines; there is no formatter, and about 350 lines exceed 120 columns. Adopting `ormolu` would reformat the whole codebase.
- **Test coverage is measured, not gated.** 94% of expressions (hpc, 2026-12-18). Cabal's coverage flag does not work with the
  package's internal libraries, so the figure was produced by compiling the tests with `-fhpc` directly, and CI does not check it.
- **Visual correctness is computed and browser-asserted, not reviewed by eye in CI.** Contrast is audited by calculation, layout and
  state rules by automated checks in three engines; there is no screenshot-comparison suite, and forced-colour rendering and
  screen readers have not been observed.
- **Platforms:** Linux and macOS are built, tested and script-checked (macOS in CI and on a Mac), and the gallery and the terminal demo
  were looked at on a Mac and judged right (informally; nothing was recorded about which browsers or terminals). Windows is untested.
- **The original design documents are partly superseded** (see the banner of [`docs/architecture.md`](architecture.md)); the
  generated documents under `docs/generated/` and `docs/decisions.md` win where they differ.
- **Last full review:** 2026-12-18 (engineering, code, architecture, documentation, UI); its findings are fixed in 0.6.0.0
  (see the "review pass" entries in [`CHANGELOG.md`](../CHANGELOG.md)).

## Deprecation

Public names are deprecated for at least one `A.B` release before removal, with a `{-# DEPRECATED #-}` pragma and a changelog
entry. Pre-1.0 this is a goal rather than a guarantee: the 0.6.0.0 release made breaking changes without a deprecation period
because nothing depended on the old names yet. From 1.0 it is a rule.
