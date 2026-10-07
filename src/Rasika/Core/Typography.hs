-- | Three voices (PDF p.6): a warm serif for the brand, a friendly sans for the interface, a ligature-rich mono.
module Rasika.Core.Typography
  ( Family (..), Weight (..), Role (..), Spec (..), spec, allowed, stack, weightValue, googleQuery
  ) where

data Family = Fraunces | Figtree | JetBrainsMono deriving (Eq, Ord, Show, Enum, Bounded)

data Weight = W400 | W500 | W600 deriving (Eq, Ord, Show, Enum, Bounded)

weightValue :: Weight -> Int
weightValue = \case W400 -> 400; W500 -> 500; W600 -> 600

-- | The weights the guidelines license per family.
allowed :: Family -> [Weight]
allowed = \case Fraunces -> [W600]; Figtree -> [W400, W500, W600]; JetBrainsMono -> [W400]

-- | Family, then fallbacks that degrade within the same genre (serif → serif, mono → mono).
stack :: Family -> [String]
stack = \case
  Fraunces -> ["Fraunces", "Georgia", "serif"]
  Figtree -> ["Figtree", "system-ui", "sans-serif"]
  JetBrainsMono -> ["JetBrains Mono", "ui-monospace", "monospace"]

-- | One Google Fonts query fragment per family (the PDF: "free on Google Fonts").
googleQuery :: Family -> String
googleQuery = \case
  Fraunces -> "family=Fraunces:wght@600"
  Figtree -> "family=Figtree:wght@400;500;600"
  JetBrainsMono -> "family=JetBrains+Mono:wght@400"

-- | @leading@ is in hundredths (105 = 1.05) so no floating point enters the canon.
data Spec = Spec { family :: Family, weight :: Weight, sizePx :: Int, leading :: Int } deriving (Eq, Show)

data Role = Display | Heading | Title | Body | Label | Caption | Code deriving (Eq, Ord, Show, Enum, Bounded)

-- | Display…Code are the PDF's scale verbatim. 'Label' (body size at title leading, medium) and 'Caption'
-- (body − 2px, body leading) are derived conservatively from it.
spec :: Role -> Spec
spec = \case
  Display -> Spec Fraunces W600 56 105
  Heading -> Spec Fraunces W600 32 115
  Title -> Spec Figtree W600 18 130
  Body -> Spec Figtree W400 14 150
  Label -> Spec Figtree W500 14 130
  Caption -> Spec Figtree W400 12 150
  Code -> Spec JetBrainsMono W400 13 175
