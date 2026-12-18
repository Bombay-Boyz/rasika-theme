-- | Markdown renderings of the canon, for generated documentation. Tables are queries over data, so the
-- docs cannot drift from the code.
module Rasika.Adapter.Markdown (tokenTable, semanticTable, decisionsTable, contrastTable, waiverSection) where

import Data.List (intercalate)
import Rasika.Core.Brand (Mode (..), Swatch, swatch)
import Rasika.Core.Colour (hex)
import Rasika.Core.Contrast
import Rasika.Core.Meaning (Meaning, meaning)
import Rasika.Core.Token

row :: [String] -> String
row cs = "| " ++ intercalate " | " cs ++ " |\n"

table :: [String] -> [[String]] -> String
table hs rs = row hs ++ row (map (const "---") hs) ++ concatMap row rs

valText :: Val -> String
valText = \case
  VByMode d l -> "dark `" ++ hex d ++ "` / light `" ++ hex l ++ "`"
  VRgb c -> "`" ++ hex c ++ "`"
  VRef n -> "→ `" ++ dotted n ++ "`"
  VPx n -> show n ++ "px"
  VFontSize n -> show n ++ "px"
  VMs n -> show n ++ "ms"
  VHundredths n -> hundredths n
  VInt n -> show n
  VWeight n -> show n
  VStack ss -> intercalate ", " ss
  VText s -> "`" ++ s ++ "`"

tokenTable :: [Entry] -> String
tokenTable es = table ["Token", "Value", "Provenance"] [["`" ++ dotted (entryName e) ++ "`", valText (entryVal e), slug (entryProv e)] | e <- es]

semanticTable :: String
semanticTable = table ["Semantic token", "Resolves to", "Dark", "Light"]
  [ ["`semantic." ++ slug m ++ "`", "`color." ++ slug (meaning m) ++ "`", "`" ++ hex (swatch Dark (meaning m)) ++ "`", "`" ++ hex (swatch Light (meaning m)) ++ "`"]
  | m <- everything :: [Meaning] ]

-- | The "Implementation Decisions" table: Decision / Value / Reason / Normative?
decisionsTable :: [Entry] -> String
decisionsTable es = table ["Decision", "Value", "Status", "Reason"]
  [ ["`" ++ dotted (entryName e) ++ "`", valText (entryVal e), status (entryProv e), entryNote e] | e <- es ]
  where status p = if p == Specified then "specified" else "inferred — adjustable"

-- | The "Waivers" section: the named exceptions to the contrast thresholds, or a statement that there are none. A pure
-- function of the waiver list and the audit rows, so a future waiver is rendered (and tested) without being enabled.
waiverSection :: [(Mode, Swatch, Backdrop)] -> [Row] -> String
waiverSection ws rows = unlines $ ["## Waivers", ""] ++ case ws of
  [] -> ["None. Every audited pair meets its threshold in both modes: non-text marks 3:1, text 4.5:1.", ""]
  _ -> [ show (length ws) ++ " rows are waived, by name (" ++ intercalate ", " [show m ++ " " ++ slug fg ++ " on " ++ backdropName bg | (m, fg, bg) <- ws] ++ ")"
           ++ (if null ratios then "" else ", ratios " ++ ratioText (minimum ratios) ++ " to " ++ ratioText (maximum ratios)) ++ ". Text is never waived.", "" ]
  where ratios = [rRatio r | r <- rows, (rMode r, rFg r, rBg r) `elem` ws]

backdropName :: Backdrop -> String
backdropName = \case OnGround g -> slug g; OnSelection -> "selection"; OnFill sw -> "fill:" ++ slug sw

ratioText :: Double -> String
ratioText x = show (fromIntegral (round (x * 100) :: Int) / 100 :: Double) ++ ":1"

contrastTable :: String
contrastTable = waiverSection waivers audit ++ table ["Mode", "Foreground", "Background", "Use", "Ratio", "Required", "Result", "Meanings"]
  [ [show (rMode r), "`" ++ hex (swatch (rMode r) (rFg r)) ++ "` " ++ slug (rFg r), backdropName (rBg r), slug (rUse r), ratioText (rRatio r), show (required (rUse r)) ++ ":1", result r, unwords (map slug (rMeanings r))]
  | r <- audit ]
  where
    result r | passes r = "PASS" | (rMode r, rFg r, rBg r) `elem` waivers = "FAIL (waived)" | otherwise = "FAIL"
