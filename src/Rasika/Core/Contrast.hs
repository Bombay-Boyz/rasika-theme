-- | Accessibility is DERIVED from the grammar, not curated: every text 'Meaning' is audited on every plane
-- and on the selection tint, in both modes; the two "on fill" meanings are audited on their fills. Three
-- requirements: body text 4.5:1, UI glyphs 3:1 (WCAG 1.4.11), and "quiet" text 3:1 — the brand's deliberately
-- recessive comment colour, which is BELOW AA by the guide's own values and is reported as such.
-- The palette is never adjusted to pass: every miss is a named 'waivers' entry, and the tests demand
-- @failures == waivers@ exactly, so a new miss fails the build and a fixed one forces the entry's removal.
module Rasika.Core.Contrast
  ( Usage (..), Backdrop (..), Row (..), required, usageOf, backdropRgb, audit, passes, failures, waivers
  ) where

import qualified Data.Map.Strict as M
import Rasika.Core.Brand (Mode (..), Swatch (..), swatch)
import Rasika.Core.Colour (Rgb, contrast)
import Rasika.Core.Editor (selectionRgb)
import Rasika.Core.Meaning (Ground (..), Meaning (..), groundSwatch, meaning)
import Rasika.Core.Token (everything)

data Usage = TextUse | QuietUse | GlyphUse deriving (Eq, Ord, Show, Enum, Bounded)

required :: Usage -> Double
required = \case TextUse -> 4.5; QuietUse -> 3.0; GlyphUse -> 3.0

usageOf :: Meaning -> Usage
usageOf = \case Focus -> GlyphUse; Current -> GlyphUse; Comment -> QuietUse; _ -> TextUse

data Backdrop = OnGround Ground | OnSelection | OnFill Swatch deriving (Eq, Ord, Show)

backdropRgb :: Mode -> Backdrop -> Rgb
backdropRgb m = \case OnGround g -> swatch m (groundSwatch g); OnSelection -> selectionRgb m; OnFill s -> swatch m s

data Row = Row { rMode :: Mode, rFg :: Swatch, rBg :: Backdrop, rUse :: Usage, rMeanings :: [Meaning], rRatio :: Double }

passes :: Row -> Bool
passes r = rRatio r >= required (rUse r)

-- | Where each meaning is placed: text on planes and on the selection wash; "on" meanings on their fill.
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

-- | The known gaps, all in 'Light' and all caused by the guide's OWN values, which this system follows exactly
-- (brand decision, docs/decisions.md: the guide wins over WCAG tuning). Two families:
--
-- * Text, 4.04–4.25:1 on Raised and the selection wash, a hair under AA: the guide's keyword colour
--   (#A85F00, its saffron-text), string colour (#2A7D52) and red (#C93A45). Each is also encoded redundantly
--   (underline, glyph, label, position).
-- * Marks, 1.5–1.9:1: the raw saffron the guide paints the caret, active-tab and rail markers with in both
--   themes. They are non-text indicators below WCAG 1.4.11's 3:1; position is also carried by the current-line
--   plane, the tab's raised surface and its text weight.
--
-- Darker alternatives (architecture doc §7: #915E08 / #29774E / #C33640; #B7770A for marks) are recorded in
-- docs/decisions.md and are a one-line change each if the brand ever chooses to adopt them.
waivers :: [(Mode, Swatch, Backdrop)]
waivers = [(Light, fg, bg) | (fg, bgs) <- [(SaffronInk, tinted), (CardamomInk, tinted), (SynString, tinted), (Chili, tinted), (Saffron, everywhere)], bg <- bgs]
  where
    tinted = [OnGround Lift, OnSelection]
    everywhere = OnSelection : map OnGround everything
