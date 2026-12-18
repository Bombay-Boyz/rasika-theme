-- | Colours follow Haskell's grammar (PDF p.5) — not a rainbow: many classes share one meaning.
--
-- Extension discipline: closed sum. A token class the editor lexes but this type lacks cannot be themed.
module Rasika.Core.Syntax (Syntax (..), syntaxStyle) where

import Rasika.Core.Meaning (Meaning (..))
import Rasika.Core.Style (Line (..), Slant (..), Style (..), plain)

-- | The Haskell syntax classes a highlighter distinguishes. Each maps to a 'Rasika.Core.Style.Style' (see @syntaxStyle@);
-- a tool classifies tokens and never picks a colour.
data Syntax
  = HsKeyword | HsType | HsTypeVariable | HsConstructor | HsFunction | HsVariable | HsParameter | HsPattern
  | HsOperator | HsTypeOperator | HsPunctuation | HsString | HsChar | HsNumber | HsBoolean | HsComment
  | HsPragma | HsPragmaDelimiter | HsModule | HsImport | HsQualified | HsAnnotation | HsHole | HsError
  deriving (Eq, Ord, Show, Enum, Bounded)

-- | Types and constructors → violet; functions → indigo; keywords → saffron; strings → cardamom; numbers and
-- pragmas → lotus; operators a quiet lilac; comments muted italic; holes chili with a wavy underline.
-- Type variables are italic violet, punctuation and pragma delimiters recede to muted (architecture doc §5.4).
syntaxStyle :: Syntax -> Style
syntaxStyle = \case
  HsKeyword -> plain Keyword; HsImport -> plain Keyword; HsQualified -> plain Keyword
  HsType -> plain Type; HsConstructor -> plain Constructor; HsBoolean -> plain Constructor
  HsModule -> plain Constructor
  HsTypeVariable -> (plain Type) {slant = Italic}
  HsFunction -> plain Function
  HsVariable -> plain Foreground; HsParameter -> plain Foreground; HsPattern -> plain Foreground
  HsAnnotation -> plain Foreground
  HsOperator -> plain Operator; HsTypeOperator -> plain Operator
  HsPunctuation -> plain Subtle; HsPragmaDelimiter -> plain Subtle
  HsString -> plain Literal; HsChar -> plain Literal
  HsNumber -> plain Number; HsPragma -> plain Pragma
  HsComment -> (plain Comment) {slant = Italic}
  HsHole -> (plain Hole) {line = Wavy}
  HsError -> (plain Error) {line = Wavy}
