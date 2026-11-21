-- | W3C-design-tokens-shaped JSON: the interchange format any future adapter (Rust, Swift, Qt, …) reads.
-- Generated from 'canonical', never edited.
module Rasika.Adapter.Json (domainFiles, themeFile) where

import Data.Char (isControl, ord)
import Data.List (intercalate)
import qualified Data.Map.Strict as M
import Data.Maybe (fromMaybe)
import Numeric (showHex)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Colour (hex)
import Rasika.Core.Token

data J = JObj [(String, J)] | JArr [J] | JStr String | JInt Int

render :: Int -> J -> String
render ind = \case
  JStr s -> show' s
  JInt n -> show n
  JArr xs -> "[" ++ intercalate ", " (map (render ind) xs) ++ "]"
  JObj [] -> "{}"
  JObj kvs -> "{\n" ++ intercalate ",\n" [pad (ind + 2) ++ show' k ++ ": " ++ render (ind + 2) v | (k, v) <- kvs] ++ "\n" ++ pad ind ++ "}"
  where
    pad n = replicate n ' '
    show' s = "\"" ++ concatMap esc s ++ "\""
    -- RFC 8259 section 7: quote, backslash and U+0000..U+001F MUST be escaped. Nothing is ever replaced: decoding the
    -- output gives back exactly the input. DEL and the C1 controls are escaped too (legal, and safe to paste into a terminal).
    esc c = case c of
      '"' -> "\\\""
      '\\' -> "\\\\"
      '\n' -> "\\n"
      '\r' -> "\\r"
      '\t' -> "\\t"
      '\b' -> "\\b"
      '\f' -> "\\f"
      _ | isControl c -> "\\u" ++ hex4 (ord c)
        | otherwise -> [c]
    hex4 n = let h = showHex n "" in replicate (4 - length h) '0' ++ h

-- | Group @(path, value)@ by leading segment; a path that ends here is a leaf.
nest :: [([String], J)] -> J
nest xs = case ([v | ([], v) <- xs], M.toList kids) of
  ([only], []) -> only
  (leaves, ks) -> JObj ([("$value", l) | l <- leaves] ++ [(k, nest v) | (k, v) <- ks])
  where kids = M.fromListWith (flip (++)) [(k, [(ks, v)]) | (k : ks, v) <- xs]

val :: Val -> J
val = \case
  VByMode d l -> JObj [("dark", JStr (hex d)), ("light", JStr (hex l))]
  VRgb c -> JStr (hex c)
  VRef n -> JStr ("{" ++ dotted n ++ "}")
  VPx n -> JStr (show n ++ "px")
  VMs n -> JStr (show n ++ "ms")
  VHundredths n -> JStr (hundredths n)
  VInt n -> JInt n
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

-- | @themes/<mode>.json@: colour, semantic and syntax with every alias resolved to a literal for the mode.
themeFile :: Mode -> [Entry] -> String
themeFile m es = render 0 (nest [(segments (entryName e), lit (entryVal e)) | e <- es, domain (entryName e) `elem` ["color", "semantic", "syntax", "editor", "ansi"]]) ++ "\n"
  where
    env = M.fromList [(entryName e, forMode m (entryVal e)) | e <- es]
    lit = \case VRef n -> maybe (JStr "") lit (M.lookup n env); VRgb c -> JStr (hex c); VText t -> JStr t; v -> val v
