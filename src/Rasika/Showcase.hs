-- | DEMO CONTENT ONLY: the PDF's @Taste.hs@, pre-tokenised. A real consumer lexes its own buffer; the theme
-- never lexes. Both showcases (website gallery, terminal demo) render this one sample.
module Rasika.Showcase (Tok, sampleSource, width, frame) where

import Rasika.Core.Component (Component (StatusBar), State (Normal))
import Rasika.Core.Diagnostic (Severity (..))
import Rasika.Core.Editor (UiScope (..))
import Rasika.Core.Meaning (Ground (..))
import Rasika.Core.Syntax (Syntax (..))
import Rasika.Terminal

type Tok = (Maybe Syntax, String)

t :: Syntax -> String -> Tok
t s x = (Just s, x)

p :: String -> Tok
p x = (Nothing, x)

sp :: Tok
sp = p " "

sampleSource :: [[Tok]]
sampleSource =
  [ [t HsPragmaDelimiter "{-#", sp, t HsPragma "LANGUAGE LambdaCase", sp, t HsPragmaDelimiter "#-}"]
  , []
  , [t HsKeyword "module", sp, t HsModule "Taste", sp, t HsKeyword "where"]
  , []
  , [t HsImport "import", sp, t HsQualified "qualified", sp, t HsModule "Data.Map", sp, t HsKeyword "as", sp, t HsModule "M"]
  , []
  , [t HsComment "-- | How long does each flavour linger?"]
  , [t HsKeyword "data", sp, t HsType "Flavour", sp, t HsOperator "=", sp, t HsConstructor "Sweet", sp, t HsOperator "|", sp, t HsConstructor "Sour", sp, t HsOperator "|", sp, t HsConstructor "Bitter"]
  , [p "  ", t HsKeyword "deriving", sp, t HsPunctuation "(", t HsType "Show", t HsPunctuation ",", sp, t HsType "Eq", t HsPunctuation ")"]
  , []
  , [t HsFunction "score", sp, t HsTypeOperator "::", sp, t HsType "Flavour", sp, t HsTypeOperator "->", sp, t HsType "Int"]
  , [t HsFunction "score", sp, t HsConstructor "Sweet", sp, t HsOperator "=", sp, t HsNumber "3"]
  , [t HsFunction "score", sp, t HsPattern "_", sp, t HsOperator "=", sp, t HsNumber "1"]
  , []
  , [t HsFunction "savour", sp, t HsTypeOperator "::", sp, t HsPunctuation "[", t HsType "Flavour", t HsPunctuation "]", sp, t HsTypeOperator "->", sp, t HsType "Maybe", sp, t HsType "Flavour"]
  , [t HsFunction "savour", sp, t HsOperator "=", sp, t HsOperator "\\", t HsKeyword "case"]
  , [p "  ", t HsPunctuation "[]", sp, t HsTypeOperator "->", sp, t HsConstructor "Nothing"]
  , [p "  ", t HsPunctuation "(", t HsParameter "f", sp, t HsOperator ":", sp, t HsPattern "_", t HsPunctuation ")", sp, t HsTypeOperator "->", sp, t HsConstructor "Just", sp, t HsHole "_"]
  , []
  , [t HsFunction "pass", sp, t HsTypeOperator "::", sp, t HsTypeVariable "a", sp, t HsTypeOperator "->", sp, t HsTypeVariable "a"]
  , []
  , [t HsFunction "greet", sp, t HsOperator "=", sp, t HsFunction "putStrLn", sp, t HsString "\"Enjoy the meal\""]
  , [t HsFunction "initial", sp, t HsOperator "=", sp, t HsChar "'S'", sp, t HsOperator ":", sp, t HsPunctuation "[]", sp, t HsComment "-- True is a constructor", sp, t HsBoolean "True"]
  ]

-- | Columns of the demo frame.
width :: Int
width = 68

-- | The demo editor frame as rows of attributed spans, each padded to 'width' so planes reach the edge. Every
-- row is meant to be drawn from 'plain' (the state after a reset). Both demos (raw escapes, vty) render this
-- one value: the knowledge of what is "current", "selected" and "a hole" lives here once.
frame :: Resolved -> [[(Attr, String)]]
frame r = concat [row n ln : [diagnostic | any ((== Just HsHole) . fst) ln] | (n, ln) <- zip [1 :: Int ..] sampleSource] ++ [status]
  where
    padTo n x = x ++ replicate (n - length x) ' '
    row n toks = (gutter, padTo 5 (' ' : show n)) : map token toks ++ [(rest, replicate (width - 5 - sum (map (length . snd) toks)) ' ')]
      where
        current = any ((== Just HsHole) . fst) toks
        selected = any ((== Just HsKeyword) . fst) toks && any ((== "data") . snd) toks
        plane | current = onBg (groundColour r Lift)
              | selected = onBg (uiBg r Selection)
              | otherwise = id
        gutter = plane ((baseAttr r) {fg = uiFg r (if current then ActiveLineNumber else LineNumber)})
        token (Nothing, x) = (plane (baseAttr r), x)
        token (Just k, x) = (plane (syntaxAttr r k), x)
        rest = plane (baseAttr r)
    diagnostic = [(severityAttr r DHole, " Hole "), (baseAttr r, padTo (width - 6) "_ :: Flavour \8212 valid fit: f")]
    status = [(body (look r StatusBar Normal), padTo width " Rasika   Taste.hs   1 hole   Haskell")]
