{-# LANGUAGE OverloadedStrings #-}
-- | The real port, on a real pseudo-terminal: this process plays the terminal emulator on the master side.
module Main (main) where

import Control.Concurrent (ThreadId, forkIO, killThread, threadDelay)
import Control.Concurrent.MVar
import Control.Exception (IOException, SomeException, bracket, catch, throwIO, try)
import Control.Monad (forever, replicateM_, void)
import Data.ByteString (ByteString)
import Data.Either (fromRight)
import Data.Maybe (mapMaybe)
import qualified Data.ByteString as BS
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import GHC.Clock (getMonotonicTime)
import System.Exit (ExitCode (ExitFailure))
import System.IO (Handle, IOMode (ReadMode, WriteMode), hClose, hFlush, hSetBinaryMode, openFile)
import System.Posix.Directory (removeDirectory)
import System.Posix.Files (createNamedPipe, removeLink, unionFileModes, ownerReadMode, ownerWriteMode)
import System.Posix.IO (closeFd, createPipe, fdToHandle, handleToFd)
import System.Posix.Signals (Handler (Catch), installHandler, raiseSignal, sigTERM)
import System.Posix.Temp (mkdtemp)
import System.Posix.Terminal
import System.Posix.Types (Fd)
import System.Timeout (timeout)
import Test.Hspec
import Test.QuickCheck (generate)
import Emulator (emulateFull, toySegment)
import Gen (genPair)
import Rasika.Terminal.Attr (plain)
import Rasika.Terminal.Clipboard (ClipboardError (..), osc52)
import Rasika.Terminal.Frame (Frame, frameCols, frameHeight, maxDimension, mkCell, mkFrame, mkRow)
import Rasika.Terminal.Input
import Rasika.Terminal.Model (garbledScreen, render)
import Rasika.Terminal.Port
import Rasika.Terminal.Posix.Winsize (getWinsize, setWinsize, sigWINCH)
import Rasika.Terminal.Session

data Pty = Pty { master :: Fd, slave :: Fd, toMaster :: Handle, fromPort :: MVar ByteString, drainer :: ThreadId }

withPty :: Int -> Int -> (Pty -> IO a) -> IO a
withPty cols rows = bracket setup teardown
  where
    setup = do
      (m, s) <- openPseudoTerminal
      _ <- setWinsize m cols rows
      h <- fdToHandle m
      hSetBinaryMode h True
      buf <- newMVar BS.empty
      t <- forkIO (forever (BS.hGetSome h 4096 >>= \b -> modifyMVar_ buf (pure . (<> b))) `catch` \(_ :: IOException) -> pure ())
      pure (Pty m s h buf t)
    teardown p = killThread (drainer p) >> hClose (toMaster p) `catch` \(_ :: IOException) -> pure ()

send :: Pty -> ByteString -> IO ()
send p b = BS.hPut (toMaster p) b >> hFlush (toMaster p)

-- | Poll until the bytes the port wrote satisfy a predicate (at most two seconds).
waitFor :: Pty -> (ByteString -> Bool) -> IO ByteString
waitFor p ok = go (200 :: Int)
  where
    go 0 = readMVar (fromPort p)
    go n = do
      b <- readMVar (fromPort p)
      if ok b then pure b else threadDelay 10000 >> go (n - 1)

next :: Port -> IO (Maybe PortEvent)
next = timeout 2000000 . portNextEvent

press :: Key -> PortEvent
press k = PInput (EKey k noMods Press)

modeSnapshot :: Fd -> IO [Bool]
modeSnapshot fd = (\a -> map (`terminalMode` a) [ProcessInput, EnableEcho, KeyboardInterrupts, ProcessOutput, StartStopOutput, MapCRtoLF]) <$> getTerminalAttributes fd

-- | How many times a sequence appears (non-overlapping).
occurrences :: ByteString -> ByteString -> Int
occurrences needle = go 0
  where
    go n hay = case BS.breakSubstring needle hay of
      (_, rest) | BS.null rest -> n
                | otherwise -> go (n + 1) (BS.drop (BS.length needle) rest)

quick :: Config
quick = defaultConfig {escapeMicros = 30000}

main :: IO ()
main = hspec $ describe "the port on a pseudo-terminal" $ do
  it "writes the session enter bytes, then the leave bytes, and nothing else for an idle session" $ withPty 80 24 $ \pty -> do
    withPortFds defaultConfig (slave pty) (slave pty) (\_ -> threadDelay 30000)
    out <- waitFor pty ((>= BS.length (enterBytes defaultModes <> leaveBytes defaultModes)) . BS.length)
    out `shouldBe` enterBytes defaultModes <> leaveBytes defaultModes

  it "is raw inside and restores the terminal attributes exactly, on normal exit" $ withPty 80 24 $ \pty -> do
    modesBefore <- modeSnapshot (slave pty)
    inside <- withPortFds defaultConfig (slave pty) (slave pty) (\_ -> modeSnapshot (slave pty))
    modesAfter <- modeSnapshot (slave pty)
    (modesBefore, inside, modesAfter) `shouldBe` (replicate 6 True, replicate 6 False, replicate 6 True)

  it "restores the terminal and writes the leave bytes when the body throws" $ withPty 80 24 $ \pty -> do
    r <- try (withPortFds defaultConfig (slave pty) (slave pty) (\_ -> throwIO (userError "boom")))
    modesAfter <- modeSnapshot (slave pty)
    out <- waitFor pty (BS.isSuffixOf (leaveBytes defaultModes))
    (either (\e -> show (e :: SomeException)) (const "no exception") r, modesAfter, BS.isSuffixOf (leaveBytes defaultModes) out)
      `shouldBe` ("user error (boom)", replicate 6 True, True)

  it "restores the terminal on SIGTERM, which it turns into an exit instead of dying raw" $ withPty 80 24 $ \pty -> do
    r <- try (withPortFds defaultConfig (slave pty) (slave pty) (\_ -> raiseSignal sigTERM >> threadDelay 2000000))
    modesAfter <- modeSnapshot (slave pty)
    out <- waitFor pty (BS.isSuffixOf (leaveBytes defaultModes))
    (r, modesAfter, BS.isSuffixOf (leaveBytes defaultModes) out) `shouldBe` (Left (ExitFailure 143), replicate 6 True, True)

  it "reads the size from the kernel" $ withPty 100 30 $ \pty ->
    withPortFds defaultConfig (slave pty) (slave pty) portSize `shouldReturn` (100, 30)

  it "delivers parsed input in order, including a sequence split across reads" $ withPty 80 24 $ \pty ->
    withPortFds quick {escapeMicros = 300000} (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      send pty "ab" >> send pty "\ESC[" >> threadDelay 5000 >> send pty "A"
      evs <- mapM (const (next port)) [1 .. 3 :: Int]
      evs `shouldBe` map Just [press (KChar 'a'), press (KChar 'b'), press KUp]

  it "a lone ESC becomes Escape only after the escape timeout" $ withPty 80 24 $ \pty ->
    withPortFds quick (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      t0 <- getMonotonicTime
      send pty "\ESC"
      ev <- next port
      t1 <- getMonotonicTime
      (ev, t1 - t0 >= 0.02) `shouldBe` (Just (press KEscape), True)

  it "bracketed paste and mouse arrive as events" $ withPty 80 24 $ \pty ->
    withPortFds quick (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      send pty "\ESC[200~hi\nthere\ESC[201~\ESC[<0;5;3M"
      a <- next port
      b <- next port
      (a, b) `shouldBe` (Just (PInput (EPaste "hi\nthere")), Just (PInput (EMouse MPress BLeft noMods 4 2)))

  it "SIGWINCH becomes one PResize carrying the new size, and the next present repaints from scratch" $ withPty 80 24 $ \pty ->
    withPortFds quick (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      portPresent port (mkFrame plain 80 24 []) Nothing
      _ <- setWinsize (master pty) 100 30
      replicateM_ 3 (raiseSignal sigWINCH)
      ev <- next port
      sz <- portSize port
      portPresent port (mkFrame plain 100 30 []) Nothing
      out <- waitFor pty (\o -> BS.length o > 200 && "\ESC[2J" `BS.isInfixOf` BS.drop (BS.length (enterBytes defaultModes) + 40) o)
      (ev, sz, "\ESC[2J" `BS.isInfixOf` BS.drop (BS.length (enterBytes defaultModes) + 40) out) `shouldBe` (Just (PResize 100 30), (100, 30), True)

  it "a resize invalidates the screen even when the size is unchanged: the identical frame is repainted in full" $ withPty 80 24 $ \pty ->
    withPortFds quick (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      let frame = mkFrame plain 80 24 []
      portPresent port frame Nothing
      portPresent port frame Nothing           -- unchanged: must write nothing
      _ <- waitFor pty (\o -> occurrences "\ESC[2J" o >= 1)
      before' <- occurrences "\ESC[2J" <$> readMVar (fromPort pty)
      raiseSignal sigWINCH
      ev <- next port
      portPresent port frame Nothing           -- same size, same frame, but the screen is no longer trusted
      out <- waitFor pty (\o -> occurrences "\ESC[2J" o >= 2)
      (ev, before', occurrences "\ESC[2J" out) `shouldBe` (Just (PResize 80 24), 1, 2)

  it "portInvalidate repaints an identical frame, and portBytes counts what was written" $ withPty 80 24 $ \pty ->
    withPortFds quick (slave pty) (slave pty) $ \port -> do
      let frame = mkFrame plain 80 24 []
      portPresent port frame Nothing
      n1 <- portBytes port
      portPresent port frame Nothing
      n2 <- portBytes port
      portInvalidate port
      portPresent port frame Nothing
      n3 <- portBytes port
      (n1 > BS.length (enterBytes defaultModes), n2 == n1, n3 > n2) `shouldBe` (True, True, True)

  it "OSC 52 clipboard bytes reach the terminal" $ withPty 80 24 $ \pty -> do
    let want = fromRight BS.empty (osc52 "hi")
    r <- withPortFds quick (slave pty) (slave pty) (`portClipboard` "hi")
    out <- waitFor pty (BS.isInfixOf want)
    (r, BS.null want, BS.isInfixOf want out) `shouldBe` (Right (), False, True)

  it "an oversized clipboard request is refused with a typed error and writes nothing" $ withPty 80 24 $ \pty -> do
    (r, written) <- withPortFds quick {clipboardLimit = 4} (slave pty) (slave pty) $ \port -> do
      sent0 <- portBytes port
      res <- portClipboard port "hello"
      sent1 <- portBytes port
      pure (res, sent1 - sent0)
    (r, written) `shouldBe` (Left (PayloadTooLarge 5 4), 0)

  it "a request exactly at the limit is sent" $ withPty 80 24 $ \pty -> do
    r <- withPortFds quick {clipboardLimit = 5} (slave pty) (slave pty) (`portClipboard` "hello")
    r `shouldBe` Right ()

  it "reports PClosed when the terminal side hangs up" $ withPty 80 24 $ \pty ->
    withPortFds quick (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      killThread (drainer pty)          -- a reader blocked in hGetSome holds the handle lock that hClose needs
      hClose (toMaster pty)
      next port `shouldReturn` Just PClosed

  it "PClosed is sticky: every later read answers it again instead of blocking forever" $ withPty 80 24 $ \pty ->
    withPortFds quick (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      killThread (drainer pty)
      hClose (toMaster pty)
      rs <- mapM (const (next port)) [1 .. 4 :: Int]
      rs `shouldBe` replicate 4 (Just PClosed)

  it "input that arrived before the hang-up is delivered first, then PClosed" $ withPty 80 24 $ \pty ->
    withPortFds quick (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      send pty "ab"
      threadDelay 100000
      killThread (drainer pty)
      hClose (toMaster pty)
      rs <- mapM (const (next port)) [1 .. 3 :: Int]
      rs `shouldBe` [Just (press (KChar 'a')), Just (press (KChar 'b')), Just PClosed]

  it "a paste whose terminator never arrives is delivered after the idle timeout, and the keyboard works again" $ withPty 80 24 $ \pty ->
    withPortFds quick {pasteIdleMicros = 100000} (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      send pty "\ESC[200~partial"
      a <- next port
      send pty "q"
      b <- next port
      (a, b) `shouldBe` (Just (PInput (EPaste "partial")), Just (press (KChar 'q')))

  it "a slow paste is NOT cut: bytes arriving within the idle timeout keep it open until its terminator" $ withPty 80 24 $ \pty ->
    withPortFds quick {pasteIdleMicros = 400000} (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      send pty "\ESC[200~one"
      threadDelay 150000 >> send pty " two"
      threadDelay 150000 >> send pty " three\ESC[201~"
      next port `shouldReturn` Just (PInput (EPaste "one two three"))

  it "a terminal that reports an absurd size is clamped, never trusted" $ withPty 60000 50000 $ \pty ->
    withPortFds defaultConfig (slave pty) (slave pty) portSize `shouldReturn` (maxDimension, maxDimension)

  it "survives a flood of over-long hostile sequences and still delivers the next key promptly" $ withPty 80 24 $ \pty ->
    withPortFds quick (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      let unit = "\ESC[" <> BS.replicate 1000 0x39 <> "m"
      _ <- forkIO (replicateM_ 200 (send pty unit) >> send pty "q")
      let loop n = do
            e <- timeout 10000000 (portNextEvent port)
            case e of
              Just (PInput (EKey (KChar 'q') _ _)) -> pure (Just n)
              Just _ -> loop (n + 1 :: Int)
              Nothing -> pure Nothing
      r <- loop 0
      r `shouldBe` Just 200

  it "what the port writes, fed to an independent emulator, shows each presented frame (20 random frame pairs)" $
    replicateM_ 20 $ do
      (a, b) <- generate genPair
      withPty (frameCols a) (frameHeight a) $ \pty -> do
        withPortFds quick (slave pty) (slave pty) $ \port -> portPresent port a (Just (0, 0)) >> portPresent port b Nothing
        let pre = enterBytes defaultModes
            post = leaveBytes defaultModes
        out <- waitFor pty (BS.isSuffixOf post)
        let body = BS.take (BS.length out - BS.length pre - BS.length post) (BS.drop (BS.length pre) out)
            (scr, _, vis) = emulateFull toySegment (T.unpack (TE.decodeUtf8 body)) (garbledScreen (frameCols b) (frameHeight b))
        (scr == render b, vis) `shouldBe` (True, False)

  -- Failure injection during ACQUISITION (not just in the body): the output descriptor is a pipe whose reader is gone,
  -- so the very first write (the session enter bytes) fails, after the signal handlers are installed and the reader
  -- thread has started. Everything set up so far must unwind.
  it "a failing first write unwinds the whole setup: it returns, restores raw mode and the previous signal handlers" $ withPty 80 24 $ \pty -> do
    (r, w) <- createPipe
    closeFd r
    hit <- newEmptyMVar
    bracket (installHandler sigTERM (Catch (void (tryPutMVar hit ()))) Nothing) (\old -> installHandler sigTERM old Nothing) $ \_ -> do
      modesBefore <- modeSnapshot (slave pty)
      res <- timeout 5000000 (try (withPortFds defaultConfig (slave pty) w (\_ -> pure ())) :: IO (Either IOException ()))
      closeFd w `catch` \(_ :: IOException) -> pure ()
      modesAfter <- modeSnapshot (slave pty)
      -- Had our handler been left replaced, this SIGTERM would be thrown at this thread as ExitFailure 143 instead.
      raiseSignal sigTERM
      fired <- timeout 1000000 (takeMVar hit)
      let outcome = case res of Nothing -> "hung"; Just (Left _) -> "failed"; Just (Right ()) -> "returned"
      (outcome :: String, modesAfter == modesBefore, fired) `shouldBe` ("failed", True, Just ())

  it "a negative escape timeout is treated as zero: a lone ESC is still delivered" $ withPty 80 24 $ \pty ->
    withPortFds quick {escapeMicros = -1} (slave pty) (slave pty) $ \port -> do
      _ <- waitFor pty (BS.isPrefixOf (enterBytes defaultModes))
      send pty "\ESC"
      next port `shouldReturn` Just (press KEscape)

  it "setWinsize refuses dimensions the kernel cannot hold, without calling ioctl, and keeps exact ones" $ withPty 80 24 $ \pty -> do
    refused <- mapM (uncurry (setWinsize (master pty))) [(0, 24), (-1, 24), (80, 0), (80, -5), (65536, 24), (80, 65536), (65616, 24), (maxBound, 24), (minBound, 24)]
    unchanged <- getWinsize (master pty)
    smallest <- (,) <$> setWinsize (master pty) 1 1 <*> getWinsize (master pty)
    largest <- (,) <$> setWinsize (master pty) 65535 65535 <*> getWinsize (master pty)
    (refused, unchanged, smallest, largest)
      `shouldBe` (replicate 9 False, Just (80, 24), (True, Just (1, 1)), (True, Just (65535, 65535)))

  -- The terminal goes away mid-session and comes back (a FIFO: the writer stays valid while its reader is closed and
  -- reopened). The failed write may have put ANY prefix of the frame on the wire, so the presenter must not believe
  -- the failed frame is on screen: after recovering, the next present has to repaint in full and be exactly right.
  it "a failed present invalidates the presenter: the next present after recovery repaints from scratch and the model is right" $
    withPty 80 24 $ \pty -> withFifo $ \path -> do
      rd1 <- openFile path ReadMode
      wr <- openFile path WriteMode >>= handleToFd
      let fa = textFrame ["alpha", "bravo"]
          fb = textFrame ["alpha", "BRAVO"]
          fc = textFrame ["charlie", "bravo"]
      (failed, bytes) <- withPortFds quick (slave pty) wr $ \port -> do
        portPresent port fa Nothing
        _ <- BS.hGetNonBlocking rd1 1048576           -- drain: only what is written AFTER recovery may be seen below
        hClose rd1                                    -- the terminal goes away: the next write fails with EPIPE
        failed <- try (portPresent port fb Nothing) :: IO (Either IOException ())
        rd2 <- openFile path ReadMode                 -- and comes back
        portPresent port fc Nothing
        threadDelay 50000
        out <- BS.hGetNonBlocking rd2 1048576
        hClose rd2
        pure (failed, out)
      let (scr, _, _) = emulateFull toySegment (T.unpack (TE.decodeUtf8 bytes)) (garbledScreen (frameCols fc) (frameHeight fc))
      (either (const "failed") (const "no failure") failed :: String, "\ESC[2J" `BS.isInfixOf` bytes, scr == render fc)
        `shouldBe` ("failed", True, True)

-- | A small frame of plain text (8 columns by 3 rows).
textFrame :: [String] -> Frame
textFrame ls = mkFrame plain 8 3 [mkRow plain 8 (mapMaybe (\c -> mkCell [c] 1 plain) l) | l <- ls]

-- | A named pipe in a fresh temporary directory, removed afterwards.
withFifo :: (FilePath -> IO a) -> IO a
withFifo act = bracket (mkdtemp "/tmp/rasika-port-fifo") (\d -> (removeLink (d <> "/p") `catch` ignore) >> removeDirectory d `catch` ignore) $ \d -> do
  let path = d <> "/p"
  createNamedPipe path (ownerReadMode `unionFileModes` ownerWriteMode)
  act path
  where ignore (_ :: IOException) = pure ()
