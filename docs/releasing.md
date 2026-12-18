# Releasing

A release is run by a maintainer. Nothing in this repository publishes anything automatically, and nothing has been published
yet: the commands below are the plan, not a record.

## Before tagging

1. [`CHANGELOG.md`](../CHANGELOG.md) has an entry for the version, with breaking changes first.
2. [`rasika-theme.cabal`](../rasika-theme.cabal) `version:` is bumped (PVP). [`package.json`](../package.json) `version` is its first three components
   ([`conformance/check-package.mjs`](../conformance/check-package.mjs) fails if not).
3. `cabal run rasika-generate` leaves no diff, and `scripts/check-api.sh --update` is committed if the public API changed.
4. Everything in [`CONTRIBUTING.md`](../CONTRIBUTING.md) "Before you start" passes, and the GitHub Actions run of the release commit is green (the
   required jobs; the GHC 9.14 canary is information).

## Haskell package

```sh
cabal check
cabal sdist                       # dist-newstyle/sdist/rasika-theme-<version>.tar.gz
scripts/test-consumer.sh          # the archive builds in a clean project
cabal upload dist-newstyle/sdist/rasika-theme-<version>.tar.gz            # a candidate first, then --publish
```

## npm package

The name `@bombay-boyz/rasika-theme` returned 404 on the registry when checked on 2026-11-29, which suggests it is free; confirm
that you own the `@bombay-boyz` scope before publishing.

```sh
cd conformance && npm ci && npm test        # package contents, Vite consumer
cd .. && npm pack --dry-run                 # read the file list once
npm publish --provenance --access public
```

The brand mark ([`assets/mark`](../assets/mark/)) is deliberately not in the package: the licence does not cover it.

## Tag

```sh
git tag -s v<version> -m "rasika-theme <version>" && git push origin v<version>
```
