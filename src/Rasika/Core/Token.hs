-- | The flat, technology-independent shape of the canon: what every adapter (and every future adapter)
-- consumes. A 'Name' is a path; a 'Val' is data; an 'Entry' remembers how much of it came from the PDF.
module Rasika.Core.Token
  ( Name (..), name, dotted, cssVar, kebab, slug, everything, hundredths, domain, segments
  , Provenance (..), Val (..), Entry (..), forMode
  ) where

import Data.Char (isLower, isUpper, toLower)
import Data.List (intercalate, mapAccumL)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Colour (Rgb)

newtype Name = Name [String] deriving (Eq, Ord, Show)

name :: [String] -> Name
name = Name

-- | First path segment ("" for the empty path) — the token's domain.
domain :: Name -> String
domain (Name ps) = case ps of d : _ -> d; [] -> ""

segments :: Name -> [String]
segments (Name ps) = ps

dotted, cssVar :: Name -> String
dotted (Name ps) = intercalate "." ps
cssVar (Name ps) = "--rasika-" ++ intercalate "-" ps

-- | @SaffronInk → saffron-ink@, @GHCi → ghci@: a hyphen only at a lower→upper boundary.
kebab :: String -> String
kebab = map toLower . concat . snd . mapAccumL (\p c -> (c, ['-' | isLower p && isUpper c] ++ [c])) ' '

slug :: Show a => a -> String
slug = kebab . show

everything :: (Enum a, Bounded a) => [a]
everything = [minBound .. maxBound]

-- | @175 → "1.75"@: fixed-point rendering, so no Double ever reaches an artifact.
hundredths :: Int -> String
hundredths n = show q ++ "." ++ (if r < 10 then "0" else "") ++ show r where (q, r) = n `divMod` 100

-- | Specified: stated by the brand guide (PDF or its HTML edition). Inferred: our decision, adjustable.
data Provenance = Specified | Inferred deriving (Eq, Ord, Show)

data Val
  = VByMode Rgb Rgb       -- ^ (dark, light)
  | VRgb Rgb
  | VRef Name             -- ^ alias: resolves to another entry
  | VPx Int | VMs Int | VHundredths Int | VInt Int
  | VFontSize Int         -- ^ a font size in px at the 16px reference root. Token files keep px; CSS renders rem, so text follows
                          --   the user's browser font-size setting and is identical at the default
  | VWeight Int           -- ^ a font weight (1-1000): a number that means something specific to typography tools
  | VStack [String] | VText String
  deriving (Eq, Show)

data Entry = Entry { entryName :: Name, entryVal :: Val, entryProv :: Provenance, entryNote :: String } deriving (Eq, Show)

forMode :: Mode -> Val -> Val
forMode m = \case VByMode d l -> VRgb (if m == Dark then d else l); v -> v
