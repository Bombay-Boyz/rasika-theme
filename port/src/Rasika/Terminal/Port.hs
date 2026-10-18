{-# LANGUAGE OverloadedStrings #-}
-- | The effectful boundary of the editor's terminal layer (ADR 0001): everything else is pure and already proven;
-- this module only moves bytes. It owns raw mode, the session modes, a reader thread that feeds the pure parser
-- (with the escape timeout), SIGWINCH, and the presenter.
--
-- Guarantees: the terminal is restored (attributes, modes, cursor) on normal exit, on exceptions and on SIGTERM /
-- SIGHUP; the event queue is bounded, so a stalled editor stops reading instead of growing memory; resize is a
-- flag, so a burst of SIGWINCH is one event carrying the latest size.
module Rasika.Terminal.Port
  ( Config (..), defaultConfig, PortEvent (..), Port (..), withPort, withPortFds
  ) where

import Control.Concurrent (forkIO, killThread, myThreadId, throwTo)
import Control.Concurrent.STM
import Control.Exception (IOException, bracket, bracket_, catch, onException)
import Control.Monad (unless, void)
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import Data.IORef (modifyIORef', newIORef, readIORef, writeIORef)
import Data.Maybe (fromMaybe)
import System.Environment (getEnvironment)
import System.Exit (ExitCode (ExitFailure))
import System.IO (Handle, hClose, hFlush, hSetBinaryMode)
import System.Posix.IO (dup, fdToHandle)
import System.Posix.Signals (Handler (Catch), Signal, installHandler, sigHUP, sigTERM)
import System.Posix.Types (Fd)
import System.Timeout (timeout)
import Rasika.Terminal.Caps (Caps, detect)
import Rasika.Terminal.Clipboard (osc52)
import Rasika.Terminal.Frame (Frame)
import Rasika.Terminal.Input
import Rasika.Terminal.Posix.Raw (withRawMode)
import Rasika.Terminal.Posix.Winsize (getWinsize, sigWINCH)
import Rasika.Terminal.Present (initialPresenter, invalidate, present)
import Rasika.Terminal.Session (Modes, defaultModes, enterBytes, leaveBytes)

-- | @escapeMicros@ is the escape timeout: how long a lone ESC waits to learn whether it begins a sequence.
-- A trade between latency of the Escape key and correctness over slow links; tune with measurements.
-- Valid range: @>= 0@ microseconds (@0@ flushes immediately). A negative value is treated as @0@: it would otherwise
-- mean \"wait forever\" to 'timeout', and a lone Escape would never be delivered.
--
-- 'inputLimits' are normalised by the parser (every limit is at least 1); see 'Limits'.
data Config = Config { sessionModes :: Modes, escapeMicros :: Int, inputLimits :: Limits, capsOverride :: Maybe Caps }

defaultConfig :: Config
defaultConfig = Config defaultModes 50000 defaultLimits Nothing

-- | 'PClosed': the input ended (EOF or a hung-up terminal); the editor should save and exit.
data PortEvent = PInput Event | PResize Int Int | PClosed deriving (Eq, Show)

data Port = Port
  { portCaps :: Caps
  , portSize :: IO (Int, Int)                              -- ^ (columns, rows), from the kernel
  , portPresent :: Frame -> Maybe (Int, Int) -> IO ()      -- ^ the minimal bytes to show a frame and place the cursor
  , portNextEvent :: IO PortEvent                          -- ^ blocks; resize arrives as 'PResize' with the new size
  , portClipboard :: ByteString -> IO ()                   -- ^ OSC 52
  , portWrite :: ByteString -> IO ()                       -- ^ raw bytes (probes, OSC 8 links, …); call 'portInvalidate' after drawing outside the presenter
  , portInvalidate :: IO ()                                -- ^ the screen is no longer what the presenter thinks: repaint on the next present
  , portBytes :: IO Int                                    -- ^ total bytes written so far (for measurement)
  }

withPort :: Config -> (Port -> IO a) -> IO a
withPort cfg = withPortFds cfg 0 1

-- | The descriptors are DUPLICATED for the handles, so closing them never closes the caller's stdin/stdout.
withPortFds :: Config -> Fd -> Fd -> (Port -> IO a) -> IO a
withPortFds cfg fin fout body = withRawMode fin $ bracket (open fin) closeQuietly $ \hin -> bracket (open fout) closeQuietly $ \hout -> do
    env <- getEnvironment
    queue <- newTBQueueIO 1024
    resizeFlag <- newTVarIO False
    presenter <- newIORef initialPresenter
    written <- newIORef (0 :: Int)
    mainThread <- myThreadId
    let write b = modifyIORef' written (+ BS.length b) >> BS.hPut hout b >> hFlush hout
        size = fromMaybe (envSize env) <$> (maybe (getWinsize fin) (pure . Just) =<< getWinsize fout)
        caps' = fromMaybe (detect env) (capsOverride cfg)
        port = Port
          { portCaps = caps', portSize = size, portWrite = write, portClipboard = write . osc52
          , portInvalidate = modifyIORef' presenter invalidate, portBytes = readIORef written
          , portPresent = \f cur -> do
              p <- readIORef presenter
              let (bytes, p') = present p f cur
              -- The new state is committed only once the bytes are out. A failed (possibly partial) write leaves the
              -- screen in an unknown state, so the presenter is invalidated: the next present repaints in full,
              -- even if the caller catches the exception and carries on.
              unless (BS.null bytes) (write bytes `onException` modifyIORef' presenter invalidate)
              writeIORef presenter p'
          , portNextEvent = do
              r <- atomically ((Left <$> (readTVar resizeFlag >>= check >> writeTVar resizeFlag False)) `orElse` (Right <$> readTBQueue queue))
              case r of
                Left () -> do
                  modifyIORef' presenter invalidate
                  (c, rw) <- size
                  pure (PResize c rw)
                Right e -> pure e }
        modes = sessionModes cfg
    -- Every resource is released by its own bracket the moment it is acquired, so a failure at ANY point of the
    -- acquisition sequence (thread creation, the first write to a dead terminal, a signal arriving mid-setup)
    -- unwinds exactly what has been set up so far. Release order is the reverse of acquisition: session leave bytes,
    -- reader thread, signal handlers; then the handles close (the reader is gone by then, so 'hClose' cannot block
    -- on the handle lock a blocked 'hGetSome' holds), then raw mode is restored.
    withHandler sigWINCH (Catch (atomically (writeTVar resizeFlag True))) $
      withHandler sigTERM (Catch (throwTo mainThread (ExitFailure 143))) $
        withHandler sigHUP (Catch (throwTo mainThread (ExitFailure 129))) $
          bracket (forkIO (pump cfg hin queue)) killThread $ \_ ->
            withSession write modes (body port)
  where
    -- Raw mode is entered FIRST, so the saved attributes are pristine: GHC's hSetBuffering NoBuffering on a terminal
    -- handle itself clears ICANON, which would poison the "original" if it ran before. We never use it; writes flush.
    open fd = dup fd >>= fdToHandle >>= \h -> hSetBinaryMode h True >> pure h
    envSize env = (num "COLUMNS" 80 env, num "LINES" 24 env)
    num k d env = fromMaybe d (lookup k env >>= \v -> case reads v of [(n, "")] | n > 0 -> Just n; _ -> Nothing)

-- | Install a handler for the duration of the action and put the previous one back afterwards, however it ends.
withHandler :: Signal -> Handler -> IO a -> IO a
withHandler sig h act = bracket (installHandler sig h Nothing) (\old -> void (installHandler sig old Nothing)) (const act)

-- | Enter the session modes, run the action, leave them. The leave bytes are also written when ENTERING fails part
-- way (the terminal may have applied some of the modes), and a failing leave write (a hung-up terminal answers EIO)
-- never replaces the real result.
withSession :: (ByteString -> IO ()) -> Modes -> IO a -> IO a
withSession write modes = bracket_ (write (enterBytes modes) `onException` leave) leave
  where leave = write (leaveBytes modes) `catch` ignoreIO

ignoreIO :: IOException -> IO ()
ignoreIO _ = pure ()

-- | Closing is cleanup: on a hung-up terminal it reports EIO, which must not replace the body's result.
closeQuietly :: Handle -> IO ()
closeQuietly h = hClose h `catch` ignoreIO

-- | The reader: bytes to the pure parser; a bounded wait only while an escape sequence is incomplete.
pump :: Config -> Handle -> TBQueue PortEvent -> IO ()
pump cfg h q = loop (parser (inputLimits cfg)) `catch` \e -> ignoreIO e >> closed
  where
    loop p = do
      r <- if awaitingTimeout p then timeout (max 0 (escapeMicros cfg)) (BS.hGetSome h 4096) else Just <$> BS.hGetSome h 4096
      case r of
        Nothing -> let (es, p') = flush p in emit es >> loop p'
        Just bs | BS.null bs -> closed
                | otherwise -> let (es, p') = feed p bs in emit es >> loop p'
    emit = mapM_ (atomically . writeTBQueue q . PInput)
    closed = void (atomically (writeTBQueue q PClosed))
