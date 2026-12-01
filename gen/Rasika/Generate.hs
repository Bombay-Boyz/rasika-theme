-- | The filesystem half of @rasika-generate@: write a set of generated files so that a failure never leaves a mix of
-- old and new content behind, and so that two generators cannot corrupt each other. All effects go through 'Fs', so
-- every failure path is testable by injecting a failing operation.
--
-- __The guarantee, stated exactly.__
--
-- 1. /Render before touching disk./ The caller has already evaluated every artifact ("app/Generate.hs").
-- 2. /Stage./ Each changed file is written, flushed and closed under a UNIQUE temporary name (exclusive creation) in
--    its destination directory, so the final rename stays on one filesystem. A failure here removes only the
--    temporaries this run created and changes NO output.
-- 3. /Commit./ Each destination is first backed up (a copy, so the destination always exists), then replaced by an
--    atomic rename of the staged file. Obsolete generated files are removed after a backup the same way.
-- 4. /Roll back./ If any commit step fails, every step already taken is undone in reverse order (rename the backup
--    back; remove a file that did not exist before). Paths that could NOT be restored are reported by name in
--    'CommitFailed': the only case in which the tree can be left mixed, and the report says which files to
--    regenerate (rerun the generator: it is idempotent).
-- 5. /Unchanged files are not touched/: same bytes, same modification time.
--
-- Not provided: durability across power loss (no @fsync@), and atomicity across files: no ordinary filesystem has a
-- multi-file atomic rename, so step 4 is a best-effort rollback, not a transaction. A rename that replaces an
-- existing file is atomic on POSIX; on Windows the @directory@ package uses @MoveFileEx@ with replace-existing, which
-- is atomic on NTFS but not guaranteed on every filesystem.
--
-- Concurrent runs are serialised by 'withLock' (an advisory lock the operating system releases when the process dies,
-- so a crash never leaves a stale lock).
module Rasika.Generate
  ( Fs (..), realFs, Action (..), WriteError (..), Outcome (..)
  , commit, orphans, withLock, withReadLockIfPresent, describeWriteError
  ) where

import Control.Exception (IOException, SomeException, finally, onException, try)
import Control.Monad (foldM, forM, unless, void, when)
import Data.List (isSuffixOf, sort)
import GHC.IO.Handle.Lock (LockMode (..), hLock)
import System.Directory
  ( copyFile, copyPermissions, createDirectoryIfMissing, doesDirectoryExist, doesFileExist, listDirectory, removeFile, renameFile )
import System.FilePath (takeDirectory, (</>))
import System.IO
  ( IOMode (ReadMode, ReadWriteMode), hClose, hFlush, hGetContents, hPutStr, hSetEncoding, hSetNewlineMode, noNewlineTranslation
  , openFile, openTempFileWithDefaultPermissions, utf8, withFile )

-- | Every effect the commit needs. A test replaces one field with a failing version.
data Fs = Fs
  { fsCreateDir :: FilePath -> IO ()
  , fsExists :: FilePath -> IO Bool
  , fsRead :: FilePath -> IO String                      -- ^ strict, UTF-8
  , fsStage :: FilePath -> String -> IO FilePath         -- ^ write UNDER A UNIQUE NAME beside the destination; flushed and closed
  , fsBackup :: FilePath -> IO FilePath                  -- ^ copy a file, byte for byte, to a unique name beside it
  , fsRename :: FilePath -> FilePath -> IO ()            -- ^ replace the destination atomically
  , fsRemove :: FilePath -> IO ()
  }

-- | What to do with one path.
data Action = Put FilePath String | Delete FilePath

data Outcome = Outcome { changed :: [FilePath], unchanged :: [FilePath] } deriving (Eq, Show)

data WriteError
  = StageFailed FilePath String
    -- ^ nothing was changed; the path and the reason
  | CommitFailed FilePath String [FilePath]
    -- ^ the path whose replacement failed, the reason, and the paths that could NOT be rolled back (empty: all restored)
  deriving (Eq, Show)

describeWriteError :: WriteError -> String
describeWriteError = \case
  StageFailed p why -> "cannot write " ++ p ++ ": " ++ why ++ " (no generated file was changed)"
  CommitFailed p why [] -> "cannot replace " ++ p ++ ": " ++ why ++ " (every file already replaced was restored; no generated file was changed)"
  CommitFailed p why bad ->
    "cannot replace " ++ p ++ ": " ++ why ++ "\n  rollback FAILED for: " ++ unwords bad
      ++ "\n  these files may be inconsistent with the canon: run rasika-generate again to repair them"

-- | The real filesystem. Temporaries are created exclusively (a fresh random name, never a predictable one) with the
-- default permissions, then take the destination's permissions if it exists; content is UTF-8 with no newline
-- translation, so the bytes are the same on every platform.
realFs :: Fs
realFs = Fs
  { fsCreateDir = createDirectoryIfMissing True
  , fsExists = doesFileExist
  , fsRead = \p -> do
      h <- openFile p ReadMode
      (do hSetEncoding h utf8
          hSetNewlineMode h noNewlineTranslation
          s <- hGetContents h
          length s `seq` pure s) `finallyClose` h
  , fsStage = \dest s -> do
      (tmp, h) <- openTempFileWithDefaultPermissions (takeDirectory dest) ".rasika-gen.tmp"
      (do hSetEncoding h utf8
          hSetNewlineMode h noNewlineTranslation
          hPutStr h s
          hFlush h
          hClose h
          e <- doesFileExist dest
          when e (copyPermissions dest tmp)) `onException` (quietly (hClose h) >> quietly (removeFile tmp))
      pure tmp
  , fsBackup = \p -> do
      (tmp, h) <- openTempFileWithDefaultPermissions (takeDirectory p) ".rasika-gen.bak"
      hClose h
      copyFile p tmp `onException` quietly (removeFile tmp)
      pure tmp
  , fsRename = renameFile
  , fsRemove = removeFile
  }
  where finallyClose act h = (act `onException` quietly (hClose h)) <* hClose h

quietly :: forall a. IO a -> IO ()
quietly io = void (try io :: IO (Either IOException a))

-- | A failure as one line.
attemptIO :: forall a. IO a -> IO (Either String a)
attemptIO io = either (Left . takeWhile (/= '\n') . show) Right <$> (try io :: IO (Either SomeException a))

-- | A step to undo.
data Undo = Restore FilePath FilePath   -- ^ destination, its backup: rename the backup back
          | Unput FilePath               -- ^ a file that did not exist before: remove it

-- | A step with its staged file; @Nothing@ stages a deletion. The flag: the destination existed.
data Staged = Staged FilePath (Maybe FilePath) Bool

stagedPath :: Staged -> FilePath
stagedPath (Staged p _ _) = p

stagedTemp :: Staged -> [FilePath]
stagedTemp (Staged _ t _) = maybe [] pure t

-- | Stage everything, then commit with rollback. See the module header for the guarantee.
commit :: Fs -> [Action] -> IO (Either WriteError Outcome)
commit fs actions = stageAll fs actions >>= \case
  Left e -> pure (Left e)
  Right plan -> do
    r <- foldM (\acc s -> either (pure . Left) (apply s) acc) (Right []) plan
    case r of
      Right done -> do
        -- success: drop the backups (best effort: a leftover backup is harmless clutter, not a wrong output)
        mapM_ (\case Restore _ b -> quietly (fsRemove fs b); Unput _ -> pure ()) done
        pure (Right (Outcome (map stagedPath plan) [p | Put p _ <- actions, p `notElem` map stagedPath plan]))
      Left (p, why, done) -> do
        bad <- rollback done
        -- every temporary is unique to this run; one already renamed is simply gone, so removing is safe
        mapM_ (quietly . fsRemove fs) (concatMap stagedTemp plan)
        pure (Left (CommitFailed p why bad))
  where
    apply s done = case s of
      Staged p (Just tmp) existed -> do
        b <- if existed then attemptIO (fsBackup fs p) else pure (Right "")
        case b of
          Left why -> pure (Left (p, why, done))
          Right bak -> attemptIO (fsRename fs tmp p) >>= \case
            Left why -> do unless (null bak) (quietly (fsRemove fs bak)); pure (Left (p, why, done))
            Right () -> pure (Right ((if existed then Restore p bak else Unput p) : done))
      Staged p Nothing _ -> attemptIO (fsBackup fs p) >>= \case
        Left why -> pure (Left (p, why, done))
        Right bak -> attemptIO (fsRemove fs p) >>= \case
          Left why -> do quietly (fsRemove fs bak); pure (Left (p, why, done))
          Right () -> pure (Right (Restore p bak : done))
    -- newest first, so each undo sees the state its own step left
    rollback done = fmap concat . forM done $ \case
      Restore p b -> either (const [p]) (const []) <$> attemptIO (fsRename fs b p)
      Unput p -> either (const [p]) (const []) <$> attemptIO (fsRemove fs p)

-- | Create directories, skip unchanged files, stage the rest. Any failure removes what was staged.
stageAll :: Fs -> [Action] -> IO (Either WriteError [Staged])
stageAll fs = go []
  where
    go acc [] = pure (Right (reverse acc))
    go acc (a : rest) = stageOne a >>= \case
      Left e -> do mapM_ (quietly . fsRemove fs) (concatMap stagedTemp acc); pure (Left e)
      Right Nothing -> go acc rest
      Right (Just s) -> go (s : acc) rest
    stageOne = \case
      Put p s -> attemptIO (fsCreateDir fs (takeDirectory p) >> fsExists fs p) >>= \case
        Left why -> pure (Left (StageFailed p why))
        Right existed -> do
          same <- if existed then either (const False) (== s) <$> attemptIO (fsRead fs p) else pure False
          if same then pure (Right Nothing) else
            either (Left . StageFailed p) (\tmp -> Right (Just (Staged p (Just tmp) existed))) <$> attemptIO (fsStage fs p s)
      Delete p -> attemptIO (fsExists fs p) >>= \case
        Left why -> pure (Left (StageFailed p why))
        Right x -> pure (Right (if x then Just (Staged p Nothing True) else Nothing))

-- | Files in the generated directories that the canon no longer produces. @dirs@ pairs a directory with the suffix of
-- the files that are generated there (a hand-written file with another suffix is never reported).
orphans :: [(FilePath, String)] -> [FilePath] -> IO [FilePath]
orphans dirs expected = fmap (sort . concat) . forM dirs $ \(d, suffix) -> do
  ok <- doesDirectoryExist d
  if not ok then pure [] else do
    names <- listDirectory d
    pure [d </> n | n <- names, suffix `isSuffixOf` n, d </> n `notElem` expected]

-- | Hold an advisory lock on a file for the duration of an action. Exclusive for writers, shared for readers; waits
-- for a conflicting holder. The operating system releases it when the process exits, so it is never stale.
withLock :: FilePath -> LockMode -> IO a -> IO a
withLock file mode act = withFile file ReadWriteMode (\h -> hLock h mode >> act)

-- | A shared lock if the lock file exists and can be opened, otherwise none. For read-only checks on a tree that may not
-- be writable (an unpacked source distribution has no lock file, and nothing can be writing to it).
withReadLockIfPresent :: FilePath -> IO a -> IO a
withReadLockIfPresent file act = try (openFile file ReadMode) >>= \case
  Left (_ :: IOException) -> act
  Right h -> (hLock h SharedLock >> act) `finally` hClose h
