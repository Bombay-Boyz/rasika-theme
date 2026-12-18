{-# LANGUAGE OverloadedStrings #-}
-- | The exact inverse of 'Rasika.Terminal.Input' on its CANONICAL events: the bytes a terminal in Rasika's
-- chosen mode (kitty keyboard protocol, SGR mouse, bracketed paste) sends. It exists for two reasons: it makes
-- the parser's round-trip law testable, and it lets an editor's own tests inject keystrokes without a terminal.
--
-- Canonical means: plain typed characters are raw UTF-8; Enter, Tab and Backspace are their single bytes;
-- Escape is always @CSI 27 u@ (a bare ESC byte is ambiguous); everything with modifiers or a non-press phase uses
-- the @CSI … u@ or @CSI 1 ; mods …@ forms. An event whose encoding exceeds the parser's 'Rasika.Terminal.Input.Limits'
-- is not canonical: the parser deliberately cuts it (hostile-input bound).
module Rasika.Terminal.Input.Encode (encodeEvent, encodeUtf8) where

import Data.Bits (shiftR, (.&.), (.|.))
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as BC
import Data.Char (ord)
import Rasika.Terminal.Input

-- | The bytes a terminal would send for an event: the inverse of the parser, used to test it (feeding the encoding of any
-- canonical event back yields that event) and to build test input.
encodeEvent :: Event -> ByteString
encodeEvent = \case
  EKey k m ph -> encodeKey k m ph
  EMouse kind b m x y -> "\ESC[<" <> num (mouseCode kind b m) <> ";" <> num (x + 1) <> ";" <> num (y + 1) <> (if kind == MRelease then "m" else "M")
  EPaste p -> "\ESC[200~" <> p <> "\ESC[201~"
  EFocus True -> "\ESC[I"
  EFocus False -> "\ESC[O"
  ECursor r c -> "\ESC[" <> num (r + 1) <> ";" <> num (c + 1) <> "R"
  EOsc code p -> "\ESC]" <> num code <> ";" <> p <> "\ESC\\"
  EDeviceAttrs ns -> "\ESC[?" <> BC.intercalate ";" (map num ns) <> "c"
  EUnknown raw -> raw

num :: Int -> ByteString
num = BC.pack . show

mouseCode :: MouseKind -> MouseButton -> Mods -> Int
mouseCode kind b m = base .|. (if shift m then 4 else 0) .|. (if alt m then 8 else 0) .|. (if ctrl m then 16 else 0) .|. motion
  where
    base = case b of
      BLeft -> 0; BMiddle -> 1; BRight -> 2; BNone -> 3
      BWheelUp -> 64; BWheelDown -> 65; BWheelLeft -> 66; BWheelRight -> 67
    motion = if kind == MDrag || kind == MMove then 32 else 0

plainMods :: Mods -> Phase -> Bool
plainMods m ph = m == noMods && ph == Press

-- | @;mods[:event]@, or nothing for the unmodified press.
modField :: Mods -> Phase -> ByteString
modField m ph
  | plainMods m ph = ""
  | otherwise = ";" <> num (1 + bits) <> (if ph == Press then "" else ":" <> num (1 + fromEnum ph))
  where bits = sum [v | (True, v) <- [(shift m, 1), (alt m, 2), (ctrl m, 4), (super m, 8)]]

csiU :: Int -> Mods -> Phase -> ByteString
csiU code m ph = "\ESC[" <> num code <> modField m ph <> "u"

encodeKey :: Key -> Mods -> Phase -> ByteString
encodeKey k m ph = case k of
  KChar c | m == noMods && ph == Press && printable c -> utf8 c
          | otherwise -> csiU (ord c) m ph
  KEnter -> single "\r" 13
  KTab -> single "\t" 9
  KBackspace -> single "\DEL" 127
  KEscape -> csiU 27 m ph
  KUp -> final 'A'
  KDown -> final 'B'
  KRight -> final 'C'
  KLeft -> final 'D'
  KHome -> final 'H'
  KEnd -> final 'F'
  KInsert -> tilde 2
  KDelete -> tilde 3
  KPageUp -> tilde 5
  KPageDown -> tilde 6
  KF 3 | not (plainMods m ph) -> tilde 13     -- CSI 1;m R would read as a cursor report: use the unambiguous tilde form
  KF n | n >= 1 && n <= 4 -> if plainMods m ph then "\ESCO" <> BC.singleton (toEnum (0x4F + n)) else final (toEnum (0x4F + n))
       | otherwise -> maybe (csiU 0 m ph) tilde (lookup n fkeys)
  where
    single raw code = if plainMods m ph then raw else csiU code m ph
    final c = "\ESC[1" <> (if plainMods m ph then "" else modField m ph) <> BC.singleton c
    tilde n = "\ESC[" <> num n <> modField m ph <> "~"
    printable c = ord c >= 0x20 && c /= '\DEL'
    fkeys = [(5, 15), (6, 17), (7, 18), (8, 19), (9, 20), (10, 21), (11, 23), (12, 24), (13, 25), (14, 26), (15, 28), (16, 29), (17, 31), (18, 32), (19, 33), (20, 34)]

-- | A string as UTF-8 bytes (total: every 'Char' is a scalar value or a surrogate; surrogates encode as their
-- three-byte form, which no terminal will accept, so callers should not produce them).
encodeUtf8 :: String -> ByteString
encodeUtf8 = BS.concat . map utf8

utf8 :: Char -> ByteString
utf8 c = BS.pack (map fromIntegral bytes)
  where
    n = ord c
    bytes | n < 0x80 = [n]
          | n < 0x800 = [0xC0 .|. (n `shiftR` 6), cont n]
          | n < 0x10000 = [0xE0 .|. (n `shiftR` 12), cont (n `shiftR` 6), cont n]
          | otherwise = [0xF0 .|. (n `shiftR` 18), cont (n `shiftR` 12), cont (n `shiftR` 6), cont n]
    cont x = 0x80 .|. (x .&. 0x3F)
