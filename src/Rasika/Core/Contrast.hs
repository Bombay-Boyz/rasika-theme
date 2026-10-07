-- | Accessibility is DERIVED from the grammar, not curated: every 'Meaning' (but the decorative 'Border') is
-- audited on every 'Ground', in both modes. Text needs 4.5:1; the two non-text signals (focus ring, current
-- position) need 3:1 (WCAG 1.4.11). Failures are not hidden and the palette is never adjusted to pass:
-- each is a named 'waivers' entry, and the tests demand @failures == waivers@ exactly.
module Rasika.Core.Contrast (Usage (..), Row (..), required, usageOf, audit, passes, failures, waivers) where

import qualified Data.Map.Strict as M
import Rasika.Core.Brand (Mode (..), Swatch (..), swatch)
import Rasika.Core.Colour (contrast)
import Rasika.Core.Meaning (Meaning (..), groundSwatch, meaning)
import Rasika.Core.Token (everything)

data Usage = TextUse | GlyphUse deriving (Eq, Ord, Show, Enum, Bounded)

required :: Usage -> Double
required = \case TextUse -> 4.5; GlyphUse -> 3.0

usageOf :: Meaning -> Usage
usageOf = \case Focus -> GlyphUse; Current -> GlyphUse; _ -> TextUse

data Row = Row { rMode :: Mode, rFg :: Swatch, rBg :: Swatch, rUse :: Usage, rMeanings :: [Meaning], rRatio :: Double }

passes :: Row -> Bool
passes r = rRatio r >= required (rUse r)

-- | One row per distinct (mode, foreground, background, usage), listing every meaning that relies on it.
audit :: [Row]
audit = [Row m fg bg u ms (contrast (swatch m fg) (swatch m bg)) | ((m, fg, bg, u), ms) <- M.toList grouped]
  where
    grouped = M.fromListWith (flip (++))
      [((m, meaning x, groundSwatch g, usageOf x), [x]) | m <- everything, x <- everything, x /= Border, g <- everything]

failures :: [(Mode, Swatch, Swatch)]
failures = [(rMode r, rFg r, rBg r) | r <- audit, not (passes r)]

-- | The known gap, stated rather than papered over. In 'Light', 'Raised' (#EFE9F7) is a hair too dark to
-- carry these four accents as AA text (4.11–4.44:1). The PDF's claim "text meets AA on every surface" holds
-- for Text, Muted, Violet and Indigo; it does not for these. Mitigation in the system: every one of them is
-- redundantly encoded (underline, glyph, label), and no brand colour was altered. Needs a brand decision.
waivers :: [(Mode, Swatch, Swatch)]
waivers = [(Light, fg, Raised) | fg <- [SaffronInk, CardamomInk, Chili, Lotus]]
