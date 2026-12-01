-- | Markdown renderings of the canon, for generated documentation. Tables are queries over data, so the
-- docs cannot drift from the code.
module Rasika.Adapter.Markdown (tokenTable, semanticTable, decisionsTable, contrastTable) where

import Data.List (intercalate, nub)
import Rasika.Core.Brand (Mode (..), swatch)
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

contrastTable :: String
contrastTable = waiverSection ++ table ["Mode", "Foreground", "Background", "Use", "Ratio", "Required", "Result", "Meanings"]
  [ [show (rMode r), "`" ++ hex (swatch (rMode r) (rFg r)) ++ "` " ++ slug (rFg r), backdrop (rBg r), slug (rUse r), ratio (rRatio r), ratio (required (rUse r)), result r, unwords (map slug (rMeanings r))]
  | r <- audit ]
  where
    backdrop = \case OnGround g -> slug g; OnSelection -> "selection"; OnFill sw -> "fill:" ++ slug sw
    waiverSection = unlines
      [ "## Waivers", ""
      , show (length waivers) ++ " rows are waived, all in " ++ unwords (nub [show m | (m, _, _) <- waivers]) ++ " mode, all for the meaning"
          ++ (if length waivedMeanings == 1 then " " else "s ") ++ unwords (map (\m -> "`" ++ slug m ++ "`") waivedMeanings)
          ++ ", ratios " ++ ratio (minimum waived) ++ " to " ++ ratio (maximum waived) ++ " against the " ++ show (required GlyphUse) ++ ":1 that non-text marks need."
      , "Text is never waived. Compensating cue: " ++ waiverCue, "" ]
    waived = [rRatio r | r <- audit, (rMode r, rFg r, rBg r) `elem` waivers]
    ratio x = show (fromIntegral (round (x * 100) :: Int) / 100 :: Double) ++ ":1"
    result r | passes r = "PASS" | (rMode r, rFg r, rBg r) `elem` waivers = "FAIL (waived)" | otherwise = "FAIL"
