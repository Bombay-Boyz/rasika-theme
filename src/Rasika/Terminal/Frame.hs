-- | A frame: what the editor wants the terminal to show, as PURE DATA. A row is a sequence of CELLS, and a cell
-- is one grapheme cluster with its display width (1 or 2) and attribute; a wide cell therefore owns its two
-- columns, and a "half character" is unrepresentable (1.2). The invariants hold by construction:
--
-- > every Row covers exactly `frameCols` columns        (mkRow pads, truncates, never splits a wide cell)
-- > every Frame has exactly `frameHeight` rows           (mkFrame pads and truncates)
--
-- Width is NOT decided here. Segmenting text into clusters and measuring them is the job of one shared width
-- authority (ADR 0002); callers inject it by producing cells with 'mkCell'.
--
-- Safety IS decided here: the diff encoder writes a cluster to the terminal verbatim, so a cluster that carried
-- ESC, BEL, CR/LF, TAB, DEL or any C1 control would be an instruction to the terminal, not text to show.
-- 'mkCell' therefore refuses every control character; callers decide how to display such input (a replacement
-- glyph, a caret form, a tab expansion) BEFORE building cells.
module Rasika.Terminal.Frame
  ( Cell, cluster, cwidth, cattr, mkCell, blank
  , Row, rowCells, mkRow
  , Frame, frameCols, frameHeight, frameRows, mkFrame, blankFrame
  ) where

import Data.Char (isControl)
import Rasika.Terminal.Attr (Attr)

data Cell = Cell { cluster :: String, cwidth :: Int, cattr :: Attr } deriving (Eq, Show)

-- | 'Nothing' for an empty cluster, a width other than 1 or 2, or a cluster containing a control character
-- (C0, DEL or C1: 'isControl'). Everything else is accepted as is; segmentation and width are the caller's contract.
mkCell :: String -> Int -> Attr -> Maybe Cell
mkCell s w a
  | null s || (w /= 1 && w /= 2) || any isControl s = Nothing
  | otherwise = Just (Cell s w a)

blank :: Attr -> Cell
blank = Cell " " 1

newtype Row = Row [Cell] deriving (Eq, Show)

rowCells :: Row -> [Cell]
rowCells (Row cs) = cs

-- | Exactly @n@ columns of cells: shorter input is padded with blanks in @pad@; longer input is cut at the edge,
-- and a wide cell that would straddle the edge is replaced by a blank (never half-drawn).
mkRow :: Attr -> Int -> [Cell] -> Row
mkRow pad n = Row . fit n
  where
    fit k cs | k <= 0 = []
             | otherwise = case cs of
                 [] -> replicate k (blank pad)
                 c : rest | cwidth c <= k -> c : fit (k - cwidth c) rest
                          | otherwise -> replicate k (blank pad)

data Frame = Frame { frameCols :: Int, frameHeight :: Int, frameRows :: [Row] } deriving (Eq, Show)

-- | Rows are re-fitted to the width, and the list is padded or cut to the height.
mkFrame :: Attr -> Int -> Int -> [Row] -> Frame
mkFrame pad c r rs = Frame c' r' (take r' (map (mkRow pad c' . rowCells) rs ++ repeat (mkRow pad c' [])))
  where
    c' = max 0 c
    r' = max 0 r

blankFrame :: Attr -> Int -> Int -> Frame
blankFrame pad c r = mkFrame pad c r []
