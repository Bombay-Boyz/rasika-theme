-- | Dimensional scales. Every value is a constructor of a closed enumeration, so being "on the grid" is
-- true by construction (1.2) — there is no way to spell 13px.
module Rasika.Core.Scale
  ( Step (..), units, px, Radius (..), radiusPx, borderPx, ringPx, Motion (..), ms
  , Density (..), padX, padY, surfacesShare, textShare, violetShare
  ) where

-- | Spacing in steps of 4px (PDF p.9).
data Step = S1 | S2 | S3 | S4 | S5 | S6 | S8 | S10 | S12 | S16 deriving (Eq, Ord, Show, Enum, Bounded)

units :: Step -> Int
units = \case S1 -> 1; S2 -> 2; S3 -> 3; S4 -> 4; S5 -> 5; S6 -> 6; S8 -> 8; S10 -> 10; S12 -> 12; S16 -> 16

-- | @px s = 4·units s@: divisibility by 4 is the definition, not a check.
px :: Step -> Int
px = (4 *) . units

-- | Controls 6, panels 12, dialogs 16 are PDF p.9; 'RPill' (status chips, toggles) is the HTML guide's 999.
-- 'RSmall' and 'RFlush' are inferred and adjustable.
data Radius = RFlush | RSmall | RControl | RPanel | RDialog | RPill deriving (Eq, Ord, Show, Enum, Bounded)

radiusPx :: Radius -> Int
radiusPx = \case RFlush -> 0; RSmall -> 4; RControl -> 6; RPanel -> 12; RDialog -> 16; RPill -> 999

-- | Borders are 1px @Line@ (PDF p.9). There is deliberately no shadow type: depth is a @Ground@, not blur.
borderPx :: Int
borderPx = 1

-- | Focus-ring width: inferred (WCAG 2.4.11 wants a ring thicker than the 1px hairline).
ringPx :: Int
ringPx = 2

-- | Calm and unhurried: three durations, no bounce, no spring.
data Motion = Fast | Normal | Slow deriving (Eq, Ord, Show, Enum, Bounded)

ms :: Motion -> Int
ms = \case Fast -> 100; Normal -> 160; Slow -> 240

-- | The only sanctioned override axis: how much air a control carries (never what colour it is).
data Density = Compact | Cozy deriving (Eq, Ord, Show, Enum, Bounded)

padY, padX :: Density -> Step
padY = \case Compact -> S1; Cozy -> S2
padX = \case Compact -> S2; Cozy -> S3

-- | "Balance on screen" (PDF p.4): surfaces ≈60%, text ≈25%, violet the remainder. Saffron is deliberately
-- not in the budget — it is a mark, not an area.
surfacesShare, textShare, violetShare :: Int
surfacesShare = 60
textShare = 25
violetShare = 100 - surfacesShare - textShare
