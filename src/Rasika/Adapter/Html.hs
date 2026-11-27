-- | HTML fragments for the gallery, rendered from the canon. They use ONLY generated classes and variables:
-- the gallery proves the tokens are expressive enough, it does not restyle anything by hand.
module Rasika.Adapter.Html (fragments, markerNames, templateProblems) where

import Data.Char (isSpace)
import Data.List (dropWhileEnd, intercalate, isInfixOf, nub)
import Rasika.Adapter.Svg (iconSvg, sprite)
import Rasika.Core.Brand (Mode (..), Swatch, swatch)
import Rasika.Core.Colour (hex)
import Rasika.Core.Component (Component, State)
import Rasika.Core.Contrast
import Rasika.Core.Diagnostic
import Rasika.Core.Editor (UiScope)
import Rasika.Core.Palette16 (Slot (..))
import Rasika.Core.Icon (catalogueHue)
import Rasika.Core.Meaning (Meaning, meaning)
import Rasika.Core.Token
import Rasika.Core.Typography (Role)
import Rasika.Showcase (sampleSource)
import Rasika.Core.Syntax (Syntax)

escape :: String -> String
escape = concatMap (\c -> case c of '<' -> "&lt;"; '>' -> "&gt;"; '&' -> "&amp;"; _ -> [c])

el :: String -> [(String, String)] -> String -> String
el tag as body = "<" ++ tag ++ concat [" " ++ k ++ "=\"" ++ v ++ "\"" | (k, v) <- as] ++ ">" ++ body ++ "</" ++ tag ++ ">"

table :: [String] -> [[String]] -> String
table hs rs = el "table" [("class", "rk-table")] (el "tr" [] (concatMap (el "th" []) hs) ++ concatMap (el "tr" [] . concatMap (el "td" [])) rs)

chip :: Mode -> Swatch -> String
chip m s = el "span" [("class", "chip"), ("data-theme", if m == Dark then "dark" else "light"), ("style", "background: var(--rasika-color-" ++ slug s ++ ")")] "" ++ " " ++ el "code" [] (hex (swatch m s))

colourTable :: String
colourTable = table ["Token", "Dark", "Light", "Semantic roles"]
  [ [el "code" [] ("color." ++ slug s), chip Dark s, chip Light s, unwords [slug m | m <- everything :: [Meaning], meaning m == s]] | s <- everything ]

semanticTable :: String
semanticTable = table ["Semantic token", "Colour"] [[el "code" [] ("semantic." ++ slug m), el "span" [("style", "color: var(--rasika-semantic-" ++ slug m ++ ")")] (slug (meaning m))] | m <- everything :: [Meaning]]

iconGrid :: String
iconGrid = el "div" [("class", "grid")] (concat [el "figure" [("style", "color: var(--rasika-color-" ++ slug (catalogueHue i) ++ ")")] (iconSvg i ++ el "figcaption" [("class", "rk-type-caption")] (slug i)) | i <- everything])

componentMatrix :: String
componentMatrix = el "div" [("class", "scroll")] (table ("Component" : map slug states) [slug c : [el "div" [("class", "rk-" ++ slug c), ("data-state", slug s)] "Aa" | s <- states] | c <- everything :: [Component]])
  where states = everything :: [State]

syntaxBlock :: String
syntaxBlock = el "pre" [("class", "rk-code-block")] (el "code" [] (intercalate "\n" (map (concatMap tok) sampleSource)))
  where tok (Nothing, x) = escape x
        tok (Just s, x) = el "span" [("class", "hs-" ++ kebab (drop 2 (show (s :: Syntax))))] (escape x)

diagnostics :: String
diagnostics = concat [el "p" [("class", "rk-diagnostic"), ("data-state", st s)] (iconSvg (aIcon a) ++ " " ++ el "span" [("class", "diag-" ++ slug s)] (aLabel a)) | s <- everything :: [Severity], let a = appearance s]
  where st s = case s of DError -> "error"; DWarning -> "warning"; DHole -> "error"; DInfo -> "info"; DSuccess -> "success"

contrastHtml :: String
contrastHtml = table ["Mode", "Foreground", "Background", "Use", "Ratio", "Required", "Result"]
  [ [show (rMode r), slug (rFg r), backdrop (rBg r), slug (rUse r), show (fromIntegral (round (rRatio r * 100) :: Int) / 100 :: Double), show (required (rUse r)), if passes r then "PASS" else "FAIL (waived)"] | r <- audit ]

backdrop :: Backdrop -> String
backdrop = \case OnGround g -> slug g; OnSelection -> "selection"; OnFill sw -> "fill:" ++ slug sw

typeSpecimens :: String
typeSpecimens = concat [el "p" [("class", "rk-type-" ++ slug r)] (slug r) | r <- everything :: [Role]]

editorTable :: String
editorTable = table ["Scope", "Colour"] [[el "code" [] ("editor." ++ kebab (show u)), chipVar ("editor-" ++ kebab (show u))] | u <- everything :: [UiScope]]
  ++ el "div" [("class", "row")] (concat [chipVar ("ansi-" ++ p ++ kebab (show sl)) | p <- ["", "bright-"], sl <- everything :: [Slot]])

chipVar :: String -> String
chipVar v = el "span" [("class", "chip"), ("title", v), ("style", "background: var(--rasika-" ++ v ++ ")")] ""

-- | Marker name → fragment. The template places each with a line holding only @<!--@name-->@. Line endings are
-- normalised (a CRLF template renders exactly like an LF one) and surrounding whitespace on a marker line is
-- ignored, so an invisible difference in the template can no longer leave a marker silently unexpanded.
fragments :: String -> String
fragments = unlines . concatMap expand . templateLines
  where expand l = maybe [l] (: []) (lookup (trim l) markerTable)

-- | The template's lines with any carriage return removed.
templateLines :: String -> [String]
templateLines = map (dropWhileEnd (== '\r')) . lines

trim :: String -> String
trim = dropWhileEnd isSpace . dropWhile isSpace

-- | Every marker the template must contain.
markerNames :: [String]
markerNames = map fst markerTable

-- | What is wrong with a template, if anything: a marker that is missing (a whole section would silently vanish),
-- used twice (duplicate content and ids), unknown or misspelt, or not alone on its line. Empty means usable.
templateProblems :: String -> [String]
templateProblems t =
  ["marker missing from the template: " ++ m | m <- markerNames, m `notElem` onOwnLine]
    ++ ["marker used more than once: " ++ m | m <- nub onOwnLine, length (filter (== m) onOwnLine) > 1]
    ++ ["unknown marker or marker not alone on its line: " ++ trim l | l <- templateLines t, "<!--@" `isInfixOf` l, trim l `notElem` markerNames]
  where onOwnLine = [trim l | l <- templateLines t, trim l `elem` markerNames]

markerTable :: [(String, String)]
markerTable = [ ("<!--@colours-->", colourTable), ("<!--@semantics-->", semanticTable), ("<!--@icons-->", iconGrid), ("<!--@components-->", componentMatrix)
      , ("<!--@syntax-->", syntaxBlock), ("<!--@diagnostics-->", diagnostics), ("<!--@editor-->", editorTable), ("<!--@contrast-->", contrastHtml), ("<!--@types-->", typeSpecimens), ("<!--@sprite-->", sprite) ]
