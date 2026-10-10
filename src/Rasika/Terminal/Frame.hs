-- | A frame: what the editor wants the terminal to show, as PURE DATA. A row is a sequence of CELLS, and a cell
-- is one grapheme cluster with its display width (1 or 2) and attribute; a wide cell therefore owns its two
-- columns, and a "half character" is unrepresentable (1.2). The invariants hold by construction:
--
-- > every Row covers exactly `frameCols` columns        (mkRow pads, truncates, never splits a wide cell)
-- > every Frame has exactly `frameHeight` rows           (mkFrame pads and truncates)
--
-- Width is NOT decided here. Segmenting text into clusters and measuring them is the job of one shared width
-- authority (ADR 0002); callers inject it by producing cells with 'mkCell'.
module Rasika.Terminal.Frame
  ( Cell, cluster, cwidth, cattr, mkCell, blank
  , Row, rowCells, mkRow
  , Frame, frameCols, frameHeight, frameRows, mkFrame, blankFrame
  ) where

import Rasika.Terminal.Attr (Attr)

data Cell = Cell { cluster :: String, cwidth :: Int, cattr :: Attr } deriving (Eq, Show)

-- | 'Nothing' for an empty cluster or a width other than 1 or 2.
mkCell :: String -> Int -> Attr -> Maybe Cell
mkCell s w a
  | null s || (w /= 1 && w /= 2) = Nothing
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
