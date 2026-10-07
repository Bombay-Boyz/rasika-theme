-- | The semantic grammar — the heart of the system.
--
-- Violet means /do this/, saffron /you are here/, chili /fix this/, cardamom /this succeeded/, indigo
-- /information, reference/. 'meaning' is mode-independent: dark and light share ONE grammar, and the editor
-- and the website resolve the same 'Action', 'Focus', 'Type' — never "editor violet" vs "website violet".
--
-- 'Current' is the raw saffron the guide paints its caret, active-tab and rail markers with in BOTH themes
-- (a mark, not text); 'Warning' and 'Keyword' are text and use the legible 'SaffronInk' tier.
--
-- 'Type'…'Comment' resolve to the guide's tuned syntax tier ('SynType' …): the same hue family as their
-- namesake (types are violet, functions indigo, strings cardamom, numbers lotus) at the lightness the guide
-- chose for code on Ink. 'OnAction' and 'OnCurrent' are the text colours that sit ON a violet or saffron fill.
module Rasika.Core.Meaning (Meaning (..), Ground (..), meaning, groundSwatch) where

import Rasika.Core.Brand (Swatch (..))

data Meaning
  = Foreground | Subtle | Border
  | Action | Focus | Current | Success | Warning | Error | Info | Link | Hole
  | OnAction | OnCurrent
  | Type | Constructor | Function | Keyword | Literal | Number | Pragma | Operator | Comment
  deriving (Eq, Ord, Show, Enum, Bounded)

meaning :: Meaning -> Swatch
meaning = \case
  Foreground -> Text;  Subtle -> Muted;  Border -> Line
  Action -> Violet;    Focus -> Violet
  OnAction -> OnViolet; OnCurrent -> OnSaffron
  Current -> Saffron; Warning -> SaffronInk; Keyword -> SaffronInk
  Success -> CardamomInk
  Error -> Chili;      Hole -> Chili
  Info -> Indigo;      Link -> Indigo
  Type -> SynType;     Constructor -> SynType;  Function -> SynFunction
  Literal -> SynString; Number -> SynNumber;    Pragma -> SynNumber
  Operator -> SynOperator; Comment -> SynComment

-- | Depth without shadows (PDF p.9): there are exactly three planes, and no constructor for a shadow.
data Ground = Floor | Plane | Lift deriving (Eq, Ord, Show, Enum, Bounded)

-- | Floor: editor background. Plane: panels, sidebars. Lift: hover, menus, current line.
groundSwatch :: Ground -> Swatch
groundSwatch = \case Floor -> Ink; Plane -> Surface; Lift -> Raised
