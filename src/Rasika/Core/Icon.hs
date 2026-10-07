-- | Outline icons on a 24px grid, 1.75px stroke, round caps and joins (PDF p.7). The stroke contract is a
-- type: 'Cap' and 'Join' each have ONE constructor, so a square cap is unrepresentable.
module Rasika.Core.Icon (Icon (..), Prim (..), glyph, gridPx, strokeHundredths, Cap (..), Join (..), catalogueHue) where

import Rasika.Core.Brand (Swatch (..))

data Icon
  = Files | Search | Module | GHCi | Packages | Build | Run | Tests
  | TypeInfo | TypeHole | Docs | Problems | Refactor | Format | Git | Settings
  deriving (Eq, Ord, Show, Enum, Bounded)

data Cap = RoundCap deriving (Eq, Show)
data Join = RoundJoin deriving (Eq, Show)

gridPx, strokeHundredths :: Int
gridPx = 24
strokeHundredths = 175

data Prim = Path String | Dashed String | Circle Double Double Double deriving (Eq, Show)

-- | One idea per icon. 'Packages' and 'Build' share the PDF's cube silhouette — one piece of knowledge, one
-- definition (0.6); hue, not shape, tells them apart there.
glyph :: Icon -> [Prim]
glyph = \case
  Files -> [Path "M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"]
  Search -> [Circle 11 11 6.5, Path "M16 16l4.5 4.5"]
  Module -> [Path "M7 4.5h2.5L17.5 20", Path "M12.4 11.6L6.5 20"]
  GHCi -> [Path box, Path "M7.5 9.5l3 2.5-3 2.5", Path "M13 15h3.5"]
  Packages -> cube
  Build -> cube
  Run -> [Path "M7 4.5l12 7.5-12 7.5z"]
  Tests -> [Circle 12 12 9, Path "M8 12.5l2.7 2.7L16 9.5"]
  TypeInfo -> [Path "M5 5h14", Path "M12 5v14", Path "M9 19h6"]
  TypeHole -> [Dashed box, Path "M9 12h6"]
  Docs -> [Path "M6 3h12a1 1 0 0 1 1 1v16a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1z", Path "M9 8.5h6"]
  Problems -> [Path "M12 3.5l9.5 16.5h-19z", Path "M12 10v4.5", Path "M12 17.5h.01"]
  Refactor -> [Path "M4 11a8 8 0 0 1 14-4.5L20 9", Path "M20 4v5h-5", Path "M20 13a8 8 0 0 1-14 4.5L4 15", Path "M4 20v-5h5"]
  Format -> [Path "M4 6h16", Path "M4 10.5h10", Path "M4 15h16", Path "M4 19.5h10"]
  Git -> [Circle 6 18 2.5, Circle 18 6 2.5, Path "M6 3.5v12", Path "M18 8.5v1a4 4 0 0 1-4 4h-4a4 4 0 0 0-4 4"]
  Settings -> [Path "M3.5 8h6", Circle 12 8 2.5, Path "M14.5 8h6", Path "M3.5 16h11", Circle 17 16 2.5, Path "M19.5 16h1"]
  where
    box = "M5 3.5h14A1.5 1.5 0 0 1 20.5 5v14a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 19V5A1.5 1.5 0 0 1 5 3.5z"
    cube = [Path "M12 3l8 4.5v9L12 21l-8-4.5v-9z", Path "M4 7.5l8 4.5 8-4.5", Path "M12 12v9"]

-- | The hues the PDF's catalogue page shows. A catalogue is not a rule: in an application an icon is drawn in
-- @currentColor@ and takes its meaning from context (Problems → Error, Tests → Success).
catalogueHue :: Icon -> Swatch
catalogueHue = \case
  Files -> Violet; Packages -> Violet; TypeInfo -> Violet
  Search -> SaffronInk; Build -> SaffronInk; Format -> SaffronInk
  GHCi -> CardamomInk; Tests -> CardamomInk; Settings -> CardamomInk
  TypeHole -> Chili; Docs -> Chili; Problems -> Chili
  Module -> Indigo; Run -> Indigo; Refactor -> Indigo; Git -> Indigo
