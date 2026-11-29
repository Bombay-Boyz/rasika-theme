module GenerateSpec (generateSpec) where

import Control.Exception (bracket_, throwIO)
import Control.Monad (forM, forM_)
import Data.IORef (IORef, atomicModifyIORef', newIORef)
import Data.List (isPrefixOf, sort)
import GHC.IO.Handle.Lock (LockMode (..))
import System.Directory
import System.FilePath ((</>), takeFileName)
import System.IO (hClose, openTempFile)
import Test.Hspec
import Rasika.Generate

-- | A fresh empty directory, removed afterwards (no @temporary@ package is assumed).
withScratch :: (FilePath -> IO a) -> IO a
withScratch act = do
  tmp <- getTemporaryDirectory
  (p, h) <- openTempFile tmp "rasika-gen-test"
  hClose h >> removeFile p >> createDirectory p
  act p `finallyRemove` p
  where finallyRemove a p = bracket_ (pure ()) (removeDirectoryRecursive p) a

-- | Make the Nth call (0-based) of an operation fail.
failNth :: IORef Int -> Int -> IO a -> IO a -> IO a
failNth counter n failing ok = do
  i <- atomicModifyIORef' counter (\c -> (c + 1, c))
  if i == n then failing else ok

letter :: Int -> String
letter i = case i of 0 -> "a"; 1 -> "b"; _ -> "c"

boom :: IO a
boom = throwIO (userError "injected failure")

-- | Every file under a directory with its contents, sorted: the state of a tree.
snapshot :: FilePath -> IO [(FilePath, String)]
snapshot root = do
  fs <- listAll ""
  forM (sort fs) $ \f -> (,) f <$> readFile (root </> f)
  where
    listAll d = do
      ns <- listDirectory (root </> d)
      concat <$> forM ns (\n -> let r = if null d then n else d </> n in do
        isDir <- doesDirectoryExist (root </> r)
        if isDir then listAll r else pure [r])

leftovers :: FilePath -> IO [FilePath]
leftovers root = filter (\f -> ".rasika-gen." `isPrefixOf` takeFileName f) . map fst <$> snapshot root

generateSpec :: Spec
generateSpec = describe "generator commit (GEN-01, GEN-02)" $ do
  let seed root = do
        createDirectoryIfMissing True (root </> "css")
        writeFile (root </> "css/a.css") "old-a\n"
        writeFile (root </> "css/b.css") "old-b\n"
        writeFile (root </> "css/c.css") "old-c\n"
      acts root = [Put (root </> "css/a.css") "new-a\n", Put (root </> "css/b.css") "new-b\n", Put (root </> "css/c.css") "new-c\n"]
      old = [("css/a.css", "old-a\n"), ("css/b.css", "old-b\n"), ("css/c.css", "old-c\n")]

  it "writes changed files, creates missing directories, and reports what changed" $ withScratch $ \root -> do
    seed root
    r <- commit realFs (acts root ++ [Put (root </> "deep/er/d.txt") "d\n"])
    final <- snapshot root
    (fmap (length . changed) r, final) `shouldBe` (Right 4, [("css/a.css", "new-a\n"), ("css/b.css", "new-b\n"), ("css/c.css", "new-c\n"), ("deep/er/d.txt", "d\n")])
    leftovers root `shouldReturn` []

  it "does not touch an unchanged file (same bytes, same modification time)" $ withScratch $ \root -> do
    seed root
    t0 <- getModificationTime (root </> "css/a.css")
    r <- commit realFs [Put (root </> "css/a.css") "old-a\n", Put (root </> "css/b.css") "new-b\n"]
    t1 <- getModificationTime (root </> "css/a.css")
    (fmap unchanged r, t1 == t0) `shouldBe` (Right [root </> "css/a.css"], True)

  it "a failure while STAGING (any file) leaves every output untouched and no temporary behind" $
    forM_ [0, 1, 2] $ \n -> withScratch $ \root -> do
      seed root
      c <- newIORef (0 :: Int)
      let fs = realFs { fsStage = \p s -> failNth c n boom (fsStage realFs p s) }
      r <- commit fs (acts root)
      final <- snapshot root
      (either (const "failed") (const "ok") r, final) `shouldBe` ("failed", old)
      leftovers root `shouldReturn` []

  it "a failure while COMMITTING is rolled back: every file is as it was, and nothing is reported unrestorable" $
    forM_ [0, 1, 2] $ \n -> withScratch $ \root -> do
      seed root
      c <- newIORef (0 :: Int)
      let fs = realFs { fsRename = \a b -> failNth c n boom (fsRename realFs a b) }
      r <- commit fs (acts root)
      final <- snapshot root
      (r, final) `shouldBe` (Left (CommitFailed (root </> ("css/" ++ letter n ++ ".css")) "user error (injected failure)" []), old)
      leftovers root `shouldReturn` []

  it "a file that did not exist before is removed again by the rollback" $ withScratch $ \root -> do
    seed root
    c <- newIORef (0 :: Int)
    let fs = realFs { fsRename = \a b -> failNth c 1 boom (fsRename realFs a b) }
    r <- commit fs [Put (root </> "css/new.css") "n\n", Put (root </> "css/a.css") "new-a\n"]
    final <- snapshot root
    (either (const "failed") (const "ok") r, final) `shouldBe` ("failed", old)

  it "when the ROLLBACK also fails, the exact paths that could not be restored are named" $ withScratch $ \root -> do
    seed root
    c <- newIORef (0 :: Int)
    -- renames 0 and 1 succeed; rename 2 (the third commit) fails; then every rollback rename fails.
    let fs = realFs { fsRename = \a b -> do
                        i <- atomicModifyIORef' c (\k -> (k + 1, k))
                        if i >= 2 then boom else fsRename realFs a b }
    r <- commit fs (acts root)
    case r of
      Left (CommitFailed p _ bad) -> (p, sort bad) `shouldBe` (root </> "css/c.css", sort [root </> "css/a.css", root </> "css/b.css"])
      other -> expectationFailure ("expected a failed commit, got " ++ show other)
    describeWriteError (CommitFailed "x" "why" ["p1", "p2"]) `shouldSatisfy` (\m -> all (`elem` words m) ["p1", "p2"] && "again" `elem` words m)

  it "a destination directory that is blocked by a file fails at staging, naming the path, changing nothing" $ withScratch $ \root -> do
    seed root
    writeFile (root </> "blocked") "i am a file\n"
    r <- commit realFs (acts root ++ [Put (root </> "blocked/x.css") "x\n"])
    final <- snapshot root
    (either (\case StageFailed p _ -> p; _ -> "?") (const "ok") r, filter ((/= "blocked") . fst) final) `shouldBe` (root </> "blocked/x.css", old)

  it "a destination that is a directory fails cleanly and rolls the earlier replacements back" $ withScratch $ \root -> do
    seed root
    removeFile (root </> "css/c.css") >> createDirectory (root </> "css/c.css")
    r <- commit realFs (acts root)
    a <- readFile (root </> "css/a.css")
    (either (const "failed") (const "ok") r, a) `shouldBe` ("failed", "old-a\n")
    leftovers root `shouldReturn` []

  it "obsolete files are deleted, and a failed commit restores them" $ withScratch $ \root -> do
    seed root
    okRun <- commit realFs [Delete (root </> "css/c.css")]
    gone <- doesFileExist (root </> "css/c.css")
    (fmap changed okRun, gone) `shouldBe` (Right [root </> "css/c.css"], False)
    c <- newIORef (0 :: Int)
    let fs = realFs { fsRename = \a b -> failNth c 0 boom (fsRename realFs a b) }
    _ <- commit fs [Put (root </> "css/a.css") "new-a\n", Delete (root </> "css/b.css")]
    snapshot root `shouldReturn` [("css/a.css", "old-a\n"), ("css/b.css", "old-b\n")]

  it "orphans: only files with the generated suffix, in the generated directories, that are not expected" $ withScratch $ \root -> do
    seed root
    writeFile (root </> "css/notes.txt") "hand written\n"
    os <- orphans [(root </> "css", ".css"), (root </> "missing-dir", ".css")] [root </> "css/a.css", root </> "css/b.css"]
    os `shouldBe` [root </> "css/c.css"]

  it "content is UTF-8 with no newline translation, and survives a round trip" $ withScratch $ \root -> do
    let s = "\233\8364 \128512 line\r\nnext\n"
    r <- commit realFs [Put (root </> "u.txt") s]
    back <- fsRead realFs (root </> "u.txt")
    (fmap changed r, back) `shouldBe` (Right [root </> "u.txt"], s)

  it "the lock is released when the action ends, so sequential holders succeed; an absent lock file means no read lock" $ withScratch $ \root -> do
    let lock = root </> ".lock"
    writeFile lock ""
    a <- withLock lock ExclusiveLock (pure (1 :: Int))
    b <- withLock lock ExclusiveLock (pure (2 :: Int))
    c <- withReadLockIfPresent lock (pure (3 :: Int))
    d <- withReadLockIfPresent (root </> "no-such-lock") (pure (4 :: Int))
    (a, b, c, d) `shouldBe` (1, 2, 3, 4)
    -- (Mutual exclusion between PROCESSES is tested by scripts/test-generate.sh: GHC itself refuses conflicting
    -- handles inside one process, so it cannot be exercised faithfully here.)
