-- | Icon contract → SVG. Stroke width, caps and joins are read from the contract, never retyped.
module Rasika.Adapter.Svg (iconSvg, iconFile, sprite) where

import Rasika.Core.Icon
import Rasika.Core.Token (hundredths, slug, everything)

num :: Double -> String
num d = let r = round d :: Int in if fromIntegral r == d then show r else show d

prim :: Prim -> String
prim = \case
  Path d -> "<path d=\"" ++ d ++ "\"/>"
  Dashed d -> "<path d=\"" ++ d ++ "\" stroke-dasharray=\"3 3\"/>"
  Circle x y r -> "<circle cx=\"" ++ num x ++ "\" cy=\"" ++ num y ++ "\" r=\"" ++ num r ++ "\"/>"

attrs :: String
attrs = concat
  [ "viewBox=\"0 0 ", show gridPx, " ", show gridPx, "\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"", hundredths strokeHundredths
  , "\" stroke-linecap=\"", cap RoundCap, "\" stroke-linejoin=\"", joint RoundJoin, "\"" ]
  where
    cap RoundCap = "round"
    joint RoundJoin = "round"

iconSvg :: Icon -> String
iconSvg i = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" ++ show gridPx ++ "\" height=\"" ++ show gridPx ++ "\" " ++ attrs ++ ">" ++ concatMap prim (glyph i) ++ "</svg>"

iconFile :: Icon -> (FilePath, String)
iconFile i = ("assets/icons/" ++ slug i ++ ".svg", iconSvg i ++ "\n")

sprite :: String
sprite = "<svg xmlns=\"http://www.w3.org/2000/svg\" style=\"display:none\">\n"
  ++ concat ["<symbol id=\"rk-icon-" ++ slug i ++ "\" " ++ attrs ++ ">" ++ concatMap prim (glyph i) ++ "</symbol>\n" | i <- everything]
  ++ "</svg>\n"
