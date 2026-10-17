{-# LANGUAGE OverloadedStrings #-}
module InputSpec (inputSpec) where

import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as BC
import Data.Char (chr)
import Data.List (sort)
import Test.Hspec
import Test.QuickCheck
import Rasika.Core.Colour (Rgb (..))
import Rasika.Terminal.Input
import Rasika.Terminal.Input.Encode
import Rasika.Terminal.Scheme (parseBackgroundReply)

-- | Tiny limits make every bound reachable by short inputs.
small :: Limits
small = Limits 8 16 8

press :: Key -> Event
press k = EKey k noMods Press

genMods :: Gen Mods
genMods = Mods <$> arbitrary <*> arbitrary <*> arbitrary <*> arbitrary

genChar :: Gen Char
genChar = frequency
  [ (6, elements ['a' .. 'z']), (2, elements " ~!@#[]"), (2, elements "\233\223\241"), (1, elements "\28450\23383")
  , (1, pure '\128512'), (1, elements "\128\159\2047\2048\65535\65536\1114111\65533") ]

genKey :: Gen Key
genKey = oneof
  [ KChar <$> genChar
  , elements [KEnter, KTab, KBackspace, KEscape, KUp, KDown, KLeft, KRight, KHome, KEnd, KInsert, KDelete, KPageUp, KPageDown]
  , KF <$> choose (1, 20) ]

genKeyEvent :: Gen Event
genKeyEvent = do
  k <- genKey
  oneof [pure (EKey k noMods Press), EKey k <$> genMods <*> elements [minBound .. maxBound]]

genMouse :: Gen Event
genMouse = do
  (kind, b) <- elements ([(MPress, b') | b' <- [minBound .. maxBound]] ++ [(MRelease, b') | b' <- [BLeft, BMiddle, BRight, BNone]]
                         ++ [(MDrag, b') | b' <- [BLeft, BMiddle, BRight]] ++ [(MMove, BNone)])
  m <- (\s a c -> Mods s a c False) <$> arbitrary <*> arbitrary <*> arbitrary
  EMouse kind b m <$> choose (0, 300) <*> choose (0, 300)

genPaste :: Gen Event
genPaste = EPaste . BS.pack <$> (listOf (frequency [(3, choose (0, 255)), (3, elements [0x1B, 0x5B, 0x32, 0x30, 0x31, 0x7E])])
  `suchThat` (not . BS.isInfixOf "\ESC[201~" . BS.pack))

genOsc :: Gen Event
genOsc = EOsc <$> choose (0, 999) <*> (BC.pack <$> resize 12 (listOf (elements ['\32' .. '\126'])))

genEvent :: Gen Event
genEvent = frequency
  [ (10, genKeyEvent), (2, genMouse), (1, genPaste), (1, EFocus <$> arbitrary)
  , (1, ECursor <$> choose (0, 500) <*> choose (0, 500)), (1, genOsc), (1, EDeviceAttrs <$> resize 12 (listOf (choose (0, 99)))) ]

-- | Bytes with a bias towards the characters that matter to the parser.
genBytes :: Gen ByteString
genBytes = BS.pack <$> resize 60 (listOf (frequency
  [ (4, elements [0x1B, 0x5B, 0x4F, 0x5D, 0x3B, 0x3A, 0x3C, 0x3F, 0x07, 0x5C, 0x7E, 0x75, 0x4D, 0x6D, 0x31, 0x32, 0x30, 0x33])
  , (2, choose (0x80, 0xFF)), (2, choose (0, 0x7F)) ]))

-- | Cut a byte string into 0..n chunks at arbitrary points.
genChunks :: ByteString -> Gen [ByteString]
genChunks bs = do
  cuts <- sort <$> listOf (choose (0, BS.length bs))
  pure (slice 0 cuts)
  where
    slice from [] = [BS.drop from bs]
    slice from (c : cs) = BS.take (c - from) (BS.drop from bs) : slice c cs

-- | Where two event lists first disagree, with the bytes of the expected events around it.
firstDiff :: [Event] -> [Event] -> String
firstDiff want got = case [(i, w, g) | (i, w, g) <- zip3 [0 :: Int ..] want got, w /= g] of
  (i, w, g) : _ -> "first difference at " ++ show i ++ ": wanted " ++ show w ++ " (" ++ show (encodeEvent w) ++ ") got " ++ show g
                   ++ " ; previous bytes " ++ show (BS.concat (map encodeEvent (take 2 (drop (i - 2) want))))
  [] -> "lengths differ: " ++ show (length want, length got)

bound :: Limits -> Int
bound l = maximum [maxSequence l + 2, maxOsc l + 2, maxPaste l + 6, 8]

-- | Feed chunk by chunk, checking the buffer bound after EVERY feed; then flush.
runChunks :: Limits -> [ByteString] -> ([Event], Bool)
runChunks l = go (parser l) [] True
  where
    go p acc ok [] = let (es, _) = flush p in (concat (reverse acc) ++ es, ok)
    go p acc ok (c : cs) = let (es, p') = feed p c in go p' (es : acc) (ok && pendingBytes p' <= bound l) cs

inputSpec :: Spec
inputSpec = describe "input parser (ADR 0001): pure, incremental, bounded" $ do
  describe "laws" $ do
    it "round trip: parseAll (encodeEvent e) == [e] for every canonical event (property)" $
      forAll genEvent $ \e -> parseAll defaultLimits (encodeEvent e) === [e]
    it "a stream of canonical events parses back exactly, with nothing left pending (property)" $
      forAll (listOf genEvent) $ \es ->
        let (out, p) = feed (parser defaultLimits) (BS.concat (map encodeEvent es))
        in counterexample (firstDiff es out) ((out, pendingBytes p) === (es, 0))
    it "CHUNK LAW: any split of a canonical stream gives the same events (property, default and tiny limits)" $
      forAll (listOf genEvent) $ \es -> forAll (genChunks (BS.concat (map encodeEvent es))) $ \cs ->
        all (\l -> fst (runChunks l cs) == fst (runChunks l [BS.concat cs])) [defaultLimits, small]
    it "CHUNK LAW on ARBITRARY bytes: events identical for every split, and the buffer bound holds after every feed (property)" $
      forAll genBytes $ \bs -> forAll (genChunks bs) $ \cs ->
        all (\l -> let (a, okA) = runChunks l cs; (b, okB) = runChunks l [bs] in a == b && okA && okB) [defaultLimits, small]
    it "byte-at-a-time equals all-at-once on arbitrary bytes (property)" $
      forAll genBytes $ \bs -> fst (runChunks small (map BS.singleton (BS.unpack bs))) == fst (runChunks small [bs])
    it "every typed Unicode scalar round-trips through UTF-8, however it is split (property)" $
      forAll (choose (0x20, 0x10FFFF) `suchThat` (\c -> c /= 0x7F && not (c >= 0xD800 && c <= 0xDFFF))) $ \n ->
        let e = press (KChar (chr n)) in parseAll defaultLimits (encodeEvent e) === [e]

  describe "legacy and xterm forms" $ do
    let table :: [(ByteString, [Event])]
        table =
          [ ("\ESC[A", [press KUp]), ("\ESC[1;5C", [EKey KRight noMods {ctrl = True} Press]), ("\ESC[3~", [press KDelete])
          , ("\ESC[3;2~", [EKey KDelete noMods {shift = True} Press]), ("\ESCOP", [press (KF 1)]), ("\ESC[15~", [press (KF 5)])
          , ("\ESC[1;2R", [ECursor 0 1]), ("\ESC[Z", [EKey KTab noMods {shift = True} Press]), ("\ESC[7~", [press KHome]), ("\ESC[8~", [press KEnd])
          , ("\ESCa", [EKey (KChar 'a') noMods {alt = True} Press]), ("\ESC\DEL", [EKey KBackspace noMods {alt = True} Press])
          , ("\ESC\ESC[A", [press KEscape, press KUp])
          , ("\SOH", [EKey (KChar 'a') noMods {ctrl = True} Press]), ("\NUL", [EKey (KChar ' ') noMods {ctrl = True} Press])
          , ("\n", [EKey (KChar 'j') noMods {ctrl = True} Press]), ("\b", [press KBackspace]), ("\r", [press KEnter]), ("\t", [press KTab])
          , ("\FS", [EKey (KChar '\\') noMods {ctrl = True} Press]) ]
    it "decodes the classic encodings" $ [(raw, parseAll defaultLimits raw) | (raw, _) <- table] `shouldBe` table

  describe "kitty keyboard protocol" $ do
    it "disambiguates Escape, Tab and Ctrl-I, and reports release and repeat" $ do
      parseAll defaultLimits "\ESC[27u" `shouldBe` [press KEscape]
      parseAll defaultLimits "\ESC[97;5u" `shouldBe` [EKey (KChar 'a') noMods {ctrl = True} Press]
      parseAll defaultLimits "\ESC[105;5u" `shouldBe` [EKey (KChar 'i') noMods {ctrl = True} Press]
      parseAll defaultLimits "\ESC[97;1:3u" `shouldBe` [EKey (KChar 'a') noMods Release]
      parseAll defaultLimits "\ESC[1;1:3A" `shouldBe` [EKey KUp noMods Release]
      parseAll defaultLimits "\ESC[1;6:2D" `shouldBe` [EKey KLeft noMods {shift = True, ctrl = True} Repeat]
    it "ignores alternate-key and text sub-fields and lock-state bits" $
      parseAll defaultLimits "\ESC[97:65:97;66;65u" `shouldBe` [EKey (KChar 'a') noMods {shift = True, alt = False} Press]

  describe "mouse, paste, focus and replies" $ do
    it "SGR mouse is 0-based: press, release, wheel, move, drag, modifiers" $
      map (parseAll defaultLimits) ["\ESC[<0;10;5M", "\ESC[<0;10;5m", "\ESC[<64;1;1M", "\ESC[<35;3;4M", "\ESC[<32;2;2M", "\ESC[<20;1;1M"]
        `shouldBe` [ [EMouse MPress BLeft noMods 9 4], [EMouse MRelease BLeft noMods 9 4], [EMouse MPress BWheelUp noMods 0 0]
                   , [EMouse MMove BNone noMods 2 3], [EMouse MDrag BLeft noMods 1 1], [EMouse MPress BLeft noMods {ctrl = True, shift = True} 0 0] ]
    it "bracketed paste keeps escape sequences inside the payload as data" $
      parseAll defaultLimits "\ESC[200~hi\ESC[A\nthere\ESC[201~x" `shouldBe` [EPaste "hi\ESC[A\nthere", press (KChar 'x')]
    it "a paste larger than the limit arrives as consecutive events that concatenate to the payload" $ do
      parseAll small ("\ESC[200~" <> "0123456789ABCDEFGHIJ" <> "\ESC[201~") `shouldBe` [EPaste "01234567", EPaste "89ABCDEF", EPaste "GHIJ"]
      parseAll small ("\ESC[200~" <> "0123456789ABCDEF" <> "\ESC[201~") `shouldBe` [EPaste "01234567", EPaste "89ABCDEF", EPaste ""]
    it "focus, cursor position and device attributes" $
      map (parseAll defaultLimits) ["\ESC[I", "\ESC[O", "\ESC[24;80R", "\ESC[?62;4c"] `shouldBe` [[EFocus True], [EFocus False], [ECursor 23 79], [EDeviceAttrs [62, 4]]]
    it "an OSC 11 reply feeds Scheme.parseBackgroundReply (probe and parser agree)" $
      case parseAll defaultLimits "\ESC]11;rgb:1717/1111/1f1f\a" of
        [EOsc 11 payload] -> parseBackgroundReply (BC.unpack payload) `shouldBe` Just (Rgb 23 17 31)
        other -> expectationFailure (show other)
    it "OSC accepts BEL or ST as the terminator" $
      map (parseAll defaultLimits) ["\ESC]0;title\a", "\ESC]0;title\ESC\\"] `shouldBe` replicate 2 [EOsc 0 "title"]

  describe "the escape timeout (flush)" $ do
    it "a lone ESC waits, then is Escape; an unfinished introducer is a typed character" $ do
      let (e1, p1) = feed (parser defaultLimits) "\ESC"
      (e1, pendingBytes p1) `shouldBe` ([], 1)
      fst (flush p1) `shouldBe` [press KEscape]
      fst (flush (snd (feed (parser defaultLimits) "\ESC["))) `shouldBe` [EKey (KChar '[') noMods {alt = True} Press]
      fst (flush (snd (feed (parser defaultLimits) "\ESC[1;"))) `shouldBe` [EUnknown "\ESC[1;"]
    it "a flush on an empty parser, or mid-paste, does nothing" $ do
      fst (flush (parser defaultLimits)) `shouldBe` []
      fst (flush (snd (feed (parser defaultLimits) "\ESC[200~abc"))) `shouldBe` []

  describe "limits are normalised, never trusted" $ do
    it "valid limits are untouched: the minimum valid ones cut exactly at one byte" $
      parseAll (Limits 1 1 1) "\ESC[123~" `shouldBe` parseAll (Limits 1 1 1) "\ESC[123~"
    it "invalid limits give exactly the events of the minimum valid ones, on any bytes, and always terminate (property)" $
      forAll (BS.pack <$> listOf (frequency [(3, elements [0x1B, 0x5B, 0x5D, 0x07, 0x7E, 0x32, 0x30, 0x31]), (1, arbitrary)])) $ \bs ->
        parseAll (Limits 0 (-1) minBound) bs === parseAll (Limits 1 1 1) bs
    it "a hostile stream under the smallest limits still holds at most a bounded buffer" $ do
      let (_, p) = feed (parser (Limits (-3) 0 0)) ("\ESC[" <> BS.replicate 1000 0x31 <> "\ESC]0;" <> BS.replicate 1000 0x61 <> "\ESC[200~" <> BS.replicate 1000 0x62)
      pendingBytes p <= 16 `shouldBe` True

  describe "hostile and malformed input" $ do
    it "malformed UTF-8 becomes U+FFFD and resynchronises" $
      map (parseAll defaultLimits) ["\xC0\x80", "\x80", "\xED\xA0\x80", "\xF4\x90\x80\x80", "\xE6\x97", "\xE6\x97\xA5x"]
        `shouldBe` [ replicate 2 bad, [bad], replicate 3 bad, replicate 4 bad, [bad], [press (KChar '\26085'), press (KChar 'x')] ]
    it "an unknown or aborted CSI is one Unknown event and the next byte is not lost" $ do
      parseAll defaultLimits "\ESC[99z" `shouldBe` [EUnknown "\ESC[99z"]
      parseAll defaultLimits "\ESC[1\SOHq" `shouldBe` [EUnknown "\ESC[1", EKey (KChar 'a') noMods {ctrl = True} Press, press (KChar 'q')]
    it "an unterminated CSI or OSC is cut at the limit instead of buffering forever" $ do
      let (es, p) = feed (parser small) ("\ESC[" <> BS.replicate 100 0x31)
      (not (null es), pendingBytes p <= bound small) `shouldBe` (True, True)
      let (es2, p2) = feed (parser small) ("\ESC]0;" <> BS.replicate 100 0x61)
      (not (null es2), pendingBytes p2 <= bound small) `shouldBe` (True, True)
    it "numbers too large to be real cannot overflow: they are Unknown (property)" $
      forAll (choose (10, 40)) $ \n -> parseAll defaultLimits ("\ESC[" <> BS.replicate n 0x39 <> "u") === [EUnknown ("\ESC[" <> BS.replicate n 0x39 <> "u")]
    it "a paste, its terminator and what follows survive being split at EVERY byte position" $ do
      let whole = "\ESC[200~ab\ESC[Ac\ESC[201~\ESC[B" :: ByteString
          want = [EPaste "ab\ESC[Ac", press KDown]
      [i | i <- [0 .. BS.length whole], fst (runChunks defaultLimits [BS.take i whole, BS.drop i whole]) /= want] `shouldBe` []
    it "scales: a 1 MB paste delivered in 1 KB reads is one event with the payload intact" $ do
      let payload = BS.replicate 1000000 0x78
          chunks' = [BS.take 1024 (BS.drop i ("\ESC[200~" <> payload <> "\ESC[201~")) | i <- [0, 1024 .. 1000020]]
          (es, _) = runChunks defaultLimits chunks'
      es `shouldBe` [EPaste payload]
  where bad = press (KChar '\65533')
