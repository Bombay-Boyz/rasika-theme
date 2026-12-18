-- | The minimal edit between two frames, and its encoding as terminal bytes.
--
-- > interpret (diffFrame a b) (render a) == render b          (Rasika.Terminal.Model; property-tested)
-- > diffFrame a a == []
--
-- Algorithm: per row, a NEW cell is unchanged iff the OLD row has an identical cell starting at the same column;
-- everything else is rewritten, as maximal runs. Because cells partition the columns, any old wide cell that a
-- rewrite overlaps is rewritten in full, so the diff never depends on how a terminal repairs a half-overwritten
-- wide character. Merging nearby runs is deliberately NOT done: it needs a benchmark first (Standard 5.6).
module Rasika.Terminal.Diff (Op (..), diffFrame, encode) where

import Data.Function (on)
import qualified Data.IntMap.Strict as IM
import Data.List (groupBy, mapAccumL)
import Rasika.Terminal.Attr (Attr, plain, reset, spans)
import Rasika.Terminal.Frame

-- | 'ClearAll' blanks the whole screen to plain default cells (use it after a resize); 'Goto' is 0-based
-- (row, column); 'Put' writes cells left to right from the cursor, each in its own attribute.
data Op = ClearAll | Goto Int Int | Put [Cell] deriving (Eq, Show)

-- | The operations that turn the first frame on screen into the second, and only those: unchanged cells are not
-- redrawn. A change of size clears the screen first.
diffFrame :: Frame -> Frame -> [Op]
diffFrame a b
  | size a /= size b = ClearAll : diffFrame (blankFrame plain (frameCols b) (frameHeight b)) b
  | otherwise = concat (zipWith3 rowOps [0 ..] (frameRows a) (frameRows b))
  where size f = (frameCols f, frameHeight f)

rowOps :: Int -> Row -> Row -> [Op]
rowOps r old new
  | old == new = []
  | otherwise = concat [[Goto r c, Put cs] | (c, cs) <- changedRuns (rowCells old) (rowCells new)]

data Marked = Marked { _col :: Int, cell :: Cell, changed :: Bool }

changedRuns :: [Cell] -> [Cell] -> [(Int, [Cell])]
changedRuns old new = [(c, map cell g) | g@(Marked c _ True : _) <- groupBy ((==) `on` changed) marked]
  where
    oldAt = IM.fromList (zip (scanl (+) 0 (map cwidth old)) old)
    (_, marked) = mapAccumL mark 0 new
    mark c n = (c + cwidth n, Marked c n (IM.lookup c oldAt /= Just n))

-- | Bytes for a list of ops, threading the terminal's current attribute (as 'spans' does).
-- Rows and columns are 1-based on the wire. The pen is @plain@ after 'ClearAll'.
encode :: Attr -> [Op] -> (String, Attr)
encode pen ops = (concat parts, end)
  where
    (end, parts) = mapAccumL step pen ops
    step p = \case
      ClearAll -> (plain, reset ++ "\ESC[2J\ESC[H")
      Goto r c -> (p, "\ESC[" ++ show (r + 1) ++ ";" ++ show (c + 1) ++ "H")
      Put cs -> let (s, p') = spans p [(cattr c, cluster c) | c <- cs] in (p', s)
