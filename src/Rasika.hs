-- | The consumer API. @import qualified Rasika as R@, then @R.colour R.dark R.Error@: semantic first, no RGB
-- literals in application code. The theme answers "how should this look?"; the application answers "what
-- does this do?".
module Rasika
  ( Theme, dark, light, themeOf, Mode (..), withDensity, Density (..), colour, raw, groundRgb, syntaxRgb, uiColour
  , UiScope (..)
  , Meaning (..), Ground (..), Swatch (..), Syntax (..), syntaxStyle, Style (..), Slant (..), Line (..)
  , Severity (..), Appearance (..), appearance, Rgb (..), hex
  ) where

import Rasika.Core.Brand (Mode (..), Swatch (..))
import Rasika.Core.Colour (Rgb (..), hex)
import Rasika.Core.Diagnostic (Appearance (..), Severity (..), appearance)
import Rasika.Core.Editor (UiScope (..))
import Rasika.Core.Meaning (Ground (..), Meaning (..))
import Rasika.Core.Scale (Density (..))
import Rasika.Core.Style (Line (..), Slant (..), Style (..))
import Rasika.Core.Syntax (Syntax (..), syntaxStyle)
import Rasika.Core.Theme
