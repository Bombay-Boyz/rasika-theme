-- | What the terminal can do, decided by a PURE function of the environment: no probing, no IO, no
-- surprises in tests. 'Depth' is ordered, so "at least 256 colours" is @depth >= Xterm256@.
--
-- Rules, in order: a non-empty @NO_COLOR@ or @TERM=dumb@ means no colour (attributes still apply: NO_COLOR
-- is about colour, not emphasis); @COLORTERM@ = truecolor/24bit, or a terminal known to support it, means
-- 24-bit; a @TERM@ mentioning 256 means the xterm cube; anything else gets the sixteen ANSI slots.
-- The curly underline is claimed only for terminals known to draw it (a terminal that does not will show a
-- plain underline, so the cue survives either way); @RASIKA_CURLY=1|0@ overrides.
module Rasika.Terminal.Caps (Depth (..), Caps (..), detect, detectOutput) where

import Data.List (isInfixOf)
import Data.Maybe (fromMaybe, isJust)
import Text.Read (readMaybe)

-- | What a program that WRITES to a handle should do, as a pure function of "is that handle a terminal?" and the
-- environment. 'Nothing' means: write plain text with no escape sequences at all (a pipe, a file, a log), because
-- 'Caps' cannot express "no attributes" (an underline or italic still carries meaning at 'NoColour').
--
-- Rules, in order:
--
-- 1. Not a terminal, and colour not forced: 'Nothing'.
-- 2. Forced means @FORCE_COLOR@ or @CLICOLOR_FORCE@ is set to anything non-empty other than @0@.
-- 3. @CLICOLOR=0@ turns colour off on a terminal, unless forced.
-- 4. Otherwise 'detect' decides the depth. @NO_COLOR@ and @TERM=dumb@ still win over a force, as in 'detect'.
--
-- For a terminal this is 'detect' with the same answer, so an editor that owns its screen can keep using 'detect'.
detectOutput :: Bool -> [(String, String)] -> Maybe Caps
detectOutput isTty env
  | not isTty && not forced = Nothing
  | clicolorOff && not forced = Just base {depth = NoColour}
  | otherwise = Just base
  where
    base = detect env
    forced = any truthy ["FORCE_COLOR", "CLICOLOR_FORCE"]
    clicolorOff = lookup "CLICOLOR" env == Just "0"
    truthy k = maybe False (\v -> not (null v) && v /= "0") (lookup k env)

-- | How many colours the terminal can show, least to most. The ordering is meaningful: @d >= Xterm256@ reads naturally.
data Depth = NoColour | Ansi16 | Xterm256 | TrueColour deriving (Eq, Ord, Show, Enum, Bounded)

-- | What a terminal can display.
data Caps = Caps
  { depth :: Depth    -- ^ colour depth
  , curly :: Bool     -- ^ curly underlines (otherwise straight)
  , italics :: Bool   -- ^ italic text
  } deriving (Eq, Show)

-- | Capabilities from an environment (@COLORTERM@, @TERM@, @NO_COLOR@, …), as a pure function of the variables passed in.
-- It does not look at the output stream: see @detectOutput@ for the pipe and terminal rules.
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
