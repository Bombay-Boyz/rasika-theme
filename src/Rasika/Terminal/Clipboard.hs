{-# LANGUAGE OverloadedStrings #-}
-- | Copy to the system clipboard over any SSH hop: OSC 52. Pure; no dependency (the base64 below is RFC 4648,
-- standard alphabet, padded, and tested against its published vectors and a decoder).
--
-- __Bounded by construction.__ There is no entry point that encodes an arbitrary amount of data. 'osc52' applies
-- 'defaultClipboardLimit'; 'osc52With' takes the caller's own limit. The size is checked on the RAW payload, in O(1),
-- BEFORE any base64 work, so an oversized request allocates nothing and emits nothing (never a partial escape
-- sequence): the caller gets a 'ClipboardError' and decides what to tell the user.
--
-- __The default limit is a compatibility policy, not a guarantee.__ It is chosen so that the encoded text stays within
-- 100,000 bytes, the figure terminal documentation most often cites (xterm's own cap; many multiplexers and some
-- terminals are lower, a few are higher). Whether a terminal honours OSC 52 at all is the user's configuration: kitty
-- and xterm can disable it, tmux needs @set-clipboard on@ (and passthrough for the terminal-level modes), and a
-- terminal that ignores the sequence gives no reply. Treat a successful 'osc52' as "sent", never as "copied".
module Rasika.Terminal.Clipboard
  ( ClipboardError (..), defaultClipboardLimit, osc52, osc52With, describeClipboardError, base64
  ) where

import Data.Bits (shiftL, shiftR, (.&.), (.|.))
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import Data.Word (Word8)

-- | Why a clipboard request was refused. @maximumBytes@ is the EFFECTIVE limit: a negative limit is treated as @0@
-- (as 'Rasika.Terminal.Port.escapeMicros' treats a negative timeout), so it is never reported back as negative.
data ClipboardError = PayloadTooLarge { actualBytes :: Int, maximumBytes :: Int }
  deriving (Eq, Show)

-- | A sentence for the user (or a log) that names both sizes.
describeClipboardError :: ClipboardError -> String
describeClipboardError (PayloadTooLarge n m) =
  "clipboard payload is " ++ show n ++ " bytes; the limit is " ++ show m ++ " bytes, so nothing was sent"

-- | 75,000 raw bytes: exactly 100,000 base64 characters. See the module header: a policy, not a promise.
defaultClipboardLimit :: Int
defaultClipboardLimit = 75000

-- | An OSC 52 "set clipboard" sequence for the payload, bounded by 'defaultClipboardLimit'.
osc52 :: ByteString -> Either ClipboardError ByteString
osc52 = osc52With defaultClipboardLimit

-- | As 'osc52' with an explicit limit on the RAW payload, in bytes. The empty payload is always accepted. The check is
-- the first thing done and costs O(1) ('BS.length'), so the encoder below never sees an oversized input.
osc52With :: Int -> ByteString -> Either ClipboardError ByteString
osc52With limit payload
  | n > cap = Left (PayloadTooLarge n cap)
  | otherwise = Right ("\ESC]52;c;" <> base64 payload <> "\ESC\\")
  where
    n = BS.length payload
    cap = max 0 limit

-- | RFC 4648 base64, padded. Total, but linear in its input: bound the input before calling it ('osc52With' does).
base64 :: ByteString -> ByteString
base64 = BS.concat . go
  where
    go s | BS.null s = []
         | otherwise = let (a, r) = BS.splitAt 3 s in group (BS.unpack a) : go r
    group = BS.pack . \case
      [x, y, z] -> [t (x `shiftR` 2), t (((x .&. 3) `shiftL` 4) .|. (y `shiftR` 4)), t (((y .&. 15) `shiftL` 2) .|. (z `shiftR` 6)), t (z .&. 63)]
      [x, y] -> [t (x `shiftR` 2), t (((x .&. 3) `shiftL` 4) .|. (y `shiftR` 4)), t ((y .&. 15) `shiftL` 2), 0x3D]
      [x] -> [t (x `shiftR` 2), t ((x .&. 3) `shiftL` 4), 0x3D, 0x3D]
      _ -> []
    t :: Word8 -> Word8
    t i = BS.index alphabet (fromIntegral i)
    alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
