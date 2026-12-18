# Security policy

## Reporting a vulnerability

Please report security problems **privately**: on GitHub, open the repository's **Security** tab and choose **Report a
vulnerability**. If that option is not available to you, open an issue that says only that you have a security report and
asks for a private channel; do not put details in a public issue.

Include what you found, how to reproduce it (a minimal input is ideal), and the version ([`rasika-theme.cabal`](rasika-theme.cabal), or the
commit). This is a small project maintained on a best-effort basis: there is no support contract and no guaranteed response
time, but reports are read and taken seriously.

## What counts

The library's job is to turn untrusted bytes and names into terminal sequences and web files. Reports of the following kinds
are in scope:

- **Input parsing:** any byte sequence that makes `Rasika.Terminal.Input` crash, hang, or use unbounded memory (the limits in
  `defaultLimits` are meant to prevent this).
- **Output injection:** any way for data (not code) to cause an escape sequence or markup to be emitted unescaped: the
  clipboard sequence (`Rasika.Terminal.Clipboard`), terminal text cells, or the generated HTML (`Rasika.Adapter.Html`).
- **The generator:** a way for `rasika-generate` to write outside the generated directories, leave a corrupt tree after a
  failure, or be driven by hostile input.
- **The local server:** [`run-website.sh`](run-website.sh) exposing anything beyond the staged gallery, or listening beyond loopback.
- **Packaging:** the npm package or source archive shipping something it should not (secrets, the brand mark).

Out of scope: a terminal that ignores or mishandles a sequence (that is the terminal's behaviour), and issues that need a
modified copy of this repository to exploit.

## Supported versions

Only the latest released version receives fixes. Before 1.0, a fix may be a breaking change.

## What the project already does

[`docs/robustness.md`](docs/robustness.md) lists the hostile-input guarantees and the evidence behind each. A report that contradicts one of them is
especially welcome.
