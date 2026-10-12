-- | Shared generators for frames (a small alphabet with wide and combining clusters, five attributes).
module Gen (genAttrs, genCells, genRow, genFrame, genPair) where

import Data.Char (GeneralCategory (NonSpacingMark), generalCategory)

import Data.Maybe (catMaybes)
import Rasika.Core.Colour (Rgb (..))
import Rasika.Terminal.Attr
import Rasika.Terminal.Frame
import Emulator (toySegment)
import Test.QuickCheck

genAttrs :: Gen Attr
genAttrs = elements [plain, plain {fg = Ansi 1}, plain {fg = Direct (Rgb 1 2 3), bg = Cube 200}, plain {italic = True, under = Curly}, plain {bg = Ansi 12}]

genCells :: Gen [Cell]
genCells = do
  t <- listOf (elements "ab c\28450\23383e\769\770")
  catMaybes <$> mapM (\(cl, w) -> mkCell cl w <$> genAttrs) (filter (not . startsWithMark . fst) (toySegment t))

genRow :: Int -> Gen Row
genRow c = mkRow plain c <$> genCells

genFrame :: Gen Frame
genFrame = do
  c <- choose (1, 10)
  r <- choose (1, 4)
  mkFrame plain c r <$> vectorOf r (genRow c)

-- | A frame and a nearby one: rows kept, regenerated, or edited at a single cell.
genPair :: Gen (Frame, Frame)
genPair = do
  a <- genFrame
  b <- mkFrame plain (frameCols a) (frameHeight a) <$> mapM (mutate (frameCols a)) (frameRows a)
  pure (a, b)
  where
    mutate c row = oneof [pure row, genRow c, editOne c row]
    editOne c row = do
      let cs = rowCells row
      i <- choose (0, length cs - 1)
      new <- genCells
      pure (mkRow plain c (take i cs ++ new ++ drop (i + 1) cs))

-- | A combining mark is never a cell of its own: the width authority attaches it to the previous cluster, so a
-- frame (and therefore a generator) must not start a cell with one.
startsWithMark :: String -> Bool
startsWithMark = \case
  c : _ -> generalCategory c == NonSpacingMark
  [] -> False
