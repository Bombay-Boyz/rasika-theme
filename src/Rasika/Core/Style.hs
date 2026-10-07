-- | A 'Style' is a /resolved-later/ text treatment: which meaning it carries, plus the two non-colour
-- channels (slant, underline) so that no distinction is carried by colour alone.
module Rasika.Core.Style (Slant (..), Line (..), Style (..), plain) where

import Rasika.Core.Meaning (Meaning)

data Slant = Upright | Italic deriving (Eq, Ord, Show, Enum, Bounded)

data Line = NoLine | Underline | Wavy deriving (Eq, Ord, Show, Enum, Bounded)

data Style = Style { tone :: Meaning, slant :: Slant, line :: Line } deriving (Eq, Show)

plain :: Meaning -> Style
plain m = Style m Upright NoLine
