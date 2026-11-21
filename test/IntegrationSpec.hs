-- | The contract for a program that is NOT the Rasika editor: one that writes to a pipe, prints into the user's
-- scrollback, or ports the canon to another language. Each group names the integration failure it prevents.
module IntegrationSpec (integrationSpec) where

import Data.List (isInfixOf, nub)
import qualified Data.Map.Strict as M
import Test.Hspec
import Rasika.Adapter.Conformance (ansiConformance)
import Rasika.Adapter.Css (modeSheet, stylesheet)
import Rasika.Adapter.Json (domainFiles)
import Rasika.Core.Brand (Mode (..), Swatch (..))
import Rasika.Core.Canon (canonical)
import Rasika.Core.Meaning (Meaning, meaning)
import Rasika.Core.Palette16 (ansiSlot)
import Rasika.Core.Syntax (Syntax)
import Rasika.Core.Theme (dark, light, themeOf)
import Rasika.Core.Token (Entry (..), Name (..), Val (..), everything, slug)
import Rasika.Terminal

tty, notTty :: Bool
tty = True
notTty = False

truecolor :: [(String, String)]
truecolor = [("TERM", "xterm-256color"), ("COLORTERM", "truecolor")]

integrationSpec :: Spec
integrationSpec = do
  describe "output detection (a program writing to a pipe must not emit escape codes)" $ do
    it "is Nothing for a pipe or file, so the caller writes plain text" $
      detectOutput notTty truecolor `shouldBe` Nothing
    it "is exactly 'detect' on a terminal" $
      detectOutput tty truecolor `shouldBe` Just (detect truecolor)
    it "honours FORCE_COLOR and CLICOLOR_FORCE on a pipe" $ do
      fmap depth (detectOutput notTty (("FORCE_COLOR", "1") : truecolor)) `shouldBe` Just TrueColour
      fmap depth (detectOutput notTty (("CLICOLOR_FORCE", "1") : truecolor)) `shouldBe` Just TrueColour
    it "does not treat FORCE_COLOR=0 or an empty value as a force" $ do
      detectOutput notTty (("FORCE_COLOR", "0") : truecolor) `shouldBe` Nothing
      detectOutput notTty (("FORCE_COLOR", "") : truecolor) `shouldBe` Nothing
    it "lets NO_COLOR win over a force: colour is off, attributes stay" $
      fmap depth (detectOutput notTty (("NO_COLOR", "1") : ("FORCE_COLOR", "1") : truecolor)) `shouldBe` Just NoColour
    it "turns colour off for CLICOLOR=0 on a terminal, unless forced" $ do
      fmap depth (detectOutput tty (("CLICOLOR", "0") : truecolor)) `shouldBe` Just NoColour
      fmap depth (detectOutput tty (("CLICOLOR", "0") : ("CLICOLOR_FORCE", "1") : truecolor)) `shouldBe` Just TrueColour
    it "never invents a capability: a forced pipe gets what the environment supports" $
      fmap depth (detectOutput notTty [("FORCE_COLOR", "1")]) `shouldBe` Just Ansi16

  describe "palette scopes (a program that does not own the screen must not repaint it)" $ do
    let caps' = Caps TrueColour True True
        scopes = everything :: [PaletteScope]
    it "no scope writes nothing" $ do
      enterWith [] caps' dark `shouldBe` ""
      leaveWith [] caps' `shouldBe` ""
    it "all scopes are exactly the editor's enter and leave" $ do
      enterWith scopes caps' dark `shouldBe` enter caps' dark
      leaveWith scopes caps' `shouldBe` leave caps'
    it "a scope writes only its own sequences" $ do
      let only s = enterWith [s] caps' dark
      only ScopeForeground `shouldSatisfy` (\x -> "]10;" `isInfixOf` x && not ("]11;" `isInfixOf` x || "]4;" `isInfixOf` x))
      only ScopeBackground `shouldSatisfy` (\x -> "]11;" `isInfixOf` x && not ("]10;" `isInfixOf` x || "]4;" `isInfixOf` x))
      only ScopeCursor `shouldSatisfy` (\x -> "]12;" `isInfixOf` x && not ("]10;" `isInfixOf` x || "]4;" `isInfixOf` x))
      length (filter (== '\ESC') (only ScopeAnsi16)) `shouldBe` 32 -- sixteen slots, each ESC ... ESC \
    it "order and repetition do not matter" $
      enterWith (reverse scopes ++ scopes) caps' light `shouldBe` enterWith scopes caps' light
    it "every scope that is entered has its own reset" $ do
      let resetOf = \case ScopeForeground -> "110"; ScopeBackground -> "111"; ScopeCursor -> "112"; ScopeAnsi16 -> "104"
      mapM_ (\s -> leaveWith [s] caps' `shouldBe` "\ESC]" ++ resetOf s ++ "\ESC\\") scopes
    it "writes nothing at all when colour is off" $
      mapM_ (\s -> (enterWith [s] (Caps NoColour True True) dark, leaveWith [s] (Caps NoColour True True)) `shouldBe` ("", "")) scopes

  describe "the sixteen-colour map (one source for the terminal, the tokens and the port fixtures)" $ do
    it "is total, and every slot is a real ANSI slot" $
      mapM_ (\s -> maybe True (\n -> n >= 0 && n <= 15) (ansiSlot s) `shouldBe` True) (everything :: [Swatch])
    it "agrees with what the terminal layer paints at sixteen colours" $
      mapM_ (\s -> swatchColour (resolve (Caps Ansi16 True True) dark) s `shouldBe` maybe Default Ansi (ansiSlot s)) (everything :: [Swatch])
    it "is published as degrade.ansi16.* tokens, one per meaning, equal to the map" $ do
      let published = M.fromList [(dotted' (entryName e), entryVal e) | e <- canonical, take 2 (segs e) == ["degrade", "ansi16"]]
          expected = M.fromList [("degrade.ansi16." ++ slug m, maybe (VText "default") VInt (ansiSlot (meaning m))) | m <- everything :: [Meaning]]
      published `shouldBe` expected
    it "is not leaked into the stylesheets: it is terminal knowledge, not a CSS variable" $ do
      stylesheet `shouldSatisfy` (not . ("degrade" `isInfixOf`))
      modeSheet Dark `shouldSatisfy` (not . ("degrade" `isInfixOf`))
    it "is in tokens/terminal.json for other languages" $
      lookup "tokens/terminal.json" (domainFiles canonical) `shouldSatisfy` maybe False ("\"degrade\"" `isInfixOf`)

  describe "the canon is well-formed (a duplicate name would silently corrupt every adapter)" $ do
    it "has unique entry names" $ do
      let names = map (segs) canonical
      length (nub names) `shouldBe` length names
    it "has no empty path and no empty segment" $
      mapM_ (\e -> segs e `shouldSatisfy` (\p -> not (null p) && all (not . null) p)) canonical
    it "never lets a name be both a value and a group (JSON would merge them)" $ do
      let names = map segs canonical
          prefixes = [take n p | p <- names, n <- [1 .. length p - 1]]
      filter (`elem` names) prefixes `shouldBe` []

  describe "port conformance fixture (docs/generated/ansi-conformance.md)" $ do
    it "covers every meaning and syntax class, in both modes, at every depth" $ do
      mapM_ (\m -> ansiConformance `shouldSatisfy` isInfixOf ("`" ++ slug m ++ "`")) (everything :: [Meaning])
      mapM_ (\x -> ansiConformance `shouldSatisfy` isInfixOf ("`" ++ slug x ++ "`")) (everything :: [Syntax])
      ansiConformance `shouldSatisfy` isInfixOf "## Dark"
      ansiConformance `shouldSatisfy` isInfixOf "## Light"
      ansiConformance `shouldSatisfy` isInfixOf "| Meaning | 24-bit | 256 | 16 | none |"
    it "is plain text: the ESC byte is written as \\e, never embedded" $
      ansiConformance `shouldSatisfy` (not . elem '\ESC')
    it "differs between modes (it would be useless if it ignored the theme)" $
      resolveMode Dark `shouldNotBe` resolveMode Light
  where
    segs e = let Name ps = entryName e in ps
    dotted' e = let Name ps = e in concatMap (\(i, p) -> (if i > (0 :: Int) then "." else "") ++ p) (zip [0 ..] ps)
    resolveMode m = [meaningAttr (resolve (Caps TrueColour True True) (themeOf m)) x | x <- everything :: [Meaning]]
