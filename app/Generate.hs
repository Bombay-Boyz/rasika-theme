-- | IO shell for 'artifacts': write them, or with @--check@ fail if the tree has drifted from the canon.
module Main (main) where

import Control.Exception (IOException, evaluate, try)
import GHC.IO.Encoding (setLocaleEncoding, utf8)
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

-- | Has this file drifted from the canon? A missing file has. Reading is forced INSIDE the 'attempt': 'readFile' is
-- lazy, so without 'evaluate' a decoding or I/O error would surface later, outside the typed error path.
stale :: (FilePath, String) -> IO (Either GenerateError Bool)
stale (p, s) = attempt (CannotRead p) $ do
  ok <- doesFileExist p
  if not ok then pure True else do
    c <- readFile p
    evaluate (length c `seq` c /= s)

run :: Bool -> IO (Either GenerateError ())
run check = attempt (CannotRead templatePath) (readFile templatePath) >>= either (pure . Left) go
  where
    go template = let as = artifacts template in
      if check then verdict <$> mapM (\a -> fmap (fst a,) <$> stale a) as
      else sequence_ <$> mapM write as
    -- The first unreadable file is an I/O error; otherwise every drifted path is reported together.
    verdict rs = sequence rs >>= \ps -> case [p | (p, True) <- ps] of
      [] -> Right ()
      ds -> Left (Drifted ds)

main :: IO ()
main = do
  setLocaleEncoding utf8
  check <- elem "--check" <$> getArgs
  r <- run check
  either (\e -> hPutStrLn stderr (describe e) >> exitFailure) (const (putStrLn (if check then "generated files are up to date" else "generated"))) r
