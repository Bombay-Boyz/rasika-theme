-- | A 'Style' is a /resolved-later/ text treatment: which meaning it carries, plus the two non-colour
-- channels (slant, underline) so that no distinction is carried by colour alone.
module Rasika.Core.Style (Slant (..), Line (..), Style (..), plain) where

import Rasika.Core.Meaning (Meaning)

-- | Roman or italic.
data Slant = Upright | Italic deriving (Eq, Ord, Show, Enum, Bounded)

-- | The underline of a style. @Wavy@ is for holes and errors, and degrades to a straight line where curls are unsupported.
data Line = NoLine | Underline | Wavy deriving (Eq, Ord, Show, Enum, Bounded)

-- | How a piece of text looks: the meaning that colours it, its slant and its underline. Never a colour value.
data Style = Style
  { tone :: Meaning  -- ^ the meaning that gives the colour
  , slant :: Slant
  , line :: Line
  } deriving (Eq, Show)

plain :: Meaning -> Style
plain m = Style m Upright NoLine
