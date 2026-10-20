-- | The terminal integration layer: a theme, resolved ONCE against what the terminal can do, into plain
-- 'Attr' values an editor's render loop can look up in O(1) and diff with 'Rasika.Terminal.Attr.diff'.
--
-- Library-agnostic by construction. An adapter for a TUI library (vty, brick, ansi-terminal, notcurses…)
-- is a function @Attr -> TheirAttr@ — one case per 'Colour' constructor — and nothing else.
--
-- Degradation keeps the grammar, not the nearest colour (as the brand's meanings, not their RGB, decide):
--
-- > TrueColour  every swatch exact
-- > Xterm256    nearest cube/grey entry
-- > Ansi16      one distinct slot per MEANING; backgrounds are left to the terminal
-- > NoColour    no colour at all; italic and underline still carry comments and holes
module Rasika.Terminal
  ( module Rasika.Terminal.Caps, module Rasika.Terminal.Attr
  , Resolved, resolve, detectEnv, caps, baseAttr, syntaxAttr, meaningAttr, severityAttr, uiFg, uiBg, groundColour
  , Look (..), look, swatchColour, onBg, enter, leave
  ) where

import Data.Array (Array, listArray, (!))
import Numeric (showHex)
import System.Environment (getEnvironment)
import Rasika.Core.Brand (Swatch (..))
import Rasika.Core.Colour (Rgb (..), nearestXterm)
import Rasika.Core.Component (Component, Fill (..), State, Visual (content, fill), visual)
import qualified Rasika.Core.Component as Visual
import Rasika.Core.Diagnostic (Appearance (..), Severity, appearance)
import Rasika.Core.Editor (Paint (..), UiScope (..), paintRgb, uiPaint)
import Rasika.Core.Meaning (Ground (..), Meaning, groundSwatch, meaning)
import Rasika.Core.Palette16 (ansi16)
import Rasika.Core.Style (Line (..), Slant (..), Style (..))
import qualified Rasika.Core.Style as St
import Rasika.Core.Syntax (Syntax, syntaxStyle)
import Rasika.Core.Theme (Theme, raw, themeMode, uiColour)
import Rasika.Core.Token (everything)
import Rasika.Terminal.Attr
import Rasika.Terminal.Caps

data Resolved = Resolved
  { caps :: Caps, rTheme :: Theme, baseAttr :: Attr
  , syntaxAttr :: Syntax -> Attr, meaningAttr :: Meaning -> Attr, severityAttr :: Severity -> Attr
  , uiFg :: UiScope -> Colour, uiBg :: UiScope -> Colour, groundColour :: Ground -> Colour
  , look :: Component -> State -> Look }

-- | A component's visual contract made concrete for a terminal: the cell attributes for its body, and the
-- colour its hairline border takes (draw borders with box-drawing characters in 'border').
data Look = Look { body :: Attr, border :: Colour } deriving (Eq, Show)

-- | Edge: read the real environment (the only IO here; the decision itself is 'detect').
detectEnv :: IO Caps
detectEnv = detect <$> getEnvironment

-- | A finite function tabulated once: lookup is an array index, and @memo f = f@ (property-tested), so the
-- bounds are never exceeded: the index is @fromEnum@ of a value of the very type that sized the array.
memo :: forall a b. (Enum a, Bounded a) => (a -> b) -> a -> b
memo f = \k -> table ! fromEnum k
  where
    keys = everything :: [a]
    table = listArray (0, length keys - 1) (map f keys) :: Array Int b

-- | Tabulate a function of two enumerations, as 'memo' does for one.
memo2 :: forall a b r. (Enum a, Bounded a, Enum b, Bounded b) => (a -> b -> r) -> a -> b -> r
memo2 f = \x y -> table ! (fromEnum x * width + fromEnum y)
  where
    xs = everything :: [a]
    ys = everything :: [b]
    width = length ys
    table = listArray (0, length xs * width - 1) [f x y | x <- xs, y <- ys] :: Array Int r

-- | Foreground colour of a swatch at this depth.
swatchColour :: Resolved -> Swatch -> Colour
swatchColour r = colourOf (caps r) (rTheme r)

colourOf :: Caps -> Theme -> Swatch -> Colour
colourOf c th s = case depth c of
  NoColour -> Default
  Ansi16 -> ansiColour s
  Xterm256 -> Cube (fromIntegral (nearestXterm rgb))
  TrueColour -> Direct rgb
  where rgb = raw th s

-- | A background is painted only where the terminal can show a true plane: 256 colours and up.
planeColour :: Caps -> Rgb -> Colour
planeColour c rgb = case depth c of
  TrueColour -> Direct rgb
  Xterm256 -> Cube (fromIntegral (nearestXterm rgb))
  _ -> Default

-- | One distinct ANSI slot per meaning-bearing swatch; the terminal's own foreground for text and planes.
ansiColour :: Swatch -> Colour
ansiColour = \case
  Muted -> Ansi 8; Line -> Ansi 8; LineStrong -> Ansi 8; SynComment -> Ansi 8
  Violet -> Ansi 5; SynType -> Ansi 5; Lotus -> Ansi 13; SynNumber -> Ansi 13
  Indigo -> Ansi 4; SynFunction -> Ansi 4; Chili -> Ansi 1
  Saffron -> Ansi 3; SaffronInk -> Ansi 3; Cardamom -> Ansi 2; CardamomInk -> Ansi 2; SynString -> Ansi 2
  SynOperator -> Ansi 7; OnViolet -> Ansi 15; OnSaffron -> Ansi 0
  Text -> Default; Ink -> Default; Surface -> Default; Raised -> Default

styleAttr :: Caps -> Theme -> Style -> Attr
styleAttr c th st = Attr (colourOf c th (meaning (tone st))) Default (slant st == Italic && italics c) underline
  where
    underline = case line st of
      NoLine -> NoUnder
      Underline -> Straight
      Wavy -> if curly c then Curly else Straight

-- | Every lookup is tabulated at 'resolve' time; per-cell cost in the render loop is one array read.
resolve :: Caps -> Theme -> Resolved
resolve c th = Resolved c th floorAttr
  (memo (onBg floorBg . styleAttr c th . syntaxStyle))
  (memo (onBg floorBg . styleAttr c th . St.plain))
  (memo (\s -> let a = appearance s in onBg floorBg (styleAttr c th (Style (aTone a) Upright (aLine a)))))
  (memo (\u -> case uiPaint (themeMode th) u of
            Pure s -> colourOf c th s
            Tint {} -> planeColour c (uiColour th u)))
  (memo (planeColour c . paintRgb (themeMode th) . uiPaint (themeMode th)))
  (memo (planeColour c . raw th . groundSwatch))
  (memo2 (\comp st -> lookOf c th (visual comp st)))
  where
    floorBg = planeColour c (raw th Ink)
    floorAttr = Attr (colourOf c th Text) floorBg False NoUnder

-- | A 'Visual' at this depth. Flat planes follow the plane rule (none below 256 colours); a SOLID fill is a signal
-- ("do this") and is kept at every depth that has colour.
lookOf :: Caps -> Theme -> Visual -> Look
lookOf c th v = Look (Attr (swatchOf (content v)) fillColour False NoUnder) (swatchOf (Visual.edge v))
  where
    swatchOf = colourOf c th . meaning
    fillColour = case fill v of
      Flat g -> planeColour c (raw th (groundSwatch g))
      Solid m -> swatchOf m

onBg :: Colour -> Attr -> Attr
onBg b a = a {bg = b}

-- | Session start: the brand's foreground, background and cursor colours, then the sixteen ANSI slots (OSC
-- 10/11/12/4), so even programs that only know "red" print on-brand. Terminals ignore sequences they do not
-- know. Inside tmux these need passthrough. Empty when colour is off. Pair every 'enter' with 'leave'.
enter :: Caps -> Theme -> String
enter c th
  | depth c == NoColour = ""
  | otherwise = concat ([osc "10" (raw th Text), osc "11" (raw th Ink), osc "12" (uiColour th Cursor)]
      ++ [osc ("4;" ++ show i) rgb | (i, (_, rgb)) <- zip [0 :: Int ..] (ansi16 (themeMode th))])

-- | Session end: RESET the palette, foreground, background and cursor colour to the terminal's own configured
-- defaults (OSC 104/110/111/112). The contract is a reset, not a restore: colours that something changed dynamically
-- before 'enter' (a script, another program) are not recovered, because that would need the previous values queried
-- and saved, which not every terminal can answer. The sequences are fixed and tested.
leave :: Caps -> String
leave c = if depth c == NoColour then "" else concat ["\ESC]" ++ n ++ "\ESC\\" | n <- ["104", "110", "111", "112"]]

osc :: String -> Rgb -> String
osc n (Rgb r g b) = "\ESC]" ++ n ++ ";rgb:" ++ two r ++ "/" ++ two g ++ "/" ++ two b ++ "\ESC\\"
  where two w = let h = showHex w "" in replicate (2 - length h) '0' ++ h
