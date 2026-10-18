-- | The mark is an ASSET, not a computation: the supplied hand-painted lambda is used as-is. This module
-- states only what the guidelines say about its use (PDF p.2), so nothing re-draws, recolours or stretches it.
module Rasika.Core.Mark (Lockup (..), minWidthPx, clearSpacePx, clearSpacePercent, asset, wordmarkTracking) where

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
-- it). It is a source-tree path, not an installed-resource lookup: it does not resolve after installation or from
-- another working directory, and nothing here promises that it does.
asset :: FilePath
asset = "assets/mark/rasika-mark.png"

-- | "Rasika" in Fraunces SemiBold, sentence case, tight tracking (value inferred: −0.02em).
wordmarkTracking :: (Family, Weight, String)
wordmarkTracking = (Fraunces, W600, "-0.02em")
