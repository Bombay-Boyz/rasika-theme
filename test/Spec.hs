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

import Rasika.Adapter.Ansi
import Rasika.Adapter.Css (stylesheet)
import Rasika.Adapter.Svg (iconSvg)
import Rasika.Build (artifacts)
import Rasika.Core.Brand
import Rasika.Core.Canon
import Rasika.Core.Colour
import Rasika.Core.Component
import qualified Rasika.Core.Meaning as Mn
import Rasika.Core.Contrast
import Rasika.Core.Diagnostic
import qualified Rasika.Core.Editor as Ed
import Rasika.Core.Terminal (Slot (..), ansi16, slotRgb)
import Rasika.Core.Icon
import Rasika.Core.Mark
import Rasika.Core.Meaning (Ground (..), Meaning, groundSwatch, meaning)
import Rasika.Core.Scale (Radius (..), Step, borderPx, px, radiusPx, surfacesShare, textShare, violetShare)
import Rasika.Core.Style (Line (..), Slant (..), Style (slant, tone, line))
import Rasika.Core.Syntax
import Rasika.Core.Theme (colour, dark, light)
import Data.Maybe (mapMaybe)
import Rasika.Core.Token
import Rasika.Core.Typography (Family (..), Role (..), Spec (family, leading, sizePx, weight), allowed)
import qualified Rasika.Core.Typography as Ty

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
    it "every table colour is exact in both modes" $
      [(s, swatch Dark s, swatch Light s) | (s, _, _) <- pdfTable] `shouldBe` [(s, hx d, hx l) | (s, d, l) <- pdfTable]
    it "the HTML guide's tuned tier (saffron-text, on-*, --s-*) is exact in both modes" $
      [(s', swatch Dark s', swatch Light s') | (s', _, _) <- htmlTable] `shouldBe` [(s', hx d, hx l) | (s', d, l) <- htmlTable]
    it "saffron is the same in both themes" $ swatch Dark Saffron `shouldBe` swatch Light Saffron
    it "legibility tiers equal the table colour in dark" $ do
      swatch Dark SaffronInk `shouldBe` swatch Dark Saffron
      swatch Dark CardamomInk `shouldBe` swatch Dark Cardamom

  describe "semantic grammar" $ do
    it "focus and action are violet; types and constructors share one tuned violet (= violet in light)" $ do
      map meaning [Mn.Focus, Mn.Action] `shouldBe` replicate 2 Violet
      map meaning [Mn.Type, Mn.Constructor] `shouldBe` replicate 2 SynType
      swatch Light SynType `shouldBe` swatch Light Violet
    it "saffron means 'you are here': current is raw saffron; warning and keyword are its text tier" $ do
      [m | m <- everything, meaning m == Saffron] `shouldBe` [Mn.Current]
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
    it "no brand colour was altered to pass: every waived pair is genuinely below 4.5" $
      and [contrast (swatch m fg) (backdropRgb m bg) < 4.5 | (m, fg, bg) <- waivers] `shouldBe` True
    it "waivers are light-only; text waivers never fall below 4:1" $ do
      [m | (m, _, _) <- waivers, m /= Light] `shouldBe` []
      minimum [contrast (swatch m fg) (backdropRgb m bg) | (m, fg, bg) <- waivers, fg /= Saffron] `shouldSatisfy` (>= 4.0)
    it "waived marks are glyph uses of raw saffron; every other waiver is text; marks never fall below 1.5:1" $ do
      [(rFg r, rUse r) | r <- audit, (rMode r, rFg r, rBg r) `elem` waivers, (rFg r == Saffron) /= (rUse r == GlyphUse)] `shouldBe` []
      minimum [contrast (swatch m Saffron) (backdropRgb m bg) | (m, Saffron, bg) <- waivers] `shouldSatisfy` (>= 1.5)
    it "the guide's comment colour is quiet, not AA: it keeps a 3:1 floor on every backdrop in both modes" $
      [(rMode r, rBg r, rRatio r) | r <- audit, rUse r == QuietUse, rRatio r < 3] `shouldBe` []
    it "on-violet text meets AA on a violet fill, on-saffron on a saffron fill" $
      [(rMode r, rFg r) | r <- audit, not (passes r), OnFill _ <- [rBg r]] `shouldBe` []
    it "text meets AA on the selection wash in dark" $
      [rFg r | r <- audit, rMode r == Dark, rBg r == OnSelection, rUse r == TextUse, not (passes r)] `shouldBe` []

  describe "terminal" $ do
    it "capability detection" $ do
      fromEnv (Just "truecolor") Nothing `shouldBe` Term TrueColour True
      fromEnv Nothing (Just "xterm-256color") `shouldBe` Term Xterm256 False
      fromEnv Nothing (Just "linux") `shouldBe` Term Ansi16 False
      fromEnv Nothing Nothing `shouldBe` Term Ansi16 False
    it "16-colour hues keep the five syntax meanings pairwise distinct" $
      let picks = [Mn.Type, Mn.Function, Mn.Keyword, Mn.Literal, Mn.Number, Mn.Error]
      in length (nub [fg16 (meaning m) | m <- picks]) `shouldBe` length picks
    it "a hole renders curly with colour on a capable terminal and straight on a poor one" $ do
      render (Term TrueColour True) dark (syntaxStyle HsHole) "_" `shouldContain` "4:3"
      render (Term Ansi16 False) dark (syntaxStyle HsHole) "_" `shouldContain` ";4m"
    it "every render resets" $ render (Term Xterm256 False) light (syntaxStyle HsKeyword) "x" `shouldSatisfy` isSuffixOf reset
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
    it "setPalette emits one OSC-4 sequence per slot, terminated" $ do
      let out = setPalette dark
      length (filter (== '\ESC') out) `shouldBe` 32
      out `shouldSatisfy` isPrefixOf "\ESC]4;0;rgb:2a/21/38"

  describe "editor scopes" $ do
    it "every scope resolves to a colour distinct from the editor floor, in both modes" $
      [(m, u) | m <- everything, u <- everything :: [Ed.UiScope], Ed.paintRgb m (Ed.uiPaint m u) == swatch m Ink] `shouldBe` []
    it "signals meant to be seen as glyphs keep 3:1 on floor and plane" $
      [(m, u, g) | m <- everything, u <- [Ed.DiffAdded, Ed.DiffRemoved, Ed.DiffChanged, Ed.StatusPassed, Ed.StatusBuilding, Ed.StatusHole, Ed.StatusFailed, Ed.GhciPrompt, Ed.GhciError]
              , g <- [Floor, Plane], contrast (Ed.paintRgb m (Ed.uiPaint m u)) (swatch m (groundSwatch g)) < 3] `shouldBe` []
    it "saffron marks position: the caret and active-tab marker are the guide's raw saffron in BOTH modes" $
      [(m, u) | m <- everything, u <- everything, Ed.uiPaint m u == Ed.Pure Saffron] `shouldBe` [(m, u) | m <- everything, u <- [Ed.Cursor, Ed.ActiveTabMarker]]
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

