module ApiSpec (apiSpec) where

import Data.Char (isAsciiUpper, isDigit)
import Data.List (isInfixOf, isPrefixOf, tails)
import Test.Hspec
import Rasika.Adapter.Css (stylesheet)
import Rasika.Adapter.Markdown (waiverSection)
import Rasika.Core.Brand (Mode (..), Swatch, swatch)
import Rasika.Core.Contrast (Backdrop (..), Row (..), audit)
import Rasika.Core.Diagnostic (Severity (..), aLabel, appearance)
import Rasika.Core.Meaning (Ground)
import qualified Rasika.Core.Meaning as Mn
import Rasika.Core.Scale (Density (..))
import Rasika.Core.Style (tone)
import Rasika.Core.Syntax (Syntax, syntaxStyle)
import Rasika.Core.Theme
import Rasika.Core.Token (everything)
import qualified Rasika.Core.Typography as Ty
import Rasika.Showcase (frame)
import Rasika.Terminal (Depth (..), resolve)
import Rasika.Terminal.Caps (Caps (..))

-- | The public convenience API that a first-time user meets: the theme values and their accessors, and the pure report
-- section that prints contrast exceptions. These were never exercised by the rest of the suite (hpc, 2026-12).
apiSpec :: Spec
apiSpec = describe "public API" $ do
  describe "Theme" $ do
    it "dark and light are the two modes at the default (cozy) density" $
      [(themeMode t, themeDensity t) | t <- [dark, light]] `shouldBe` [(Dark, Cozy), (Light, Cozy)]
    it "themeOf picks the theme for a mode, and is the inverse of themeMode" $ do
      (themeOf Dark, themeOf Light) `shouldBe` (dark, light)
      map (themeMode . themeOf) [Dark, Light] `shouldBe` [Dark, Light]
    it "withDensity changes the density and nothing else, and leaves the original alone" $ do
      let t = withDensity Compact light
      (themeMode t, themeDensity t, themeDensity light) `shouldBe` (Light, Compact, Cozy)
    it "raw is the swatch of the theme's mode, for every swatch in both modes" $
      [(m, s) | m <- everything, s <- everything :: [Swatch], raw (themeOf m) s /= swatch m s] `shouldBe` []
    it "groundRgb is the raw colour of the ground's swatch, for every ground in both modes" $
      [(m, g) | m <- everything, g <- everything :: [Ground], groundRgb (themeOf m) g /= raw (themeOf m) (Mn.groundSwatch g)] `shouldBe` []
    it "syntaxRgb is the colour of the syntax class's tone, for every class in both modes" $
      [(m, s) | m <- everything, s <- everything :: [Syntax], syntaxRgb (themeOf m) s /= colour (themeOf m) (tone (syntaxStyle s))] `shouldBe` []
  describe "the waiver section of the contrast report" $ do
    it "says so plainly when there are no waivers" $
      waiverSection [] audit `shouldSatisfy` ("None. Every audited pair meets its threshold" `isInfixOf`)
    it "lists a waiver by name with its ratio and says text is never waived" $
      case audit of
        r : _ -> do
          let out = waiverSection [(rMode r, rFg r, rBg r)] audit
          ("1 rows are waived, by name (" `isInfixOf` out, "ratios" `isInfixOf` out, "Text is never waived." `isInfixOf` out) `shouldBe` (True, True, True)
        [] -> expectationFailure "the audit has no rows"
    it "is total: a waiver that matches no audit row is listed without ratios, and nothing crashes" $
      case audit of
        r : _ -> let out = waiverSection [(rMode r, rFg r, rBg r)] [] in ("rows are waived" `isInfixOf` out, "ratios" `isInfixOf` out) `shouldBe` (True, False)
        [] -> expectationFailure "the audit has no rows"
    it "a waiver on a selection or a fill is named as such" $
      case audit of
        r : _ -> do
          let named b = waiverSection [(rMode r, rFg r, b)] []
          ("selection" `isInfixOf` named OnSelection, "fill:" `isInfixOf` named (OnFill (rFg r))) `shouldBe` (True, True)
        [] -> expectationFailure "the audit has no rows"
  describe "type sizes follow the user's font-size setting (WCAG 1.4.4 and the user's own default)" $ do
    let sizeOf role = [ read ds * 10000 + read (pad4 fs) | t <- tails stylesheet, (name ++ ": ") `isPrefixOf` t
                      , let v = drop (length name + 2) t, let (ds, rest) = span isDigit v, not (null ds)
                      , let fs = case rest of '.' : more -> takeWhile isDigit more; _ -> ""
                      , "rem;" `isPrefixOf` dropWhile (\c -> isDigit c || c == '.') v ] :: [Integer]
          where name = "--rasika-type-" ++ lower (show role) ++ "-size"
        pad4 f = take 4 (f ++ repeat '0')
        lower = map (\c -> if isAsciiUpper c then toEnum (fromEnum c + 32) else c)
    it "every role's size is emitted in rem and, times 16, is exactly its pixel size (identical at the default 16px root)" $
      [r | r <- everything :: [Ty.Role], map (* 16) (sizeOf r) /= [fromIntegral (Ty.sizePx (Ty.spec r)) * 10000]] `shouldBe` []
    it "no font size is a pixel value, and the page's base text is set on body, not on html (a rem size on html would compound)" $ do
      ("font-size: " `isInfixOf` stylesheet, any (\t -> "font-size: " `isPrefixOf` t && "px" `isPrefixOf` dropWhile (\c -> isDigit c || c == '.') (drop 11 t)) (tails stylesheet)) `shouldBe` (True, False)
      ("html { background: var(--rasika-semantic-canvas); color: var(--rasika-semantic-foreground); }" `isInfixOf` stylesheet, "body { font-family:" `isInfixOf` stylesheet) `shouldBe` (True, True)
  describe "the terminal showcase" $
    it "shows the typed-hole diagnostic row, and its severity word is the voice guide's label (no second copy of the wording)" $ do
      let text = unlines [concatMap snd row | row <- frame (resolve (Caps TrueColour True True) dark)]
      ("valid fit" `isInfixOf` text, aLabel (appearance DHole) `isInfixOf` text) `shouldBe` (True, True)
