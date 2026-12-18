-- | CSS custom properties plus a generated component layer. Both are RENDERINGS of the canon:
-- tokens come from @canonical@; component rules come from 'visual'. Nothing here decides a colour.
--
-- Dark is the default (architecture doc, decision 4). An OS-following page is opt-in: @data-theme="auto"@.
--
-- Scoped tokens (colours AND the semantic aliases that point at them) are declared together in every theme
-- scope. Declaring an alias once at ':root' would freeze its dark value into nested @data-theme@ subtrees.
module Rasika.Adapter.Css (stylesheet, modeSheet) where

import Data.List (intercalate)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Canon (canonical)
import Rasika.Core.Colour (hex)
import Rasika.Core.Component
import Rasika.Core.Diagnostic (Appearance (..), Severity, appearance)
import Rasika.Core.Meaning (Ground (..))
import Rasika.Core.Scale (Motion)
import Rasika.Core.Style (Line (..), Slant (..), Style (..))
import Rasika.Core.Syntax (Syntax, syntaxStyle)
import Rasika.Core.Token
import Rasika.Core.Typography (FontFile (..), Role (..), familyName, fontFiles, fontPath, unicodeRange, weightValue)

-- | @n@ px as rem against the 16px reference root, exactly: sixteenths have a finite decimal expansion, so this is integer
-- arithmetic (14 -> @0.875rem@, 13 -> @0.8125rem@, 56 -> @3.5rem@) and never a rounded 'Double'.
remText :: Int -> String
remText n = show whole ++ (if null frac then "" else '.' : frac) ++ "rem"
  where (whole, r) = (n * 625) `divMod` 10000
        frac = reverse (dropWhile (== '0') (reverse (let t = show r in replicate (4 - length t) '0' ++ t)))

val :: Mode -> Val -> String
val m v = case forMode m v of
  VRgb c -> hex c
  VRef n -> "var(" ++ cssVar n ++ ")"
  VPx n -> show n ++ "px"
  VFontSize n -> remText n
  VMs n -> show n ++ "ms"
  VHundredths n -> hundredths n
  VInt n -> show n
  VWeight n -> show n
  VStack ss -> intercalate ", " (map quote ss)
  VText t -> t
  VByMode _ _ -> ""
  where quote s = if ' ' `elem` s then "\"" ++ s ++ "\"" else s

-- | Colours and anything aliasing colours or semantics: these must follow the theme scope.
scoped :: Entry -> Bool
scoped e = case entryVal e of VByMode _ _ -> True; VRef n -> domain n `elem` ["color", "semantic"]; _ -> False

emitted :: Entry -> Bool
emitted e = domain (entryName e) `notElem` ["syntax", "degrade"] && entryName e /= name ["mark", "asset"]

vars :: Mode -> [Entry] -> [String]
vars m es = ["  " ++ cssVar (entryName e) ++ ": " ++ val m (entryVal e) ++ ";" | e <- es]

block :: String -> [String] -> String
block sel ds = sel ++ " {\n" ++ unlines ds ++ "}\n"

scheme :: Mode -> String
scheme m = "  color-scheme: " ++ (if m == Dark then "dark" else "light") ++ ";"

-- | @dark.css@ / @light.css@: one fixed theme, for consumers that do not want the switch.
modeSheet :: Mode -> String
modeSheet m = banner ++ block ":root" (scheme m : vars m (filter (\e -> emitted e && scoped e) canonical))

banner :: String
banner = "/* Generated from the Rasika canon (Rasika.Core.Canon). Do not edit. */\n"

stylesheet :: String
stylesheet = concat
  [ banner, fonts, "\n", block ":root" (vars Dark (filter (\e -> emitted e && not (scoped e)) canonical) ++ densityDefault), "\n"
  , block ":root, [data-theme=\"dark\"]" themeDark, "\n"
  , "@media (prefers-color-scheme: light) {\n" ++ block "  :root[data-theme=\"auto\"]" themeLight ++ "}\n\n"
  , block "[data-theme=\"light\"]" themeLight, "\n"
  , block "[data-density=\"compact\"]" compact, "\n", reducedMotion, "\n", forcedColors, "\n", baseRules, "\n"
  , unlines (concatMap typeClass everything), unlines (concatMap componentRules everything)
  , unlines (map syntaxRule everything), unlines (map diagnosticRule everything) ]
  where
    themeOf m = scheme m : vars m (filter (\e -> emitted e && scoped e) canonical)
    themeDark = themeOf Dark
    themeLight = themeOf Light
    densityDefault = ["  --rasika-pad-y: var(--rasika-density-cozy-pad-y);", "  --rasika-pad-x: var(--rasika-density-cozy-pad-x);"]
    compact = ["  --rasika-pad-y: var(--rasika-density-compact-pad-y);", "  --rasika-pad-x: var(--rasika-density-compact-pad-x);"]

-- | The brand typefaces, self-hosted: one @font-face per file in 'fontFiles', addressed from this stylesheet's own
-- directory (@css/@ sits beside @assets/@). No request leaves the origin; a missing file falls back within the stack.
fonts :: String
fonts = unlines (map face fontFiles)
  where
    face (FontFile f w s) = unlines
      [ "@font-face {"
      , "  font-family: \"" ++ familyName f ++ "\";"
      , "  font-style: normal;"
      , "  font-weight: " ++ show (weightValue w) ++ ";"
      , "  font-display: swap;"
      , "  src: url(\"../" ++ fontPath (FontFile f w s) ++ "\") format(\"woff2\");"
      , "  unicode-range: " ++ unicodeRange s ++ ";"
      , "}" ]

reducedMotion :: String
reducedMotion = "@media (prefers-reduced-motion: reduce) {\n  :root {\n" ++ unlines ["    --rasika-motion-" ++ slug x ++ ": 0ms;" | x <- (everything :: [Motion])] ++ "  }\n}\n"

-- | Windows High Contrast and other forced-colour modes replace every author colour with the user's system colours and
-- drop backgrounds, so a state carried by FILL alone disappears. This block states each such cue a second way, with
-- outlines (which take no space, so nothing moves) and border styles, using only system colours. It changes nothing
-- outside forced-colour mode.
forcedColors :: String
forcedColors = unlines
  [ "@media (forced-colors: active) {"
  , "  :where([class^=\"rk-\"], [class*=\" rk-\"]):focus-visible,"
  , "  [data-state=\"focus\"] { outline: 2px solid Highlight; outline-offset: 2px; }"
  , "  [data-state=\"selected\"], [data-state=\"current\"], [aria-selected=\"true\"], [aria-current] { outline: 2px solid Highlight; outline-offset: -2px; }"
  , "  [data-state=\"modified\"] { border-style: dashed; }"
  , "  [data-state=\"error\"], [aria-invalid=\"true\"] { border-style: double; border-width: 3px; }"
  , "  [data-state=\"warning\"] { border-style: dashed; border-width: 2px; }"
  , "  [data-state=\"disabled\"], :where([class^=\"rk-\"], [class*=\" rk-\"]):disabled, [aria-disabled=\"true\"] { color: GrayText; border-color: GrayText; border-style: dotted; }"
  , "}" ]

sem :: String -> String
sem s = "var(--rasika-semantic-" ++ s ++ ")"

groundVar :: Ground -> String
groundVar = sem . \case Floor -> "canvas"; Plane -> "surface"; Lift -> "raised"

fillVar :: Fill -> String
fillVar = \case Flat g -> groundVar g; Solid m -> sem (slug m)

typeDecls :: Role -> [String]
typeDecls r = ["font-" ++ k ++ ": var(--rasika-type-" ++ slug r ++ "-" ++ v ++ ");" | (k, v) <- [("family", "family"), ("size", "size"), ("weight", "weight")]]
  ++ ["line-height: var(--rasika-type-" ++ slug r ++ "-leading);"]

typeClass :: Role -> [String]
typeClass r = [".rk-type-" ++ slug r ++ " {"] ++ map ("  " ++) (typeDecls r ++ [lig | r == Code]) ++ ["}"]
  where lig = "font-variant-ligatures: contextual common-ligatures;"

baseRules :: String
baseRules = unlines
  [ "html { background: " ++ groundVar Floor ++ "; color: " ++ sem "foreground" ++ "; }"
  , "body { " ++ unwords (typeDecls Body) ++ " }"
  , "a { color: " ++ sem "link" ++ "; }"
  , ":focus-visible { outline: var(--rasika-focus-ring-width) solid " ++ sem "focus" ++ "; outline-offset: var(--rasika-focus-ring-offset); }"
  , "::selection { background: var(--rasika-editor-selection); }"
  , "input, textarea, .rk-code-editor, .rk-terminal { caret-color: " ++ sem "current" ++ "; }"
  , "code, pre, kbd { " ++ unwords (typeDecls Code) ++ " font-variant-ligatures: contextual common-ligatures; }" ]

decls :: Visual -> [String]
decls v = ["background: " ++ fillVar (fill v) ++ ";", "color: " ++ sem (slug (content v)) ++ ";", "border-color: " ++ sem (slug (edge v)) ++ ";"]

padding :: Kind -> String
padding = \case
  Control -> "var(--rasika-pad-y) var(--rasika-pad-x)"
  Indicator -> "var(--rasika-space-1) var(--rasika-space-2)"
  _ -> "var(--rasika-space-4)"

fontRole :: Kind -> Role
fontRole = \case Control -> Label; Indicator -> Caption; Editor -> Code; _ -> Body

-- | CSS hooks per state: the pseudo-class or ARIA state a consumer's markup already has, plus @data-state@
-- for markup that cannot (and for galleries that must show a state at rest).
--
-- Two cascade rules keep every colour PAIR legible, because a state rule may change the fill and the text colour
-- together (Active is violet with its @On…@ text) and the two must never come from different rules:
--
-- * The hover condition is wrapped in @:where()@, which contributes no specificity. Written bare it weighed more
--   than the pressed and selected states, so a hovered, pressed button took Hover's background but Active's text
--   colour (about 1.2:1). Now every state hook outranks hover and source order settles equals.
-- * The @:active@ pseudo-class is only for things a pointer presses. It matches an element AND ITS ANCESTORS for
--   as long as the button is held, so on a panel, input or editor it would repaint the whole container (and, in a
--   code editor, every click-drag selection). Those keep the explicit @[aria-pressed]@ and @data-state@ hooks.
hooks :: Component -> State -> [String]
hooks c s = pseudo ++ ["[data-state=\"" ++ slug s ++ "\"]"]
  where
    pseudo = case s of
      Normal -> []
      Hover -> [":where(:hover:not(:disabled):not([aria-disabled=\"true\"]))"]
      Focus -> [":focus-visible"]
      Active -> [":active" | pressedByPointer c] ++ ["[aria-pressed=\"true\"]"]
      Selected -> ["[aria-selected=\"true\"]"]
      Current -> ["[aria-current=\"true\"]", "[aria-current=\"page\"]"]
      Modified -> []
      Error -> ["[aria-invalid=\"true\"]"]
      Warning -> []
      Success -> []
      Info -> []
      Disabled -> [":disabled", "[aria-disabled=\"true\"]"]

-- | Components that are pressed as a whole, so the pointer's pressed state is theirs: the buttons and the tab.
pressedByPointer :: Component -> Bool
pressedByPointer = (`elem` [Button, PrimaryButton, IconButton, Tab])

componentRules :: Component -> [String]
componentRules c = block' sel (own ++ decls b) : [block' (intercalate ",\n" [sel ++ h | h <- hooks c s]) d | s <- everything, s /= Normal, let d = diff s, not (null d)]
  where
    sel = ".rk-" ++ slug c
    k = kind c
    b = visual c Normal
    own = [ "box-sizing: border-box;", "border-style: solid;", "border-width: var(--rasika-border-width);"
          , "border-radius: var(--rasika-radius-" ++ kebab (drop 1 (show (radius c))) ++ ");", "padding: " ++ padding k ++ ";" ]
          ++ typeDecls (fontRole k)
          ++ ["transition: background-color var(--rasika-motion-fast) var(--rasika-motion-easing), border-color var(--rasika-motion-fast) var(--rasika-motion-easing);"]
    -- A state's rule lists what differs from the base, with one exception that is the point of this function: when
    -- the FILL differs (@decls@ is background, text, edge), the text colour is stated too, even if it equals the
    -- base's. A fill and the text drawn on it must always come from the same rule; otherwise two states that apply
    -- together (pressed and selected) leave one state's fill under another's text colour.
    diff s = let v = visual c s
                 fillChanged = fill v /= fill b
             in [x | (i, (x, y)) <- zip [0 :: Int ..] (zip (decls v) (decls b)), x /= y || (fillChanged && i == 1)]
    block' sl ds = sl ++ " {\n" ++ unlines (map ("  " ++) ds) ++ "}"

styleDecls :: Style -> [String]
styleDecls st = ["color: " ++ sem (slug (tone st)) ++ ";"] ++ ["font-style: italic;" | slant st == Italic] ++ under
  where
    under = case line st of
      NoLine -> []
      Underline -> ["text-decoration: underline;"]
      Wavy -> ["text-decoration: underline wavy " ++ sem (slug (tone st)) ++ ";", "text-underline-offset: var(--rasika-space-1);"]

rule :: String -> Style -> String
rule sel st = sel ++ " { " ++ unwords (styleDecls st) ++ " }"

syntaxRule :: Syntax -> String
syntaxRule s = rule (".hs-" ++ kebab (drop 2 (show s))) (syntaxStyle s)

diagnosticRule :: Severity -> String
diagnosticRule s = let a = appearance s in rule (".diag-" ++ slug s) (Style (aTone a) Upright (aLine a))
