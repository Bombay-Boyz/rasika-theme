-- | A frame: what the editor wants the terminal to show, as PURE DATA. A row is a sequence of CELLS, and a cell
-- is one grapheme cluster with its display width (1 or 2) and attribute; a wide cell therefore owns its two
-- columns, and a "half character" is unrepresentable (1.2). The invariants hold by construction:
--
-- > every Row covers exactly `frameCols` columns        (mkRow pads, truncates, never splits a wide cell)
-- > every Frame has exactly `frameHeight` rows           (mkFrame pads and truncates)
-- > every Frame is at most 'maxDimension' in each direction  (a hostile or broken size cannot exhaust memory)
--
-- Width is NOT decided here. Segmenting text into clusters and measuring them is the job of one shared width
-- authority (ADR 0002); callers inject it by producing cells with 'mkCell'.
--
-- Safety IS decided here: the diff encoder writes a cluster to the terminal verbatim, so a cluster that carried
-- ESC, BEL, CR/LF, TAB, DEL or any C1 control would be an instruction to the terminal, not text to show.
-- 'mkCell' therefore refuses every control character. A caller that must DISPLAY such input maps it first:
-- 'controlGlyph' gives the standard visible stand-in; a tab, which needs the column, is expanded by the caller.
module Rasika.Terminal.Frame
  ( Cell, cluster, cwidth, cattr, mkCell, controlGlyph, blank
  , Row, rowCells, mkRow
  , Frame, frameCols, frameHeight, frameRows, mkFrame, blankFrame
  , maxDimension, clampDimension, parseDimension
  ) where

import Data.Char (chr, isControl, isDigit, ord)
import Rasika.Terminal.Attr (Attr)

-- | One screen cell: a grapheme cluster, the columns it occupies and its attributes. Build it with 'mkCell', which
-- rejects what a terminal cannot show.
data Cell = Cell
  { cluster :: String  -- ^ the text shown (one grapheme cluster)
  , cwidth :: Int      -- ^ columns it occupies: 1, or 2 for a wide cluster
  , cattr :: Attr      -- ^ its colours and styles
  } deriving (Eq, Show)

-- | 'Nothing' for an empty cluster, a width other than 1 or 2, or a cluster containing a control character
-- (C0, DEL or C1: 'isControl'). Everything else is accepted as is; segmentation and width are the caller's contract.
mkCell :: String -> Int -> Attr -> Maybe Cell
mkCell s w a
  | null s || (w /= 1 && w /= 2) || any isControl s = Nothing
  | otherwise = Just (Cell s w a)

-- | The visible stand-in for a character that 'mkCell' would refuse, so an editor can show a control instead of
-- sending it. Total: anything that is not a control character is returned unchanged.
--
-- > C0 (U+0000..U+001F)   the matching "control picture", U+2400..U+241F  (ESC becomes U+241B, TAB U+2409, NUL U+2400)
-- > DEL (U+007F)          U+2421
-- > C1 (U+0080..U+009F)   U+FFFD, the replacement character (the control pictures have no C1 block)
--
-- The result is never a control character, so @mkCell [controlGlyph c] w a@ accepts it. Width is not decided here
-- (ADR 0002): these glyphs are one column in every terminal this project targets, but a caller that overrides
-- widths for ambiguous characters must account for U+FFFD.
controlGlyph :: Char -> Char
controlGlyph c
  | n < 0x20 = chr (0x2400 + n)
  | n == 0x7F = '\x2421'
  | isControl c = '\xFFFD'
  | otherwise = c
  where n = ord c

-- | A single space with the given attributes: the cell of an empty position.
blank :: Attr -> Cell
blank = Cell " " 1

-- | One line of a frame. Its cells are fitted to the frame width by 'mkFrame'; a wide cell is never split.
newtype Row = Row [Cell] deriving (Eq, Show)

-- | The cells of a row, left to right.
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

-- | A complete picture of the screen, @frameHeight@ rows of @frameCols@ columns each. Construct it with 'mkFrame', which
-- clamps the size and pads or trims every row, so a 'Frame' is always rectangular.
data Frame = Frame
  { frameCols :: Int     -- ^ width in columns
  , frameHeight :: Int   -- ^ height in rows
  , frameRows :: [Row]   -- ^ exactly @frameHeight@ rows, each exactly @frameCols@ columns wide
  } deriving (Eq, Show)

-- | The largest frame in either direction. A terminal can report any 16-bit size and an environment variable can
-- say anything, yet presenting a frame costs time and memory proportional to its area; 2048 x 2048 is far beyond
-- any real window (a 4K screen at a tiny font is a few hundred columns) and presents in a fraction of a second.
maxDimension :: Int
maxDimension = 2048

-- | Force a size into @[0, 'maxDimension']@.
clampDimension :: Int -> Int
clampDimension = max 0 . min maxDimension

-- | A terminal size taken from TEXT (the COLUMNS / LINES environment variables): decimal digits only, at most
-- five of them, so it can neither be negative nor overflow (@reads@ at 'Int' silently wraps), and zero means
-- "unknown". A value above 'maxDimension' is clamped to it.
parseDimension :: String -> Maybe Int
parseDimension s
  | not (null s), length s <= 5, all isDigit s, n > 0 = Just (clampDimension n)
  | otherwise = Nothing
  where n = read s :: Int

-- | Rows are re-fitted to the width, and the list is padded or cut to the height. Both sizes are clamped to
-- @[0, 'maxDimension']@.
mkFrame :: Attr -> Int -> Int -> [Row] -> Frame
mkFrame pad c r rs = Frame c' r' (take r' (map (mkRow pad c' . rowCells) rs ++ repeat (mkRow pad c' [])))
  where
    c' = clampDimension c
    r' = clampDimension r

-- | A frame of blank cells in the given attributes: @blankFrame pad columns rows@. The size is clamped like 'mkFrame'.
blankFrame :: Attr -> Int -> Int -> Frame
blankFrame pad c r = mkFrame pad c r []
