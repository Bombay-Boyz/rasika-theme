{-# LANGUAGE OverloadedStrings #-}
-- | Frames to bytes, with the state that makes it incremental: the last frame shown, the terminal's current
-- attribute (pen) and cursor. PURE: the effectful port only writes what this returns.
--
-- Law (property-tested through the byte emulator): after presenting any sequence of frames, a terminal that
-- received exactly the returned bytes shows the last frame and has its cursor where asked — wherever it
-- started, because the first present (or one after 'invalidate', e.g. a resize) clears the screen first.
--
-- A non-empty update is wrapped in synchronized output (DEC mode 2026, ignored where unsupported) with the cursor
-- hidden while drawing, which is what makes a frame appear atomically instead of tearing.
module Rasika.Terminal.Present (Presenter, initialPresenter, invalidate, present) where

import Data.ByteString (ByteString)
import Data.Maybe (fromMaybe)
import Rasika.Terminal.Attr (Attr, plain)
import Rasika.Terminal.Diff (diffFrame, encode)
import Rasika.Terminal.Frame (Frame, blankFrame, frameCols, frameHeight)
import Rasika.Terminal.Input.Encode (encodeUtf8)

-- | What the presenter remembers so that each draw sends only the difference: the last frame shown, the attributes
-- the terminal is currently set to, and the last cursor position it was given.
data Presenter = Presenter
  { lastFrame :: Maybe Frame                  -- ^ the frame on screen, if one has been drawn
  , pen :: Attr                               -- ^ the attributes the terminal is currently in
  , lastCursor :: Maybe (Maybe (Int, Int))    -- ^ the last cursor request: never given, hidden, or placed
  }

-- | Nothing drawn yet, so the first draw paints everything.
initialPresenter :: Presenter
initialPresenter = Presenter Nothing plain Nothing

-- | The screen's content is no longer known (resize, suspend, foreign output): the next present repaints it all.
invalidate :: Presenter -> Presenter
invalidate p = p {lastFrame = Nothing, lastCursor = Nothing}

-- | @present p frame cursor@: bytes to write, and the new state. @cursor@ is 0-based (row, column) or hidden. A
-- cursor outside the frame is clamped into it (it can never produce a malformed sequence), and with an empty frame
-- there is nowhere to put it, so it is hidden.
present :: Presenter -> Frame -> Maybe (Int, Int) -> (ByteString, Presenter)
present p f requested = (bytes, p {lastFrame = Just f, pen = pen', lastCursor = Just cur})
  where
    cur = clampCursor f requested
    ops = diffFrame (fromMaybe (blankFrame plain 0 0) (lastFrame p)) f
    (body, pen') = encode (pen p) ops
    unchanged = null ops && lastCursor p == Just cur
    bytes
      | unchanged = ""
      | null ops = encodeUtf8 (place cur)
      | otherwise = encodeUtf8 ("\ESC[?2026h\ESC[?25l" ++ body ++ place cur ++ "\ESC[?2026l")
    clampCursor fr = \case
      Just (r, c) | frameHeight fr > 0 && frameCols fr > 0 ->
        Just (max 0 (min (frameHeight fr - 1) r), max 0 (min (frameCols fr - 1) c))
      _ -> Nothing
    place Nothing = "\ESC[?25l"
    place (Just (r, c)) = "\ESC[" ++ show (r + 1) ++ ";" ++ show (c + 1) ++ "H\ESC[?25h"
