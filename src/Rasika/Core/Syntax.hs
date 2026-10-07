-- | Colours follow Haskell's grammar (PDF p.5) — not a rainbow: many classes share one meaning.
--
-- Extension discipline (0.2): closed sum. A token class the editor lexes but this type lacks cannot be themed.
module Rasika.Core.Syntax (Syntax (..), syntaxStyle) where

import Rasika.Core.Meaning (Meaning (..))
import Rasika.Core.Style (Line (..), Slant (..), Style (..), plain)

data Syntax
  = HsKeyword | HsType | HsConstructor | HsFunction | HsVariable | HsParameter | HsPattern
  | HsOperator | HsTypeOperator | HsString | HsChar | HsNumber | HsBoolean | HsComment | HsPragma
  | HsModule | HsImport | HsQualified | HsAnnotation | HsHole | HsError
  deriving (Eq, Ord, Show, Enum, Bounded)

-- | Types and constructors → violet; functions → indigo; keywords → saffron; strings → cardamom; numbers and
-- pragmas → lotus; comments → muted italic; holes → chili with a wavy underline; operators stay text-coloured.
syntaxStyle :: Syntax -> Style
syntaxStyle = \case
  HsKeyword -> plain Keyword; HsImport -> plain Keyword; HsQualified -> plain Keyword
  HsType -> plain Type; HsConstructor -> plain Constructor; HsBoolean -> plain Constructor
  HsModule -> plain Constructor
  HsFunction -> plain Function
  HsVariable -> plain Foreground; HsParameter -> plain Foreground; HsPattern -> plain Foreground
  HsOperator -> plain Foreground; HsTypeOperator -> plain Foreground; HsAnnotation -> plain Foreground
  HsString -> plain Literal; HsChar -> plain Literal
  HsNumber -> plain Number; HsPragma -> plain Pragma
  HsComment -> (plain Comment) {slant = Italic}
  HsHole -> (plain Hole) {line = Wavy}
  HsError -> (plain Error) {line = Wavy}
