-- | The whole artifact set as a PURE manifest: path ↦ contents. The IO shell (app/Generate.hs) only writes
-- or compares; so "the checked-in files are current" is a function equality, testable without touching disk.
module Rasika.Build (artifacts, problems, generatedDirs) where

import Rasika.Adapter.Conformance (ansiConformance)
import Rasika.Adapter.Css (modeSheet, stylesheet)
import Rasika.Adapter.Dtcg (dtcgFiles)
import Rasika.Adapter.Html (fragments, templateProblems)
import Rasika.Adapter.Json (aliasProblems, domainFiles, themeFile)
import Rasika.Adapter.Markdown
import Rasika.Adapter.Svg (iconFile, sprite)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Canon (canonical, decisions)
import Rasika.Core.Token (everything)

-- | Everything that makes generating from this input unsound, as readable messages (empty means sound): a template
-- that cannot be expanded faithfully, or a canon whose aliases do not resolve. The IO shell refuses to write, or to
-- bless a check, while this is non-empty.
problems :: String -> [String]
problems template = templateProblems template ++ aliasProblems canonical

-- | @artifacts template@: every generated file. @template@ is @examples/website/index.template.html@.
artifacts :: String -> [(FilePath, String)]
artifacts template = concat
  [ domainFiles canonical
  , dtcgFiles canonical
  , [("themes/dark.json", themeFile Dark canonical), ("themes/light.json", themeFile Light canonical)]
  , [("css/rasika.css", stylesheet), ("css/dark.css", modeSheet Dark), ("css/light.css", modeSheet Light)]
  , map iconFile everything, [("assets/icons/sprite.svg", sprite)]
  , [ ("docs/generated/tokens.md", "# Canonical tokens\n\n" ++ tokenTable canonical)
    , ("docs/generated/semantics.md", "# Semantic tokens\n\n" ++ semanticTable)
    , ("docs/generated/decisions.md", "# Implementation decisions\n\nEverything below is OUR decision, not the PDF's.\n\n" ++ decisionsTable decisions)
    , ("docs/generated/accessibility.md", "# Contrast audit\n\n" ++ contrastTable)
    , ("docs/generated/ansi-conformance.md", ansiConformance)
    , ("examples/website/index.html", fragments template) ] ]

-- | The directories that hold ONLY generated files, with the suffix of those files. A file with that suffix in one of
-- them that 'artifacts' no longer produces is obsolete (an icon removed from the canon, say): @rasika-generate@
-- reports it and, when writing, removes it. A hand-written file elsewhere (fonts, the mark) is never touched.
generatedDirs :: [(FilePath, String)]
generatedDirs = [("assets/icons", ".svg"), ("tokens", ".json"), ("themes", ".json"), ("css", ".css"), ("docs/generated", ".md"), ("dtcg", ".json")]
