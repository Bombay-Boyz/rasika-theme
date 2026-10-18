{-# LANGUAGE OverloadedStrings #-}
module SessionSpec (sessionSpec) where

import Data.Bits (shiftL, (.|.))
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as BC
import Data.Maybe (isJust)
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import Test.Hspec
import Test.QuickCheck
import Emulator (emulateFull, toySegment)
import Gen (genFrame, genPair)
import Rasika.Terminal.Attr (plain)
import Rasika.Terminal.Clipboard
import Rasika.Terminal.Frame (Frame, frameCols, frameHeight, mkFrame)
import Rasika.Terminal.Input (Event (EOsc), parseAll, defaultLimits)
import Rasika.Terminal.Model (garbledScreen, render)
import Rasika.Terminal.Present
import Rasika.Terminal.Session

-- | The private-mode tokens in a byte string: the only sequences a session emits.
data Tok = Set Int | Reset Int | Push | Pop deriving (Eq, Show)

tokens :: ByteString -> [Tok]
tokens bs = case BS.breakSubstring "\ESC[" bs of
  (_, rest) | BS.null rest -> []
  (_, rest) ->
    let body = BS.drop 2 rest
        (params, remaining) = BS.span (\b -> b >= 0x20 && b <= 0x3F) body
    in case (BC.unpack params, BS.uncons remaining) of
      ('?' : n, Just (0x68, r)) -> Set (read n) : tokens r
      ('?' : n, Just (0x6C, r)) -> Reset (read n) : tokens r
      (">3", Just (0x75, r)) -> Push : tokens r
      ("<", Just (0x75, r)) -> Pop : tokens r
      (_, Just (_, r)) -> tokens r
      (_, Nothing) -> []

inverse :: Tok -> Tok
inverse = \case Set n -> Reset n; Reset n -> Set n; Push -> Pop; Pop -> Push

allModes :: [Modes]
allModes = [Modes a m p f k | a <- [False, True], m <- [False, True], p <- [False, True], f <- [False, True], k <- [False, True]]

-- | A reference decoder, independent of the encoder under test.
unbase64 :: ByteString -> ByteString
unbase64 = BS.pack . go . map val . filter (/= 0x3D) . BS.unpack
  where
    val c | c >= 0x41 && c <= 0x5A = c - 0x41
          | c >= 0x61 && c <= 0x7A = c - 0x61 + 26
          | c >= 0x30 && c <= 0x39 = c - 0x30 + 52
          | c == 0x2B = 62
          | otherwise = 63
    go (a : b : c : d : r) = fromIntegral (a `shiftL` 2 .|. b `div` 16) : fromIntegral ((b `mod` 16) `shiftL` 4 .|. c `div` 4) : fromIntegral ((c `mod` 4) `shiftL` 6 .|. d) : go r
    go [a, b, c] = [fromIntegral (a `shiftL` 2 .|. b `div` 16), fromIntegral ((b `mod` 16) `shiftL` 4 .|. c `div` 4)]
    go [a, b] = [fromIntegral (a `shiftL` 2 .|. b `div` 16)]
    go _ = []

runBytes :: ByteString -> Frame -> Maybe (Int, Int) -> Property
runBytes bytes f cur =
  let (scr, pos, vis) = emulateFull toySegment (T.unpack (TE.decodeUtf8 bytes)) (garbledScreen (frameCols f) (frameHeight f))
  in counterexample ("bytes " ++ show bytes ++ "\nscreen " ++ show scr ++ "\nwanted " ++ show (render f) ++ "\ncursor " ++ show (pos, vis, cur))
       (scr == render f && vis == isJust cur && maybe True (== pos) cur)

sessionSpec :: Spec
sessionSpec = describe "terminal session, clipboard and presenter" $ do
  describe "session modes" $ do
    it "leave undoes enter in reverse, for all 32 combinations of modes" $
      [m | m <- allModes, filter (`notElem` [Set 25, Reset 2026]) (tokens (leaveBytes m)) /= map inverse (reverse (tokens (enterBytes m)))] `shouldBe` []
    it "leave always restores the cursor and attributes, even with every mode off" $
      [m | m <- allModes, Set 25 `notElem` tokens (leaveBytes m) || not ("\ESC[0m" `BS.isInfixOf` leaveBytes m)] `shouldBe` []
    it "autowrap is always disabled on entry and restored on exit" $
      [m | m <- allModes, Reset 7 `notElem` tokens (enterBytes m) || Set 7 `notElem` tokens (leaveBytes m)] `shouldBe` []
    it "the default session uses the alternate screen, SGR mouse, paste, focus and kitty keys" $
      tokens (enterBytes defaultModes) `shouldBe` [Set 1049, Reset 7, Set 1002, Set 1006, Set 2004, Set 1004, Push]

  describe "clipboard (OSC 52)" $ do
    it "base64 matches the RFC 4648 test vectors" $
      map base64 ["", "f", "fo", "foo", "foob", "fooba", "foobar"] `shouldBe` ["", "Zg==", "Zm8=", "Zm9v", "Zm9vYg==", "Zm9vYmE=", "Zm9vYmFy"]
    it "base64 decodes back, with the exact padded length (property)" $
      forAll (BS.pack <$> listOf arbitrary) $ \bs -> unbase64 (base64 bs) == bs && BS.length (base64 bs) == 4 * ((BS.length bs + 2) `div` 3)
    it "an OSC 52 copy is a well-formed OSC that the input parser reads back" $
      parseAll defaultLimits (osc52 "hello") `shouldBe` [EOsc 52 "c;aGVsbG8="]

  describe "presenter: frames to bytes (the byte-level law, with cursor)" $ do
    it "the first present paints a whole frame from ANY screen, with the cursor placed (property)" $
      forAll genFrame $ \f -> forAll (elements [Nothing, Just (0, 0)]) $ \cur -> runBytes (fst (present initialPresenter f cur)) f cur
    it "a sequence of frames converges on the last one (property)" $
      forAll genPair $ \(a, b) -> forAll (elements [Nothing, Just (0, 0)]) $ \cur ->
        let (b1, p1) = present initialPresenter a cur
            (b2, _) = present p1 b cur
        in runBytes (b1 <> b2) b cur
    it "after invalidate (e.g. a resize) the next present repaints fully on an unknown screen (property)" $
      forAll genPair $ \(a, b) ->
        let (_, p1) = present initialPresenter a Nothing
        in runBytes (fst (present (invalidate p1) b (Just (0, 0)))) b (Just (0, 0))
    it "a frame of a different size clears first and still ends correct (property)" $
      forAll genFrame $ \a -> forAll genFrame $ \b ->
        let (b1, p1) = present initialPresenter a Nothing
            (b2, _) = present p1 b Nothing
        in (frameCols a, frameHeight a) /= (frameCols b, frameHeight b) ==> runBytes (b1 <> b2) b Nothing
    it "presenting the same frame and cursor again writes nothing (property)" $
      forAll genFrame $ \f -> let (_, p1) = present initialPresenter f (Just (0, 0)) in BS.null (fst (present p1 f (Just (0, 0))))
    it "a cursor-only change writes only the cursor, with no synchronized-output wrapper" $ do
      let f = mkFrame plain 4 2 []
          (_, p1) = present initialPresenter f (Just (0, 0))
      fst (present p1 f (Just (1, 2))) `shouldBe` "\ESC[2;3H\ESC[?25h"
      fst (present p1 f Nothing) `shouldBe` "\ESC[?25l"
    it "a real update is wrapped in synchronized output with the cursor hidden while drawing" $ do
      let out = fst (present initialPresenter (mkFrame plain 2 1 []) (Just (0, 1)))
      (BS.take 14 out, BS.drop (BS.length out - 8) out) `shouldBe` ("\ESC[?2026h\ESC[?25l", "\ESC[?2026l")
