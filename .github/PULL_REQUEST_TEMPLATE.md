## What and why

<!-- One paragraph: the problem, and why this change is the right fix. Link the issue if there is one. -->

## Checklist

- [ ] `cabal build all && cabal test all` pass
- [ ] `cabal run rasika-generate -- --check` is clean (if you changed the canon, you ran `cabal run rasika-generate` and committed the output; never edit generated files by hand)
- [ ] Public API changed? `scripts/check-api.sh --update` is committed and `CHANGELOG.md` says why
- [ ] New or changed public names have Haddock comments (`scripts/check-docs-coverage.sh`)
- [ ] Behaviour you changed has a test that fails without the change
- [ ] Docs updated, and every claim in them is something that was actually run (`docs/stability.md` says what is and is not verified)
- [ ] No colour literal outside `Rasika.Core.Brand`; no colour chosen in application code (see `docs/integration.md`)
