-- | The consumer-facing handle. A 'Theme' is a mode plus a density; everything else is a pure function of it.
-- The type is abstract: there is no way to build a theme with a different saffron, a shadow, or a gradient,
-- because no such field exists. The correct path is the only path.
module Rasika.Core.Theme
  ( Theme, dark, light, themeOf, withDensity, themeMode, themeDensity, colour, raw, groundRgb, syntaxRgb, uiColour
  ) where

import Rasika.Core.Brand (Mode (..), Swatch, swatch)
import Rasika.Core.Colour (Rgb)
import Rasika.Core.Editor (UiScope, paintRgb, uiPaint)
import Rasika.Core.Meaning (Ground, Meaning, groundSwatch, meaning)
import Rasika.Core.Scale (Density (..))
import Rasika.Core.Style (Style (..))
import Rasika.Core.Syntax (Syntax, syntaxStyle)

-- | What an application chooses: a 'Mode' and a 'Density'. Nothing else about the look is configurable.
data Theme = Theme
  { themeMode :: Mode        -- ^ 'Dark' or 'Light'
  , themeDensity :: Density  -- ^ 'Cozy' (default) or 'Compact': padding only
  } deriving (Eq, Show)

-- | The dark theme at the default density.
dark :: Theme
dark = Theme Dark Cozy

-- | The light theme at the default density.
light :: Theme
light = Theme Light Cozy

-- | The theme for a mode, e.g. the result of 'Rasika.Terminal.Scheme.chooseMode'.
themeOf :: Mode -> Theme
themeOf = \case Dark -> dark; Light -> light

-- | The one sanctioned override. Colour, type and shape are not parameters.
withDensity :: Density -> Theme -> Theme
withDensity d t = t {themeDensity = d}

-- | Semantic first: @colour t Error@, never an RGB literal in application code.
colour :: Theme -> Meaning -> Rgb
colour t = raw t . meaning

-- | The colour of a named brand swatch in this theme's mode. Prefer 'colour' (a meaning): ask for a swatch directly
-- only when you are drawing the brand itself.
raw :: Theme -> Swatch -> Rgb
raw = swatch . themeMode

-- | The colour of a ground (canvas, plane, raised surface…) in this theme.
groundRgb :: Theme -> Ground -> Rgb
groundRgb t = raw t . groundSwatch

-- | The colour of a Haskell syntax class in this theme. Its slant and underline are in 'syntaxStyle'.
syntaxRgb :: Theme -> Syntax -> Rgb
syntaxRgb t = colour t . tone . syntaxStyle

-- | Colour of an editor surface (selection, cursor, line numbers, diff, status, REPL): see 'UiScope'.
uiColour :: Theme -> UiScope -> Rgb
uiColour t u = paintRgb (themeMode t) (uiPaint (themeMode t) u)
