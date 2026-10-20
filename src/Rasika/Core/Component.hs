-- | Visual CONTRACTS, not widgets. @visual c s@ says how component @c@ looks in state @s@; behaviour belongs
-- to the application. The 31×12 table is not stored — it is /derived/: a component has a 'Kind', a kind has a
-- base look, and each state is a small pure edit ('inState'). Adding a state or kind updates every adapter.
--
-- Extension discipline (0.2): 'Component' is a closed sum (this system owns the vocabulary).
module Rasika.Core.Component
  ( Component (..), State (..), Kind (..), Fill (..), Visual (..), kind, radius, essentialBoundary, base, inState, visual
  ) where

import Rasika.Core.Meaning (Ground (..))
import qualified Rasika.Core.Meaning as M
import Rasika.Core.Scale (Radius (..))

data Component
  = Button | PrimaryButton | IconButton | Input | Select | Checkbox | Radio | Tabs | Tab
  | Panel | Card | Dialog | Tooltip | Menu | ContextMenu | StatusBar | StatusChip | Badge | Toast | Notification
  | Sidebar | Toolbar | CommandPalette | Tree | List | Table | CodeBlock | CodeEditor | Terminal | Diff
  | Diagnostic | TypeTooltip
  deriving (Eq, Ord, Show, Enum, Bounded)

-- | Declared in cascade order: later states win, so 'Disabled' is last and always overrides.
data State
  = Normal | Hover | Focus | Active | Selected | Current | Modified | Error | Warning | Success | Info | Disabled
  deriving (Eq, Ord, Show, Enum, Bounded)

data Kind = Control | Container | Overlay | Indicator | Editor deriving (Eq, Ord, Show, Enum, Bounded)

-- | A fill is either a flat plane (depth without shadows) or a solid signal colour (violet: the thing to act on).
data Fill = Flat Ground | Solid M.Meaning deriving (Eq, Show)

-- | Content and edge carry 'M.Meaning'; text on a 'Solid' fill uses the matching @On…@ meaning.
data Visual = Visual { fill :: Fill, content :: M.Meaning, edge :: M.Meaning } deriving (Eq, Show)

kind :: Component -> Kind
kind = \case
  Button -> Control; PrimaryButton -> Control; IconButton -> Control; Input -> Control; Select -> Control; Checkbox -> Control
  Radio -> Control; Tabs -> Control; Tab -> Control
  Panel -> Container; Card -> Container; Tooltip -> Container; TypeTooltip -> Container; Toast -> Container
  Notification -> Container; Sidebar -> Container; Toolbar -> Container; StatusBar -> Container
  Tree -> Container; List -> Container; Table -> Container; CodeBlock -> Container; Diagnostic -> Container
  Dialog -> Overlay; Menu -> Overlay; ContextMenu -> Overlay; CommandPalette -> Overlay
  StatusChip -> Indicator; Badge -> Indicator
  CodeEditor -> Editor; Terminal -> Editor; Diff -> Editor

-- | Does the component's own edge identify it? A text field, a select, a checkbox or a radio has no label of its own
-- that says "this is a control": its boundary is the visual information (WCAG 1.4.11), so it rests on the audited
-- 'M.Boundary' edge, not the decorative 'M.Border' hairline. Buttons, tabs and the rest are identified by their text,
-- glyph or fill, and an inactive ('Disabled') component is exempt, so those keep the hairline.
essentialBoundary :: Component -> Bool
essentialBoundary c = c `elem` [Input, Select, Checkbox, Radio]

-- | Restrained: controls 6, panels 12, dialogs 16 (PDF p.9); badges 4, status chips pill (HTML guide); editor
-- surfaces run flush.
radius :: Component -> Radius
radius c = case kind c of
  Control -> RControl; Container -> RPanel; Indicator -> if c == StatusChip then RPill else RSmall; Editor -> RFlush
  Overlay -> if c == CommandPalette || c == Dialog then RDialog else RPanel

-- | Default look per component. Exactly two components speak in solid violet at rest: the primary button
-- ("do this") and the status bar (HTML guide); everything else sits on a plane with a hairline edge, except the
-- controls whose boundary identifies them ('essentialBoundary'), which keep the audited 'M.Boundary' edge.
base :: Component -> Visual
base c = case c of
  PrimaryButton -> loud
  StatusBar -> loud
  _ -> Visual (Flat (case kind c of Editor -> Floor; Overlay -> Lift; _ -> Plane)) M.Foreground (if essentialBoundary c then M.Boundary else M.Border)
  where loud = Visual (Solid M.Action) M.OnAction M.Action

-- | Each state is an edit. Signals recolour the edge of anything, and additionally the text of an
-- 'Indicator' (whose job is to speak). Idempotent: @inState k s . inState k s = inState k s@.
inState :: Kind -> State -> Visual -> Visual
inState k s v = case s of
  Normal -> v
  Hover -> v {fill = lifted (fill v)}                -- Raised is "hover" (PDF p.3); a solid fill stays put
  Focus -> v {edge = M.Focus}                        -- violet: this will take input
  Active -> v {fill = Solid M.Action, edge = M.Action, content = M.OnAction}
  Selected -> v {fill = lifted (fill v), edge = M.Action}
  Current -> v {edge = M.Current}                    -- saffron: you are here
  Modified -> signal M.Info
  Error -> signal M.Error
  Warning -> signal M.Warning
  Success -> signal M.Success
  Info -> signal M.Info
  Disabled -> v {fill = quieted (fill v), content = M.Subtle, edge = M.Border}
  where
    signal m = v {edge = m, content = if k == Indicator then m else content v}
    lifted = \case Flat _ -> Flat Lift; f -> f
    quieted = \case Solid _ -> Flat Plane; f -> f   -- a disabled control cannot shout

visual :: Component -> State -> Visual
visual c s = inState (kind c) s (base c)
