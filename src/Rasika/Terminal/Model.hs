-- | The reference semantics of 'Op': an executable specification of a terminal screen. Backend authors can run
-- their output through it; the tests use it to PROVE 'diffFrame'. Columns are explicit, so a wide cell is a
-- 'Start' followed by a 'Trail', and a terminal's repair of a half-overwritten wide character is modelled as
-- 'Garbled' — a column that equals no rendered frame, so any diff that relied on the repair would fail its law.
module Rasika.Terminal.Model (Col (..), Screen, screenRows, render, blankScreen, garbledScreen, screenSize, writeCell, interpret) where

import Rasika.Terminal.Attr (Attr, plain)
import Rasika.Terminal.Diff (Op (..))
import Rasika.Terminal.Frame

data Col = Start String Int Attr | Trail | Garbled deriving (Eq, Show)

newtype Screen = Screen [[Col]] deriving (Eq, Show)

render :: Frame -> Screen
render f = Screen [concatMap colsOf (rowCells r) | r <- frameRows f]

colsOf :: Cell -> [Col]
colsOf c = Start (cluster c) (cwidth c) (cattr c) : [Trail | cwidth c == 2]

screenRows :: Screen -> [[Col]]
screenRows (Screen g) = g

-- | (columns, rows).
screenSize :: Screen -> (Int, Int)
screenSize (Screen g) = case g of [] -> (0, 0); r : _ -> (length r, length g)

blankScreen, garbledScreen :: Int -> Int -> Screen
blankScreen c r = Screen (replicate r (replicate c (Start " " 1 plain)))
garbledScreen c r = Screen (replicate r (replicate c Garbled))

-- | Write one cell at (row, column). Out of range is ignored (no autowrap: diffs never need it).
writeCell :: Int -> Int -> Cell -> Screen -> Screen
writeCell r c x (Screen g) = Screen (zipWith edit [0 ..] g)
  where
    w = cwidth x
    edit i row
      | i /= r || c < 0 || c + w > length row = row
      | otherwise = repairRow (take c row ++ colsOf x ++ drop (c + w) row)

-- | After any write: a wide 'Start' must have its 'Trail', and a 'Trail' must follow a wide 'Start'.
repairRow :: [Col] -> [Col]
repairRow cs = zipWith3 fix (Nothing : map Just cs) cs (drop 1 (map Just cs) ++ [Nothing])
  where
    fix prev c next = case c of
      Start _ 2 _ | next /= Just Trail -> Garbled
      Trail | not (wideStart prev) -> Garbled
      _ -> c
    wideStart = \case Just (Start _ 2 _) -> True; _ -> False

interpret :: [Op] -> Screen -> Screen
interpret ops s0 = fst (foldl step (s0, (0, 0)) ops)
  where
    step (s, (r, c)) = \case
      ClearAll -> (uncurry blankScreen (screenSize s), (0, 0))
      Goto r' c' -> (s, (r', c'))
      Put cs -> foldl put (s, (r, c)) cs
    put (s, (r, c)) x = (writeCell r c x s, (r, c + cwidth x))
