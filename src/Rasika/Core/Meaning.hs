-- | The semantic grammar — the heart of the system.
--
-- Violet means /do this/, saffron /you are here/, chili /fix this/, cardamom /this succeeded/, indigo
-- /information, reference/. 'meaning' is mode-independent: dark and light share ONE grammar, and the editor
-- and the website resolve the same 'Action', 'Focus', 'Type' — never "editor violet" vs "website violet".
module Rasika.Core.Meaning (Meaning (..), Ground (..), meaning, groundSwatch) where

import Rasika.Core.Brand (Swatch (..))

data Meaning
  = Foreground | Subtle | Border
  | Action | Focus | Current | Success | Warning | Error | Info | Link | Hole
  | Type | Constructor | Function | Keyword | Literal | Number | Pragma | Comment
  deriving (Eq, Ord, Show, Enum, Bounded)

meaning :: Meaning -> Swatch
meaning = \case
  Foreground -> Text;  Subtle -> Muted;  Border -> Line
  Action -> Violet;    Focus -> Violet;   Type -> Violet;  Constructor -> Violet
  Current -> SaffronInk; Warning -> SaffronInk; Keyword -> SaffronInk
  Success -> CardamomInk; Literal -> CardamomInk
  Error -> Chili;      Hole -> Chili
  Info -> Indigo;      Link -> Indigo;    Function -> Indigo
  Number -> Lotus;     Pragma -> Lotus;   Comment -> Muted

-- | Depth without shadows (PDF p.9): there are exactly three planes, and no constructor for a shadow.
data Ground = Floor | Plane | Lift deriving (Eq, Ord, Show, Enum, Bounded)

-- | Floor: editor background. Plane: panels, sidebars. Lift: hover, menus, current line.
groundSwatch :: Ground -> Swatch
groundSwatch = \case Floor -> Ink; Plane -> Surface; Lift -> Raised
