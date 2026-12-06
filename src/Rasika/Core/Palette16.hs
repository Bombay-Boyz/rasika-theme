-- | The sixteen ANSI slots as brand colours, for terminals and REPL panels that accept a palette (OSC 4).
-- Slots are SEMANTIC, so the palette stays readable in both modes: red is 'Chili', green the success tier,
-- yellow the saffron TEXT tier (raw saffron is unreadable on light), blue 'Indigo', magenta 'Violet';
-- cyan, absent from the brand, is a flat 50/50 mix of blue and green. Black is the 'Raised' plane, white is
-- 'Muted'; bright black is the guide's quiet comment colour (what tools use for dim text) and bright white is
-- 'Text'. The other brights lean 25% towards 'Text'. All sixteen are distinct and readable in both modes.
module Rasika.Core.Palette16 (Slot (..), slotRgb, brightRgb, ansi16, ansiSlot) where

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

-- | The ANSI slot (0-15) that carries a swatch when a terminal can show only sixteen colours; 'Nothing' means the
-- terminal's own foreground (text and planes). One slot per MEANING-bearing swatch, so the grammar survives the
-- loss of colour depth. Several swatches share a slot by design (the saffron tiers, the muted and comment greys);
-- 'docs/generated/ansi-conformance.md' and the @degrade.*@ tokens list the result. Pure and total.
ansiSlot :: Swatch -> Maybe Int
ansiSlot = \case
  Muted -> Just 8; Line -> Just 8; LineStrong -> Just 8; SynComment -> Just 8
  Violet -> Just 5; SynType -> Just 5; Lotus -> Just 13; SynNumber -> Just 13
  Indigo -> Just 4; SynFunction -> Just 4; Chili -> Just 1
  Saffron -> Just 3; SaffronInk -> Just 3; SaffronMark -> Just 3; Cardamom -> Just 2; CardamomInk -> Just 2; SynString -> Just 2
  SynOperator -> Just 7; OnViolet -> Just 15; OnSaffron -> Just 0
  Text -> Nothing; Ink -> Nothing; Surface -> Nothing; Raised -> Nothing

-- | Names and colours in OSC-4 order: slots 0–7, then 8–15.
ansi16 :: Mode -> [(String, Rgb)]
ansi16 m = [(kebab (show s), slotRgb m s) | s <- everything] ++ [("bright-" ++ kebab (show s), brightRgb m s) | s <- everything]
