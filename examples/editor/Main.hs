-- | Terminal consumer (@rasika-editor-demo [light]@): renders the shared sample through 'Rasika' and the ANSI adapter ONLY. No RGB literal
-- appears here (§28) — colour is a function of 'Syntax' and 'Severity'.
module Main (main) where

import System.Environment (getArgs, lookupEnv)
import Rasika
import Rasika.Adapter.Ansi (Term, background, fromEnv, render, reset)
import Rasika.Showcase (sampleSource)

paint :: Term -> Theme -> (Maybe Syntax, String) -> String
paint t th = \case
  (Nothing, s) -> render t th (Style Foreground Upright NoLine) s
  (Just k, s) -> render t th (syntaxStyle k) s

diag :: Term -> Theme -> Severity -> String
diag t th s = let a = appearance s in render t th (Style (aTone a) Upright (aLine a)) (aLabel a)

main :: IO ()
main = do
  t <- fromEnv <$> lookupEnv "COLORTERM" <*> lookupEnv "TERM"
  args <- getArgs
  let th = if "light" `elem` args then light else dark
  putStr (background t th Floor)
  mapM_ (putStrLn . concatMap (paint t th)) sampleSource
  putStrLn (unwords (map (diag t th) [minBound .. maxBound]))
  putStr reset
