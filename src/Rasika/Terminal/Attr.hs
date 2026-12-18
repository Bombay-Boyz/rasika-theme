-- | Terminal cell attributes as DATA, and the escape stream as a DIFF between them.
--
-- A renderer holds the terminal's current 'Attr'; to paint a cell with attribute @b@ it emits @diff a b@.
-- The whole module rests on one law (property-tested): applying the diff takes you exactly there —
--
-- > foldl (flip apply) a (diff a b) == b          and          diff a a == []
--
-- so equal neighbours cost zero bytes, and no sequence ever depends on a reset it did not emit.
module Rasika.Terminal.Attr
  ( Colour (..), Under (..), Attr (..), Sgr (..), plain, apply, diff, sgr, reset, spans
  ) where

import Data.List (intercalate, mapAccumL)
import Rasika.Core.Colour (Rgb (..))

-- | @Ansi n@: slot 0–15. @Cube n@: xterm-256 index 16–255. @Direct@: 24-bit (each channel is a byte by type).
-- The constructors are public, so an index outside its range is representable; it is never an error and never
-- reaches the terminal as an invalid SGR parameter: 'sgr' encodes it as 'Default' (see 'validColour').
data Colour = Default | Ansi Int | Cube Int | Direct Rgb deriving (Eq, Show)

-- | Underline style of a cell.
data Under = NoUnder | Straight | Curly deriving (Eq, Ord, Show, Enum, Bounded)

-- | Underline colour is deliberately absent: every brand underline takes its text colour (YAGNI, 0.7).
data Attr = Attr { fg :: Colour, bg :: Colour, italic :: Bool, under :: Under } deriving (Eq, Show)

-- | No colour, no italics, no underline: the terminal's own defaults.
plain :: Attr
plain = Attr Default Default False NoUnder

-- | One change to a cell's attributes, the unit 'diff' produces and 'sgr' encodes.
data Sgr = SetFg Colour | SetBg Colour | SetItalic Bool | SetUnder Under deriving (Eq, Show)

-- | Apply one change to a cell's attributes.
apply :: Sgr -> Attr -> Attr
apply = \case
  SetFg c -> \a -> a {fg = c}
  SetBg c -> \a -> a {bg = c}
  SetItalic b -> \a -> a {italic = b}
  SetUnder u -> \a -> a {under = u}

-- | The minimal changes that turn the first attributes into the second (empty when they are equal).
diff :: Attr -> Attr -> [Sgr]
diff a b = [SetFg (fg b) | fg a /= fg b] ++ [SetBg (bg b) | bg a /= bg b]
  ++ [SetItalic (italic b) | italic a /= italic b] ++ [SetUnder (under b) | under a /= under b]

-- | One CSI sequence for a whole diff (empty diff, empty string).
sgr :: [Sgr] -> String
sgr [] = ""
sgr xs = "\ESC[" ++ intercalate ";" (concatMap params xs) ++ "m"

-- | The sequence that returns every attribute to the terminal's default.
reset :: String
reset = "\ESC[0m"

params :: Sgr -> [String]
params = \case
  SetFg c -> colour 30 38 c
  SetBg c -> colour 40 48 c
  SetItalic b -> [if b then "3" else "23"]
  SetUnder u -> [case u of NoUnder -> "24"; Straight -> "4"; Curly -> "4:3"]
  where
    colour :: Int -> Int -> Colour -> [String]
    colour base _ c | not (validColour c) = [show (base + 9)]
    colour base ext c = case c of
      Default -> [show (base + 9)]
      Ansi n -> [show (if n < 8 then base + n else base + 52 + n)]   -- 8–15 are the bright codes 90–97 / 100–107
      Cube n -> [show ext, "5", show n]
      Direct (Rgb r g b) -> [show ext, "2", show r, show g, show b]

-- | Is the colour inside its documented range? Out-of-range colours encode as 'Default'.
validColour :: Colour -> Bool
validColour = \case
  Ansi n -> n >= 0 && n <= 15
  Cube n -> n >= 16 && n <= 255
  Default -> True
  Direct _ -> True

-- | Paint spans left to right from a known terminal state; returns the text and the state it leaves behind
-- (@mapAccumL@: a state threaded through a structure-preserving traversal, 4.1). Empty spans emit nothing.
spans :: Attr -> [(Attr, String)] -> (String, Attr)
spans start xs = (concat parts, end)
  where
    (end, parts) = mapAccumL step start xs
    step cur (a, t) = if null t then (cur, "") else (a, sgr (diff cur a) ++ t)
