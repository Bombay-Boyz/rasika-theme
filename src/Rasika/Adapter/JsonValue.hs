-- | A tiny JSON value and its deterministic pretty-printer, shared by the JSON adapters ("Rasika.Adapter.Json" and
-- "Rasika.Adapter.Dtcg"). Pure and total; no dependency. Numbers are carried as already-rendered text ('JNum'), so no
-- 'Double' ever reaches an artifact and the output is the same on every platform.
module Rasika.Adapter.JsonValue (J (..), render, nest) where

import Data.Char (isControl, ord)
import Data.List (intercalate)
import qualified Data.Map.Strict as M
import Numeric (showHex)

-- | @JNum@ must hold a valid JSON number (the callers build it from integers only).
data J = JObj [(String, J)] | JArr [J] | JStr String | JInt Int | JNum String

render :: Int -> J -> String
render ind = \case
  JStr s -> show' s
  JInt n -> show n
  JNum t -> t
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

