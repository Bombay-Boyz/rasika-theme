-- | DEMO CONTENT ONLY: the PDF's @Taste.hs@, pre-tokenised. A real consumer lexes its own buffer; the theme
-- never lexes. Both showcases (website gallery, terminal demo) render this one sample.
module Rasika.Showcase (Tok, sampleSource) where

import Rasika.Core.Syntax (Syntax (..))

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
