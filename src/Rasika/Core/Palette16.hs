-- | The sixteen ANSI slots as brand colours, for terminals and REPL panels that accept a palette (OSC 4).
-- Slots are SEMANTIC, so the palette stays readable in both modes: red is 'Chili', green the success tier,
-- yellow the saffron TEXT tier (raw saffron is unreadable on light), blue 'Indigo', magenta 'Violet';
-- cyan, absent from the brand, is a flat 50/50 mix of blue and green. Black is the 'Raised' plane, white is
-- 'Muted'; bright black is the guide's quiet comment colour (what tools use for dim text) and bright white is
-- 'Text'. The other brights lean 25% towards 'Text'. All sixteen are distinct and readable in both modes.
module Rasika.Core.Palette16 (Slot (..), slotRgb, brightRgb, ansi16) where

import Rasika.Core.Brand (Mode, Swatch (..), swatch)
import Rasika.Core.Colour (Rgb, mix)
import Rasika.Core.Token (everything, kebab)

data Slot = Black | Red | Green | Yellow | Blue | Magenta | Cyan | White deriving (Eq, Ord, Show, Enum, Bounded)

slotRgb :: Mode -> Slot -> Rgb
slotRgb m = \case
  Black -> swatch m Raised; Red -> swatch m Chili; Green -> swatch m CardamomInk; Yellow -> swatch m SaffronInk
  Blue -> swatch m Indigo; Magenta -> swatch m Violet; Cyan -> mix 50 (swatch m Indigo) (swatch m CardamomInk)
  White -> swatch m Muted

brightRgb :: Mode -> Slot -> Rgb
brightRgb m = \case
  Black -> swatch m SynComment
  White -> swatch m Text
  s -> mix 25 (swatch m Text) (slotRgb m s)

-- | Names and colours in OSC-4 order: slots 0–7, then 8–15.
ansi16 :: Mode -> [(String, Rgb)]
ansi16 m = [(kebab (show s), slotRgb m s) | s <- everything] ++ [("bright-" ++ kebab (show s), brightRgb m s) | s <- everything]
