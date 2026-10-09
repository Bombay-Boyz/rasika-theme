# rasika-theme-vty

Opt-in vty adapter for `rasika-theme`. Build it with the second project file so the core never needs vty:

```sh
cabal build --project-file=cabal.project.vty all
cabal test  --project-file=cabal.project.vty rasika-theme-vty-test
cabal run   --project-file=cabal.project.vty rasika-vty-demo     # needs a real terminal
```

```haskell
vty <- mkVty defaultConfig
let r = resolve (vtyCaps vty) dark              -- depth negotiated by vty itself
update vty (picture r (frameImage rows))        -- rows :: [[(Attr, String)]]
```

**Link with `-threaded`.** vty reads input on OS threads; without it the program stops at startup with
"RTS doesn't support multiple OS threads".

vty cannot draw curly underlines and has no escape passthrough, so wrap `mkVty`/`shutdown` with
`Rasika.Terminal.enter`/`leave` to set the terminal's background, cursor and palette.
Builds against vty 5.38+ or vty 6.x (a cabal flag, chosen by the solver; vty 6 needs `vty-crossplatform` for `mkVty`).
GHC 9.14 needs vty 6: vty 5.x requires `deepseq < 1.5`. Verified here against vty 5.38 only; the vty 6 branch uses the same
core API and is expected, not proven, to compile.
