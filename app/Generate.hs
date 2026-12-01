-- | IO shell for 'artifacts': write them, or with @--check@ fail if the tree has drifted from the canon.
--
-- Guarantee (the precise statement and its limits are in "Rasika.Generate"): the template is read and validated and
-- every artifact is fully evaluated BEFORE the disk is touched; each changed file is staged under a unique temporary
-- name, then replaced by an atomic rename with a backup; if any replacement fails, every replacement already made is
-- rolled back and any file that could not be restored is named, so the tree is never silently left mixed. Unchanged
-- files are not touched. Obsolete generated files are reported by @--check@ and removed when writing. Concurrent runs
-- are serialised by an advisory lock on @.rasika-generate.lock@.
module Main (main) where

import Control.Exception (IOException, evaluate, try)
import GHC.IO.Encoding (setLocaleEncoding, utf8)
import GHC.IO.Handle.Lock (LockMode (..))
import System.Directory (doesFileExist)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)
import Rasika.Build (artifacts, generatedDirs, problems)
import Rasika.Generate (Action (..), WriteError, commit, describeWriteError, orphans, realFs, withLock, withReadLockIfPresent)

templatePath, lockPath :: FilePath
templatePath = "examples/website/index.template.html"
lockPath = ".rasika-generate.lock"

-- | The only failures this shell can have, converted from foreign exceptions at the call site (1.6).
data GenerateError
  = CannotRead FilePath String
  | BadInput [String]
  | Drifted [FilePath] [FilePath]    -- ^ missing or stale files; obsolete generated files
  | Write WriteError

describe :: GenerateError -> String
describe = \case
  CannotRead p why -> "cannot read " ++ p ++ ": " ++ why
  BadInput ps -> "cannot generate: " ++ templatePath ++ " or the canon is unsound:\n  " ++ unlines' ps
  Drifted ds os -> "generated files are out of date with the canon (run rasika-generate): " ++ unwords ds
    ++ (if null os then "" else (if null ds then "" else "; ") ++ "obsolete generated files (rasika-generate removes them): " ++ unwords os)
  Write e -> describeWriteError e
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
        -- Evaluate every artifact completely BEFORE touching the disk.
        mapM_ (evaluate . length . snd) as
        obsolete <- orphans generatedDirs (map fst as)
        if check then verdict obsolete <$> mapM (\a -> fmap (fst a,) <$> stale a) as
        else either (Left . Write) (const (Right ())) <$> commit realFs (map (uncurry Put) as ++ map Delete obsolete)
    -- The first unreadable file is an I/O error; otherwise every drifted path is reported together.
    verdict obsolete rs = sequence rs >>= \ps -> case ([p | (p, True) <- ps], obsolete) of
      ([], []) -> Right ()
      (ds, os) -> Left (Drifted ds os)

main :: IO ()
main = do
  setLocaleEncoding utf8
  check <- elem "--check" <$> getArgs
  r <- if check then withReadLockIfPresent lockPath (run check) else withLock lockPath ExclusiveLock (run check)
  either (\e -> hPutStrLn stderr (describe e) >> exitFailure) (const (putStrLn (if check then "generated files are up to date" else "generated"))) r
