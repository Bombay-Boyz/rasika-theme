module DtcgSpec (dtcgSpec) where

import Data.List (isInfixOf, isSuffixOf)
import Data.Maybe (fromMaybe)
import Test.Hspec
import Rasika.Adapter.Dtcg
import Rasika.Build (artifacts)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Canon (canonical)
import Rasika.Core.Token (entryName)

dtcgSpec :: Spec
dtcgSpec = describe "strict DTCG export (ECOSYS-01)" $ do
  let files = [(p, s) | (p, s) <- artifacts "", "dtcg/" `isInfixOf` p]
      count needle hay = length (filter (needle `isInfixOf`) (map (take (length needle)) (tails' hay)))
      tails' s = case s of [] -> [[]]; _ : r -> s : tails' r
  it "emits one file per mode, named by the DTCG convention" $
    map fst files `shouldBe` ["dtcg/rasika.dark.tokens.json", "dtcg/rasika.light.tokens.json"]
  it "every canon token is either exported with a type or listed as omitted, in both modes, and never both" $
    mapM_ (\m -> do
      let omitted = length (dtcgOmitted m canonical)
          file = fromMaybe "" (lookup ("dtcg/rasika." ++ (if m == Dark then "dark" else "light") ++ ".tokens.json") files)
          typed = count "\"$type\"" file
      (typed + omitted) `shouldBe` length (map entryName canonical)) [Dark, Light]
  it "no file carries the non-spec $provenance property, and every file declares the spec version" $
    mapM_ (\(_, s) -> ("\"$provenance\"" `isInfixOf` s, "2025.10/format.json" `isInfixOf` s) `shouldBe` (False, True)) files
  it "numbers are rendered from integers: no exponent notation (a digit, e, then a sign) appears, and known bytes render exactly" $ do
    let exponent' s = or (zipWith3 (\x y z -> x `elem` ['0' .. '9'] && y `elem` "eE" && z `elem` ("-+" :: String)) s (drop 1 s) (drop 2 s))
    mapM_ (\(_, s) -> exponent' s `shouldBe` False) files
    -- #2A2138 is bytes 42, 33, 56: 42/255 = 0.164706, 33/255 = 0.129412, 56/255 = 0.219608 (six places, half-up)
    let joined = concatMap snd files
    mapM_ (\needle -> (needle, needle `isInfixOf` joined) `shouldBe` (needle, True)) ["\"components\": [0.164706, 0.129412, 0.219608],\n        \"hex\": \"#2A2138\""]
  it "the files end with a newline and are valid enough to start and end as one object" $
    mapM_ (\(_, s) -> (take 1 s, "}\n" `isSuffixOf` s) `shouldBe` ("{", True)) files
