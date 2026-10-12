-- | TEST-ONLY: a byte-level terminal emulator for the exact subset 'Rasika.Terminal.Diff.encode' emits (CUP, ED 2,
-- SGR), plus a toy width authority. It is the independent second half of the end-to-end law
-- @emulate (encode (diffFrame a b)) (render a) == render b@: it parses BYTES, so an encoder bug cannot hide.
module Emulator (Segmenter, toySegment, emulate, emulateFull) where

import Data.Char (GeneralCategory (NonSpacingMark), generalCategory)
import Data.Maybe (mapMaybe)
import Rasika.Core.Colour (Rgb (..))
import Rasika.Terminal.Attr
import Rasika.Terminal.Diff (Op (ClearAll))
import Rasika.Terminal.Frame (mkCell)
import Rasika.Terminal.Model
import Text.Read (readMaybe)

type Segmenter = String -> [(String, Int)]

-- | Not authoritative: U+4E00–U+9FFF are wide; a non-spacing mark joins the previous cluster.
toySegment :: Segmenter
toySegment = reverse . foldl step []
  where
    step ((s, w) : rest) c | generalCategory c == NonSpacingMark = (s ++ [c], w) : rest
    step acc c = ([c], if c >= '\x4E00' && c <= '\x9FFF' then 2 else 1) : acc

data St = St { screen :: Screen, cursor :: (Int, Int), pen :: Attr, visible :: Bool }

emulate :: Segmenter -> String -> Screen -> Screen
emulate seg input s0 = let (s, _, _) = emulateFull seg input s0 in s

-- | The final screen, cursor (row, column) and cursor visibility.
emulateFull :: Segmenter -> String -> Screen -> (Screen, (Int, Int), Bool)
emulateFull seg input s0 = let st = go input (St s0 (0, 0) plain True) in (screen st, cursor st, visible st)
  where
    go [] st = st
    go ('\ESC' : '[' : rest) st = case break (\c -> c >= '@' && c <= '~') rest of
      (params, f : more) -> go more (csi f params st)
      (_, []) -> st
    go ('\ESC' : more) st = go more st
    go s st = let (txt, more) = break (== '\ESC') s in go more (text txt st)
    csi 'H' params st = st {cursor = home params}
    csi 'J' "2" st = st {screen = interpret [ClearAll] (screen st)}
    csi 'm' params st = st {pen = sgr' (splitOn ';' params) (pen st)}
    csi 'h' "?25" st = st {visible = True}
    csi 'l' "?25" st = st {visible = False}
    csi _ _ st = st
    text txt st = foldl put st (seg txt)
    put st (cl, w) = case mkCell cl w (pen st) of
      Just c -> let (r, col) = cursor st in st {screen = writeCell r col c (screen st), cursor = (r, col + w)}
      Nothing -> st
    home params = case mapMaybe readMaybe (splitOn ';' params) of
      [r, c] -> (r - 1, c - 1)
      _ -> (0, 0)

splitOn :: Char -> String -> [String]
splitOn d s = case break (== d) s of
  (a, _ : rest) -> a : splitOn d rest
  (a, []) -> [a]

-- | The SGR parameters 'sgr' emits, applied left to right.
sgr' :: [String] -> Attr -> Attr
sgr' ts a = case ts of
  [] -> a
  ("" : r) -> sgr' r plain
  ("0" : r) -> sgr' r plain
  ("3" : r) -> sgr' r a {italic = True}
  ("23" : r) -> sgr' r a {italic = False}
  ("4" : r) -> sgr' r a {under = Straight}
  ("4:3" : r) -> sgr' r a {under = Curly}
  ("24" : r) -> sgr' r a {under = NoUnder}
  ("39" : r) -> sgr' r a {fg = Default}
  ("49" : r) -> sgr' r a {bg = Default}
  ("38" : "5" : n : r) -> sgr' r (setColour True (Cube <$> readMaybe n) a)
  ("48" : "5" : n : r) -> sgr' r (setColour False (Cube <$> readMaybe n) a)
  ("38" : "2" : x : y : z : r) -> sgr' r (setColour True (direct x y z) a)
  ("48" : "2" : x : y : z : r) -> sgr' r (setColour False (direct x y z) a)
  (t : r) -> sgr' r (case readMaybe t :: Maybe Int of
    Just n | n >= 30 && n <= 37 -> a {fg = Ansi (n - 30)}
           | n >= 90 && n <= 97 -> a {fg = Ansi (n - 82)}
           | n >= 40 && n <= 47 -> a {bg = Ansi (n - 40)}
           | n >= 100 && n <= 107 -> a {bg = Ansi (n - 92)}
    _ -> a)
  where
    direct x y z = (\r g b -> Direct (Rgb r g b)) <$> readMaybe x <*> readMaybe y <*> readMaybe z

-- | Set the foreground (@True@) or background (@False@) when the parameters parsed; otherwise leave it.
setColour :: Bool -> Maybe Colour -> Attr -> Attr
setColour isFg mc a = case mc of
  Nothing -> a
  Just c -> if isFg then a {fg = c} else a {bg = c}
