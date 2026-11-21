-- | The reference for a program that is NOT an editor: a command-line tool that prints into the user's scrollback.
-- It shows the four rules that make a Rasika-themed tool a good citizen.
--
-- 1. Ask the OUTPUT HANDLE, not the environment alone ('detectFor'): a pipe or a file gets plain text, no escapes.
-- 2. Choose dark or light from the environment ('chooseMode'); never ask the user to configure a theme.
-- 3. Paint FOREGROUND only. The user's terminal owns the background, so 'bg' is reset, and the palette is never
--    changed ('enterWith' is not called: that is for programs that own the screen).
-- 4. Every message carries its meaning in WORDS and an underline style as well as colour (the grammar's own rule),
--    so nothing is lost at 'NoColour'.
--
-- > rasika-cli-demo                      colour on a terminal, plain text through a pipe
-- > FORCE_COLOR=1 rasika-cli-demo | cat  colour forced through a pipe
-- > NO_COLOR=1 rasika-cli-demo           no colour; underlines remain
-- > RASIKA_THEME=light rasika-cli-demo   the light mode
module Main (main) where

import System.Environment (getEnvironment)
import System.IO (hSetEncoding, stdout, utf8)
import Rasika
import Rasika.Terminal
import Rasika.Terminal.Scheme (chooseMode)

-- | Wrap text in an attribute, with the background left to the terminal. 'Nothing' (not a terminal) is plain text.
paint :: Maybe Resolved -> (Resolved -> Attr) -> String -> String
paint Nothing _ s = s
paint (Just r) pick s = sgr (diff plain a) ++ s ++ reset
  where a = (pick r) {bg = Default}

main :: IO ()
main = do
  hSetEncoding stdout utf8
  env <- getEnvironment
  out <- detectFor stdout
  let theme = themeOf (chooseMode env Nothing)
      resolved = fmap (\c -> resolve c theme) out
      sev s = paint resolved (`severityAttr` s)
      dim = paint resolved (`meaningAttr` Subtle)
  putStrLn (sev DError "error" ++ ": could not compile `ledger-parse`")
  putStrLn (sev DWarning "warning" ++ ": the import of `Data.List` is redundant")
  putStrLn (sev DHole "hole" ++ ": found hole `_` of type `Int`")
  putStrLn (sev DSuccess "ok" ++ ": 12 modules compiled")
  putStrLn (dim "   = see: src/Ledger/Parse.hs:42:14")
