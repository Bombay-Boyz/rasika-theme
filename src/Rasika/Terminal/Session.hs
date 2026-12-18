{-# LANGUAGE OverloadedStrings #-}
-- | The terminal modes a session turns on and, symmetrically, off again — as PURE bytes, so the symmetry is a
-- tested law and not a hope. Order matters: 'leaveBytes' undoes 'enterBytes' in reverse (after first ending any
-- synchronized output a presenter left open).
--
-- Autowrap is always disabled (the diff never relies on it, and a write into the last cell must not scroll).
-- The kitty keyboard flags pushed are 1 (disambiguate escape codes) and 2 (report press, repeat, release); a
-- terminal that does not know the sequence ignores it. Probe first (CSI ? u) if you must know. Inside tmux the
-- terminal-level modes need passthrough.
module Rasika.Terminal.Session (Modes (..), defaultModes, enterBytes, leaveBytes) where

import Data.ByteString (ByteString)
import qualified Data.ByteString as BS

-- | Which terminal modes a program switches on for its session. 'leaveBytes' undoes 'enterBytes' in reverse order and
-- always restores the cursor and attributes.
data Modes = Modes
  { altScreen :: Bool       -- ^ use the alternate screen (the shell's scrollback is untouched)
  , mouse :: Bool           -- ^ report mouse events
  , bracketedPaste :: Bool  -- ^ deliver pastes as one event, not as typed keys
  , focusEvents :: Bool     -- ^ report the terminal gaining and losing focus
  , kittyKeys :: Bool       -- ^ ask for the kitty keyboard protocol (key releases and unambiguous keys)
  }
  deriving (Eq, Show)

-- | Every mode on.
defaultModes :: Modes
defaultModes = Modes True True True True True

-- | The bytes that switch the selected modes on, in a fixed order.
enterBytes :: Modes -> ByteString
enterBytes m = BS.concat $
  ["\ESC[?1049h" | altScreen m] ++ ["\ESC[?7l"] ++ ["\ESC[?1002h\ESC[?1006h" | mouse m]
  ++ ["\ESC[?2004h" | bracketedPaste m] ++ ["\ESC[?1004h" | focusEvents m] ++ ["\ESC[>3u" | kittyKeys m]

-- | Always ends with the cursor shown and attributes reset, whatever the modes: a crashed editor must not leave
-- an invisible cursor behind. It also always BEGINS by ending synchronized output (DEC mode 2026): a frame
-- ('Rasika.Terminal.Present.present') is bracketed by 2026 set/reset, so a write cut short between them would leave
-- the terminal buffering updates, and the restore bytes below would not show. Terminals that do not know the mode
-- ignore it, and resetting a mode that is not set is harmless.
leaveBytes :: Modes -> ByteString
leaveBytes m = BS.concat $
  ["\ESC[?2026l"] ++ ["\ESC[<u" | kittyKeys m] ++ ["\ESC[?1004l" | focusEvents m] ++ ["\ESC[?2004l" | bracketedPaste m]
  ++ ["\ESC[?1006l\ESC[?1002l" | mouse m] ++ ["\ESC[?7h", "\ESC[?25h", "\ESC[0m"] ++ ["\ESC[?1049l" | altScreen m]
