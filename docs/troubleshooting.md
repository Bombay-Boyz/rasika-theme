# Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `rasika-generate --check` says files are "out of date" | You changed the canon or a generated file by hand. Run `cabal run rasika-generate`, review the diff, commit it. Never edit generated files. |
| `--check` lists "obsolete generated files" | A file in [`css/`](../css/), [`tokens/`](../tokens/), [`themes/`](../themes/), [`dtcg/`](../dtcg/), [`assets/icons/`](../assets/icons/) or [`docs/generated/`](generated/) is no longer produced by the canon. `rasika-generate` removes it. Hand-written files with another suffix are never touched. |
| `rasika-generate` waits and prints nothing | Another generator holds `.rasika-generate.lock`. It waits for it; the operating system releases the lock when that process exits, so a crash never leaves it stuck. |
| `cannot replace … rollback FAILED for: …` | A rename failed and some files could not be put back (permissions, a full disk). The message names them. Fix the cause and run `rasika-generate` again: it is idempotent and repairs them. |
| Fonts do not load on the website | Serve over http, not `file://` (some browsers refuse fonts from file URLs): [`./run-website.sh`](../run-website.sh). With a bundler, import [`css/rasika.css`](../css/rasika.css) from the package so it can resolve `../assets/fonts/`. |
| [`./run-website.sh`](../run-website.sh) says the port is busy | `PORT=9000 ./run-website.sh`. It listens on `127.0.0.1` only; to see it from another machine use an SSH tunnel, not a different bind address. |
| A copy to the clipboard does nothing | `osc52` returns `Right` when it was *sent*. The terminal must allow OSC 52 (kitty and xterm can disable it; tmux needs `set-clipboard on`). A `Left` means the payload was over the limit and nothing was sent. |
| `osc52` returns `PayloadTooLarge` | Your payload is over `defaultClipboardLimit` (75,000 bytes). Use `osc52With` with a lower or higher limit if you know your terminal's. |
| Colours look wrong in a terminal | `NO_COLOR` removes colour; `TERM=dumb` removes colour and italics; pipes get no escape sequences at all unless `FORCE_COLOR` is set. See [`docs/integration.md`](integration.md). |
| `cabal build` of the Vty adapter cannot find `vty-crossplatform` | You enabled `-f vty6`. The default (vty 5.38) is the verified configuration; vty 6 is opt-in and has never been compiled. |
| [`scripts/check-api.sh`](../scripts/check-api.sh) says it is skipped | Your GHC is not the one the snapshot was made with (9.4.7). The pinned CI job is the gate. |
| A DTCG tool rejects `dtcg/*.json` | That is a bug here. Run `cd conformance && npm ci && npm test` to confirm the files satisfy the specification's schema, then report the tool and version. |
