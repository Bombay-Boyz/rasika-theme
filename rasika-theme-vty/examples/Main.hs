{-# LANGUAGE CPP #-}
-- | The same frame as @rasika-editor-demo@, drawn by vty. Needs a real terminal; any key quits.
-- Light or dark is chosen from the environment (@RASIKA_THEME@, @COLORFGBG@); a real editor would also pass
-- the terminal's OSC 11 reply to 'chooseMode'.
module Main (main) where

import qualified Graphics.Vty as V
#ifdef VTY6
import Graphics.Vty.CrossPlatform (mkVty)
#else
import Graphics.Vty (mkVty)
#endif
import System.Environment (getEnvironment)
import System.IO (hFlush, stdout)
import Rasika
import Rasika.Showcase (frame)
import Rasika.Terminal
import Rasika.Terminal.Scheme (chooseMode)
import Rasika.Terminal.Vty

main :: IO ()
main = do
  env <- getEnvironment
  let th = themeOf (chooseMode env Nothing)
      sessionCaps = detect env
  putStr (enter sessionCaps th) >> hFlush stdout     -- before vty takes the screen
  vty <- mkVty V.defaultConfig
  let r = resolve (vtyCaps vty) th
  V.update vty (picture r (frameImage (frame r)))
  _ <- V.nextEvent vty
  V.shutdown vty
  putStr (leave sessionCaps)                         -- after vty gives it back
