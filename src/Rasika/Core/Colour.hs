-- | Colour arithmetic. Pure; knows no brand.
--
-- Invariant (1.2): 'Rgb' is three bytes, so every inhabitant is a valid sRGB colour.
module Rasika.Core.Colour (Rgb (..), hex, luminance, contrast, mix, nearestXterm) where

import Data.Char (toUpper)
import Data.Foldable (minimumBy)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Ord (comparing)
import Data.Word (Word8)
import Numeric (showHex)

-- | An sRGB colour, one byte per channel.
data Rgb = Rgb Word8 Word8 Word8 deriving (Eq, Ord, Show)

-- | @#RRGGBB@, upper-case, always seven characters.
hex :: Rgb -> String
hex (Rgb r g b) = '#' : concatMap byte [r, g, b]
  where byte w = let s = map toUpper (showHex w "") in replicate (2 - length s) '0' ++ s

-- | WCAG 2.x relative luminance, in [0,1].
luminance :: Rgb -> Double
luminance (Rgb r g b) = 0.2126 * lin r + 0.7152 * lin g + 0.0722 * lin b
  where
    lin w = let c = fromIntegral w / 255 in if c <= 0.03928 then c / 12.92 else ((c + 0.055) / 1.055) ** 2.4

-- | WCAG contrast ratio: symmetric, in [1,21], and 1 exactly on equal luminance.
contrast :: Rgb -> Rgb -> Double
contrast a b = (max la lb + 0.05) / (min la lb + 0.05) where (la, lb) = (luminance a, luminance b)

-- | @mix p fg bg@: @p@ percent of @fg@ over @bg@, as a FLAT colour (never alpha), so a terminal with no alpha
-- channel receives exactly what a browser does. @p@ is clamped to [0,100]; channels round half-up, hence
-- @mix 0 = bg@, @mix 100 = fg@, and every channel lies between its two inputs.
mix :: Int -> Rgb -> Rgb -> Rgb
mix p (Rgb r g b) (Rgb r' g' b') = Rgb (ch r r') (ch g g') (ch b b')
  where
    q = max 0 (min 100 p)
    ch x y = fromIntegral ((q * fromIntegral x + (100 - q) * fromIntegral y + 50) `div` 100 :: Int)

-- | Nearest entry of the xterm-256 colour cube and grey ramp (indices 16–255), by squared sRGB distance.
-- 'minimumBy' over a 'NonEmpty' is total, a single strict pass (4.1, 4.10), and keeps the first of equals.
-- (Deliberately not @foldl'@: it moved into the Prelude in GHC 9.10, which would make an explicit import a
-- -Wunused-imports error on newer compilers and a missing name on older ones.) The 16 system colours are
-- excluded: terminals let users redefine them.
nearestXterm :: Rgb -> Word8
nearestXterm (Rgb cr cg cb) = fst (minimumBy (comparing dist) xterm)
  where
    dist (_, Rgb r g b) = sq r cr + sq g cg + sq b cb
    sq x y = (fromIntegral x - fromIntegral y :: Int) ^ (2 :: Int)

-- | Candidates: the 6×6×6 cube (levels 0,95,135,…,255) followed by 24 greys (8,18,…,238).
xterm :: NonEmpty (Word8, Rgb)
xterm = cube 0 0 0 :| ([cube r g b | r <- [0 .. 5], g <- [0 .. 5], b <- [0 .. 5], (r, g, b) /= (0, 0, 0)] ++ greys)
  where
    level :: Int -> Word8
    level n = if n == 0 then 0 else fromIntegral (55 + 40 * n)
    cube r g b = (fromIntegral (16 + 36 * r + 6 * g + b), Rgb (level r) (level g) (level b))
    greys = [(fromIntegral (232 + i), Rgb v v v) | i <- [0 .. 23 :: Int], let v = fromIntegral (8 + 10 * i)]
