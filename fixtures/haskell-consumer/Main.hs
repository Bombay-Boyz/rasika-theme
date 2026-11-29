-- Uses ONLY what a consumer can import from the packed archive. Prints three lines that scripts/test-consumer.sh checks
-- against the DTCG export (a different artefact, produced by the same canon).
module Main (main) where

import qualified Data.ByteString.Char8 as BC
import Rasika (Meaning (..), Mode (..), colour, themeOf)
import Rasika.Core.Colour (hex)
import Rasika.Terminal.Clipboard (defaultClipboardLimit, osc52)

main :: IO ()
main = do
  putStrLn (hex (colour (themeOf Dark) Error))
  putStrLn (either (const "refused") (const "sent") (osc52 (BC.pack "hello")))
  putStrLn (either (const "refused") (const "sent") (osc52 (BC.replicate (defaultClipboardLimit + 1) 'x')))
