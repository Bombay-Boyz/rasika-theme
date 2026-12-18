module Main (main) where

import Control.Monad (forM)
import GHC.IO.Encoding (setLocaleEncoding, utf8)
import Data.Char (isHexDigit)
import Data.List (isInfixOf, isPrefixOf, isSuffixOf, nub, sort, tails)
import qualified Data.Map.Strict as M
import qualified Data.Set as S
import System.Directory (doesDirectoryExist, listDirectory)
import System.FilePath ((</>))
import Test.Hspec
import Test.QuickCheck

import Rasika.Terminal
import Rasika.Terminal.Scheme
import Emulator (emulate, toySegment)
import Gen (genCells, genFrame, genPair)
import ApiSpec (apiSpec)
import ArchitectureSpec (architectureSpec)
import CascadeSpec (cascadeSpec)
import FontSpec (fontSpec)
import DtcgSpec (dtcgSpec)
import GenerateSpec (generateSpec)
import HardeningSpec (hardeningSpec)
import HtmlSpec (htmlSpec)
import IntegrationSpec (integrationSpec)
import InputSpec (inputSpec)
import RobustSpec (robustSpec)
import SessionSpec (sessionSpec)
import Rasika.Terminal.Diff (Op (..), diffFrame, encode)
import Rasika.Terminal.Frame
import Rasika.Terminal.Model (Col (..), blankScreen, garbledScreen, interpret, render, screenRows)
import Numeric (showHex)
import Rasika.Adapter.Css (stylesheet)
import Rasika.Adapter.Svg (iconSvg)
import Rasika.Build (artifacts)
import Rasika.Core.Brand
import Rasika.Core.Canon
import Rasika.Core.Colour
import Rasika.Core.Component
import qualified Rasika.Core.Meaning as Mn
import Rasika.Core.Contrast hiding (Row)
import Rasika.Core.Diagnostic
import qualified Rasika.Core.Editor as Ed
import Rasika.Core.Palette16 (Slot (..), ansi16, slotRgb)
import Rasika.Core.Icon
import Rasika.Core.Mark
import Rasika.Core.Meaning (Ground (..), Meaning, groundSwatch, meaning)
import Rasika.Core.Scale (Radius (..), Step, borderPx, px, radiusPx, surfacesShare, textShare, violetShare)
import Rasika.Core.Style (Line (..), Slant (..), Style (slant, tone, line))
import Rasika.Core.Syntax
import Rasika.Core.Theme (colour, dark, light)
import Data.Maybe (fromMaybe, mapMaybe)
import Rasika.Core.Token
import Rasika.Core.Typography (Family (..), Role (..), Spec (family, leading, sizePx, weight), allowed)
import qualified Rasika.Core.Typography as Ty

genColour :: Gen Colour
genColour = oneof [pure Default, Ansi <$> choose (0, 15), Cube <$> choose (16, 255), Direct <$> genRgb]

genAttr :: Gen Attr
genAttr = Attr <$> genColour <*> genColour <*> arbitrary <*> elements everything

-- | Remove CSI … m sequences, leaving the text a terminal would show.
stripSgr :: String -> String
stripSgr = \case
  '\ESC' : '[' : r -> stripSgr (drop 1 (dropWhile (/= 'm') r))
  c : r -> c : stripSgr r
  [] -> []

genRgb :: Gen Rgb
genRgb = Rgb <$> arbitrary <*> arbitrary <*> arbitrary

hx :: String -> Rgb
hx s = case s of
  ['#', a, b, c, d, e, f] -> Rgb (byte a b) (byte c d) (byte e f)
  _ -> Rgb 0 0 0
  where byte x y = fromIntegral (16 * digit x + digit y)
        digit c = length (takeWhile (/= c) "0123456789ABCDEF")

-- | PDF pp.3-4, transcribed independently of Brand.hs: (swatch, dark, light).
pdfTable :: [(Swatch, String, String)]
pdfTable =
  [ (Ink, "#17111F", "#F8F5FC"), (Surface, "#1F1829", "#FFFFFF"), (Raised, "#2A2138", "#EFE9F7")
  , (Line, "#3A2F4D", "#DDD3EC"), (Text, "#EDE7F5", "#231A33"), (Muted, "#9C90B3", "#6B5F82")
  , (Violet, "#9B7BE0", "#6A44B8"), (Saffron, "#F4B03E", "#F4B03E"), (Cardamom, "#7CC49A", "#2F8A5B")
  , (Chili, "#F0646E", "#C93A45"), (Indigo, "#6FB1E8", "#2563B0"), (Lotus, "#EE8FB5", "#B93D74") ]

-- | The HTML guide's tuned tier, transcribed independently of Brand.hs: (swatch, dark, light).
htmlTable :: [(Swatch, String, String)]
htmlTable =
  [ (SaffronInk, "#F4B03E", "#A85F00"), (OnViolet, "#17111F", "#FFFFFF"), (OnSaffron, "#2A1B00", "#2A1B00")
  , (SynType, "#B39BEF", "#6A44B8"), (SynFunction, "#7DB7EE", "#1F5FAE"), (SynString, "#86CBA2", "#2A7D52")
  , (SynNumber, "#EE8FB5", "#B3306B"), (SynOperator, "#BDB1D6", "#5A4C73"), (SynComment, "#7F7396", "#8A7FA0") ]

-- | The guide's own values where this system departs from them (decision D3), transcribed independently of Brand.hs.
guideDepartures :: [(Swatch, Mode, String)]
guideDepartures =
  [ (SaffronInk, Light, "#A85F00"), (CardamomInk, Light, "#2A7D52"), (SynString, Light, "#2A7D52")
  , (Chili, Light, "#C93A45"), (SynComment, Dark, "#7F7396"), (SynComment, Light, "#8A7FA0") ]

departed :: [(Swatch, Mode)]
departed = [(s, m) | (s, m, _) <- guideDepartures]

hsFiles :: FilePath -> IO [FilePath]
hsFiles d = do
  ok <- doesDirectoryExist d
  if not ok then pure [] else do
    es <- listDirectory d
    fmap concat . forM es $ \e -> do
      let p = d </> e
      sub <- doesDirectoryExist p
      if sub then hsFiles p else pure [p | ".hs" `isSuffixOf` p]

-- | A colour literal outside comments: @#@ + six hex digits, or the constructor application @Rgb 0x@.
literals :: String -> Bool
literals = any ((\l -> "Rgb 0x" `isInfixOf` l || hashHex l) . code) . lines
  where
    code = go where go ('-' : '-' : _) = []; go (c : r) = c : go r; go [] = []
    hashHex ('#' : r) = length (takeWhile isHexDigit r) == 6 || hashHex r
    hashHex (_ : r) = hashHex r
    hashHex [] = False

-- | @--rasika-x: …@ at the start of a declaration → @--rasika-x@.
varName :: String -> Maybe String
varName x = if "--rasika-" `isPrefixOf` x then Just (takeWhile (\c -> c /= ':' && c /= ' ') x) else Nothing

-- | Every @var(--rasika-…)@ occurrence on a line.
uses :: String -> [String]
uses l = [takeWhile (/= ')') (drop 4 t) | t <- tails l, "var(--rasika-" `isPrefixOf` t]

main :: IO ()
main = setLocaleEncoding utf8 >> hspec suite

suite :: SpecWith ()
suite = do
  describe "brand fidelity (PDF pp.3-4)" $ do
    it "every table colour is exact in both modes, except the recorded departures (decision D3)" $
      [(s, m) | (s, d, l) <- pdfTable, (m, g) <- [(Dark, d), (Light, l)], swatch m s /= hx g, (s, m) `notElem` departed] `shouldBe` []
    it "the HTML guide's tuned tier (saffron-text, on-*, --s-*) is exact in both modes, except the recorded departures" $
      [(s, m) | (s, d, l) <- htmlTable, (m, g) <- [(Dark, d), (Light, l)], swatch m s /= hx g, (s, m) `notElem` departed] `shouldBe` []
    it "saffron is the same in both themes" $ swatch Dark Saffron `shouldBe` swatch Light Saffron
    it "legibility tiers equal the table colour in dark" $ do
      swatch Dark SaffronInk `shouldBe` swatch Dark Saffron
      swatch Dark CardamomInk `shouldBe` swatch Dark Cardamom

  describe "semantic grammar" $ do
    it "focus and action are violet; types and constructors share one tuned violet (= violet in light)" $ do
      map meaning [Mn.Focus, Mn.Action] `shouldBe` replicate 2 Violet
      map meaning [Mn.Type, Mn.Constructor] `shouldBe` replicate 2 SynType
      swatch Light SynType `shouldBe` swatch Light Violet
    it "saffron means 'you are here': current is its mark tier (saffron in Dark, its 3:1 cousin in Light); warning and keyword are its text tier; the brand Saffron itself is a meaning of nothing (it is the fill and the logo)" $ do
      [m | m <- everything, meaning m == SaffronMark] `shouldBe` [Mn.Current]
      [m | m <- everything, meaning m == Saffron] `shouldBe` []
      [m | m <- everything, meaning m == SaffronInk] `shouldBe` [Mn.Warning, Mn.Keyword]
    it "chili is reserved for problems" $ [m | m <- everything, meaning m == Chili] `shouldBe` [Mn.Error, Mn.Hole]
    it "every semantic token and ground resolves to an existing colour token" $ do
      let env = M.fromList [(entryName e, e) | e <- canonical]
          dangling = [n | Entry _ (VRef n) _ _ <- canonical, not (M.member n env)]
      dangling `shouldBe` []
    it "aliases terminate (no cycles)" $ do
      let env = M.fromList [(entryName e, entryVal e) | e <- canonical]
          depthOf = go (0 :: Int)
          go k n | k > 8 = k
                 | otherwise = case M.lookup n env of Just (VRef m) -> go (k + 1) m; _ -> k
      maximum [depthOf (entryName e) | e <- canonical] `shouldSatisfy` (<= 3)
    it "dark and light implement exactly the same semantic roles" $
      [(m, swatch Dark (meaning m) `seq` swatch Light (meaning m) `seq` ()) | m <- everything] `shouldSatisfy` ((== length (everything :: [Meaning])) . length)
    it "theme switch changes every non-saffron surface" $
      [g | g <- everything :: [Ground], colour dark Mn.Foreground == colour light Mn.Foreground || swatch Dark (groundSwatch g) == swatch Light (groundSwatch g)] `shouldBe` []
    it "canon has one semantic entry per Meaning and per Ground" $
      length [() | Entry n _ _ _ <- canonical, domain n == "semantic"] `shouldBe` length (everything :: [Meaning]) + length (everything :: [Ground])

  describe "syntax" $ do
    it "is not a rainbow: every class shares at most 10 swatches (text, muted, operator, comment + six hues)" $
      length (nub [meaning (tone (syntaxStyle s)) | s <- everything :: [Syntax]]) `shouldSatisfy` (<= 10)
    it "operators use the quiet lilac, punctuation and pragma delimiters recede to muted" $ do
      map (tone . syntaxStyle) [HsOperator, HsTypeOperator] `shouldBe` [Mn.Operator, Mn.Operator]
      map (tone . syntaxStyle) [HsPunctuation, HsPragmaDelimiter] `shouldBe` [Mn.Subtle, Mn.Subtle]
    it "type variables are italic violet (a second cue beyond colour)" $ (tone (syntaxStyle HsTypeVariable), slant (syntaxStyle HsTypeVariable)) `shouldBe` (Mn.Type, Italic)
    it "pragmas and numbers share lotus" $ map (meaning . tone . syntaxStyle) [HsPragma, HsNumber] `shouldBe` [SynNumber, SynNumber]
    it "holes are chili and wavy" $ (tone (syntaxStyle HsHole), line (syntaxStyle HsHole)) `shouldBe` (Mn.Hole, Wavy)
    it "comments are muted and italic" $ show (syntaxStyle HsComment) `shouldContain` "Italic"

  describe "diagnostics (no meaning by colour alone)" $
    it "(glyph, underline, label) is injective across severities" $
      length (nub [(aIcon a, aLine a, aLabel a) | s <- everything, let a = appearance s]) `shouldBe` length (everything :: [Severity])

  describe "typography" $ do
    it "every role uses a licensed weight of its family" $
      [r | r <- everything :: [Role], let s = Ty.spec r, weight s `notElem` allowed (family s)] `shouldBe` []
    it "scale is the PDF's verbatim" $
      [(sizePx s, leading s) | r <- [Display, Heading, Title, Body, Code], let s = Ty.spec r]
        `shouldBe` [(56, 105), (32, 115), (18, 130), (14, 150), (13, 175)]
    it "brand voices: Fraunces 600, Figtree interface, JetBrains Mono code" $
      [family (Ty.spec r) | r <- [Display, Body, Code]] `shouldBe` [Fraunces, Figtree, JetBrainsMono]

  describe "geometry" $ do
    it "every spacing step is on the 4px grid" $ [s | s <- everything :: [Step], px s `mod` 4 /= 0] `shouldBe` []
    it "spacing steps are strictly increasing" $ let xs = map px (everything :: [Step]) in and (zipWith (<) xs (drop 1 xs)) `shouldBe` True
    it "radii: controls 6, panels 12, dialogs 16; strictly increasing" $ do
      map radiusPx [RControl, RPanel, RDialog] `shouldBe` [6, 12, 16]
      let xs = map radiusPx (everything :: [Radius]) in and (zipWith (<) xs (drop 1 xs)) `shouldBe` True
    it "border is 1px" $ borderPx `shouldBe` 1
    it "balance sums to 100" $ surfacesShare + textShare + violetShare `shouldBe` 100
    it "no shadow and no gradient in the generated stylesheet" $ do
      stylesheet `shouldSatisfy` (not . isInfixOf "box-shadow")
      stylesheet `shouldSatisfy` (not . isInfixOf "gradient")
    it "only status chips are pills; every other radius is within 16" $ do
      [c | c <- everything, radius c == RPill] `shouldBe` [StatusChip]
      maximum [radiusPx (radius c) | c <- everything, c /= StatusChip] `shouldBe` 16
    it "radii include the guide's pill" $ radiusPx RPill `shouldBe` 999

  describe "components" $ do
    it "disabled is always muted, regardless of kind" $
      [c | c <- everything, content (visual c Disabled) /= Mn.Subtle] `shouldBe` []
    it "states are idempotent (property over kind × state × component)" $
      property $ forAll (elements everything) $ \c -> forAll (elements everything) $ \s ->
        inState (kind c) s (inState (kind c) s (base c)) == inState (kind c) s (base c)
    it "exactly the primary button and the status bar rest on a solid violet fill" $
      [c | c <- everything, fill (visual c Normal) == Solid Mn.Action] `shouldBe` [PrimaryButton, StatusBar]
    it "text on a solid fill uses the matching on-colour" $
      [c | c <- everything, s <- everything, fill (visual c s) == Solid Mn.Action, content (visual c s) /= Mn.OnAction, s /= Disabled] `shouldBe` []
    it "a disabled control never shouts: no solid fill" $
      [c | c <- everything, Solid _ <- [fill (visual c Disabled)]] `shouldBe` []
    it "focus is violet, current is saffron, error is chili" $
      [edge (visual Button s) | s <- [Focus, Current, Error]] `shouldBe` [Mn.Focus, Mn.Current, Mn.Error]

  describe "icons" $ do
    it "24px grid, 1.75px stroke, round caps and joins" $ do
      (gridPx, strokeHundredths) `shouldBe` (24, 175)
      mapM_ (\i -> do iconSvg i `shouldContain` "stroke-width=\"1.75\""
                      iconSvg i `shouldContain` "stroke-linecap=\"round\""
                      iconSvg i `shouldContain` "stroke-linejoin=\"round\""
                      iconSvg i `shouldContain` "fill=\"none\"") (everything :: [Icon])
    it "all 16 catalogue icons exist and each has a glyph" $
      (length (everything :: [Icon]), any (null . glyph) everything) `shouldBe` (16, False)

  describe "mark" $ do
    it "minimums are 20px (mark) and 24px (lockup)" $ map minWidthPx [MarkOnly, WithWordmark] `shouldBe` [20, 24]
    it "clear space is at least a quarter of any width (property + boundary)" $
      property $ \(Positive w) -> 4 * clearSpacePx w >= w && clearSpacePx w <= w `div` 4 + 1
    it "clear space of the minimum mark is 5px" $ clearSpacePx 20 `shouldBe` 5

  describe "accessibility" $ do
    it "primary text meets AA on every surface in both modes" $
      [(m, g) | m <- everything, g <- everything, contrast (swatch m Text) (swatch m (groundSwatch g)) < 4.5] `shouldBe` []
    it "the only AA failures are the documented waivers, exactly" $ sort failures `shouldBe` sort waivers
    it "dark theme has zero failures" $ [f | f@(m, _, _) <- failures, m == Dark] `shouldBe` []
    it "there are NO waivers (decision D4): every audited pair passes in both modes, and the list stays pinned to the failures" $
      (waivers, failures) `shouldBe` ([], [])
    it "the 'you are here' mark is at least 3.05:1 on every ground and on the selection wash, in both modes (the project's 0.05 margin)" $ do
      let rows = [rRatio r | r <- audit, Mn.Current `elem` rMeanings r]
      (length rows >= 8, minimum rows >= 3.05) `shouldBe` (True, True)
    it "SaffronMark (D4): saffron itself in Dark; in Light a deepening of saffron whose hue stays within one degree; brand Saffron untouched; used only as the Current mark" $ do
      let hueOf (Rgb r g b) = let c w = fromIntegral w / 255 :: Double
                                  (x, y, z) = (c r, c g, c b)
                                  hi = maximum [x, y, z]; lo = minimum [x, y, z]; d = hi - lo
                              in 60 * (if hi == x then (y - z) / d else if hi == y then 2 + (z - x) / d else 4 + (x - y) / d)
      swatch Dark SaffronMark `shouldBe` swatch Dark Saffron
      swatch Light Saffron `shouldBe` Rgb 0xF4 0xB0 0x3E
      abs (hueOf (swatch Light SaffronMark) - hueOf (swatch Light Saffron)) `shouldSatisfy` (< 1)
      [m | m <- everything, meaning m == SaffronMark] `shouldBe` [Mn.Current]
      [u | u <- everything, Ed.uiPaint Dark u == Ed.Pure SaffronMark] `shouldBe` [Ed.Cursor, Ed.ActiveTabMarker]
    it "the generated report says there are no waivers" $
      fromMaybe "" (lookup "docs/generated/accessibility.md" (artifacts "")) `shouldSatisfy` ("None. Every audited pair meets its threshold" `isInfixOf`)
    it "comments are text like any other: AA (4.5:1) on every backdrop in both modes, and there is no quieter tier" $ do
      usageOf Mn.Comment `shouldBe` TextUse
      [(rMode r, rBg r, rRatio r) | r <- audit, rFg r == SynComment, rRatio r < 4.5] `shouldBe` []
    it "on-violet text meets AA on a violet fill, on-saffron on a saffron fill" $
      [(rMode r, rFg r) | r <- audit, not (passes r), OnFill _ <- [rBg r]] `shouldBe` []
    it "text meets AA on the selection wash in dark" $
      [rFg r | r <- audit, rMode r == Dark, rBg r == OnSelection, rUse r == TextUse, not (passes r)] `shouldBe` []

  describe "departures from the guide (decision D3)" $ do
    it "the set of departures is closed and pinned: exactly these six, each recording the guide's own value" $ do
      sort [(s, m, g) | (s, m, Rgb r gg b) <- departures, let g = (r, gg, b)] `shouldBe` sort [(s, m, (r, gg, b)) | (s, m, h) <- guideDepartures, let Rgb r gg b = hx h]
    it "each departure was needed: the guide's value misses on some backdrop it is used on, and ours passes on every one" $
      [ (s, m) | (s, m, g) <- departures
      , let rows = [r | r <- audit, rMode r == m, rFg r == s]
      , null rows || not (any (\r -> contrast g (backdropRgb m (rBg r)) < required (rUse r)) rows) || not (all passes rows) ] `shouldBe` []
    it "each departure is a small move (no channel by more than 0x20), so hue and character are kept" $
      [ (s, m) | (s, m, Rgb a b c) <- departures, let Rgb x y z = swatch m s
      , maximum [abs (fromIntegral a - fromIntegral x), abs (fromIntegral b - fromIntegral y), abs (fromIntegral c - fromIntegral z)] > (0x20 :: Int) ] `shouldBe` []
    it "light saffron, cardamom, string and red text reach 4.5:1 on every backdrop, as does the comment in both modes" $
      [(rMode r, rFg r, rBg r) | r <- audit, rFg r `elem` [SaffronInk, CardamomInk, SynString, Chili, SynComment], rRatio r < 4.5] `shouldBe` []

  describe "essential boundaries (decision C2)" $ do
    it "the classification is exactly input, select, checkbox and radio" $
      [c | c <- everything, essentialBoundary c] `shouldBe` [Input, Select, Checkbox, Radio]
    it "an essential component never falls back to the decorative hairline, except when Disabled (inactive components are exempt)" $
      [(c, s) | c <- everything, essentialBoundary c, s <- everything, s /= Disabled, edge (visual c s) == Mn.Border] `shouldBe` []
    it "every other component rests on the hairline or an action edge, never on the strong boundary" $
      [c | c <- everything, not (essentialBoundary c), edge (visual c Normal) `notElem` [Mn.Border, Mn.Action]] `shouldBe` []
    it "the boundary is audited as a glyph on every ground and the selection wash in both modes, and passes everywhere" $ do
      let rows = [r | r <- audit, rFg r == LineStrong]
      sort [(rMode r, rBg r) | r <- rows] `shouldBe` sort [(m, bd) | m <- everything, bd <- OnSelection : map OnGround everything]
      [(rMode r, rBg r, rRatio r) | r <- rows, not (passes r), rUse r /= GlyphUse || rRatio r < 3] `shouldBe` []
    it "the decorative hairline is never audited, and stays the guide's colour" $ do
      [rMode r | r <- audit, rFg r == Line] `shouldBe` []
      [(m, swatch m Line) | m <- everything] `shouldBe` [(Dark, hx "#3A2F4D"), (Light, hx "#DDD3EC")]
    it "the generated CSS gives exactly the essential components the boundary colour, and Disabled returns them to the hairline" $ do
      let blockFrom key = takeWhile (/= '}') (concat (take 1 [t | t <- tails stylesheet, key `isPrefixOf` t]))
          strong c = "border-color: var(--rasika-semantic-boundary);" `isInfixOf` blockFrom (".rk-" ++ slug c ++ " {")
      [c | c <- everything, strong c /= essentialBoundary c] `shouldBe` []
      "border-color: var(--rasika-semantic-border);" `isInfixOf` blockFrom ".rk-input:disabled" `shouldBe` True
    it "in a terminal the boundary draws in its own colour: an input's edge differs from a button's" $ do
      let r = resolve (Caps TrueColour True True) dark
      (border (look r Input Normal), border (look r Button Normal)) `shouldBe` (Direct (swatch Dark LineStrong), Direct (swatch Dark Line))

  describe "terminal capabilities (a pure function of the environment)" $ do
    it "NO_COLOR (non-empty) and TERM=dumb mean no colour; an empty NO_COLOR does not" $ do
      depth (detect [("NO_COLOR", "1"), ("COLORTERM", "truecolor")]) `shouldBe` NoColour
      depth (detect [("TERM", "dumb")]) `shouldBe` NoColour
      depth (detect [("NO_COLOR", ""), ("COLORTERM", "truecolor")]) `shouldBe` TrueColour
    it "depth follows COLORTERM, known terminals, then TERM, then the sixteen slots" $
      map (depth . detect)
        [ [("COLORTERM", "truecolor")], [("COLORTERM", "24bit")], [("TERM", "xterm-kitty")], [("WT_SESSION", "x")]
        , [("TERM", "xterm-256color")], [("TERM", "tmux-256color")], [("TERM", "linux")], [] ]
        `shouldBe` [TrueColour, TrueColour, TrueColour, TrueColour, Xterm256, Xterm256, Ansi16, Ansi16]
    it "the curly underline is claimed only for terminals known to draw it" $
      map (curly . detect)
        [ [("TERM", "xterm-kitty")], [("TERM_PROGRAM", "WezTerm")], [("VTE_VERSION", "5200")], [("VTE_VERSION", "5100")]
        , [("COLORTERM", "truecolor")], [("TERM", "tmux-256color")], [] ]
        `shouldBe` [True, True, True, False, False, False, False]
    it "RASIKA_CURLY overrides detection both ways" $
      (curly (detect [("RASIKA_CURLY", "1")]), curly (detect [("TERM", "xterm-kitty"), ("RASIKA_CURLY", "0")])) `shouldBe` (True, False)
    it "italics are off only on the Linux console and dumb terminals" $
      map (italics . detect) [[("TERM", "linux")], [("TERM", "dumb")], [("TERM", "xterm")], []] `shouldBe` [False, False, True, True]

  describe "attribute algebra (the law: diff then apply reaches the target)" $ do
    it "applying diff a b to a yields b (property)" $
      forAll genAttr $ \a -> forAll genAttr $ \b -> foldl (flip apply) a (diff a b) == b
    it "diff a a is empty: equal neighbours cost zero bytes (property)" $ forAll genAttr $ \a -> null (diff a a)
    it "diff is minimal: one edit per differing field (property)" $
      forAll genAttr $ \a -> forAll genAttr $ \b ->
        length (diff a b) == length (filter id [fg a /= fg b, bg a /= bg b, italic a /= italic b, under a /= under b])
    it "sgr: exact bytes for every colour form and underline" $ do
      sgr [] `shouldBe` ""
      sgr [SetFg (Direct (Rgb 1 2 3)), SetBg (Cube 200)] `shouldBe` "\ESC[38;2;1;2;3;48;5;200m"
      sgr [SetFg (Ansi 5), SetFg (Ansi 13), SetBg (Ansi 9), SetBg Default, SetFg Default] `shouldBe` "\ESC[35;95;101;49;39m"
      sgr [SetItalic True, SetItalic False, SetUnder Curly, SetUnder Straight, SetUnder NoUnder] `shouldBe` "\ESC[3;23;4:3;4;24m"
    it "spans: text survives, equal attributes share one sequence, empty spans vanish" $ do
      let a = plain {fg = Ansi 1}; b = plain {fg = Ansi 2}
          (out, end) = spans plain [(a, "x"), (a, "y"), (b, ""), (b, "z")]
      (stripSgr out, end) `shouldBe` ("xyz", b)
      length (filter (== '\ESC') out) `shouldBe` 2
    it "spans stripped equals the concatenated text (property)" $
      forAll (listOf ((,) <$> genAttr <*> listOf (elements "abc xyz[;m0"))) $ \xs -> stripSgr (fst (spans plain xs)) == concatMap snd xs

  describe "resolved theme (one lookup per cell, graceful at every depth)" $ do
    let at d cv = resolve (Caps d cv True) dark
        everyDepth = everything :: [Depth]
    it "TrueColour is exact: keyword and base are the brand's own colours" $ do
      fg (syntaxAttr (at TrueColour True) HsKeyword) `shouldBe` Direct (swatch Dark SaffronInk)
      (fg (baseAttr (at TrueColour True)), bg (baseAttr (at TrueColour True))) `shouldBe` (Direct (swatch Dark Text), Direct (swatch Dark Ink))
    it "Xterm256 uses only the cube and grey ramp, never the redefinable sixteen" $
      [s | s <- everything :: [Syntax], Cube n <- [fg (syntaxAttr (at Xterm256 False) s)], n < 16] `shouldBe` []
    it "Ansi16 paints no planes and keeps the key meanings pairwise distinct" $ do
      let r = at Ansi16 False
      [u | u <- everything :: [Ed.UiScope], uiBg r u /= Default] `shouldBe` []
      [g | g <- everything :: [Ground], groundColour r g /= Default] `shouldBe` []
      let picks = [Mn.Type, Mn.Function, Mn.Keyword, Mn.Literal, Mn.Number, Mn.Error]
      length (nub [fg (meaningAttr r m) | m <- picks]) `shouldBe` length picks
    it "NoColour has no colour anywhere, yet comments stay italic and holes underlined" $ do
      let r = at NoColour True
      [s | s <- everything :: [Syntax], fg (syntaxAttr r s) /= Default || bg (syntaxAttr r s) /= Default] `shouldBe` []
      (italic (syntaxAttr r HsComment), under (syntaxAttr r HsHole)) `shouldBe` (True, Curly)
    it "the grammar survives every depth: types and constructors agree, functions differ from types" $
      [d | d <- everyDepth, d /= NoColour
         , let r = at d False, fg (syntaxAttr r HsType) /= fg (syntaxAttr r HsConstructor) || fg (syntaxAttr r HsType) == fg (syntaxAttr r HsFunction)] `shouldBe` []
    it "a hole is curly only where the terminal draws it, and always underlined (second cue beyond colour)" $ do
      map (under . (`syntaxAttr` HsHole) . at TrueColour) [True, False] `shouldBe` [Curly, Straight]
    it "italics are dropped where the terminal has none" $
      italic (syntaxAttr (resolve (Caps Ansi16 False False) dark) HsComment) `shouldBe` False
    it "light and dark differ in the resolved base" $
      fg (baseAttr (resolve (Caps TrueColour True True) light)) `shouldNotBe` fg (baseAttr (at TrueColour True))
    it "the selection wash is a flat colour on a plane-capable terminal" $
      uiBg (at TrueColour True) Ed.Selection `shouldBe` Direct (Ed.selectionRgb Dark)
    it "memoised lookups cover every syntax class, severity and meaning without error (totality)" $ do
      let r = at TrueColour True
      length [() | s <- everything :: [Syntax], bg (syntaxAttr r s) == bg (baseAttr r)] `shouldBe` length (everything :: [Syntax])
      length [() | s <- everything :: [Severity], bg (severityAttr r s) == bg (baseAttr r)] `shouldBe` length (everything :: [Severity])
      length (nub [fg (meaningAttr r m) | m <- everything :: [Meaning]]) `shouldSatisfy` (> 5)

  describe "component looks (visual contracts, concrete for a terminal)" $ do
    let r d = resolve (Caps d True True) dark
        lookAt d = look (r d)
    it "the primary button and status bar are solid violet with on-violet text, and keep it even at 16 colours" $ do
      [body (lookAt TrueColour c Normal) | c <- [PrimaryButton, StatusBar]] `shouldBe` replicate 2 (Attr (Direct (swatch Dark OnViolet)) (Direct (swatch Dark Violet)) False NoUnder)
      [bg (body (lookAt Ansi16 c Normal)) | c <- [PrimaryButton, StatusBar]] `shouldBe` [Ansi 5, Ansi 5]
    it "ordinary containers rest on a plane where planes exist, and on the terminal's own background where not" $ do
      bg (body (lookAt TrueColour Panel Normal)) `shouldBe` Direct (swatch Dark Surface)
      [bg (body (lookAt d Panel Normal)) | d <- [Ansi16, NoColour]] `shouldBe` [Default, Default]
    it "hover lifts a flat plane to Raised; a disabled primary button loses its shout" $ do
      bg (body (lookAt TrueColour Button Hover)) `shouldBe` Direct (swatch Dark Raised)
      bg (body (lookAt TrueColour PrimaryButton Disabled)) `shouldBe` Direct (swatch Dark Surface)
    it "focus is a violet edge, current a saffron edge, error a chili edge" $
      [border (lookAt TrueColour Input st) | st <- [Focus, Current, Error]] `shouldBe` map (Direct . swatch Dark) [Violet, Saffron, Chili]
    it "every component in every state resolves at every depth (totality of the tabulation)" $
      length [() | d <- everything, c <- everything :: [Component], st <- everything :: [State], body (lookAt d c st) == body (lookAt d c st)]
        `shouldBe` length (everything :: [Depth]) * length (everything :: [Component]) * length (everything :: [State])

  describe "terminal session (OSC 10/11/12/4 in, 104/110/111/112 out)" $ do
    it "emits nothing when colour is off" $ (enter (Caps NoColour True True) dark, leave (Caps NoColour True True)) `shouldBe` ("", "")
    it "sets the brand background and 16 palette slots, and restores all on leave" $ do
      let c = Caps TrueColour True True
          out = enter c dark
      out `shouldContain` "\ESC]11;rgb:17/11/1f\ESC\\"
      out `shouldContain` "\ESC]12;rgb:f4/b0/3e\ESC\\"
      length (filter (== '\ESC') out) `shouldBe` 38
      leave c `shouldBe` "\ESC]104\ESC\\\ESC]110\ESC\\\ESC]111\ESC\\\ESC]112\ESC\\"
    it "the first palette slot is the raised plane (black)" $ enter (Caps Ansi16 False True) dark `shouldContain` "\ESC]4;0;rgb:2a/21/38"

  describe "automatic light/dark (vision §8.10), pure over the reply and the environment" $ do
    let hexN n v = let h = showHex (v :: Int) "" in replicate (n - length h) '0' ++ h
        reply n (Rgb r g b) = "\ESC]11;rgb:" ++ hexN n (fromIntegral r * (if n == 4 then 257 else 1)) ++ "/" ++ hexN n (fromIntegral g * (if n == 4 then 257 else 1)) ++ "/" ++ hexN n (fromIntegral b * (if n == 4 then 257 else 1)) ++ "\ESC\\"
    it "the query is OSC 11 with a question mark" $ backgroundQuery `shouldBe` "\ESC]11;?\ESC\\"
    it "parses 1-, 2- and 4-digit components with BEL or ST terminators" $ do
      parseBackgroundReply "\ESC]11;rgb:17/11/1f\ESC\\" `shouldBe` Just (Rgb 23 17 31)
      parseBackgroundReply "\ESC]11;rgb:1717/1111/1f1f\a" `shouldBe` Just (Rgb 23 17 31)
      parseBackgroundReply "\ESC]11;rgb:f/0/8\a" `shouldBe` Just (Rgb 255 0 136)
    it "rejects anything else, totally" $
      map parseBackgroundReply ["", "hello", "rgb:zz/00/00", "rgb:11/22", "rgb:12345/0/0", "rgb:/1/2", "\ESC]11;rgba:1/2/3/4\a"]
        `shouldBe` [Nothing, Nothing, Nothing, Nothing, Nothing, Nothing, Nothing]
    it "round-trips every colour through the 2-digit and the 4-digit form (property)" $ do
      forAll genRgb $ \c -> parseBackgroundReply (reply 2 c) == Just c && parseBackgroundReply (reply 4 c) == Just c
    it "classifies the brand's own floors correctly, and the extremes" $ do
      [modeOfBackground (swatch m Ink) | m <- everything] `shouldBe` [Dark, Light]
      (modeOfBackground (Rgb 0 0 0), modeOfBackground (Rgb 255 255 255)) `shouldBe` (Dark, Light)
    it "reads COLORFGBG: dark backgrounds 0-6 and 8, light 7 and 9-15" $
      map fromColorFgBg ["15;0", "0;15", "15;default;0", "7;7", "0;8", "", "x"] `shouldBe` [Just Dark, Just Light, Just Dark, Just Light, Just Dark, Nothing, Nothing]
    it "precedence: explicit override, then the terminal's reply, then COLORFGBG, then the brand default (dark)" $ do
      chooseMode [("RASIKA_THEME", "light")] (Just (Rgb 0 0 0)) `shouldBe` Light
      chooseMode [("COLORFGBG", "0;15")] (Just (Rgb 0 0 0)) `shouldBe` Dark
      chooseMode [("COLORFGBG", "0;15")] Nothing `shouldBe` Light
      chooseMode [] Nothing `shouldBe` Dark
      chooseMode [("RASIKA_THEME", "nonsense")] Nothing `shouldBe` Dark

  describe "frame, diff and the terminal model (ADR 0001)" $ do
    let cellOf ch a = fromMaybe (blank plain) (mkCell [ch] 1 a)
        wide ch a = fromMaybe (blank plain) (mkCell [ch] 2 a)
        red = plain {fg = Ansi 1}
        rowOf = mkFrame plain 5 1 . (: []) . mkRow plain 5
        written ops = sum [length cs | Put cs <- ops]
    it "mkCell accepts widths 1 and 2 and non-empty clusters only" $
      map (\(c, w) -> fmap cwidth (mkCell c w plain)) [("a", 1), ("\28450", 2), ("", 1), ("a", 0), ("a", 3)] `shouldBe` [Just 1, Just 2, Nothing, Nothing, Nothing]
    it "mkRow covers exactly n columns, always (property)" $
      forAll (choose (0, 12)) $ \n -> forAll genCells $ \cs -> sum (map cwidth (rowCells (mkRow plain n cs))) == n
    it "a wide cell that would straddle the edge becomes a blank, never half-drawn" $
      map cluster (rowCells (mkRow plain 3 [cellOf 'a' plain, cellOf 'b' plain, wide '\28450' plain])) `shouldBe` ["a", "b", " "]
    it "diffFrame a a is empty (property)" $ forAll genFrame $ \a -> null (diffFrame a a)
    it "an identical blank frame diffs to nothing" $ diffFrame (blankFrame plain 80 24) (blankFrame plain 80 24) `shouldBe` []
    it "LAW: interpret (diffFrame a b) (render a) == render b (property)" $
      forAll genPair $ \(a, b) -> interpret (diffFrame a b) (render a) == render b
    it "LAW end to end: the ENCODED BYTES, parsed by an independent emulator, reach render b (property)" $
      forAll genPair $ \(a, b) -> emulate toySegment (fst (encode plain (diffFrame a b))) (render a) == render b
    it "after a resize the diff needs no knowledge of the old content: even a garbled screen ends correct (property)" $
      forAll genFrame $ \a -> forAll genFrame $ \b -> (frameCols a, frameHeight a) /= (frameCols b, frameHeight b) ==>
        emulate toySegment (fst (encode plain (diffFrame a b))) (garbledScreen (frameCols b) (frameHeight b)) == render b
    it "never rewrites an unchanged cell: cells written equals cells changed, by an independent oracle (property)" $
      forAll genPair $ \(a, b) ->
        let changedCells = length [() | (old, new) <- zip (screenRows (render a)) (screenRows (render b)), (o, n@(Start {})) <- zip old new, o /= n]
        in written (diffFrame a b) == changedCells
    it "a single-cell edit is one Goto and one Put" $
      diffFrame (rowOf [cellOf c plain | c <- "abcde"]) (rowOf [cellOf c plain | c <- "abXde"])
        `shouldBe` [Goto 0 2, Put [cellOf 'X' plain]]
    it "REGRESSION overwriting half of a wide cell rewrites its other half" $ do
      let a = rowOf [cellOf 'x' plain, wide '\28450' plain, cellOf 'y' plain]
          b = rowOf [cellOf 'x' plain, cellOf 'p' plain, cellOf 'q' plain, cellOf 'y' plain]
      diffFrame a b `shouldBe` [Goto 0 1, Put [cellOf 'p' plain, cellOf 'q' plain]]
    it "the model is sensitive: a diff that left half a wide cell behind would be caught" $ do
      let a = rowOf [cellOf 'x' plain, wide '\28450' plain, cellOf 'y' plain]
          b = rowOf [cellOf 'x' plain, cellOf 'p' plain, cellOf 'q' plain, cellOf 'y' plain]
      interpret [Goto 0 1, Put [cellOf 'p' plain]] (render a) `shouldNotBe` render b
      any (elem Garbled) (screenRows (interpret [Goto 0 1, Put [cellOf 'p' plain]] (render a))) `shouldBe` True
    it "golden bytes: a coloured single-cell edit, and a clear" $ do
      encode plain [Goto 1 2, Put [cellOf 'x' red]] `shouldBe` ("\ESC[2;3H\ESC[31mx", red)
      encode red [ClearAll] `shouldBe` ("\ESC[0m\ESC[2J\ESC[H", plain)
    it "equal neighbouring attributes share one sequence; a wide cell advances two columns" $
      fst (encode plain [Put [cellOf 'a' red, cellOf 'b' red, wide '\28450' red]]) `shouldBe` "\ESC[31mab\28450"
    it "scales: a fully different 200x60 frame (12,000 cells) is one Put per row, and the law holds" $ do
      let big ch = mkFrame plain 200 60 (replicate 60 (mkRow plain 200 (replicate 200 (cellOf ch plain))))
          ops = diffFrame (big 'a') (big 'b')
      (written ops, length [() | Goto _ _ <- ops]) `shouldBe` (12000, 60)
      interpret ops (render (big 'a')) `shouldBe` render (big 'b')
    it "ClearAll then paint reproduces a frame on any screen of its size (property)" $
      forAll genFrame $ \b -> interpret (ClearAll : diffFrame (blankFrame plain (frameCols b) (frameHeight b)) b) (garbledScreen (frameCols b) (frameHeight b)) == render b
    it "blankScreen is what a blank frame renders to" $ render (blankFrame plain 4 2) `shouldBe` blankScreen 4 2

  inputSpec
  sessionSpec
  hardeningSpec
  htmlSpec
  generateSpec
  dtcgSpec
  apiSpec
  architectureSpec
  integrationSpec
  fontSpec
  cascadeSpec
  robustSpec

  describe "xterm-256 matching" $ do
    it "nearestXterm is exact on cube corners" $ (nearestXterm (Rgb 0 0 0), nearestXterm (Rgb 255 255 255)) `shouldBe` (16, 231)
    it "nearestXterm never selects a redefinable system colour (property)" $ forAll genRgb $ \c -> nearestXterm c >= 16
    it "scales to a large input (strict sum over 10^5 colours; sum is a strict fold in base >= 4.16)" $
      sum [fromIntegral (nearestXterm (Rgb (fromIntegral n) 7 9)) | n <- [1 .. 100000 :: Int]] `shouldSatisfy` (> (0 :: Int))

  describe "terminal palette (OSC 4)" $ do
    it "has sixteen distinct slots per mode" $
      [length (nub (map snd (ansi16 m))) | m <- everything] `shouldBe` [16, 16]
    it "every chromatic slot is at least 3:1 on the editor floor in both modes" $
      [(m, sl) | m <- everything, sl <- [Red, Green, Yellow, Blue, Magenta, Cyan], contrast (slotRgb m sl) (swatch m Ink) < 3] `shouldBe` []
    it "black is the raised plane, white is muted, bright white is text, bright black is the quiet comment colour" $
      [(slotRgb m Black, slotRgb m White, lookup "bright-white" (ansi16 m), lookup "bright-black" (ansi16 m)) | m <- everything]
        `shouldBe` [(swatch m Raised, swatch m Muted, Just (swatch m Text), Just (swatch m SynComment)) | m <- everything]

  describe "editor scopes" $ do
    it "every scope resolves to a colour distinct from the editor floor, in both modes" $
      [(m, u) | m <- everything, u <- everything :: [Ed.UiScope], Ed.paintRgb m (Ed.uiPaint m u) == swatch m Ink] `shouldBe` []
    it "signals meant to be seen as glyphs keep 3:1 on floor and plane" $
      [(m, u, g) | m <- everything, u <- [Ed.DiffAdded, Ed.DiffRemoved, Ed.DiffChanged, Ed.StatusPassed, Ed.StatusBuilding, Ed.StatusHole, Ed.StatusFailed, Ed.GhciPrompt, Ed.GhciError]
              , g <- [Floor, Plane], contrast (Ed.paintRgb m (Ed.uiPaint m u)) (swatch m (groundSwatch g)) < 3] `shouldBe` []
    it "saffron marks position: the caret and active-tab marker use the mark tier in BOTH modes (raw saffron in Dark, D4's 3:1 cousin in Light), and nothing uses raw Saffron as an editor paint" $ do
      [(m, u) | m <- everything, u <- everything, Ed.uiPaint m u == Ed.Pure SaffronMark] `shouldBe` [(m, u) | m <- everything, u <- [Ed.Cursor, Ed.ActiveTabMarker]]
      [(m, u) | m <- everything, u <- everything, Ed.uiPaint m u == Ed.Pure Saffron] `shouldBe` []
    it "position text (active line number, REPL prompt) uses the text-safe tier" $
      [u | u <- everything, Ed.uiPaint Dark u == Ed.Pure SaffronInk] `shouldBe` [Ed.ActiveLineNumber, Ed.GhciPrompt]
    it "in dark the saffron marks keep 3:1 on every plane" $
      [u | u <- [Ed.Cursor, Ed.ActiveTabMarker], g <- everything, contrast (Ed.paintRgb Dark (Ed.uiPaint Dark u)) (swatch Dark (groundSwatch g)) < 3] `shouldBe` []
    it "the selection wash is distinguishable from the current line in both modes" $
      [m | m <- everything, Ed.selectionRgb m == swatch m Raised] `shouldBe` []
    it "the current line is the brand's Raised plane" $ Ed.uiPaint Light Ed.CurrentLine `shouldBe` Ed.Pure Raised

  describe "mix (flat tints)" $ do
    it "endpoints: 0% is the background, 100% the foreground; out-of-range clamps" $ do
      forAll genRgb $ \a -> forAll genRgb $ \b -> mix 0 a b == b && mix 100 a b == a && mix (-5) a b == b && mix 400 a b == a
    it "every channel lies between its inputs (property)" $
      forAll genRgb $ \a -> forAll genRgb $ \b -> forAll (choose (0, 100)) $ \p ->
        let Rgb r g bl = mix p a b; Rgb r1 g1 b1 = a; Rgb r2 g2 b2 = b
            between x y z = x >= min y z && x <= max y z
        in between r r1 r2 && between g g1 g2 && between bl b1 b2

  describe "stylesheet integrity" $ do
    it "every var(--rasika-*) the stylesheet uses is defined by it" $ do
      t <- readFile "examples/website/index.template.html"
      let defined = mapMaybe (varName . dropWhile (== ' ')) (lines stylesheet)
          used = concatMap uses (lines stylesheet ++ lines t)
      [v | v <- nub used, v `notElem` defined] `shouldBe` []

  describe "colour arithmetic" $ do
    it "contrast is symmetric and >= 1 (property)" $ forAll genRgb $ \a -> forAll genRgb $ \b -> contrast a b == contrast b a && contrast a b >= 1
    it "contrast is 21 for black/white" $
      contrast (Rgb 0 0 0) (Rgb 255 255 255) `shouldSatisfy` (\x -> abs (x - 21) < 1e-9)
    it "hex is always 7 characters (property)" $ forAll genRgb $ \c -> length (hex c) == 7
    it "hex is #RRGGBB, upper-case, zero-padded at boundaries" $
      (hex (Rgb 0 0 0), hex (Rgb 255 255 255), hex (Rgb 1 10 160)) `shouldBe` ("#000000", "#FFFFFF", "#010AA0")

  describe "no accidental colours" $
    it "colour literals appear only in Brand.hs" $ do
      fs <- concat <$> mapM hsFiles ["src", "app", "examples"]
      offenders <- fmap concat . forM fs $ \f -> do s <- readFile f; pure [f | literals s, not ("Brand.hs" `isSuffixOf` f)]
      offenders `shouldBe` []

  describe "generated artifacts" $ do
    it "checked-in files equal the canon's rendering (no drift)" $ do
      t <- readFile "examples/website/index.template.html"
      stale <- fmap concat . forM (artifacts t) $ \(p, s) -> do c <- readFile p; pure [p | c /= s]
      stale `shouldBe` []
    it "artifact paths are unique" $
      let ps = map fst (artifacts "") in length ps `shouldBe` S.size (S.fromList ps)
    it "the stylesheet defines every semantic variable the CSS API promises" $
      mapM_ (\m -> stylesheet `shouldContain` ("--rasika-semantic-" ++ slug m ++ ":")) (everything :: [Meaning])
    it "dark is the default and the OS is followed only on opt-in (data-theme=auto)" $ do
      stylesheet `shouldContain` ":root, [data-theme=\"dark\"] {"
      stylesheet `shouldContain` ":root[data-theme=\"auto\"] {"
      stylesheet `shouldSatisfy` (not . isInfixOf ":root:not([data-theme])")
    it "light scope redefines semantics (no frozen dark alias)" $
      stylesheet `shouldContain` "[data-theme=\"light\"] {\n  color-scheme: light;"

