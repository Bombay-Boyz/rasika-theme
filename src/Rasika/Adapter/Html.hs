-- | HTML fragments for the gallery, rendered from the canon. They use ONLY generated classes and variables:
-- the gallery proves the tokens are expressive enough, it does not restyle anything by hand.
--
-- __Markup is built, never concatenated.__ Every fragment is an 'Html' value. 'text' escapes its argument for a text
-- context and 'el' escapes every attribute value for a double-quoted attribute context, so the only way raw markup
-- enters the output is 'trusted', which is private to this module and used for exactly one thing: the SVG that
-- "Rasika.Adapter.Svg" builds from the canon's own constants. Tag and attribute NAMES are validated by 'isSafeName'
-- (a name is a code-level constant here, never data; an unsafe one is dropped, or replaced by @span@, so a mistake can
-- never become an injection). No current call site passes a value that is not a constant or derived from a closed
-- enumeration; the escaping is there so that a future one cannot become a vulnerability.
module Rasika.Adapter.Html
  ( fragments, markerNames, templateProblems
  , Html, renderHtml, text, el, isSafeName, escapeText, escapeAttribute
  ) where

import Data.Char (GeneralCategory (Surrogate), generalCategory, isAsciiLower, isControl, isDigit, isSpace)
import Data.List (dropWhileEnd, intersperse, isInfixOf, isPrefixOf, nub)
import Rasika.Adapter.Svg (iconSvgDecorative, sprite)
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

-- | A fragment of markup that is already safe to place in a document.
newtype Html = Html String

instance Semigroup Html where Html a <> Html b = Html (a ++ b)
instance Monoid Html where mempty = Html ""

renderHtml :: Html -> String
renderHtml (Html s) = s

-- | Text content: @&@, @<@ and @>@ are escaped, and characters HTML cannot carry (see 'clean') are replaced.
text :: String -> Html
text = Html . escapeText

-- | Markup that is NOT escaped. Private: the argument must come from this package's own generators, never from data.
trusted :: String -> Html
trusted = Html

-- | A character that can be written into an HTML document, or U+FFFD in its place. NUL, the C0 and C1 controls (other
-- than tab, line feed and carriage return), DEL and lone surrogates are parse errors in HTML or are not encodable as
-- UTF-8; replacing them keeps the output valid and the damage visible, and nothing is dropped silently.
clean :: Char -> Char
clean c
  | c `elem` ("\t\n\r" :: String) = c
  | isControl c || generalCategory c == Surrogate = '\xFFFD'
  | otherwise = c

-- | For a text context: @&@, @<@, @>@.
escapeText :: String -> String
escapeText = concatMap (\c -> case clean c of '<' -> "&lt;"; '>' -> "&gt;"; '&' -> "&amp;"; x -> [x])

-- | For a quoted attribute value: @&@, @\"@, @'@, @<@, @>@. Escaping both quote characters makes the result safe in a
-- double-quoted AND a single-quoted attribute, so the context can change without the escaping being revisited.
escapeAttribute :: String -> String
escapeAttribute = concatMap (\c -> case clean c of
  '<' -> "&lt;"; '>' -> "&gt;"; '&' -> "&amp;"; '"' -> "&quot;"; '\'' -> "&#39;"; x -> [x])

-- | A name this module will emit: lower-case ASCII letters, digits and hyphens, starting with a letter (so
-- @data-state@ and @aria-label@ pass, and nothing that could close a tag or open an attribute can). Event handlers
-- (@on…@) are never emitted.
isSafeName :: String -> Bool
isSafeName n = case n of
  c : cs -> isAsciiLower c && all (\x -> isAsciiLower x || isDigit x || x == '-') cs && not ("on" `isPrefixOf` n)
  [] -> False

-- | A tag name this module will emit: a safe name that is not one of the tags that execute or embed content. (The
-- deny-list is for TAGS only: @style@ is a perfectly good attribute.)
isSafeTag :: String -> Bool
isSafeTag t = isSafeName t && t `notElem` ["script", "style", "iframe", "object", "embed", "base", "link", "meta"]

-- | An element. Attribute values are escaped; the body is already 'Html'. An unsafe attribute name is dropped and an
-- unsafe tag name becomes @span@ (see 'isSafeName', 'isSafeTag').
el :: String -> [(String, String)] -> [Html] -> Html
el tag as body = Html ("<" ++ t ++ concat [" " ++ k ++ "=\"" ++ escapeAttribute v ++ "\"" | (k, v) <- as, isSafeName k] ++ ">" ++ concatMap renderHtml body ++ "</" ++ t ++ ">")
  where t = if isSafeTag tag then tag else "span"

-- | A data table with its own accessible name (a caption), explicit header and body sections, and column headers that
-- say what they head (@scope="col"@). With @rowHeads@ the first cell of each row heads that row (@scope="row"@).
-- EVERY table sits in its own 'scrollRegion': a wide table (the seven-column contrast audit) must scroll inside its box,
-- never widen the page, which on a phone would make the whole page scroll sideways.
table :: String -> Bool -> [String] -> [[Html]] -> Html
table caption rowHeads hs rs = scrollRegion caption [dataTable caption rowHeads hs rs]

dataTable :: String -> Bool -> [String] -> [[Html]] -> Html
dataTable caption rowHeads hs rs = el "table" [("class", "rk-table")]
  [ el "caption" [("class", "rk-type-caption")] [text caption]
  , el "thead" [] [el "tr" [] [el "th" [("scope", "col")] [text h] | h <- hs]]
  , el "tbody" [] [el "tr" [] (zipWith cell [0 :: Int ..] r) | r <- rs] ]
  where cell i c | rowHeads && i == 0 = el "th" [("scope", "row")] [c]
                 | otherwise = el "td" [] [c]

-- | A region that scrolls sideways must be reachable and nameable from the keyboard (WCAG 2.1.1, 4.1.2).
scrollRegion :: String -> [Html] -> Html
scrollRegion label = el "div" [("class", "scroll"), ("role", "region"), ("aria-label", label), ("tabindex", "0")]

chip :: Mode -> Swatch -> Html
chip m s = el "span" [("class", "chip"), ("data-theme", if m == Dark then "dark" else "light"), ("style", "background: var(--rasika-color-" ++ slug s ++ ")")] []
  <> text " " <> el "code" [] [text (hex (swatch m s))]

colourTable :: Html
colourTable = table "Colour tokens" True ["Token", "Dark", "Light", "Semantic roles"]
  [ [el "code" [] [text ("color." ++ slug s)], chip Dark s, chip Light s, text (unwords [slug m | m <- everything :: [Meaning], meaning m == s])] | s <- everything ]

semanticTable :: Html
semanticTable = table "Semantic tokens" True ["Semantic token", "Colour"]
  [[el "code" [] [text ("semantic." ++ slug m)], el "span" [("style", "color: var(--rasika-semantic-" ++ slug m ++ ")")] [text (slug (meaning m))]] | m <- everything :: [Meaning]]

-- | Each icon is named by its own caption, so the glyph itself is decorative (see 'iconSvgDecorative').
iconGrid :: Html
iconGrid = el "div" [("class", "grid")]
  [el "figure" [("style", "color: var(--rasika-color-" ++ slug (catalogueHue i) ++ ")")] [trusted (iconSvgDecorative i), el "figcaption" [("class", "rk-type-caption")] [text (slug i)]] | i <- everything]

componentMatrix :: Html
componentMatrix = table "Every component in every state" True ("Component" : map slug states) [text (slug c) : [el "div" [("class", "rk-" ++ slug c), ("data-state", slug s)] [text "Aa"] | s <- states] | c <- everything :: [Component]]
  where states = everything :: [State]

syntaxBlock :: Html
syntaxBlock = el "pre" [("class", "rk-code-block"), ("role", "region"), ("aria-label", "Haskell syntax sample"), ("tabindex", "0")]
  [el "code" [] [mconcat (intersperse (text "\n") (map (foldMap tok) sampleSource))]]
  where tok (Nothing, x) = text x
        tok (Just s, x) = el "span" [("class", "hs-" ++ kebab (drop 2 (show (s :: Syntax))))] [text x]

-- | The glyph sits beside the severity's own word, so it is decorative.
diagnostics :: Html
diagnostics = mconcat [el "p" [("class", "rk-diagnostic"), ("data-state", st s)] [trusted (iconSvgDecorative (aIcon a)), text " ", el "span" [("class", "diag-" ++ slug s)] [text (aLabel a)]] | s <- everything :: [Severity], let a = appearance s]
  where st s = case s of DError -> "error"; DWarning -> "warning"; DHole -> "error"; DInfo -> "info"; DSuccess -> "success"

contrastHtml :: Html
contrastHtml = table "Contrast audit" False ["Mode", "Foreground", "Background", "Use", "Ratio", "Required", "Result"]
  [ map text [show (rMode r), slug (rFg r), backdrop (rBg r), slug (rUse r), show (fromIntegral (round (rRatio r * 100) :: Int) / 100 :: Double), show (required (rUse r)), if passes r then "PASS" else "FAIL (waived)"] | r <- audit ]

backdrop :: Backdrop -> String
backdrop = \case OnGround g -> slug g; OnSelection -> "selection"; OnFill sw -> "fill:" ++ slug sw

typeSpecimens :: Html
typeSpecimens = mconcat [el "p" [("class", "rk-type-" ++ slug r)] [text (slug r)] | r <- everything :: [Role]]

editorTable :: Html
editorTable = table "Editor surfaces" True ["Scope", "Colour"] [[el "code" [] [text ("editor." ++ kebab (show u))], chipVar ("editor-" ++ kebab (show u))] | u <- everything :: [UiScope]]
  <> el "div" [("class", "row"), ("role", "group"), ("aria-label", "The sixteen terminal palette colours")] [chipVar ("ansi-" ++ p ++ kebab (show sl)) | p <- ["", "bright-"], sl <- everything :: [Slot]]

-- | A swatch with no text of its own: it is an image of a colour, named by the token it shows.
chipVar :: String -> Html
chipVar v = el "span" [("class", "chip"), ("role", "img"), ("aria-label", v), ("title", v), ("style", "background: var(--rasika-" ++ v ++ ")")] []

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
markerTable = map (fmap renderHtml)
  [ ("<!--@colours-->", colourTable), ("<!--@semantics-->", semanticTable), ("<!--@icons-->", iconGrid), ("<!--@components-->", componentMatrix)
  , ("<!--@syntax-->", syntaxBlock), ("<!--@diagnostics-->", diagnostics), ("<!--@editor-->", editorTable), ("<!--@contrast-->", contrastHtml)
  , ("<!--@types-->", typeSpecimens), ("<!--@sprite-->", trusted sprite) ]
