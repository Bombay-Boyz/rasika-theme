-- | A miniature editor frame drawn ONLY through 'Rasika.Terminal'. No colour literal appears here (§28).
--
-- > rasika-editor-demo [light] [--depth=true|256|16|none] [--curly=on|off] [--osc]
--
-- @--depth@ and @--curly@ preview how the theme degrades; @--osc@ also sets the terminal's own background,
-- cursor and ANSI palette for the run and resets them afterwards, however the run ends. Each row starts from 'plain' — the state
-- after 'reset' — so the first span paints the base background too, and 'spans' emits only what changes.
module Main (main) where

import System.Environment (getArgs)
import System.IO (hSetEncoding, stdout, utf8)
import Rasika
import Rasika.Showcase (frame)
import Rasika.Terminal

tweak :: String -> Caps -> Caps
tweak arg c = case arg of
  "--depth=true" -> c {depth = TrueColour}
  "--depth=256" -> c {depth = Xterm256}
  "--depth=16" -> c {depth = Ansi16}
  "--depth=none" -> c {depth = NoColour}
  "--curly=on" -> c {curly = True}
  "--curly=off" -> c {curly = False}
  _ -> c

main :: IO ()
main = do
  hSetEncoding stdout utf8
  args <- getArgs
  env <- detectEnv
  let c = foldr tweak env args
      th = if "light" `elem` args then light else dark
      session = "--osc" `elem` args
  print c
  -- 'withTheme' resets the palette on EVERY exit path (an exception, a closed pipe, SIGTERM), not just the happy one.
  (if session then withTheme putStr c th else id) $
    mapM_ (\row -> putStrLn (fst (spans plain row) ++ reset)) (frame (resolve c th))
