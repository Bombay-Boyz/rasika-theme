{-# LANGUAGE CPP #-}
-- | The same frame as @rasika-editor-demo@, drawn by vty. Needs a real terminal; any key quits.
-- Light or dark is chosen from the environment (@RASIKA_THEME@, @COLORFGBG@); a real editor would also pass
-- the terminal's OSC 11 reply to 'chooseMode'.
module Main (main) where

import Control.Exception (IOException, bracket, bracket_, catch)
import Control.Monad (void)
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
      -- Palette session and vty are each a bracket: the terminal is given back whether acquisition, drawing or event
      -- handling throws. A failing restore is swallowed so that it can never replace the real exception.
      palette = bracket_ (emit (enter sessionCaps th)) (emit (leave sessionCaps) `catch` \(_ :: IOException) -> pure ())
      emit s = putStr s >> hFlush stdout
  palette $                                          -- before vty takes the screen, after it gives it back
    bracket (mkVty V.defaultConfig) V.shutdown $ \vty -> do
      let r = resolve (vtyCaps vty) th
      V.update vty (picture r (frameImage (frame r)))
      void (V.nextEvent vty)
