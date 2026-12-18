module ArchitectureSpec (architectureSpec) where

import Control.Monad (forM)
import Data.Char (isSpace)
import Data.List (isPrefixOf, isSuffixOf, nub, sort)
import System.Directory (doesDirectoryExist, listDirectory)
import System.FilePath ((</>))
import Test.Hspec
import Rasika.Build (artifacts, generatedDirs)

-- | Every .hs file under a directory, recursively.
hsFiles :: FilePath -> IO [FilePath]
hsFiles d = do
  names <- listDirectory d
  fmap concat . forM names $ \n -> do
    let p = d </> n
    isDir <- doesDirectoryExist p
    if isDir then hsFiles p else pure [p | ".hs" `isSuffixOf` n]

-- | The Rasika modules a source file imports (qualified or not).
importsOf :: String -> [String]
importsOf src = [m | l <- lines src, Just rest <- [stripImport l], let m = takeWhile (\c -> c /= ' ' && c /= '(') rest, "Rasika" `isPrefixOf` m]
  where stripImport l = case words l of
          "import" : "qualified" : m : _ -> Just m
          "import" : m : _ | m /= "qualified" -> Just m
          _ -> Nothing

moduleOf :: FilePath -> String
moduleOf = map (\c -> if c == '/' then '.' else c) . dropExt . drop (length "src/")
  where dropExt = reverse . drop 3 . reverse

data Layer = Core | Adapter | Terminal | Top deriving (Eq, Show)

layerOf :: String -> Layer
layerOf m
  | "Rasika.Core." `isPrefixOf` m = Core
  | "Rasika.Adapter." `isPrefixOf` m = Adapter
  | m == "Rasika.Terminal" || "Rasika.Terminal." `isPrefixOf` m = Terminal
  | otherwise = Top   -- the facade, Rasika.Build, Rasika.Showcase: they assemble the layers

-- | The ONLY cross-layer imports below the top, each with a reason. A new one needs a line here AND a reason in
-- docs/architecture.md, and an unused entry fails the test so the list cannot rot.
exceptions :: [(String, String)]
exceptions =
  [ ("Rasika.Adapter.Html", "Rasika.Showcase")           -- the gallery's syntax sample is the showcase's sample
  , ("Rasika.Adapter.Conformance", "Rasika.Terminal")    -- the ANSI conformance table is rendered by the terminal layer itself
  ]

allowed :: (String, String) -> Bool
allowed (from, to) = case (layerOf from, layerOf to) of
  (Core, Core) -> True
  (Adapter, l) | l `elem` [Core, Adapter] -> True
  (Terminal, l) | l `elem` [Core, Terminal] -> True
  (Top, _) -> True
  _ -> any (\(f, t) -> f == from && t `isPrefixOf` to) exceptions

architectureSpec :: Spec
architectureSpec = describe "architecture (docs/architecture.md, 'Module layering')" $ do
  files <- runIO (hsFiles "src")
  srcs <- runIO (forM files (\f -> (,) (moduleOf f) <$> readFile f))
  let edges = nub [(m, i) | (m, s) <- srcs, i <- importsOf s, i /= m]
  it "finds the library's modules (the test is not vacuous)" $
    (length srcs > 30, length edges > 60) `shouldBe` (True, True)
  it "Core imports only Core; Adapters import Core and Adapters; Terminal imports Core and Terminal; only the facade, Build and Showcase assemble layers" $
    [e | e <- edges, not (allowed e)] `shouldBe` []
  it "every documented exception is actually used (the list cannot rot)" $
    [e | e@(f, t) <- exceptions, not (any (\(a, b) -> a == f && t `isPrefixOf` b) edges)] `shouldBe` []
  it "there are no import cycles among the library's modules" $ do
    let succs m = [b | (a, b) <- edges, a == m]
        reach seen [] = seen
        reach seen (x : xs) | x `elem` seen = reach seen xs
                            | otherwise = reach (x : seen) (succs x ++ xs)
    [m | (m, _) <- srcs, m `elem` concatMap (reach [] . succs) [m]] `shouldBe` []
  it "the Core layer is pure: no System, IORef or concurrency imports (the one data-file lookup, Core.Mark, is the sole IO)" $ do
    let impure l = any (`isPrefixOf` l) ["import System.", "import qualified System.", "import Data.IORef", "import Control.Concurrent", "import GHC.IO"]
        offenders = sort [m | (m, s) <- srcs, layerOf m == Core, any (impure . dropWhile isSpace) (lines s)]
    offenders `shouldBe` []
  describe "generated directories (generator orphan detection)" $ do
    let paths = map fst (artifacts "")
        exempt = ["examples/website/index.html"]   -- generated from a hand-written template, in a hand-written directory
        inGenerated p = any (\(d, suffix) -> (d ++ "/") `isPrefixOf` p && suffix `isSuffixOf` p) generatedDirs
    it "every generated file lives in a generated directory (or is an explicit exemption), so obsolete ones are detected" $
      [p | p <- paths, p `notElem` exempt, not (inGenerated p)] `shouldBe` []
    it "every generated directory holds at least one generated file (no stale entry could delete a hand-written one)" $
      [d | (d, _) <- generatedDirs, not (any ((d ++ "/") `isPrefixOf`) paths)] `shouldBe` []
