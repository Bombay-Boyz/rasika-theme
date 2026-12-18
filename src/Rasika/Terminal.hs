-- | The terminal integration layer: a theme, resolved ONCE against what the terminal can do, into plain
-- 'Attr' values an editor's render loop can look up in O(1) and diff with 'Rasika.Terminal.Attr.diff'.
--
-- Library-agnostic by construction. An adapter for a TUI library (vty, brick, ansi-terminal, notcurses…)
-- is a function @Attr -> TheirAttr@ — one case per 'Colour' constructor — and nothing else.
--
-- Degradation keeps the grammar, not the nearest colour (as the brand's meanings, not their RGB, decide):
--
-- > TrueColour  every swatch exact
-- > Xterm256    nearest cube/grey entry
-- > Ansi16      one distinct slot per MEANING; backgrounds are left to the terminal
-- > NoColour    no colour at all; italic and underline still carry comments and holes
--
-- The WCAG contrast audit ('Rasika.Core.Contrast') covers the 24-bit palette. At 'Ansi16' the colours are the USER's
-- terminal palette, which no library can audit (bright black, ANSI 8, is invisible in some popular schemes); the
-- grammar survives, the ratio is not guaranteed. 'enter' / 'withTheme' replace the sixteen slots with the brand's
-- own where the terminal honours OSC 4, which restores the audited colours; where it does not, test the terminal.
module Rasika.Terminal
  ( module Rasika.Terminal.Caps, module Rasika.Terminal.Attr
  , Resolved, resolve, detectEnv, detectFor, caps, baseAttr, syntaxAttr, meaningAttr, severityAttr, uiFg, uiBg, groundColour
  , Look (..), look, swatchColour, onBg, enter, leave, withTheme, withThemeWith
  , PaletteScope (..), enterWith, leaveWith
  ) where

import Control.Exception (IOException, bracket_, onException, try)
import Control.Monad (unless, void)
import Data.Array (Array, listArray, (!))
import Numeric (showHex)
import System.Environment (getEnvironment)
import System.IO (Handle, hIsTerminalDevice)
import Rasika.Core.Brand (Swatch (..))
import Rasika.Core.Colour (Rgb (..), nearestXterm)
import Rasika.Core.Component (Component, Fill (..), State, Visual (content, fill), visual)
import qualified Rasika.Core.Component as Visual
import Rasika.Core.Diagnostic (Appearance (..), Severity, appearance)
import Rasika.Core.Editor (Paint (..), UiScope (..), paintRgb, uiPaint)
import Rasika.Core.Meaning (Ground (..), Meaning, groundSwatch, meaning)
import Rasika.Core.Palette16 (ansi16, ansiSlot)
import Rasika.Core.Style (Line (..), Slant (..), Style (..))
import qualified Rasika.Core.Style as St
import Rasika.Core.Syntax (Syntax, syntaxStyle)
import Rasika.Core.Theme (Theme, raw, themeMode, uiColour)
import Rasika.Core.Token (everything)
import Rasika.Terminal.Attr
import Rasika.Terminal.Caps

-- | A theme made concrete for one terminal: every question a program asks ("what attributes for a keyword?") answered
-- once, at the terminal's colour depth, so drawing code does no colour arithmetic.
data Resolved = Resolved
  { caps :: Caps                              -- ^ the capabilities it was resolved for
  , rTheme :: Theme                           -- ^ the theme it was resolved from
  , baseAttr :: Attr                          -- ^ ordinary text on the canvas
  , syntaxAttr :: Syntax -> Attr              -- ^ attributes for a syntax class
  , meaningAttr :: Meaning -> Attr            -- ^ attributes for a meaning
  , severityAttr :: Severity -> Attr          -- ^ attributes for a diagnostic severity
  , uiFg :: UiScope -> Colour                 -- ^ foreground of an editor surface
  , uiBg :: UiScope -> Colour                 -- ^ background of an editor surface
  , groundColour :: Ground -> Colour          -- ^ background of a ground
  , look :: Component -> State -> Look        -- ^ a component in a state
  }

-- | A component's visual contract made concrete for a terminal: the cell attributes for its body, and the
-- colour its hairline border takes (draw borders with box-drawing characters in 'border').
data Look = Look { body :: Attr, border :: Colour } deriving (Eq, Show)

-- | Edge: read the real environment (the only IO here; the decision itself is 'detect').
detectEnv :: IO Caps
detectEnv = detect <$> getEnvironment

-- | What to do when writing to this handle: 'Nothing' means it is not a terminal and colour is not forced, so write
-- plain text with no escape sequences; 'Just' gives the capabilities. The decision itself is the pure
-- 'Rasika.Terminal.Caps.detectOutput'; this reads the handle and the environment.
detectFor :: Handle -> IO (Maybe Caps)
detectFor h = detectOutput <$> hIsTerminalDevice h <*> getEnvironment

-- | A finite function tabulated once: lookup is an array index, and @memo f = f@ (property-tested), so the
-- bounds are never exceeded: the index is @fromEnum@ of a value of the very type that sized the array.
memo :: forall a b. (Enum a, Bounded a) => (a -> b) -> a -> b
memo f = \k -> table ! fromEnum k
  where
    keys = everything :: [a]
    table = listArray (0, length keys - 1) (map f keys) :: Array Int b

-- | Tabulate a function of two enumerations, as 'memo' does for one.
memo2 :: forall a b r. (Enum a, Bounded a, Enum b, Bounded b) => (a -> b -> r) -> a -> b -> r
memo2 f = \x y -> table ! (fromEnum x * width + fromEnum y)
  where
    xs = everything :: [a]
    ys = everything :: [b]
    width = length ys
    table = listArray (0, length xs * width - 1) [f x y | x <- xs, y <- ys] :: Array Int r

-- | Foreground colour of a swatch at this depth.
swatchColour :: Resolved -> Swatch -> Colour
swatchColour r = colourOf (caps r) (rTheme r)

colourOf :: Caps -> Theme -> Swatch -> Colour
colourOf c th s = case depth c of
  NoColour -> Default
  Ansi16 -> ansiColour s
  Xterm256 -> Cube (fromIntegral (nearestXterm rgb))
  TrueColour -> Direct rgb
  where rgb = raw th s

-- | A background is painted only where the terminal can show a true plane: 256 colours and up.
planeColour :: Caps -> Rgb -> Colour
planeColour c rgb = case depth c of
  TrueColour -> Direct rgb
  Xterm256 -> Cube (fromIntegral (nearestXterm rgb))
  _ -> Default

-- | One distinct ANSI slot per meaning-bearing swatch; the terminal's own foreground for text and planes.
-- The table is 'Rasika.Core.Palette16.ansiSlot', so the canon, the generated tokens and this module cannot disagree.
ansiColour :: Swatch -> Colour
ansiColour = maybe Default Ansi . ansiSlot

styleAttr :: Caps -> Theme -> Style -> Attr
styleAttr c th st = Attr (colourOf c th (meaning (tone st))) Default (slant st == Italic && italics c) underline
  where
    underline = case line st of
      NoLine -> NoUnder
      Underline -> Straight
      Wavy -> if curly c then Curly else Straight

-- | Every lookup is tabulated at 'resolve' time; per-cell cost in the render loop is one array read.
resolve :: Caps -> Theme -> Resolved
resolve c th = Resolved c th floorAttr
  (memo (onBg floorBg . styleAttr c th . syntaxStyle))
  (memo (onBg floorBg . styleAttr c th . St.plain))
  (memo (\s -> let a = appearance s in onBg floorBg (styleAttr c th (Style (aTone a) Upright (aLine a)))))
  (memo (\u -> case uiPaint (themeMode th) u of
            Pure s -> colourOf c th s
            Tint {} -> planeColour c (uiColour th u)))
  (memo (planeColour c . paintRgb (themeMode th) . uiPaint (themeMode th)))
  (memo (planeColour c . raw th . groundSwatch))
  (memo2 (\comp st -> lookOf c th (visual comp st)))
  where
    floorBg = planeColour c (raw th Ink)
    floorAttr = Attr (colourOf c th Text) floorBg False NoUnder

-- | A 'Visual' at this depth. Flat planes follow the plane rule (none below 256 colours); a SOLID fill is a signal
-- ("do this") and is kept at every depth that has colour.
lookOf :: Caps -> Theme -> Visual -> Look
lookOf c th v = Look (Attr (swatchOf (content v)) fillColour False NoUnder) (swatchOf (Visual.edge v))
  where
    swatchOf = colourOf c th . meaning
    fillColour = case fill v of
      Flat g -> planeColour c (raw th (groundSwatch g))
      Solid m -> swatchOf m

-- | The same attributes on a different background.
onBg :: Colour -> Attr -> Attr
onBg b a = a {bg = b}

-- | The parts of the terminal's own configuration that 'enterWith' may change. A program that prints into the user's
-- scrollback (a build tool, a CLI) should change none of them: foreground colours alone are enough. A full-screen
-- editor that owns the screen may change all of them ('enter').
data PaletteScope = ScopeForeground | ScopeBackground | ScopeCursor | ScopeAnsi16
  deriving (Eq, Ord, Show, Enum, Bounded)

-- | Session start for the chosen scopes: the brand's foreground, background and cursor colours (OSC 10/11/12) and the
-- sixteen ANSI slots (OSC 4). Always emitted in that order, whatever order or repetition the caller gives. Empty when
-- colour is off or no scope is chosen. Terminals ignore sequences they do not know. Inside tmux these need
-- passthrough. Pair every 'enterWith' with a 'leaveWith' of the same scopes.
enterWith :: [PaletteScope] -> Caps -> Theme -> String
enterWith scopes c th
  | depth c == NoColour = ""
  | otherwise = concat
      ([osc "10" (raw th Text) | has ScopeForeground]
        ++ [osc "11" (raw th Ink) | has ScopeBackground]
        ++ [osc "12" (uiColour th Cursor) | has ScopeCursor]
        ++ [osc ("4;" ++ show i) rgb | has ScopeAnsi16, (i, (_, rgb)) <- zip [0 :: Int ..] (ansi16 (themeMode th))])
  where has s = s `elem` scopes

-- | Session start for every scope: what a full-screen editor wants. Pair every 'enter' with 'leave'.
enter :: Caps -> Theme -> String
enter = enterWith everything

-- | Session end for the chosen scopes: RESET each to the terminal's own configured default (OSC 104 for the palette,
-- 110, 111, 112 for foreground, background and cursor). The contract is a reset, not a restore: colours that something
-- changed dynamically before 'enterWith' (a script, another program) are not recovered, because that would need the
-- previous values queried and saved, which not every terminal can answer. The sequences are fixed and tested.
leaveWith :: [PaletteScope] -> Caps -> String
leaveWith scopes c
  | depth c == NoColour = ""
  | otherwise = concat ["\ESC]" ++ n ++ "\ESC\\" | n <- [n' | (sc, n') <- resets, sc `elem` scopes]]
  where resets = [(ScopeAnsi16, "104"), (ScopeForeground, "110"), (ScopeBackground, "111"), (ScopeCursor, "112")]

-- | Session end for every scope.
leave :: Caps -> String
leave = leaveWith everything

-- | Run an action with the theme's colours applied, and ALWAYS reset them afterwards: on a normal return, on an
-- exception, and when the process is told to stop (an asynchronous exception unwinds through here), so a crash
-- cannot leave the user's terminal recoloured. @write@ is how bytes reach the terminal (e.g. 'Rasika.Terminal.Port.portWrite',
-- or @putStr@). The reset is best effort: if the terminal is already gone (a closed pipe) the failure to write it is
-- swallowed, so it can never replace the exception that is actually unwinding. Every scope: what a full-screen editor
-- wants; a program that prints into the user's scrollback should use 'withThemeWith' with fewer.
withTheme :: (String -> IO ()) -> Caps -> Theme -> IO a -> IO a
withTheme = withThemeWith everything

-- | 'withTheme' for the chosen scopes only: 'enterWith' on the way in, the matching 'leaveWith' on EVERY way out.
withThemeWith :: [PaletteScope] -> (String -> IO ()) -> Caps -> Theme -> IO a -> IO a
withThemeWith scopes write c th = bracket_ (put (enterWith scopes c th) `onException` restore) restore
  where
    put s = unless (null s) (write s)
    restore = void (try (put (leaveWith scopes c)) :: IO (Either IOException ()))

osc :: String -> Rgb -> String
osc n (Rgb r g b) = "\ESC]" ++ n ++ ";rgb:" ++ two r ++ "/" ++ two g ++ "/" ++ two b ++ "\ESC\\"
  where two w = let h = showHex w "" in replicate (2 - length h) '0' ++ h
