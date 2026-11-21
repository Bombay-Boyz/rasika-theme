-- | The terminal's answer for every meaning and syntax class, at every colour depth, in both modes, as a table of
-- the exact escape sequences. It is a pure function of the canon and 'Rasika.Terminal.resolve', so it cannot drift
-- from the code (the generator's @--check@ and the test suite compare it with the checked-in file).
--
-- Its job is conformance: a port to another language or terminal library is correct when it produces the same
-- attributes for the same meaning. The table is the golden fixture.
module Rasika.Adapter.Conformance (ansiConformance) where

import Data.List (intercalate)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Meaning (Meaning)
import Rasika.Core.Syntax (Syntax)
import Rasika.Core.Theme (themeOf)
import Rasika.Core.Token (everything, slug)
import Rasika.Terminal

row :: [String] -> String
row cs = "| " ++ intercalate " | " cs ++ " |\n"

-- | The four depths a theme resolves against, in the order of the columns.
depths :: [(String, Depth)]
depths = [("24-bit", TrueColour), ("256", Xterm256), ("16", Ansi16), ("none", NoColour)]

-- | The escape bytes for an attribute from the terminal's reset state, with ESC written as @\e@ so the file is text.
shown :: Attr -> String
shown a = case sgr (diff plain a) of
  "" -> "(none)"
  s -> "`" ++ concatMap (\c -> if c == '\ESC' then "\\e" else [c]) s ++ "`"

section :: Mode -> String
section m = concat
  [ "## ", show m, "\n\n"
  , row ("Meaning" : map fst depths), row ("---" : map (const "---") depths)
  , concat [row (("`" ++ slug x ++ "`") : [shown (meaningAttr (r d) x) | (_, d) <- depths]) | x <- everything :: [Meaning]]
  , "\n", row ("Syntax class" : map fst depths), row ("---" : map (const "---") depths)
  , concat [row (("`" ++ slug x ++ "`") : [shown (syntaxAttr (r d) x) | (_, d) <- depths]) | x <- everything :: [Syntax]]
  , "\n" ]
  where r d = resolve (Caps d True True) (themeOf m)

-- | The whole document.
ansiConformance :: String
ansiConformance = trimEnd body ++ "\n"
  where
    trimEnd = reverse . dropWhile (== '\n') . reverse
    body = concat
      [ "# ANSI conformance\n\n"
        , "Generated from the canon. Do not edit. For every meaning and syntax class: the escape sequence the terminal layer "
        , "emits from the reset state, at each colour depth, in each mode (`\\e` is the ESC byte).\n\n"
        , "A port to another language is conformant when it produces the same foreground, background and attributes for the "
        , "same row. Curly underlines and italics are shown as a terminal that supports them would receive them; backgrounds "
        , "appear only at 256 colours and above, because a sixteen-colour terminal's own background is the only reliable plane.\n\n"
        , section Dark, section Light ]
