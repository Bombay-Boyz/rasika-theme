-- | The brand: the ONLY module in which colour literals may appear (enforced by test).
--
-- 'swatch' is a total function @Mode × Swatch → Rgb@; exhaustive matching makes "dark and light define
-- exactly the same roles" a compile-time theorem rather than a test.
--
-- Provenance. The twelve table swatches are PDF pp.3–4. The remaining swatches are the tuned tier of the
-- brand guide's HTML edition (its @--saffron-text@, @--on-violet@, @--on-saffron@ and @--s-*@ variables):
-- the guide tunes syntax and text-on-fill colours per theme rather than reusing the table colours, because
-- e.g. the table's saffron is 1.75:1 as light-theme text. 'SaffronInk' IS @--saffron-text@; 'CardamomInk' is
-- the guide's light string colour (and equals 'Cardamom' in 'Dark').
--
-- Departures from the guide (decisions C2 and D3, docs/decisions.md). Two kinds, both recorded and both tested:
--
-- * 'LineStrong' is ours: the edge of a control whose boundary is what identifies it (WCAG 1.4.11 asks 3:1 for that).
--   The guide's @Line@ swatch stays the decorative hairline.
-- * 'departures' lists every swatch whose value is NOT the guide's, with the guide's value. Each was a text colour the
--   guide itself sets below AA (4.5:1) on some backdrop; each is the smallest move from the guide's value, along the
--   line toward black (accents) or toward the body-text colour (comments), that reaches at least 4.55:1 on every
--   backdrop the audit uses, so hue is kept and the change is as small as the standard allows.
--
-- * 'SaffronMark' is ours (decision D4): the colour of the "you are here" marks (caret, active-tab marker, rail marker).
--   The guide paints those with raw saffron in both themes; in 'Light' that is 1.56-1.89:1 against the grounds, below the
--   3:1 that WCAG 1.4.11 asks of a non-text indicator. It is NOT a replacement for 'Saffron' (the brand colour, still
--   exact in both modes and still used for fills, the logo and the icons' accent): 'Dark' is saffron itself, and 'Light'
--   is the closest colour to saffron, by perceptual distance (OKLab), that clears 3:1 on every light ground and the
--   selection wash (3.07:1 on the worst). Its hue is saffron's to within 0.3 degrees; it is deeper and more saturated.
--   Never use it as a fill: text on it would be 4.51:1, barely AA.
--
-- Extension discipline: closed sum. Adding a swatch is a compile error at every site that must learn it.
module Rasika.Core.Brand (Mode (..), Swatch (..), swatch, departures) where

import Rasika.Core.Colour (Rgb (..))

-- | The two themes. The only axis a consumer chooses besides density.
data Mode = Dark | Light deriving (Eq, Ord, Show, Enum, Bounded)

-- | A named brand colour, the raw material of every meaning. Application code asks for a 'Rasika.Core.Meaning.Meaning'
-- instead; a swatch is for drawing the brand itself. Each has one value per 'Mode' (see 'swatch').
data Swatch
  = Ink | Surface | Raised | Line | LineStrong | Text | Muted
  | Violet | Saffron | Cardamom | Chili | Indigo | Lotus
  | SaffronInk | SaffronMark | CardamomInk | OnViolet | OnSaffron
  | SynType | SynFunction | SynString | SynNumber | SynOperator | SynComment
  deriving (Eq, Ord, Show, Enum, Bounded)

swatch :: Mode -> Swatch -> Rgb
swatch Dark = \case
  Ink -> Rgb 0x17 0x11 0x1F; Surface -> Rgb 0x1F 0x18 0x29; Raised -> Rgb 0x2A 0x21 0x38
  Line -> Rgb 0x3A 0x2F 0x4D; LineStrong -> Rgb 0x78 0x6E 0x87; Text -> Rgb 0xED 0xE7 0xF5; Muted -> Rgb 0x9C 0x90 0xB3
  Violet -> Rgb 0x9B 0x7B 0xE0; Saffron -> Rgb 0xF4 0xB0 0x3E; Cardamom -> Rgb 0x7C 0xC4 0x9A
  Chili -> Rgb 0xF0 0x64 0x6E; Indigo -> Rgb 0x6F 0xB1 0xE8; Lotus -> Rgb 0xEE 0x8F 0xB5
  SaffronInk -> swatch Dark Saffron; SaffronMark -> swatch Dark Saffron; CardamomInk -> swatch Dark Cardamom
  OnViolet -> swatch Dark Ink; OnSaffron -> Rgb 0x2A 0x1B 0x00
  SynType -> Rgb 0xB3 0x9B 0xEF; SynFunction -> Rgb 0x7D 0xB7 0xEE; SynString -> Rgb 0x86 0xCB 0xA2
  SynNumber -> Rgb 0xEE 0x8F 0xB5; SynOperator -> Rgb 0xBD 0xB1 0xD6; SynComment -> Rgb 0x93 0x88 0xA7
swatch Light = \case
  Ink -> Rgb 0xF8 0xF5 0xFC; Surface -> Rgb 0xFF 0xFF 0xFF; Raised -> Rgb 0xEF 0xE9 0xF7
  Line -> Rgb 0xDD 0xD3 0xEC; LineStrong -> Rgb 0x88 0x7E 0x97; Text -> Rgb 0x23 0x1A 0x33; Muted -> Rgb 0x6B 0x5F 0x82
  Violet -> Rgb 0x6A 0x44 0xB8; Saffron -> Rgb 0xF4 0xB0 0x3E; Cardamom -> Rgb 0x2F 0x8A 0x5B
  Chili -> Rgb 0xBE 0x37 0x41; Indigo -> Rgb 0x25 0x63 0xB0; Lotus -> Rgb 0xB9 0x3D 0x74
  SaffronInk -> Rgb 0x9C 0x58 0x00; SaffronMark -> Rgb 0xB7 0x77 0x0A; CardamomInk -> Rgb 0x28 0x76 0x4D
  OnViolet -> Rgb 0xFF 0xFF 0xFF; OnSaffron -> Rgb 0x2A 0x1B 0x00
  SynType -> Rgb 0x6A 0x44 0xB8; SynFunction -> Rgb 0x1F 0x5F 0xAE; SynString -> Rgb 0x28 0x76 0x4D
  SynNumber -> Rgb 0xB3 0x30 0x6B; SynOperator -> Rgb 0x5A 0x4C 0x73; SynComment -> Rgb 0x6E 0x64 0x83

-- | Every place this system departs from the guide's own value: the swatch, the mode, and the GUIDE's value (the
-- value in 'swatch' is ours). Decision D3. The list is closed and pinned by a test: a new departure must be added
-- here, with the guide's value, and the test says if the guide's value did not actually need changing.
departures :: [(Swatch, Mode, Rgb)]
departures =
  [ (SaffronInk, Light, Rgb 0xA8 0x5F 0x00), (CardamomInk, Light, Rgb 0x2A 0x7D 0x52), (SynString, Light, Rgb 0x2A 0x7D 0x52)
  , (Chili, Light, Rgb 0xC9 0x3A 0x45), (SynComment, Dark, Rgb 0x7F 0x73 0x96), (SynComment, Light, Rgb 0x8A 0x7F 0xA0) ]
