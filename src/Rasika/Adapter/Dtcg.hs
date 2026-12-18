-- | A STRICT Design Tokens Community Group export (format specification 2025.10), one self-contained file per mode.
--
-- This is separate from "Rasika.Adapter.Json" on purpose. @tokens/*.json@ is Rasika's own interchange format: richer
-- (provenance, per-mode objects, untyped text values) and therefore not valid DTCG. This module emits only what the
-- specification can express, and is validated against the specification's own JSON Schema in CI (@scripts/validate-dtcg.mjs@).
--
-- Mapping (the table is also in @docs/dtcg.md@):
--
-- > Rasika            DTCG
-- > VRgb / VByMode    color        {colorSpace: "srgb", components: [r, g, b] in [0,1], hex}, resolved for the file's mode
-- > VRef              the alias {a.b}, with the resolved $type stated
-- > VPx, VFontSize   dimension    {value, unit: "px"}   (CSS renders VFontSize as rem; tokens stay px)
-- > VMs               duration     {value, unit: "ms"}
-- > VHundredths, VInt number
-- > VWeight           fontWeight
-- > VStack            fontFamily   (array)
-- > VText "ease-out"… cubicBezier  (the CSS keyword's published control points)
-- > any other VText   NOT EXPRESSIBLE: no DTCG type. Listed under $extensions."dev.rasika".omitted, never dropped silently
--
-- Rasika's provenance and description travel as @$description@ and @$extensions."dev.rasika".provenance@ (the
-- specification reserves @$extensions@ for vendor data and asks for reverse-domain keys). Colour components are
-- rendered from integers only (six decimals), so no 'Double' reaches the file and every component converts back to its
-- exact byte.
module Rasika.Adapter.Dtcg (dtcgFiles, dtcgVersion, dtcgOmitted) where

import qualified Data.Map.Strict as M
import Data.Maybe (mapMaybe)
import Rasika.Adapter.JsonValue (J (..), nest, render)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Colour (Rgb (..), hex)
import Rasika.Core.Token

-- | The specification version this export targets and is validated against.
dtcgVersion :: String
dtcgVersion = "2025.10"

-- | A DTCG token type and its @$value@.
data Typed = Typed String J

-- | @0.5@, @1@, @1.75@: a non-negative fixed-point number with at most @digits@ decimals, trailing zeros removed.
fixed :: Int -> Int -> String
fixed digits n = whole ++ (if null frac then "" else '.' : frac)
  where
    (q, r) = n `divMod` (10 ^ digits)
    whole = show q
    padded = let t = show r in replicate (digits - length t) '0' ++ t
    frac = reverse (dropWhile (== '0') (reverse padded))

-- | A colour channel byte as a decimal in [0,1], six places, rounded half-up. Integer arithmetic only.
component :: Integral a => a -> J
component w = JNum (fixed 6 ((fromIntegral w * 1000000 + 127) `div` 255))

colour :: Rgb -> J
colour c@(Rgb r g b) = JObj [("colorSpace", JStr "srgb"), ("components", JArr (map component [r, g, b])), ("hex", JStr (hex c))]

-- | The control points of the CSS easing keywords (CSS Easing Functions): the only text value that has a DTCG type.
easing :: String -> Maybe [String]
easing k = lookup k
  [ ("linear", ["0", "0", "1", "1"]), ("ease", ["0.25", "0.1", "0.25", "1"]), ("ease-in", ["0.42", "0", "1", "1"])
  , ("ease-out", ["0", "0", "0.58", "1"]), ("ease-in-out", ["0.42", "0", "0.58", "1"]) ]

-- | A value that is not an alias, if DTCG can express it.
direct :: Val -> Maybe Typed
direct = \case
  VRgb c -> Just (Typed "color" (colour c))
  VByMode _ _ -> Nothing                       -- resolved by 'forMode' before this is called
  VRef _ -> Nothing
  VPx n -> Just (Typed "dimension" (JObj [("value", JInt n), ("unit", JStr "px")]))
  VFontSize n -> Just (Typed "dimension" (JObj [("value", JInt n), ("unit", JStr "px")]))
  VMs n -> Just (Typed "duration" (JObj [("value", JInt n), ("unit", JStr "ms")]))
  VHundredths n -> Just (Typed "number" (JNum (fixed 2 n)))
  VInt n -> Just (Typed "number" (JInt n))
  VWeight n -> Just (Typed "fontWeight" (JInt n))
  VStack ss | not (null ss) -> Just (Typed "fontFamily" (JArr (map JStr ss)))
            | otherwise -> Nothing
  VText t -> Typed "cubicBezier" . JArr . map JNum <$> easing t

-- | Every entry's type and value for one mode, with aliases kept as aliases. An alias whose chain ends in something DTCG
-- cannot type (or is dangling or cyclic) is itself not expressible.
typedFor :: Mode -> [Entry] -> M.Map Name (Typed, Maybe Name)
typedFor m es = M.fromList [(n, t) | e <- es, let n = entryName e, Just t <- [typeOf [n] (forMode m (entryVal e))]]
  where
    env = M.fromList [(entryName e, forMode m (entryVal e)) | e <- es]
    typeOf seen = \case
      VRef t | t `elem` seen -> Nothing
             | otherwise -> do v <- M.lookup t env
                               Typed ty _ <- fst <$> typeOf (t : seen) v
                               pure (Typed ty (JStr ("{" ++ dotted t ++ "}")), Just t)
      v -> (, Nothing) <$> direct v

-- | The entries (for one mode) that have no DTCG form, with their Rasika text value: reported, never silently lost.
dtcgOmitted :: Mode -> [Entry] -> [(String, String)]
dtcgOmitted m es = [(dotted (entryName e), text (forMode m (entryVal e))) | e <- es, M.notMember (entryName e) (typedFor m es)]
  where text = \case VText t -> t; VStack ss -> unwords ss; v -> show v

provenance :: Entry -> J
provenance e = JObj [("dev.rasika", JObj [("provenance", JStr (slug (entryProv e)))])]

token :: M.Map Name (Typed, Maybe Name) -> Entry -> Maybe ([String], J)
token typed e = do
  (Typed ty v, _) <- M.lookup (entryName e) typed
  pure (segments (entryName e), JObj ([("$type", JStr ty), ("$value", v)] ++ [("$description", JStr (entryNote e)) | not (null (entryNote e))] ++ [("$extensions", provenance e)]))

-- | @dtcg/rasika.<mode>.tokens.json@, strict DTCG, aliases resolved within the file.
dtcgFile :: Mode -> [Entry] -> (FilePath, String)
dtcgFile m es = ("dtcg/rasika." ++ lower m ++ ".tokens.json", render 0 (JObj (header ++ groups)) ++ "\n")
  where
    lower = \case Dark -> "dark"; Light -> "light"
    typed = typedFor m es
    groups = case nest (mapMaybe (token typed) es) of JObj kvs -> kvs; _ -> []
    omitted = dtcgOmitted m es
    header =
      [ ("$schema", JStr ("https://www.designtokens.org/schemas/" ++ dtcgVersion ++ "/format.json"))
      , ("$description", JStr ("Rasika design tokens, " ++ lower m ++ " mode. Generated from the typed canon; strict DTCG " ++ dtcgVersion ++ ". Rasika-only data is under $extensions.\"dev.rasika\"."))
      , ("$extensions", JObj [("dev.rasika", JObj [ ("profile", JStr ("dtcg-" ++ dtcgVersion)), ("mode", JStr (lower m))
                                                  , ("omitted", JObj [(k, JStr v) | (k, v) <- omitted]) ])]) ]

-- | Both modes.
dtcgFiles :: [Entry] -> [(FilePath, String)]
dtcgFiles es = [dtcgFile Dark es, dtcgFile Light es]
