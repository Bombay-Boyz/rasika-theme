-- | IO shell for 'artifacts': write them, or with @--check@ fail if the tree has drifted from the canon.
module Main (main) where

import Control.Exception (IOException, try)
import GHC.IO.Encoding (setLocaleEncoding, utf8)
import Control.Monad (filterM, unless)
import System.Directory (createDirectoryIfMissing, doesFileExist)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.FilePath (takeDirectory)
import System.IO (hPutStrLn, stderr)
import Rasika.Build (artifacts)

templatePath :: FilePath
templatePath = "examples/website/index.template.html"

-- | The only failures this shell can have, converted from foreign exceptions at the call site (1.6).
data GenerateError = CannotRead FilePath String | CannotWrite FilePath String | Drifted [FilePath]

describe :: GenerateError -> String
describe = \case
  CannotRead p why -> "cannot read " ++ p ++ ": " ++ why
  CannotWrite p why -> "cannot write " ++ p ++ ": " ++ why
  Drifted ps -> "generated files are out of date with the canon (run rasika-generate): " ++ unwords ps

attempt :: (String -> GenerateError) -> IO a -> IO (Either GenerateError a)
attempt wrap io = either (\e -> Left (wrap (show (e :: IOException)))) Right <$> try io

write :: (FilePath, String) -> IO (Either GenerateError ())
write (p, s) = attempt (CannotWrite p) (createDirectoryIfMissing True (takeDirectory p) >> writeFile p s)

stale :: (FilePath, String) -> IO Bool
stale (p, s) = do
  ok <- doesFileExist p
  if not ok then pure True else (/= s) <$> readFile p

run :: Bool -> IO (Either GenerateError ())
run check = attempt (CannotRead templatePath) (readFile templatePath) >>= either (pure . Left) go
  where
    go template = let as = artifacts template in
      if check then (\ds -> if null ds then Right () else Left (Drifted (map fst ds))) <$> filterM stale as
      else sequence_ <$> mapM write as

main :: IO ()
main = do
  setLocaleEncoding utf8
  check <- elem "--check" <$> getArgs
  r <- run check
  either (\e -> hPutStrLn stderr (describe e) >> exitFailure) (const (unless check (putStrLn "generated"))) r
