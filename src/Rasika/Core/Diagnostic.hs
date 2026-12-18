-- | A diagnostic is local and precise: a hole is a wavy chili underline under ONE span, never a red screen.
-- Meaning is never carried by colour alone — each severity also owns a glyph and an underline style, and
-- @(aIcon, aLine)@ is injective (tested), so a monochrome reader can still tell them apart.
module Rasika.Core.Diagnostic (Severity (..), Appearance (..), appearance) where

import Rasika.Core.Icon (Icon (..))
import Rasika.Core.Meaning (Meaning (..))
import Rasika.Core.Style (Line (..))

-- | What a diagnostic is. Each has one 'Appearance' (see @appearance@) so that errors never differ between tools.
data Severity = DError | DWarning | DHole | DInfo | DSuccess deriving (Eq, Ord, Show, Enum, Bounded)

-- | Everything about how a severity looks, with no colour value in it.
data Appearance = Appearance
  { aTone :: Meaning  -- ^ the meaning that colours it
  , aLine :: Line     -- ^ the underline under the offending text
  , aIcon :: Icon     -- ^ the catalogue icon shown with it
  , aLabel :: String  -- ^ the plain-language label (voice guide)
  } deriving (Eq, Show)

-- | Labels follow the voice guide: say what happened, plainly.
appearance :: Severity -> Appearance
appearance = \case
  DError -> Appearance Error Wavy Problems "Error"
  DWarning -> Appearance Warning Underline Problems "Warning"
  DHole -> Appearance Hole Wavy TypeHole "Hole"
  DInfo -> Appearance Info NoLine TypeInfo "Info"
  DSuccess -> Appearance Success NoLine Tests "Passed"
