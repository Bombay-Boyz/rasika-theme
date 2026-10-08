-- | A miniature editor frame drawn ONLY through 'Rasika.Terminal': gutter, current line, selection, hole
-- diagnostic and status bar. No colour literal appears here (§28); every colour is a lookup in 'Resolved'.
--
-- > rasika-editor-demo [light] [--depth=true|256|16|none] [--curly=on|off] [--osc]
--
-- @--depth@ and @--curly@ preview how the theme degrades; @--osc@ also sets the terminal's own background,
-- cursor and ANSI palette for the run and restores them afterwards.
module Main (main) where

import System.Environment (getArgs)
import System.IO (hSetEncoding, stdout, utf8)
import Rasika
import Rasika.Showcase (sampleSource)
import Rasika.Terminal

width :: Int
width = 68

tweak :: String -> Caps -> Caps
tweak arg c
  | arg == "--depth=true" = c {depth = TrueColour}
  | arg == "--depth=256" = c {depth = Xterm256}
  | arg == "--depth=16" = c {depth = Ansi16}
  | arg == "--depth=none" = c {depth = NoColour}
  | arg == "--curly=on" = c {curly = True}
  | arg == "--curly=off" = c {curly = False}
  | otherwise = c

pad :: Int -> String -> String
pad n s = s ++ replicate (n - length s) ' '

-- | One editor row: gutter, then tokens, then padding so a plane (current line, selection) reaches the edge.
row :: Resolved -> Int -> [(Maybe Syntax, String)] -> String
row r n toks = fst (spans plain (gutter : map token toks ++ [(rest, replicate (width - used) ' ')])) ++ reset ++ "\n"
  where
    isCurrent = any ((== Just HsHole) . fst) toks
    isSelected = any ((== Just HsKeyword) . fst) toks && any ((== "data") . snd) toks
    plane
      | isCurrent = onBg (groundColour r Lift)
      | isSelected = onBg (uiBg r Selection)
      | otherwise = id
    numberScope = if isCurrent then ActiveLineNumber else LineNumber
    gutter = (plane (baseAttr r) {fg = uiFg r numberScope}, pad 5 (' ' : show n))
    token (Nothing, t) = (plane (baseAttr r), t)
    token (Just k, t) = (plane (syntaxAttr r k), t)
    rest = plane (baseAttr r)
    used = 5 + sum (map (length . snd) toks)

diagnostic :: Resolved -> String
diagnostic r = fst (spans plain [(severityAttr r DHole, " Hole "), (baseAttr r, "_ :: Flavour — valid fit: f   ")]) ++ reset ++ "\n"

status :: Resolved -> String
status r = fst (spans plain [(bar, pad width " Rasika   Taste.hs   1 hole   Haskell")]) ++ reset ++ "\n"
  where bar = Attr (swatchColour r OnViolet) (swatchColour r Violet) False NoUnder

main :: IO ()
main = do
  hSetEncoding stdout utf8
  args <- getArgs
  env <- detectEnv
  let c = foldr tweak env args
      th = if "light" `elem` args then light else dark
      r = resolve c th
      session = "--osc" `elem` args
  print c
  putStr (if session then enter c th else "")
  mapM_ putStr (concat [row r n ln : [diagnostic r | any ((== Just HsHole) . fst) ln] | (n, ln) <- zip [1 ..] sampleSource])
  putStr (status r)
  putStr (if session then leave c else "")
