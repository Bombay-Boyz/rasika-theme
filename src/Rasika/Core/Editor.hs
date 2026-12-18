-- | Editor-surface scopes: the things an editor paints that are not source tokens. Each scope names a
-- 'Paint' — a swatch, or a flat tint of one swatch over another — never an RGB literal.
-- Tints exist because selection and hover washes must keep text legible on top of them; "Rasika.Core.Contrast" audits
-- every text meaning against the selection tint, so changing 'selectionPercent' is checked, not guessed.
module Rasika.Core.Editor (UiScope (..), Paint (..), uiPaint, paintRgb, selectionPercent, selectionRgb) where

import Rasika.Core.Brand (Mode (..), Swatch (..), swatch)
import Rasika.Core.Colour (Rgb, mix)

data Paint = Pure Swatch | Tint Int Swatch Swatch deriving (Eq, Show)  -- ^ @Tint p a b@: p% of a over b

-- | A surface of an editor or terminal UI (selection, cursor, line numbers, diff marks…) whose colour is not a text
-- meaning. See @uiPaint@.
data UiScope
  = Selection | CurrentLine | LineNumber | ActiveLineNumber | Cursor | ActiveTabMarker
  | DiffAdded | DiffRemoved | DiffChanged
  | StatusPassed | StatusBuilding | StatusHole | StatusFailed
  | GhciPrompt | GhciOutput | GhciError
  deriving (Eq, Ord, Show, Enum, Bounded)

-- | Violet over Ink. Dark can carry 15% and every text meaning keeps 4.5:1. Light's text is already nearer the
-- threshold, so its wash is 8%: the strongest at which every text meaning, comments included, keeps 4.5:1 on it
-- ('Rasika.Core.Contrast' audits this; the selection wash is the tightest backdrop of all).
selectionPercent :: Mode -> Int
selectionPercent = \case Dark -> 15; Light -> 8

-- | Saffron marks "you are here": the cursor and active-tab marker in the guide's raw saffron, the active line
-- number and REPL prompt (text) in its text-safe tier;
-- chili marks only what must be fixed; cardamom what passed. Line numbers are the guide's comment colour.
uiPaint :: Mode -> UiScope -> Paint
uiPaint m = \case
  Selection -> Tint (selectionPercent m) Violet Ink
  CurrentLine -> Pure Raised
  LineNumber -> Pure SynComment
  ActiveLineNumber -> Pure SaffronInk
  Cursor -> Pure SaffronMark      -- HTML guide .caret is raw saffron; SaffronMark is saffron in Dark and its 3:1 cousin in Light (D4)
  ActiveTabMarker -> Pure SaffronMark -- HTML guide .tab.on / .rail .b.on are raw saffron; see Cursor
  DiffAdded -> Pure CardamomInk
  DiffRemoved -> Pure Chili
  DiffChanged -> Pure Indigo
  StatusPassed -> Pure CardamomInk
  StatusBuilding -> Pure Indigo
  StatusHole -> Pure Chili
  StatusFailed -> Pure Chili
  GhciPrompt -> Pure SaffronInk
  GhciOutput -> Pure Muted
  GhciError -> Pure Chili

paintRgb :: Mode -> Paint -> Rgb
paintRgb m = \case
  Pure s -> swatch m s
  Tint p a b -> mix p (swatch m a) (swatch m b)

selectionRgb :: Mode -> Rgb
selectionRgb m = paintRgb m (uiPaint m Selection)
