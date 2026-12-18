-- | W3C-design-tokens-shaped JSON: the interchange format any future adapter (Rust, Swift, Qt, …) reads.
-- Generated from @canonical@, never edited.
module Rasika.Adapter.Json (domainFiles, themeFile, aliasProblems) where

import Data.List (intercalate, nub)
import qualified Data.Map.Strict as M
import Data.Maybe (fromMaybe)
import Rasika.Adapter.JsonValue (J (..), nest, render)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Colour (hex)
import Rasika.Core.Token

val :: Val -> J
val = \case
  VByMode d l -> JObj [("dark", JStr (hex d)), ("light", JStr (hex l))]
  VRgb c -> JStr (hex c)
  VRef n -> JStr ("{" ++ dotted n ++ "}")
  VPx n -> JStr (show n ++ "px")
  VFontSize n -> JStr (show n ++ "px")
  VMs n -> JStr (show n ++ "ms")
  VHundredths n -> JStr (hundredths n)
  VInt n -> JInt n
  VWeight n -> JInt n
  VStack ss -> JArr (map JStr ss)
  VText t -> JStr t

leaf :: Entry -> J
leaf e = JObj ([("$value", val (entryVal e)), ("$provenance", JStr (slug (entryProv e)))] ++ [("$description", JStr (entryNote e)) | not (null (entryNote e))])

fileOf :: String -> FilePath
fileOf d = fromMaybe "brand" (lookup d table) ++ ".json"
  where
    table = [("color", "color"), ("semantic", "semantic"), ("syntax", "syntax"), ("type", "typography"), ("space", "spacing")
            , ("radius", "shape"), ("border", "shape"), ("elevation", "shape"), ("focus", "shape"), ("icon", "icon"), ("motion", "motion"), ("editor", "editor"), ("ansi", "terminal"), ("degrade", "terminal")]

-- | @tokens/*.json@: one file per domain, each entry carrying its provenance.
domainFiles :: [Entry] -> [(FilePath, String)]
domainFiles es = [("tokens/" ++ f, render 0 (nest [(segments (entryName e), leaf e) | e <- group]) ++ "\n") | (f, group) <- M.toList byFile]
  where byFile = M.fromListWith (flip (++)) [(fileOf (domain (entryName e)), [e]) | e <- es]

-- | Every alias that cannot be resolved, for either mode: a reference to a name that does not exist, or a cycle.
-- 'themeFile' is TOTAL (it renders such an alias as an empty string rather than diverging), so this is how a bad
-- alias is found: the canon must report none, and the build refuses to generate from one.
aliasProblems :: [Entry] -> [String]
aliasProblems es = nub [msg | e <- es, m <- everything, msg <- walk m [entryName e] (forMode m (entryVal e))]
  where
    env m = M.fromList [(entryName x, forMode m (entryVal x)) | x <- es]
    walk m seen = \case
      VRef n
        | n `elem` seen -> ["alias cycle: " ++ intercalate " -> " (map dotted (reverse (n : seen)))]
        | otherwise -> maybe ["dangling alias: " ++ dotted (head' seen) ++ " -> " ++ dotted n] (walk m (n : seen)) (M.lookup n (env m))
      _ -> []
    head' = \case x : _ -> x; [] -> name []

-- | @themes/<mode>.json@: colour, semantic and syntax with every alias resolved to a literal for the mode. Total:
-- an unresolvable alias (see 'aliasProblems') becomes an empty string, and a cycle is cut where it closes.
themeFile :: Mode -> [Entry] -> String
themeFile m es = render 0 (nest [(segments (entryName e), lit [entryName e] (entryVal e)) | e <- es, domain (entryName e) `elem` ["color", "semantic", "syntax", "editor", "ansi"]]) ++ "\n"
  where
    env = M.fromList [(entryName e, forMode m (entryVal e)) | e <- es]
    lit seen = \case
      VRef n | n `elem` seen -> JStr ""
             | otherwise -> maybe (JStr "") (lit (n : seen)) (M.lookup n env)
      VRgb c -> JStr (hex c)
      VText t -> JStr t
      v -> val v
