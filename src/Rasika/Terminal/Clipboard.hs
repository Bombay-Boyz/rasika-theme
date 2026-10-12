{-# LANGUAGE OverloadedStrings #-}
-- | Copy to the system clipboard over any SSH hop: OSC 52. Pure; no dependency (the base64 below is RFC 4648,
-- standard alphabet, padded, and tested against its published vectors and a decoder).
-- Terminals cap the payload (commonly around 100 KB) and some only honour it when enabled; tmux needs
-- passthrough. The editor decides what to do when a terminal ignores it.
module Rasika.Terminal.Clipboard (osc52, base64) where

import Data.Bits (shiftL, shiftR, (.&.), (.|.))
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import Data.Word (Word8)

osc52 :: ByteString -> ByteString
osc52 payload = "\ESC]52;c;" <> base64 payload <> "\ESC\\"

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
