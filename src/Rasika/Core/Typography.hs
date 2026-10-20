-- | Three voices (PDF p.6): a warm serif for the brand, a friendly sans for the interface, a ligature-rich mono.
--
-- The faces are SELF-HOSTED (decision B2, docs/decisions.md): 'fontFiles' lists every @woff2@ the stylesheet declares,
-- 'fontPath' says where each lives in the package, and nothing here, or in any generated file, names a third-party host.
module Rasika.Core.Typography
  ( Family (..), Weight (..), Role (..), Spec (..), spec, allowed, familyName, stack, weightValue
  , Subset (..), FontFile (..), fontFiles, fontPath, licencePath, unicodeRange
  ) where

data Family = Fraunces | Figtree | JetBrainsMono deriving (Eq, Ord, Show, Enum, Bounded)

data Weight = W400 | W500 | W600 deriving (Eq, Ord, Show, Enum, Bounded)

weightValue :: Weight -> Int
weightValue = \case W400 -> 400; W500 -> 500; W600 -> 600

-- | The weights the guidelines license per family.
allowed :: Family -> [Weight]
allowed = \case Fraunces -> [W600]; Figtree -> [W400, W500, W600]; JetBrainsMono -> [W400]

-- | The name a stylesheet uses for the family (@font-family@).
familyName :: Family -> String
familyName = \case Fraunces -> "Fraunces"; Figtree -> "Figtree"; JetBrainsMono -> "JetBrains Mono"

-- | Family, then fallbacks that degrade within the same genre (serif → serif, mono → mono).
stack :: Family -> [String]
stack f = familyName f : case f of
  Fraunces -> ["Georgia", "serif"]
  Figtree -> ["system-ui", "sans-serif"]
  JetBrainsMono -> ["ui-monospace", "monospace"]

-- | The two Unicode subsets shipped per weight: Basic Latin with the punctuation code and prose need, and the Latin
-- extensions. A browser fetches a subset only when the page uses characters from its 'unicodeRange'.
data Subset = Latin | LatinExt deriving (Eq, Ord, Show, Enum, Bounded)

-- | One self-hosted file: a family at one of its 'allowed' weights, in one subset (always the upright style, the
-- only one the brand uses).
data FontFile = FontFile { fontFamily :: Family, fontWeight :: Weight, fontSubset :: Subset } deriving (Eq, Ord, Show)

-- | Every file the stylesheet declares: each family at each of its licensed weights, in each subset.
fontFiles :: [FontFile]
fontFiles = [FontFile f w s | f <- [minBound .. maxBound], w <- allowed f, s <- [minBound .. maxBound]]

-- | Where the file lives, RELATIVE TO THE PACKAGE ROOT (the source tree or an unpacked source distribution; the
-- generated stylesheet addresses it from @css/@ as @../@ + this path). A source-tree path, as 'Rasika.Core.Mark.asset'.
fontPath :: FontFile -> FilePath
fontPath (FontFile f w s) = "assets/fonts/" ++ stem f ++ "-" ++ subsetName s ++ "-" ++ show (weightValue w) ++ "-normal.woff2"

-- | The licence text that must travel with a family's files (SIL Open Font License 1.1), package-root relative.
licencePath :: Family -> FilePath
licencePath f = "assets/fonts/OFL-" ++ stem f ++ ".txt"

stem :: Family -> String
stem = \case Fraunces -> "fraunces"; Figtree -> "figtree"; JetBrainsMono -> "jetbrains-mono"

subsetName :: Subset -> String
subsetName = \case Latin -> "latin"; LatinExt -> "latin-ext"

-- | The code points a subset's file covers, in CSS @unicode-range@ syntax. These are the ranges the files were cut
-- for (the same for all three families); changing a file means changing its range here, and the test that compares
-- the generated stylesheet to the canon says so.
unicodeRange :: Subset -> String
unicodeRange = \case
  Latin -> "U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,U+0308,U+0329,U+2000-206F,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD"
  LatinExt -> "U+0100-02BA,U+02BD-02C5,U+02C7-02CC,U+02CE-02D7,U+02DD-02FF,U+0304,U+0308,U+0329,U+1D00-1DBF,U+1E00-1E9F,U+1EF2-1EFF,U+2020,U+20A0-20AB,U+20AD-20C0,U+2113,U+2C60-2C7F,U+A720-A7FF"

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
