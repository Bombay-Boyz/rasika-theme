-- | vty, one constructor at a time. Nothing here decides a colour: 'Rasika.Terminal.resolve' already did,
-- at the depth vty itself negotiated ('capsFromColorMode'), so what you resolve is what vty will draw.
--
-- Honest limits of vty (not of the theme): its 'V.Style' has no curly underline, so a hole is drawn with a
-- straight underline — the second cue survives, only its shape differs — and it offers no escape
-- passthrough, so the terminal session ('Rasika.Terminal.enter' / 'leave') must wrap 'V.mkVty' and
-- 'V.shutdown', outside vty's control.
module Rasika.Terminal.Vty
  ( toVtyColor, toVtyAttr, capsFromColorMode, vtyCaps, toVtyImage, frameImage, picture
  ) where

import Data.Bits ((.|.))
import qualified Graphics.Vty as V
import Rasika.Core.Colour (Rgb (..))
import Rasika.Terminal

-- | @Cube n@ is the xterm index 16–255; vty's 'V.Color240' counts from 16, so the offset is exactly @n − 16@
-- (tested against vty's own table). An index below 16 can only be an ANSI slot, so it maps there: total.
toVtyColor :: Colour -> V.MaybeDefault V.Color
toVtyColor = \case
  Default -> V.Default
  Ansi n -> V.SetTo (V.ISOColor (fromIntegral n))
  Cube n | n < 16 -> V.SetTo (V.ISOColor (fromIntegral n))
         | otherwise -> V.SetTo (V.Color240 (fromIntegral (n - 16)))
  Direct (Rgb r g b) -> V.SetTo (V.RGBColor r g b)

toVtyAttr :: Attr -> V.Attr
toVtyAttr a = V.Attr
  { V.attrStyle = V.SetTo ((if italic a then V.italic else 0) .|. (if under a /= NoUnder then V.underline else 0))
  , V.attrForeColor = toVtyColor (fg a)
  , V.attrBackColor = toVtyColor (bg a)
  , V.attrURL = V.Default }

-- | vty negotiates its own colour mode from the terminfo database; trust it. It cannot draw a curly underline.
capsFromColorMode :: V.ColorMode -> Caps
capsFromColorMode = \case
  V.NoColor -> Caps NoColour False True
  V.ColorMode8 -> Caps Ansi16 False True
  V.ColorMode16 -> Caps Ansi16 False True
  V.ColorMode240 _ -> Caps Xterm256 False True
  V.FullColor -> Caps TrueColour False True

vtyCaps :: V.Vty -> Caps
vtyCaps = capsFromColorMode . V.outputColorMode . V.outputIface

toVtyImage :: [(Attr, String)] -> V.Image
toVtyImage xs = V.horizCat [V.string (toVtyAttr a) t | (a, t) <- xs]

-- | Rows from 'Rasika.Showcase.frame' (or your own) stacked into one image.
frameImage :: [[(Attr, String)]] -> V.Image
frameImage = V.vertCat . map toVtyImage

-- | A picture whose background is the editor floor, so uncovered cells are on-brand too.
picture :: Resolved -> V.Image -> V.Picture
picture r img = (V.picForImage img) {V.picBackground = V.Background ' ' (toVtyAttr (baseAttr r))}
