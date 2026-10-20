-- | Decision B2: the brand typefaces are self-hosted. These tests pin what that means: the generated CSS makes no
-- third-party request, declares exactly the files the canon lists, and every one of those files, with its licence
-- and checksum, is really in the package (the sdist job runs them again from the unpacked archive).
module FontSpec (fontSpec) where

import qualified Data.ByteString as BS
import Data.Char (isSpace)
import Data.List (isInfixOf, isSuffixOf, nub, sort, stripPrefix, tails)
import Data.Maybe (fromMaybe)
import System.Directory (doesFileExist, listDirectory)
import System.FilePath (takeFileName)
import Test.Hspec
import Rasika.Adapter.Css (modeSheet, stylesheet)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Typography (Family (..), FontFile (..), familyName, fontFiles, fontPath, licencePath, stack, unicodeRange, weightValue)

-- | One parsed @font-face block: family, weight, source URL, range, and whether the three fixed declarations are present.
data Face = Face { fFamily :: String, fWeight :: String, fSrc :: String, fRange :: String, fFixed :: Bool } deriving (Eq, Ord, Show)

faces :: String -> [Face]
faces css = [parse (takeWhile (/= '}') rest) | t <- tails css, Just rest <- [stripPrefix "@font-face {" t]]
  where
    parse body = let ds = [(trim k, trim (drop 1 v)) | d <- splitOn ';' body, let (k, v) = break (== ':') d, not (all isSpace d)]
                     get k = fromMaybe "" (lookup k ds)
                 in Face (unquote (get "font-family")) (get "font-weight") (get "src") (get "unicode-range")
                         (get "font-style" == "normal" && get "font-display" == "swap" && "format(\"woff2\")" `isSuffixOf` get "src")
    trim = reverse . dropWhile isSpace . reverse . dropWhile isSpace
    unquote = filter (/= '"')
    splitOn c s = case break (== c) s of (a, _ : more) -> a : splitOn c more; (a, []) -> [a]

fontSpec :: Spec
fontSpec = describe "self-hosted typefaces (decision B2)" $ do
  let sheets = [("rasika.css", stylesheet), ("dark.css", modeSheet Dark), ("light.css", modeSheet Light)]
  it "no generated stylesheet makes a third-party request: no @import, no absolute or scheme-relative URL" $
    [name | (name, css) <- sheets, any (`isInfixOf` css) ["@import", "http://", "https://", "url(//", "url(\"//", "googleapis", "gstatic"]] `shouldBe` []
  it "the stylesheet declares exactly one @font-face per canon file: same family, weight, URL and range, upright and swap" $ do
    let want = sort [Face (familyName f) (show (weightValue w)) ("url(\"../" ++ fontPath ff ++ "\") format(\"woff2\")") (unicodeRange s) True | ff@(FontFile f w s) <- fontFiles]
    sort (faces stylesheet) `shouldBe` want
  it "ships both subsets of every licensed weight: 10 files, no duplicates" $ do
    length fontFiles `shouldBe` 10
    length (nub (map fontPath fontFiles)) `shouldBe` 10
    [(f, length [() | FontFile g _ _ <- fontFiles, g == f]) | f <- [minBound .. maxBound :: Family]]
      `shouldBe` [(Fraunces, 2), (Figtree, 6), (JetBrainsMono, 2)]
  it "every file exists and is a real woff2 (signature 'wOF2'), not an empty placeholder" $ do
    heads <- mapM (\ff -> do b <- BS.readFile (fontPath ff); pure (fontPath ff, BS.take 4 b, BS.length b)) fontFiles
    [p | (p, sig, n) <- heads, sig /= BS.pack [0x77, 0x4F, 0x46, 0x32] || n < 1000] `shouldBe` []
  it "every family ships its licence text, and it is the SIL Open Font License 1.1" $ do
    ts <- mapM (readFile . licencePath) [minBound .. maxBound]
    [licencePath f | (f, t) <- zip [minBound .. maxBound] ts, not ("SIL OPEN FONT LICENSE Version 1.1" `isInfixOf` t)] `shouldBe` []
  it "nothing orphaned: every woff2 on disk is a canon file, and the checksum list covers files and licences" $ do
    onDisk <- filter (".woff2" `isSuffixOf`) <$> listDirectory "assets/fonts"
    sort onDisk `shouldBe` sort (map (takeFileName . fontPath) fontFiles)
    sums <- readFile "assets/fonts/SHA256SUMS"
    let listed = map (takeFileName . trimFile) (lines sums)
    [n | n <- map (takeFileName . fontPath) fontFiles ++ map (takeFileName . licencePath) [minBound .. maxBound], n `notElem` listed] `shouldBe` []
  it "the provenance note ships with the fonts" $ doesFileExist "assets/fonts/README.md" `shouldReturn` True
  it "the stacks are unchanged: the family first, then fallbacks within the same genre" $
    map stack [minBound .. maxBound]
      `shouldBe` [["Fraunces", "Georgia", "serif"], ["Figtree", "system-ui", "sans-serif"], ["JetBrains Mono", "ui-monospace", "monospace"]]
  where
    trimFile l = case words l of [_, f] -> f; _ -> ""
