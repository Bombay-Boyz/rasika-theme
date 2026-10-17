{-# LANGUAGE CApiFFI #-}
-- | The terminal's size, from the kernel: @ioctl(TIOCGWINSZ)@. This is the ONE foreign call in the project, and
-- it exists because @unix@ has no winsize binding and a query by escape sequence is slower, racier and fails
-- under some multiplexers. @capi@ (not @ccall@) is used because @ioctl@ is variadic. Linux and BSD only.
module Rasika.Terminal.Posix.Winsize (getWinsize, setWinsize, sigWINCH) where

import Data.Word (Word16)
import Foreign.C.Types (CInt (..), CULong (..))
import Foreign.Marshal.Alloc (allocaBytes)
import Foreign.Marshal.Utils (fillBytes)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekByteOff, pokeByteOff)
import System.Posix.Signals (Signal)
import System.Posix.Types (Fd (..))

foreign import capi unsafe "sys/ioctl.h ioctl" c_ioctl :: CInt -> CULong -> Ptr Word16 -> IO CInt
foreign import capi "sys/ioctl.h value TIOCGWINSZ" tiocgwinsz :: CULong
foreign import capi "sys/ioctl.h value TIOCSWINSZ" tiocswinsz :: CULong

foreign import capi "signal.h value SIGWINCH" c_sigwinch :: CInt

-- | The window-size-change signal, from the C headers (older @unix@ versions do not export it).
sigWINCH :: Signal
sigWINCH = c_sigwinch

-- | @(columns, rows)@, or 'Nothing' when the descriptor is not a terminal or reports a zero size.
getWinsize :: Fd -> IO (Maybe (Int, Int))
getWinsize (Fd fd) = allocaBytes 8 $ \p -> do
  r <- c_ioctl fd tiocgwinsz p
  if r /= 0 then pure Nothing else do
    rows <- peekByteOff p 0 :: IO Word16
    cols <- peekByteOff p 2 :: IO Word16
    pure (if rows == 0 || cols == 0 then Nothing else Just (fromIntegral cols, fromIntegral rows))

-- | Set the size (used by tests that drive a pseudo-terminal, and by tools that resize one). 'True' on success.
-- Both dimensions must be in @1 .. 65535@ (the kernel stores 16 bits, and zero means "no size", as for 'getWinsize');
-- anything else returns 'False' WITHOUT calling @ioctl@, instead of wrapping silently into a different size.
setWinsize :: Fd -> Int -> Int -> IO Bool
setWinsize (Fd fd) cols rows
  | not (representable cols && representable rows) = pure False
  | otherwise = allocaBytes 8 $ \p -> do
      fillBytes p 0 8
      pokeByteOff p 0 (fromIntegral rows :: Word16)
      pokeByteOff p 2 (fromIntegral cols :: Word16)
      (== 0) <$> c_ioctl fd tiocswinsz p
  where representable n = n >= 1 && n <= fromIntegral (maxBound :: Word16)
