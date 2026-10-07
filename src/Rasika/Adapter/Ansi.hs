-- | Terminal rendering of a 'Style'. Three depths, ONE hierarchy: the 16-colour fallback maps by MEANING
-- (swatch → a distinct ANSI hue), not by nearest RGB, so "types, functions, keywords, strings, numbers" stay
-- pairwise distinguishable on the poorest terminal (tested as injectivity on the text hues).
module Rasika.Adapter.Ansi (Depth (..), Term (..), fromEnv, render, background, reset, fg16, setPalette) where

import Data.List (intercalate, isInfixOf)
import Rasika.Core.Brand (Swatch (..))
import Rasika.Core.Colour (Rgb (..), nearestXterm)
import Rasika.Core.Meaning (Ground, groundSwatch, meaning)
import Rasika.Core.Style (Line (..), Slant (..), Style (..))
import Rasika.Core.Terminal (ansi16)
import Rasika.Core.Theme (Theme, raw, themeMode)
import Numeric (showHex)

data Depth = TrueColour | Xterm256 | Ansi16 deriving (Eq, Ord, Show, Enum, Bounded)

-- | @curly@: whether the terminal draws the wavy underline (@CSI 4:3 m@); otherwise holes get a straight one.
data Term = Term { depth :: Depth, curly :: Bool } deriving (Eq, Show)

-- | Pure capability guess from @$COLORTERM@ and @$TERM@; the IO shell supplies the two strings.
fromEnv :: Maybe String -> Maybe String -> Term
fromEnv colorterm term
  | colorterm `elem` map Just ["truecolor", "24bit"] = Term TrueColour True
  | maybe False ("256" `isInfixOf`) term = Term Xterm256 False
  | otherwise = Term Ansi16 False

data Layer = Fg | Bg deriving (Eq, Show)

esc :: String -> String
esc p = "\ESC[" ++ p ++ "m"

reset :: String
reset = esc "0"

-- | Foreground SGR code of the 16-colour fallback. Text is the terminal default; Muted is bright black.
fg16 :: Swatch -> Int
fg16 = \case
  Text -> 39; Muted -> 90; Violet -> 35; Lotus -> 95; Indigo -> 34; Chili -> 31
  Saffron -> 33; SaffronInk -> 33; Cardamom -> 32; CardamomInk -> 32
  Ink -> 39; Surface -> 39; Raised -> 39; Line -> 90
  SynType -> 35; SynFunction -> 34; SynString -> 32; SynNumber -> 95; SynOperator -> 37; SynComment -> 90
  OnViolet -> 97; OnSaffron -> 30

colour :: Term -> Theme -> Layer -> Swatch -> String
colour t th l s = case depth t of
  TrueColour -> let Rgb r g b = raw th s in intercalate ";" [lead, "2", show r, show g, show b]
  Xterm256 -> intercalate ";" [lead, "5", show (nearestXterm (raw th s))]
  Ansi16 -> show (fg16 s + if l == Bg then 10 else 0)
  where lead = if l == Fg then "38" else "48"

underlineColour :: Term -> Theme -> Swatch -> [String]
underlineColour t th s = case depth t of
  TrueColour -> let Rgb r g b = raw th s in ["58:2::" ++ intercalate ":" (map show [r, g, b])]
  Xterm256 -> ["58:5:" ++ show (nearestXterm (raw th s))]
  Ansi16 -> []

-- | Escape sequence that paints a ground (e.g. the editor 'Floor') as background. 16-colour terminals keep their own.
background :: Term -> Theme -> Ground -> String
background t th g = if depth t == Ansi16 then "" else esc (colour t th Bg (groundSwatch g))

render :: Term -> Theme -> Style -> String -> String
render t th st s = esc (intercalate ";" (colour t th Fg sw : ["3" | slant st == Italic] ++ ul)) ++ s ++ reset
  where
    sw = meaning (tone st)
    ul = case line st of
      NoLine -> []
      Underline -> ["4"]
      Wavy -> if curly t then "4:3" : underlineColour t th sw else ["4"]

-- | OSC 4 sequences that load the sixteen brand ANSI slots into a terminal that supports it (xterm, kitty,
-- WezTerm, iTerm2, …), so even programs that only know \"red\" and \"green\" print in brand colours.
setPalette :: Theme -> String
setPalette th = concat [osc i c | (i, (_, c)) <- zip [0 :: Int ..] (ansi16 (themeMode th))]
  where
    osc i (Rgb r g b) = "\ESC]4;" ++ show i ++ ";rgb:" ++ two r ++ "/" ++ two g ++ "/" ++ two b ++ "\ESC\\"
    two w = let h = showHex w "" in replicate (2 - length h) '0' ++ h
