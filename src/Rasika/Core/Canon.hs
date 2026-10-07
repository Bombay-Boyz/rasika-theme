-- | The canonical token manifest: every domain module flattened into ONE list of 'Entry'. This is the single
-- source of truth; JSON, CSS, ANSI documentation and tables are renderings of it, never copies.
-- Each entry records its provenance, so the "Implementation Decisions" document is a query, not prose.
module Rasika.Core.Canon (canonical, decisions) where

import Rasika.Core.Brand (Mode (..), Swatch (..), swatch)
import Rasika.Core.Colour (hex)
import Rasika.Core.Icon (gridPx, strokeHundredths)
import Rasika.Core.Mark (asset, clearSpacePercent, minWidthPx, Lockup (..), wordmarkTracking)
import Rasika.Core.Meaning (Ground (..), Meaning (..), groundSwatch, meaning)
import Rasika.Core.Scale
import Rasika.Core.Style (Style (..))
import Rasika.Core.Syntax (Syntax (..), syntaxStyle)
import Rasika.Core.Token
import Rasika.Core.Typography

canonical :: [Entry]
canonical = concat [colours, semantics, syntaxes, typography, spacing, shapes, borders, icons, motion, balance, marks, densities]

-- | Everything that is not verbatim from the PDF: the complete list of our own decisions.
decisions :: [Entry]
decisions = filter ((/= Specified) . entryProv) canonical

ref :: [String] -> Val
ref = VRef . name

specified, inferred :: [String] -> Val -> String -> Entry
specified n v = Entry (name n) v Specified
inferred n v = Entry (name n) v Inferred

colours :: [Entry]
colours = map one everything ++ [inferred ["color", "bg"] (ref ["color", "ink"]) "Alias of ink: the task's CSS API names the editor background 'bg'."]
  where
    one s = Entry (name ["color", slug s]) (VByMode (swatch Dark s) (swatch Light s)) (prov s) (note s)
    prov = \case SaffronInk -> Sampled; CardamomInk -> Sampled; _ -> Specified
    note = \case
      SaffronInk -> tier SaffronInk Saffron
      CardamomInk -> tier CardamomInk Cardamom
      _ -> "PDF pp.3-4 colour table."
    tier s base = "Legibility tier: light = " ++ hex (swatch Light s) ++ ", sampled from the PDF p.5 syntax render, because " ++ slug base ++ " is too light to read as text on light surfaces. Dark = " ++ slug base ++ "."

semantics :: [Entry]
semantics = map one everything ++ map plane everything
  where
    one m = Entry (name ["semantic", slug m]) (swatchRef (meaning m)) (if m == Warning then Inferred else Specified)
      (if m == Warning then "Saffron for warnings comes from the task's state map; the PDF is silent." else "PDF p.3-5 semantics.")
    plane g = specified ["semantic", groundName g] (swatchRef (groundSwatch g)) "PDF p.3: Ink, Surface, Raised."
    swatchRef s = ref ["color", slug s]

groundName :: Ground -> String
groundName = \case Floor -> "canvas"; Plane -> "surface"; Lift -> "raised"

syntaxes :: [Entry]
syntaxes = concatMap one everything
  where
    one s = let st = syntaxStyle s; n = ["syntax", kebab (drop 2 (show s))]; p = if s `elem` fromPdf then Specified else Inferred
            in [ Entry (name (n ++ ["colour"])) (ref ["semantic", slug (tone st)]) p ""
               , Entry (name (n ++ ["slant"])) (VText (slug (slant st))) p ""
               , Entry (name (n ++ ["line"])) (VText (slug (line st))) p "" ]
    fromPdf = [HsKeyword, HsType, HsConstructor, HsFunction, HsString, HsNumber, HsPragma, HsComment, HsHole, HsOperator]

typography :: [Entry]
typography = [specified ["type", "family", slug f] (VStack (stack f)) "PDF p.6." | f <- everything]
  ++ concatMap role everything ++ [specified ["type", "code", "ligatures"] (VText "on") "PDF p.6: ligatures on."]
  where
    role r = let s = spec r; p = if r `elem` [Label, Caption] then Inferred else Specified in
      [ Entry (name ["type", slug r, k]) v p (if p == Inferred then "Derived conservatively from the PDF scale." else "PDF p.6-7 scale.")
      | (k, v) <- [ ("family", ref ["type", "family", slug (family s)]), ("weight", VInt (weightValue (weight s)))
                  , ("size", VPx (sizePx s)), ("leading", VHundredths (leading s)) ] ]

spacing :: [Entry]
spacing = [specified ["space", show (units s)] (VPx (px s)) "PDF p.9: steps of 4px." | s <- everything]

shapes :: [Entry]
shapes = [Entry (name ["radius", kebab (drop 1 (show r))]) (VPx (radiusPx r)) (p r) "PDF p.9 shows 6 / 12 / 16; others inferred." | r <- everything]
  where p r = if r `elem` [RControl, RPanel, RDialog] then Specified else Inferred

borders :: [Entry]
borders =
  [ specified ["border", "width"] (VPx borderPx) "PDF p.9: 1px."
  , specified ["border", "colour"] (ref ["semantic", "border"]) "PDF p.9: Line."
  , specified ["elevation", "shadow"] (VText "none") "PDF p.9: no drop shadows; depth is Surface and Raised."
  , inferred ["focus", "ring-width"] (VPx ringPx) "A ring thicker than the 1px hairline, for WCAG 2.4.11."
  , inferred ["focus", "ring-offset"] (ref ["space", "1"]) "One grid step." ]

icons :: [Entry]
icons =
  [ specified ["icon", "size"] (VPx gridPx) "PDF p.7: 24px grid."
  , specified ["icon", "stroke"] (VHundredths strokeHundredths) "PDF p.7: 1.75px."
  , specified ["icon", "linecap"] (VText "round") "PDF p.7."
  , specified ["icon", "linejoin"] (VText "round") "PDF p.7." ]

motion :: [Entry]
motion = [inferred ["motion", slug m] (VMs (ms m)) "Calm: short, no bounce. The PDF sets no durations." | m <- everything]
  ++ [inferred ["motion", "easing"] (VText "ease-out") "Single decelerating curve."]

balance :: [Entry]
balance = [specified ["balance", k] (VInt v) "PDF p.4: surfaces 60, text 25, violet remainder." | (k, v) <- [("surfaces", surfacesShare), ("text", textShare), ("violet", violetShare)]]

marks :: [Entry]
marks =
  [ specified ["mark", "min-width"] (VPx (minWidthPx MarkOnly)) "PDF p.2."
  , specified ["mark", "lockup-min-width"] (VPx (minWidthPx WithWordmark)) "PDF p.2."
  , specified ["mark", "clear-space"] (VInt clearSpacePercent) "PDF p.2: a quarter of the mark's width, every side (percent)."
  , inferred ["mark", "wordmark-tracking"] (VText tracking) "PDF says 'tight tracking' without a value."
  , specified ["mark", "asset"] (VText asset) "The supplied brush artwork, used unmodified." ]
  where (_, _, tracking) = wordmarkTracking

densities :: [Entry]
densities = concat [[inferred ["density", slug d, "pad-y"] (VPx (px (padY d))) h, inferred ["density", slug d, "pad-x"] (VPx (px (padX d))) h] | d <- everything]
  where h = "Control padding; the one sanctioned override axis."
