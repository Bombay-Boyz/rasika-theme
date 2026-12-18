-- | The canonical token manifest: every domain module flattened into ONE list of 'Entry'. This is the single
-- source of truth; JSON, CSS, ANSI documentation and tables are renderings of it, never copies.
-- Each entry records its provenance, so the "Implementation Decisions" document is a query, not prose.
module Rasika.Core.Canon (canonical, decisions) where

import Rasika.Core.Brand (Mode (..), Swatch (..), departures, swatch)
import Rasika.Core.Editor (UiScope (..), paintRgb, uiPaint)
import Rasika.Core.Icon (gridPx, strokeHundredths)
import Rasika.Core.Colour (hex)
import Rasika.Core.Mark (asset, clearSpacePercent, minWidthPx, Lockup (..), wordmarkTracking)
import Rasika.Core.Meaning (Ground (..), Meaning (..), groundSwatch, meaning)
import Rasika.Core.Scale
import Rasika.Core.Style (Style (..))
import Rasika.Core.Palette16 (ansi16, ansiSlot)
import Rasika.Core.Syntax (Syntax (..), syntaxStyle)
import Rasika.Core.Token
import Rasika.Core.Typography

canonical :: [Entry]
canonical = concat [colours, semantics, syntaxes, editor, terminal, degrade, typography, spacing, shapes, borders, icons, motion, balance, marks, densities]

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
    one s = Entry (name ["color", slug s]) (VByMode (swatch Dark s) (swatch Light s)) (prov s) (note s ++ departed s)
    -- A swatch is the guide's unless it is ours (decision C2) or departs from the guide's value (decision D3).
    prov s = if s == LineStrong || s == SaffronMark || any (\(x, _, _) -> x == s) departures then Inferred else Specified
    departed s = concat [" Decision D3: " ++ show m ++ " adjusted to AA; the guide's value is " ++ hex g ++ "." | (x, m, g) <- departures, x == s]
    note = \case
      LineStrong -> "Decision C2: the edge of a control whose boundary identifies it (input, select, checkbox, radio); 3:1 on every backdrop. Line stays the decorative hairline."
      SaffronMark -> "Decision D4: the colour of the caret, active-tab marker and rail marker. Dark = saffron; Light = the closest colour to saffron (OKLab) that is 3:1 on every light ground. Never a fill."
      SaffronInk -> "Brand guide HTML --saffron-text. Table saffron is 1.75:1 as light-theme text; dark = saffron."
      CardamomInk -> "Brand guide HTML light string colour. Table cardamom is 3.97:1 as light-theme text; dark = cardamom."
      OnViolet -> "Brand guide HTML --on-violet: text on a violet fill."
      OnSaffron -> "Brand guide HTML --on-saffron: text on a saffron fill."
      s | s >= SynType -> "Brand guide HTML --s-*: the tuned syntax tier."
      _ -> "PDF pp.3-4 colour table."

semantics :: [Entry]
semantics = map one everything ++ map plane everything
  where
    one m = if m == Boundary
      then Entry (name ["semantic", slug m]) (swatchRef (meaning m)) Inferred "Decision C2: the audited edge of a control that the edge identifies; Border stays the decorative hairline."
      else Entry (name ["semantic", slug m]) (swatchRef (meaning m)) Specified "Brand guide semantics (PDF pp.3-5; HTML for the tuned tiers)."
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

-- | Editor-surface paints. Only the current line (PDF p.3) and the guide's line-number and REPL-prompt colours are
-- the brand's; the rest follow the architecture doc §5.4 and are ours to adjust.
editor :: [Entry]
editor = [Entry (name ["editor", kebab (show u)]) (VByMode (paintRgb Dark (uiPaint Dark u)) (paintRgb Light (uiPaint Light u))) (if u `elem` [CurrentLine, LineNumber, GhciPrompt] then Specified else Inferred) "" | u <- everything]

-- | The sixteen ANSI slots (see Rasika.Core.Palette16); a palette for terminals that accept one.
terminal :: [Entry]
terminal = [inferred ["ansi", n] (VByMode d l) "Semantic ANSI slot; see Rasika.Core.Palette16." | ((n, d), (_, l)) <- zip (ansi16 Dark) (ansi16 Light)]

-- | How each meaning survives a sixteen-colour terminal: the ANSI slot that carries it, or the terminal's own
-- foreground. A non-Haskell port reads this instead of re-deriving it. It is NOT emitted as CSS.
degrade :: [Entry]
degrade =
  [ inferred ["degrade", "ansi16", slug m] (maybe (VText "default") VInt (ansiSlot (meaning m)))
      "Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot."
  | m <- everything :: [Meaning] ]

typography :: [Entry]
typography = [specified ["type", "family", slug f] (VStack (stack f)) "PDF p.6." | f <- everything]
  ++ concatMap role everything ++ [specified ["type", "code", "ligatures"] (VText "on") "PDF p.6: ligatures on."]
  where
    role r = let s = spec r; p = if r `elem` [Label, Caption] then Inferred else Specified in
      [ Entry (name ["type", slug r, k]) v p (if p == Inferred then "Derived conservatively from the PDF scale." else "PDF p.6-7 scale.")
      | (k, v) <- [ ("family", ref ["type", "family", slug (family s)]), ("weight", VWeight (weightValue (weight s)))
                  , ("size", VFontSize (sizePx s)), ("leading", VHundredths (leading s)) ] ]

spacing :: [Entry]
spacing = [specified ["space", show (units s)] (VPx (px s)) "PDF p.9: steps of 4px." | s <- everything]

shapes :: [Entry]
shapes = [Entry (name ["radius", kebab (drop 1 (show r))]) (VPx (radiusPx r)) (p r) "PDF p.9: 6 / 12 / 16; HTML guide: pill 999; others inferred." | r <- everything]
  where p r = if r `elem` [RControl, RPanel, RDialog, RPill] then Specified else Inferred

borders :: [Entry]
borders =
  [ specified ["border", "width"] (VPx borderPx) "PDF p.9: 1px."
  , specified ["border", "colour"] (ref ["semantic", "border"]) "PDF p.9: Line."
  , inferred ["border", "colour-strong"] (ref ["semantic", "boundary"]) "Decision C2: the edge of inputs, selects, checkboxes and radios, 3:1 on every backdrop."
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
