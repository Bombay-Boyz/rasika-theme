-- | What the terminal can do, decided by a PURE function of the environment: no probing, no IO, no
-- surprises in tests. 'Depth' is ordered, so "at least 256 colours" is @depth >= Xterm256@.
--
-- Rules, in order: a non-empty @NO_COLOR@ or @TERM=dumb@ means no colour (attributes still apply: NO_COLOR
-- is about colour, not emphasis); @COLORTERM@ = truecolor/24bit, or a terminal known to support it, means
-- 24-bit; a @TERM@ mentioning 256 means the xterm cube; anything else gets the sixteen ANSI slots.
-- The curly underline is claimed only for terminals known to draw it (a terminal that does not will show a
-- plain underline, so the cue survives either way); @RASIKA_CURLY=1|0@ overrides.
module Rasika.Terminal.Caps (Depth (..), Caps (..), detect) where

import Data.List (isInfixOf)
import Data.Maybe (fromMaybe, isJust)
import Text.Read (readMaybe)

data Depth = NoColour | Ansi16 | Xterm256 | TrueColour deriving (Eq, Ord, Show, Enum, Bounded)

data Caps = Caps { depth :: Depth, curly :: Bool, italics :: Bool } deriving (Eq, Show)

detect :: [(String, String)] -> Caps
detect env = Caps colour curliness (term `notElem` ["linux", "dumb"])
  where
    get k = lookup k env
    set k = maybe False (not . null) (get k)
    term = fromMaybe "" (get "TERM")
    known = any (`isInfixOf` term) ["kitty", "alacritty", "wezterm", "ghostty", "foot"]
    colour
      | set "NO_COLOR" || term == "dumb" = NoColour
      | get "COLORTERM" `elem` map Just ["truecolor", "24bit"] || known || set "WT_SESSION" = TrueColour
      | "256" `isInfixOf` term = Xterm256
      | otherwise = Ansi16
    curliness = case get "RASIKA_CURLY" of
      Just v -> v == "1"
      Nothing -> known || set "KITTY_WINDOW_ID" || set "WT_SESSION" || get "TERM_PROGRAM" `elem` map Just ["WezTerm", "iTerm.app", "ghostty"]
        || isJust (get "VTE_VERSION" >>= readMaybe @Int >>= \v -> if v >= 5200 then Just v else Nothing)
