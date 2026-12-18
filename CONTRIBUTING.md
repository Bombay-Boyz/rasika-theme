# Contributing

This repository is a reference for implementing the Rasika theme. Changes are judged by one question: does the canon stay the
single source, and does the build still prove it?

## Before you start

```sh
cabal build all
cabal test all
cabal run rasika-generate -- --check     # generated files must equal the canon
```

Also run the checks that match what you touched (all are in CI): [`scripts/check-api.sh`](scripts/check-api.sh) (public API), `scripts/test-generate.sh
"$(cabal list-bin rasika-generate)"` (generator), [`scripts/test-website-server.sh`](scripts/test-website-server.sh), [`scripts/test-consumer.sh`](scripts/test-consumer.sh) (clean-room consumer),
[`scripts/check-style.sh`](scripts/check-style.sh) (whitespace), [`scripts/check-docs-coverage.sh`](scripts/check-docs-coverage.sh) (every public name has a Haddock comment), and
`cd conformance && npm ci && npm test` (documentation links, strict DTCG and the npm package). If you change the public API on purpose, run
`scripts/check-api.sh --update`, commit the snapshot and say why in [`CHANGELOG.md`](CHANGELOG.md).

All three must pass before and after your change. `-Werror` is on in this repository and in CI (and off for consumers).
If you touch the stylesheet, the gallery or the website, also run the browser tests (`cd smoke && npm ci && npx playwright
install chromium && node gallery.mjs && node states.mjs`; `BROWSER=firefox` runs them in another engine).

## The rules

1. **Colour literals live in `Rasika.Core.Brand` only.** A test fails if one appears elsewhere.
2. **Never edit a generated file.** [`css/`](css/), [`tokens/`](tokens/), [`themes/`](themes/), [`assets/icons/`](assets/icons/) and [`docs/generated/`](docs/generated/) are the output of
   `cabal run rasika-generate`. Change the canon, regenerate, and commit both.
3. **Keep the sums closed.** `Swatch`, `Meaning`, `Syntax`, `Component`, `State` and `Icon` are closed on purpose: a missing case
   must be a compile error. Do not add a catch-all pattern to silence one.
4. **Record provenance.** An entry the brand guide specifies is `Specified`. Anything you decide is `Inferred` and carries a
   note saying why. A departure from the guide's own value goes in `Brand.departures` with the guide's value.
5. **Do not weaken accessibility.** Text is 4.5:1 and non-text marks 3:1 on every backdrop. The audit pins
   `failures == waivers`. A new failure fails the build, and a fixed waiver must be deleted. Never lower a threshold.
6. **Do not add what the brand does not have.** No shadow type, no gradient, no off-grid spacing, no second accent. If it
   cannot be expressed, it cannot be misused.
7. **Keep the core pure.** IO belongs in `Rasika.Terminal` (`detectFor`, `detectEnv`), in `rasika-theme:port`, and in the
   generator.
8. **A state that changes a fill states its text colour.** Two states can apply together (pressed and selected, hovered and
   held down), and a rule that sets only the fill leaves it under another state's text. [`test/CascadeSpec.hs`](test/CascadeSpec.hs) and
   [`smoke/states.mjs`](smoke/states.mjs) enforce it; do not weaken them to make a new state pass.
9. **Input is hostile.** Anything the terminal sends, and every size it reports, is untrusted: bounded buffers, no partial
   functions, no unbounded allocation. Add a case to [`test/RobustSpec.hs`](test/RobustSpec.hs) (a property over cut-up hostile streams, not one
   example) for any new parsing or sizing code.

## How to add things

- **A new colour or meaning.** Add the constructor, then follow the compile errors: every function that must learn it
  will fail to compile. Then run `cabal run rasika-generate`, read the diff in [`docs/generated/accessibility.md`](docs/generated/accessibility.md), and fix
  any contrast failure by choosing a value, not by adding a waiver.
- **A new output target.** A function `[Entry] -> [(FilePath, String)]` in `Rasika.Adapter.*`, one line in
  `Rasika.Build.artifacts`, and a test. Adapters depend on the core, never the reverse.
- **A new terminal behaviour.** Add the pure function first, with a test that fails on the old behaviour, then the IO edge.
  A test you have not seen fail proves nothing: break the code on purpose once and confirm.

## Tests

[`test/Spec.hs`](test/Spec.hs) is the entry point. [`test/IntegrationSpec.hs`](test/IntegrationSpec.hs) is the contract for programs that are not the editor (output
detection, palette scopes, the sixteen-colour map, canon well-formedness, and the port fixture). [`test/CascadeSpec.hs`](test/CascadeSpec.hs) resolves
the generated stylesheet's cascade; [`test/RobustSpec.hs`](test/RobustSpec.hs) holds the stress and outlier tests (hostile input, sizes, cursors,
aliases, templates, the palette bracket); [`port/test/PortSpec.hs`](port/test/PortSpec.hs) runs the port over a real pty; [`smoke/`](smoke/) drives a real browser
(`gallery.mjs` loads the page, `states.mjs` checks every state with real mouse input). Put a new group next to the thing it
protects, and name the failure it prevents. [`docs/robustness.md`](docs/robustness.md) lists what is verified and what is not: update its table when
that changes.

## Commits

One logical change per commit, with a message that says what and why ("Add detectFor: pipes get plain text"), not
"patch" or "fix". Update [`CHANGELOG.md`](CHANGELOG.md) under *Unreleased*.
