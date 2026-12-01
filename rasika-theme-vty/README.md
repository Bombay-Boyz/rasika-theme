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
Builds against vty 5.38+ by default. vty 6 is opt-in (`-f vty6`; it needs `vty-crossplatform` for `mkVty`) and has never been
compiled. GHC 9.14 needs vty 6, because vty 5 requires `deepseq < 1.5`, so the adapter is not expected to build on 9.14 until
the vty 6 branch has been verified. Verified: vty 5.38 with `rasika-theme` 0.6.0.0, GHC 9.4.7 (build and tests).
