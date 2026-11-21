-- | The whole artifact set as a PURE manifest: path ↦ contents. The IO shell (app/Generate.hs) only writes
-- or compares; so "the checked-in files are current" is a function equality, testable without touching disk.
module Rasika.Build (artifacts) where

import Rasika.Adapter.Conformance (ansiConformance)
import Rasika.Adapter.Css (modeSheet, stylesheet)
import Rasika.Adapter.Html (fragments)
import Rasika.Adapter.Json (domainFiles, themeFile)
import Rasika.Adapter.Markdown
import Rasika.Adapter.Svg (iconFile, sprite)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Canon (canonical, decisions)
import Rasika.Core.Token (everything)

-- | @artifacts template@: every generated file. @template@ is @examples/website/index.template.html@.
artifacts :: String -> [(FilePath, String)]
artifacts template = concat
  [ domainFiles canonical
  , [("themes/dark.json", themeFile Dark canonical), ("themes/light.json", themeFile Light canonical)]
  , [("css/rasika.css", stylesheet), ("css/dark.css", modeSheet Dark), ("css/light.css", modeSheet Light)]
  , map iconFile everything, [("assets/icons/sprite.svg", sprite)]
  , [ ("docs/generated/tokens.md", "# Canonical tokens\n\n" ++ tokenTable canonical)
    , ("docs/generated/semantics.md", "# Semantic tokens\n\n" ++ semanticTable)
    , ("docs/generated/decisions.md", "# Implementation decisions\n\nEverything below is OUR decision, not the PDF's.\n\n" ++ decisionsTable decisions)
    , ("docs/generated/accessibility.md", "# Contrast audit\n\n" ++ contrastTable)
    , ("docs/generated/ansi-conformance.md", ansiConformance)
    , ("examples/website/index.html", fragments template) ] ]
