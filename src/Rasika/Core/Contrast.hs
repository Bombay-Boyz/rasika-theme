-- | Accessibility is DERIVED from the grammar, not curated: every text 'Meaning' is audited on every plane
-- and on the selection tint, in both modes; the two "on fill" meanings are audited on their fills. Two
-- requirements: text 4.5:1 (WCAG 1.4.3; comments included, there is no quieter tier) and UI glyphs 3:1 (WCAG 1.4.11,
-- which also covers the essential 'Boundary' edge of a control). The decorative 'Border' hairline is exempt and is
-- never audited. Every miss is a named 'waivers' entry, and the tests demand @failures == waivers@ exactly, so a new
-- miss fails the build and a fixed one forces the entry's removal. The palette is adjusted to pass only where
-- decision D3 says so ('Rasika.Core.Brand.departures'); thresholds are never weakened.
module Rasika.Core.Contrast
  ( Usage (..), Backdrop (..), Row (..), required, usageOf, backdropRgb, audit, passes, failures, waivers, waivedMeanings, waiverCue
  ) where

import qualified Data.Map.Strict as M
import Rasika.Core.Brand (Mode (..), Swatch (..), swatch)
import Rasika.Core.Colour (Rgb, contrast)
import Rasika.Core.Editor (selectionRgb)
import Rasika.Core.Meaning (Ground (..), Meaning (..), groundSwatch, meaning)
import Rasika.Core.Token (everything)

data Usage = TextUse | GlyphUse deriving (Eq, Ord, Show, Enum, Bounded)

required :: Usage -> Double
required = \case TextUse -> 4.5; GlyphUse -> 3.0

usageOf :: Meaning -> Usage
usageOf = \case Focus -> GlyphUse; Current -> GlyphUse; Boundary -> GlyphUse; _ -> TextUse

data Backdrop = OnGround Ground | OnSelection | OnFill Swatch deriving (Eq, Ord, Show)

backdropRgb :: Mode -> Backdrop -> Rgb
backdropRgb m = \case OnGround g -> swatch m (groundSwatch g); OnSelection -> selectionRgb m; OnFill s -> swatch m s

data Row = Row { rMode :: Mode, rFg :: Swatch, rBg :: Backdrop, rUse :: Usage, rMeanings :: [Meaning], rRatio :: Double }

passes :: Row -> Bool
passes r = rRatio r >= required (rUse r)

-- | Where each meaning is placed: text on planes and on the selection wash; "on" meanings on their fill. 'Border' is
-- decorative (WCAG 1.4.11 exempts it) and has no placements; 'Boundary' is audited like the other glyph meanings.
placements :: Meaning -> [Backdrop]
placements = \case
  Border -> []
  OnAction -> [OnFill Violet]
  OnCurrent -> [OnFill Saffron]
  _ -> OnSelection : map OnGround everything

-- | One row per distinct (mode, foreground, backdrop, usage), listing every meaning that relies on it.
audit :: [Row]
audit = [Row m fg bg u ms (contrast (swatch m fg) (backdropRgb m bg)) | ((m, fg, bg, u), ms) <- M.toList grouped]
  where
    grouped = M.fromListWith (flip (++)) [((m, meaning x, bg, usageOf x), [x]) | m <- everything, x <- everything, bg <- placements x]

failures :: [(Mode, Swatch, Backdrop)]
failures = [(rMode r, rFg r, rBg r) | r <- audit, not (passes r)]

-- | The one known gap, in 'Light' and caused by the brand itself: the raw saffron the guide paints the caret, active-tab
-- and rail markers with in both themes. These are non-text indicators at 1.56-1.89:1, below WCAG 1.4.11's 3:1. The
-- brand signature wins here (decision D3: kept, as a named exception); position is also carried by the current-line
-- plane, the tab's raised surface and its text weight. The darker alternative, #B7770A (3.07:1), is recorded in
-- docs/decisions.md and is a one-line change plus deleting these entries if the brand ever adopts it.
--
-- There are no text waivers: the guide's light-theme accents and the comment colour were the ones below 4.5:1, and
-- they were adjusted ('Rasika.Core.Brand.departures').
waivers :: [(Mode, Swatch, Backdrop)]
waivers = [(Light, Saffron, bg) | bg <- OnSelection : map OnGround everything]

-- | The ONLY meanings a waiver may cover. Text is never waived (there are no text waivers), and neither is any
-- essential control edge: the waiver is confined to the saffron "you are here" mark, and a test fails if it spreads.
waivedMeanings :: [Meaning]
waivedMeanings = [Current]

-- | What carries the same information when the saffron mark is below 3:1. The generated report prints it next to the
-- waivers, so a reader can judge the exception without reading the source. None of these depends on the saffron mark.
waiverCue :: String
waiverCue = "Position is also carried by the current-line plane, the active tab's raised surface and its text weight (shape, surface and weight, not colour alone)."
