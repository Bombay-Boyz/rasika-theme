-- | Raw mode, with restoration that does not depend on the caller remembering (and that tolerates a hung-up terminal): 'withRawMode' is a bracket, so the
-- saved attributes come back on normal exit, on an exception, and on the asynchronous exceptions the port
-- raises for SIGTERM and SIGHUP.
--
-- Raw here means: no line editing, no echo, no signal keys (Ctrl-C arrives as a key, which the editor owns), no
-- flow control, no CR/LF translation, no output post-processing, 8-bit characters, and a read returns as soon
-- as one byte is available.
module Rasika.Terminal.Posix.Raw (withRawMode, rawAttributes) where

import Control.Exception (IOException, bracket, catch)
import System.Posix.Terminal
import System.Posix.Types (Fd)

rawAttributes :: TerminalAttributes -> TerminalAttributes
rawAttributes a = (`withMinInput` 1) . (`withTime` 0) . (`withBits` 8) $ foldl withoutMode a
  [ ProcessInput, EnableEcho, EchoErase, EchoKill, EchoLF, KeyboardInterrupts, ExtendedFunctions
  , StartStopOutput, StartStopInput, MapCRtoLF, MapLFtoCR, IgnoreCR, StripHighBit, InterruptOnBreak, CheckParity
  , EnableParity, ProcessOutput ]

withRawMode :: Fd -> IO a -> IO a
withRawMode fd act = bracket (getTerminalAttributes fd) restore (\old -> setTerminalAttributes fd (rawAttributes old) Immediately >> act)
  where
    -- A terminal that has hung up (the emulator window closed, SIGHUP) answers EIO. It cannot be restored and does not
    -- need to be; the failure must not replace the real result of the body.
    restore old = setTerminalAttributes fd old Immediately `catch` \(_ :: IOException) -> pure ()
