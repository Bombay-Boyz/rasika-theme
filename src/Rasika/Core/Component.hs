-- | Visual CONTRACTS, not widgets. @visual c s@ says how component @c@ looks in state @s@; behaviour belongs
-- to the application. The 31×12 table is not stored — it is /derived/: a component has a 'Kind', a kind has a
-- base look, and each state is a small pure edit ('inState'). Adding a state or kind updates every adapter.
--
-- Extension discipline (0.2): 'Component' is a closed sum (this system owns the vocabulary).
module Rasika.Core.Component
  ( Component (..), State (..), Kind (..), Visual (..), kind, radius, base, inState, visual
  ) where

import Rasika.Core.Meaning (Ground (..))
import qualified Rasika.Core.Meaning as M
import Rasika.Core.Scale (Radius (..))

data Component
  = Button | IconButton | Input | Select | Checkbox | Radio | Tabs | Tab
  | Panel | Card | Dialog | Tooltip | Menu | ContextMenu | StatusBar | StatusChip | Badge | Toast | Notification
  | Sidebar | Toolbar | CommandPalette | Tree | List | Table | CodeBlock | CodeEditor | Terminal | Diff
  | Diagnostic | TypeTooltip
  deriving (Eq, Ord, Show, Enum, Bounded)

-- | Declared in cascade order: later states win, so 'Disabled' is last and always overrides.
data State
  = Normal | Hover | Focus | Active | Selected | Current | Modified | Error | Warning | Success | Info | Disabled
  deriving (Eq, Ord, Show, Enum, Bounded)

data Kind = Control | Container | Overlay | Indicator | Editor deriving (Eq, Ord, Show, Enum, Bounded)

-- | Fill sits on a 'Ground'; content and edge carry 'Meaning'.
data Visual = Visual { fill :: Ground, content :: M.Meaning, edge :: M.Meaning } deriving (Eq, Show)

kind :: Component -> Kind
kind = \case
  Button -> Control; IconButton -> Control; Input -> Control; Select -> Control; Checkbox -> Control
  Radio -> Control; Tabs -> Control; Tab -> Control
  Panel -> Container; Card -> Container; Tooltip -> Container; TypeTooltip -> Container; Toast -> Container
  Notification -> Container; Sidebar -> Container; Toolbar -> Container; StatusBar -> Container
  Tree -> Container; List -> Container; Table -> Container; CodeBlock -> Container; Diagnostic -> Container
  Dialog -> Overlay; Menu -> Overlay; ContextMenu -> Overlay; CommandPalette -> Overlay
  StatusChip -> Indicator; Badge -> Indicator
  CodeEditor -> Editor; Terminal -> Editor; Diff -> Editor

-- | Restrained: controls 6, panels 12, dialogs 16 (PDF p.9); indicators 4; editor surfaces run flush.
radius :: Component -> Radius
radius c = case kind c of
  Control -> RControl; Container -> RPanel; Indicator -> RSmall; Editor -> RFlush
  Overlay -> if c == CommandPalette || c == Dialog then RDialog else RPanel

-- | Default plane per kind; edges are hairlines in 'Border'.
base :: Component -> Visual
base c = Visual (case kind c of Editor -> Floor; Overlay -> Lift; _ -> Plane) M.Foreground M.Border

-- | Each state is an edit. Signals recolour the edge of anything, and additionally the text of an
-- 'Indicator' (whose job is to speak). Idempotent: @inState k s . inState k s = inState k s@.
inState :: Kind -> State -> Visual -> Visual
inState k s v = case s of
  Normal -> v
  Hover -> v {fill = Lift}                           -- Raised is "hover" (PDF p.3)
  Focus -> v {edge = M.Focus}                        -- violet: this will take input
  Active -> v {edge = M.Action, content = M.Action}  -- violet: do this
  Selected -> v {fill = Lift, edge = M.Action}
  Current -> v {edge = M.Current}                    -- saffron: you are here
  Modified -> signal M.Info
  Error -> signal M.Error
  Warning -> signal M.Warning
  Success -> signal M.Success
  Info -> signal M.Info
  Disabled -> v {content = M.Subtle, edge = M.Border}
  where signal m = v {edge = m, content = if k == Indicator then m else content v}

visual :: Component -> State -> Visual
visual c s = inState (kind c) s (base c)
