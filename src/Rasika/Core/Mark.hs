-- | The mark is an ASSET, not a computation: the supplied hand-painted lambda is used as-is. This module
-- states only what the guidelines say about its use (PDF p.2), so nothing re-draws, recolours or stretches it.
module Rasika.Core.Mark (Lockup (..), minWidthPx, clearSpacePx, clearSpacePercent, asset, installedAsset, wordmarkTracking) where

import Paths_rasika_theme (getDataFileName)
import Rasika.Core.Typography (Family (..), Weight (..))

data Lockup = MarkOnly | WithWordmark deriving (Eq, Ord, Show, Enum, Bounded)

-- | Smallest permitted rendering: 20px wide for the mark, 24px for the lockup.
minWidthPx :: Lockup -> Int
minWidthPx = \case MarkOnly -> 20; WithWordmark -> 24

clearSpacePercent :: Int
clearSpacePercent = 25

-- | A quarter of the mark's width, rounded up, free on every side.
clearSpacePx :: Int -> Int
clearSpacePx w = (w * clearSpacePercent + 99) `div` 100

-- | The mark's path RELATIVE TO THE PACKAGE ROOT (the source tree or an unpacked source distribution, which ships
-- it). It is the canon's name for the file, written into the tokens and the generated CSS. It is a source-tree path:
-- it does not resolve after installation or from another working directory. Programs that must READ the file use
-- 'installedAsset'.
asset :: FilePath
asset = "assets/mark/rasika-mark.png"

-- | Where the mark's file actually is for the running program: the installed data directory after @cabal install@,
-- the package's own directory inside a build tree, or the directory named by @rasika_theme_datadir@ when that
-- environment variable is set (Cabal's relocation hook). Resolves from any working directory. Does not check that
-- the file exists; the package's tests do.
installedAsset :: IO FilePath
installedAsset = getDataFileName asset

-- | "Rasika" in Fraunces SemiBold, sentence case, tight tracking (value inferred: −0.02em).
wordmarkTracking :: (Family, Weight, String)
wordmarkTracking = (Fraunces, W600, "-0.02em")
