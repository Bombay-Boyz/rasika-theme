-- | IO shell for 'artifacts': write them, or with @--check@ fail if the tree has drifted from the canon.
--
-- Writing is all-or-nothing in intent and atomic per file: the template is read and validated, every artifact is
-- fully evaluated, and only then is anything touched on disk; each file is written beside its destination and
-- renamed into place, so a failure can never leave a half-written generated file behind.
module Main (main) where

import Control.Exception (IOException, evaluate, onException, try)
import Control.Monad (void)
import GHC.IO.Encoding (setLocaleEncoding, utf8)
import System.Directory (createDirectoryIfMissing, doesFileExist, removeFile, renameFile)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.FilePath (takeDirectory)
import System.IO (hPutStrLn, stderr)
import Rasika.Build (artifacts, problems)

templatePath :: FilePath
templatePath = "examples/website/index.template.html"

-- | The only failures this shell can have, converted from foreign exceptions at the call site (1.6).
data GenerateError
  = CannotRead FilePath String
  | CannotWrite FilePath String
  | BadInput [String]
  | Drifted [FilePath]

describe :: GenerateError -> String
describe = \case
  CannotRead p why -> "cannot read " ++ p ++ ": " ++ why
  CannotWrite p why -> "cannot write " ++ p ++ ": " ++ why
  BadInput ps -> "cannot generate: " ++ templatePath ++ " or the canon is unsound:\n  " ++ unlines' ps
  Drifted ps -> "generated files are out of date with the canon (run rasika-generate): " ++ unwords ps
  where unlines' = foldr1' (\a b -> a ++ "\n  " ++ b)
        foldr1' f xs = case xs of [] -> ""; _ -> foldr1 f xs

attempt :: (String -> GenerateError) -> IO a -> IO (Either GenerateError a)
attempt wrap io = either (\e -> Left (wrap (show (e :: IOException)))) Right <$> try io

-- | Read a whole file NOW. 'readFile' is lazy, so without the 'evaluate' a decoding or I/O error would surface
-- later, outside the typed error path and attributed to whatever happened to consume the text.
readStrict :: FilePath -> IO String
readStrict p = do
  s <- readFile p
  _ <- evaluate (length s)
  pure s

-- | Write beside the destination, then rename into place. The content is forced first, and a failed attempt removes
-- its temporary file, so the destination is either the old file or the complete new one.
write :: (FilePath, String) -> IO (Either GenerateError ())
write (p, s) = attempt (CannotWrite p) $ do
  createDirectoryIfMissing True (takeDirectory p)
  let tmp = p ++ ".rasika-tmp"
  (writeFile tmp s >> renameFile tmp p) `onException` ignoringIO (removeFile tmp)
  where ignoringIO io = void (try io :: IO (Either IOException ()))

-- | Has this file drifted from the canon? A missing file has.
stale :: (FilePath, String) -> IO (Either GenerateError Bool)
stale (p, s) = attempt (CannotRead p) $ do
  ok <- doesFileExist p
  if not ok then pure True else (/= s) <$> readStrict p

run :: Bool -> IO (Either GenerateError ())
run check = attempt (CannotRead templatePath) (readStrict templatePath) >>= either (pure . Left) go
  where
    go template = case problems template of
      ps@(_ : _) -> pure (Left (BadInput ps))
      [] -> do
        let as = artifacts template
        -- Evaluate every artifact completely BEFORE touching the disk: all or nothing.
        mapM_ (evaluate . length . snd) as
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
