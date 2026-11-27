{-# LANGUAGE OverloadedStrings #-}
-- | Stress and outlier tests for the audit's findings. Each group states the failure it pins; the properties run
-- far more cases than the default and are aimed at the boundaries: hostile byte streams cut at every position,
-- sizes at and beyond the clamp, cursors anywhere in the 'Int' range, aliases that dangle or loop, templates with
-- invisible differences, and a session that fails half way.
module RobustSpec (robustSpec) where

import Control.Exception (IOException, evaluate, throwIO, try)
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as BC
import Control.Monad (when)
import Data.Char (isDigit)
import Data.Maybe (isJust)
import Data.IORef (modifyIORef, newIORef, readIORef)
import Data.List (isInfixOf)
import System.Exit (ExitCode (ExitFailure))
import System.Timeout (timeout)
import Test.Hspec
import Test.QuickCheck
import Rasika.Adapter.Html (fragments, markerNames, templateProblems)
import Rasika.Adapter.Json (aliasProblems, themeFile)
import Rasika.Build (problems)
import Rasika.Core.Brand (Mode (..))
import Rasika.Core.Canon (canonical)
import Rasika.Core.Theme (dark)
import Rasika.Core.Token
import Rasika.Terminal (Caps (..), Depth (..), enter, leave, withTheme)
import Rasika.Terminal.Attr (plain)
import Rasika.Terminal.Frame
import Rasika.Terminal.Input
import Rasika.Terminal.Present (initialPresenter, present)

small :: Limits
small = Limits 8 16 8

-- | Events for the input delivered in these chunks (a flush at the end, as when the escape timeout expires).
chunked :: Limits -> [ByteString] -> [Event]
chunked lim cs = let (es, p) = foldl step ([], parser lim) cs in es ++ fst (flush p)
  where step (acc, q) c = let (e, q') = feed q c in (acc ++ e, q')

-- | Cut a string into pieces of the given (cycled, positive) sizes.
chop :: [Int] -> ByteString -> [ByteString]
chop sizes = go (cycle (if null sizes then [1] else map (max 1) sizes))
  where go (n : ns) s | BS.null s = [] | otherwise = let (a, b) = BS.splitAt n s in a : go ns b
        go [] s = [s]

-- | Input built from the pieces that matter to the parser: introducers, runs of parameter bytes, terminators,
-- paste markers and raw noise.
genHostile :: Gen ByteString
genHostile = BS.concat <$> listOf (frequency
  [ (3, pure "\ESC["), (2, pure "\ESC]"), (4, (`BC.replicate` '1') <$> choose (0, 40)), (2, elements [";", ":", "?", " "])
  , (2, elements ["\a", "\ESC\\"]), (3, elements ["m", "u", "~", "A", "z", "q", "\r"]), (1, pure "\ESC[200~"), (1, pure "\ESC[201~")
  , (1, BS.pack <$> listOf arbitrary) ])

genSizes :: Gen [Int]
genSizes = listOf1 (choose (1, 9))

robustSpec :: Spec
robustSpec = describe "robustness and stress" $ do
  describe "input parser: hostile input is contained" $ do
    it "an over-long CSI is one EUnknown and its tail is discarded, not typed" $ do
      parseAll small ("\ESC[" <> BC.replicate 100 '1' <> "mz") `shouldBe`
        [EUnknown ("\ESC[" <> BC.replicate 8 '1'), EKey (KChar 'z') noMods Press]
      parseAll small ("\ESC[" <> BC.replicate 100 '1' <> "\rz") `shouldBe`
        [EUnknown ("\ESC[" <> BC.replicate 8 '1'), EKey KEnter noMods Press, EKey (KChar 'z') noMods Press]
    it "for ANY over-long run and ANY final byte, exactly one event comes out" $
      property $ \(Positive n) -> forAll (choose (0x40, 0x7E)) $ \f ->
        length (parseAll small ("\ESC[" <> BC.replicate (9 + n `mod` 600) ';' <> BS.singleton f)) === 1
    it "an over-long OSC is one EUnknown and its tail is discarded, with BEL or ST as the end" $ do
      let body = BC.replicate 100 'a'
          expected = [EUnknown ("\ESC]" <> BC.replicate 16 'a'), EKey (KChar 'z') noMods Press]
      parseAll small ("\ESC]" <> body <> "\az") `shouldBe` expected
      parseAll small ("\ESC]" <> body <> "\ESC\\z") `shouldBe` expected
    it "a split ST at the end of a discarded OSC is recognised across reads" $
      chunked small ["\ESC]" <> BC.replicate 100 'a' <> "\ESC", "\\z"] `shouldBe`
        [EUnknown ("\ESC]" <> BC.replicate 16 'a'), EKey (KChar 'z') noMods Press]
    it "chunk independence holds for hostile streams, with the smallest limits, at 3000 cases" $
      withMaxSuccess 3000 $ forAll genHostile $ \bs -> forAll genSizes $ \sizes ->
        chunked small (chop sizes bs) === parseAll small bs
    it "chunk independence holds for hostile streams with the default limits" $
      withMaxSuccess 1500 $ forAll genHostile $ \bs -> forAll genSizes $ \sizes ->
        chunked defaultLimits (chop sizes bs) === parseAll defaultLimits bs
    it "a discard in progress ends when the escape timeout fires, so it can never swallow the keyboard" $ do
      let (_, p) = feed (parser small) ("\ESC[" <> BC.replicate 100 '1')
      awaitingTimeout p `shouldBe` True
      let (es, p') = flush p
      es `shouldBe` []
      fst (feed p' "q") `shouldBe` [EKey (KChar 'q') noMods Press]
    it "two megabytes of over-long sequences, in read-sized chunks, stay bounded and finish" $ do
      let unit = "\ESC[" <> BC.replicate 1000 '9' <> "m" :: ByteString
          stream = BS.concat (replicate 2000 unit)
          step (n, q, w) c = let (e, q') = feed q c in (n + length e, q', max w (pendingBytes q'))
          (events, _, worst) = foldl step (0 :: Int, parser defaultLimits, 0) (chop [4096] stream)
      r <- timeout 20000000 (evaluate (events + worst))
      r `shouldSatisfy` isJust
      events `shouldBe` 2000
      worst `shouldSatisfy` (< 600)

  describe "bracketed paste that never ends" $ do
    it "is delivered as it stands by abortPaste, after which the keyboard works" $ do
      let (es, p) = feed (parser defaultLimits) "\ESC[200~abc"
      es `shouldBe` []
      isPasting p `shouldBe` True
      let (aborted, p') = abortPaste p
      aborted `shouldBe` [EPaste "abc"]
      isPasting p' `shouldBe` False
      fst (feed p' "q") `shouldBe` [EKey (KChar 'q') noMods Press]
    it "keeps bytes that might have become the terminator" $
      fst (abortPaste (snd (feed (parser defaultLimits) "\ESC[200~abc\ESC[20"))) `shouldBe` [EPaste "abc\ESC[20"]
    it "abortPaste does nothing outside a paste" $
      fst (abortPaste (parser defaultLimits)) `shouldBe` []
    it "loses no payload byte, under any chunking and a tiny paste limit, at 2000 cases" $
      withMaxSuccess 2000 $ forAll (BS.filter (/= 0x1B) . BS.pack <$> listOf arbitrary) $ \payload -> forAll genSizes $ \sizes ->
        let lim = Limits 8 16 5
            step (acc, q) c = let (e, q') = feed q c in (acc ++ e, q')
            (during, p) = foldl step ([], parser lim) (chop sizes ("\ESC[200~" <> payload))
            (final, _) = abortPaste p
        in BS.concat [b | EPaste b <- during ++ final] === payload

  describe "kitty private-use key codes are not text" $ do
    it "keypad, media and lock codes are EUnknown, never KChar" $
      sequence_ [ parseAll defaultLimits (BC.pack ("\ESC[" ++ show c ++ "u")) `shouldBe` [EUnknown (BC.pack ("\ESC[" ++ show c ++ "u"))]
                | c <- [57344, 57358, 57399, 57414, 57441, 63743 :: Int] ]
    it "the code points just above the private-use block are still typed" $
      sequence_ [ parseAll defaultLimits (BC.pack ("\ESC[" ++ show c ++ "u")) `shouldBe` [EKey (KChar (toEnum c)) noMods Press]
                | c <- [63744, 65536, 0x10FFFF :: Int] ]
    it "no code point in the block ever yields a typed character, at 2000 cases" $
      withMaxSuccess 2000 $ forAll (choose (0xE000, 0xF8FF)) $ \c ->
        forAll (choose (1, 16)) $ \m ->
          not (or [True | EKey (KChar _) _ _ <- parseAll defaultLimits (BC.pack ("\ESC[" ++ show (c :: Int) ++ ";" ++ show (m :: Int) ++ "u"))])

  describe "frame sizes are bounded" $ do
    it "mkFrame clamps both directions and tolerates negatives" $ do
      (frameCols (blankFrame plain maxBound maxBound), frameHeight (blankFrame plain maxBound maxBound)) `shouldBe` (maxDimension, maxDimension)
      (frameCols (blankFrame plain (-5) (-1)), frameHeight (blankFrame plain (-5) (-1))) `shouldBe` (0, 0)
    it "parseDimension accepts only plain positive decimals and never overflows" $ do
      map parseDimension ["80", "1", "99999", "0", "", "-5", "+80", " 80", "80 ", "8e1", "123456", "18446744073709551617", "٨٠"]
        `shouldBe` [Just 80, Just 1, Just maxDimension, Nothing, Nothing, Nothing, Nothing, Nothing, Nothing, Nothing, Nothing, Nothing, Nothing]
    it "parseDimension is always within range, for arbitrary text, at 5000 cases" $
      withMaxSuccess 5000 $ forAll (oneof [arbitrary, listOf (elements ("0123456789-+ e" :: String))]) $ \s ->
        case parseDimension s of
          Nothing -> property True
          Just n -> counterexample s (n >= 1 && n <= maxDimension && all isDigit s)
    it "presenting the largest permitted frame finishes promptly" $ do
      r <- timeout 30000000 (evaluate (BS.length (fst (present initialPresenter (blankFrame plain maxBound maxBound) Nothing))))
      r `shouldSatisfy` (> Just 0)

  describe "the cursor can never produce a malformed sequence" $ do
    let f = blankFrame plain 4 2
        out cur = fst (present initialPresenter f cur)
    it "an out-of-range cursor is clamped into the frame" $ do
      out (Just (-5, 3)) `shouldSatisfy` ("\ESC[1;4H" `BS.isInfixOf`)
      out (Just (500, 900)) `shouldSatisfy` ("\ESC[2;4H" `BS.isInfixOf`)
      out (Just (minBound, maxBound)) `shouldSatisfy` ("\ESC[1;4H" `BS.isInfixOf`)
    it "for ANY cursor the output equals the output for the clamped cursor, at 3000 cases" $
      withMaxSuccess 3000 $ \(r, c) ->
        out (Just (r, c)) === out (Just (max 0 (min 1 r), max 0 (min 3 c)))
    it "an empty frame has nowhere to put a cursor, so it is hidden" $ do
      let e = blankFrame plain 0 0
      fst (present initialPresenter e (Just (3, 3))) `shouldBe` fst (present initialPresenter e Nothing)

  describe "theme aliases" $ do
    let entry n v = Entry (name n) v Specified ""
    it "the canon has no dangling or cyclic alias" $ aliasProblems canonical `shouldBe` []
    it "a dangling alias is reported and renders empty, without diverging" $ do
      let es = [entry ["color", "a"] (VRef (name ["color", "missing"]))]
      aliasProblems es `shouldSatisfy` any ("dangling alias" `isInfixOf`)
      themeFile Dark es `shouldSatisfy` ("\"\"" `isInfixOf`)
    it "a cycle (direct, mutual, or through a long chain) is reported and the output is still produced" $ do
      let ring n = [entry ["color", show i] (VRef (name ["color", show ((i + 1) `mod` n)])) | i <- [0 .. n - 1 :: Int]]
      sequence_ [ do aliasProblems (ring n) `shouldSatisfy` any ("alias cycle" `isInfixOf`)
                     r <- timeout 5000000 (evaluate (length (themeFile Dark (ring n))))
                     r `shouldSatisfy` (> Just 0)
                | n <- [1, 2, 3, 500] ]

  describe "the HTML template" $ do
    let marker = "<!--@colours-->"
        withLine l = unlines ("<main>" : l : "</main>" : [m | m <- markerNames, m /= marker])
    it "the real template is sound, and the whole build input has no problems" $ do
      marker `shouldSatisfy` (`elem` markerNames)
      t <- readFile "examples/website/index.template.html"
      templateProblems t `shouldBe` []
      problems t `shouldBe` []
    it "a CRLF template renders exactly like an LF one, and nothing is left unexpanded" $ do
      t <- readFile "examples/website/index.template.html"
      let crlf = concatMap (\c -> if c == '\n' then "\r\n" else [c]) t
      fragments crlf `shouldBe` fragments t
      fragments crlf `shouldSatisfy` (not . ("<!--@" `isInfixOf`))
      fragments crlf `shouldSatisfy` (not . ('\r' `elem`))
    it "a marker with surrounding whitespace is still expanded" $ do
      fragments (withLine ("   " ++ marker ++ "  \t")) `shouldSatisfy` (not . (marker `isInfixOf`))
    it "a missing, duplicated, misspelt or inline marker is a reported problem" $ do
      templateProblems (unlines (drop 1 markerNames)) `shouldSatisfy` any ("missing" `isInfixOf`)
      templateProblems (unlines (marker : markerNames)) `shouldSatisfy` any ("more than once" `isInfixOf`)
      templateProblems (unlines ("<!--@colors-->" : markerNames)) `shouldSatisfy` any ("unknown" `isInfixOf`)
      templateProblems (unlines (("<p>" ++ marker) : markerNames)) `shouldSatisfy` any ("not alone" `isInfixOf`)

  describe "withTheme resets the palette on every exit path" $ do
    let caps = Caps TrueColour False True
        run body = do
          ref <- newIORef []
          r <- try (withTheme (\s -> modifyIORef ref (s :)) caps dark body)
          written <- reverse <$> readIORef ref
          pure (r, written)
    it "on a normal return" $ do
      (r, w) <- run (pure (42 :: Int))
      (r :: Either IOException Int) `shouldBe` Right 42
      w `shouldBe` [enter caps dark, leave caps]
    it "when the body throws" $ do
      (r, w) <- run (throwIO (userError "boom") :: IO ())
      r `shouldBe` Left (userError "boom")
      w `shouldBe` [enter caps dark, leave caps]
    it "when the process is told to stop (an asynchronous exit unwinds through it)" $ do
      ref <- newIORef []
      r <- try (withTheme (\s -> modifyIORef ref (s :)) caps dark (throwIO (ExitFailure 143) :: IO ()))
      r `shouldBe` Left (ExitFailure 143)
      reverse <$> readIORef ref `shouldReturn` [enter caps dark, leave caps]
    it "a terminal that has gone away cannot replace the real exception" $ do
      calls <- newIORef (0 :: Int)
      let write _ = do
            n <- readIORef calls
            modifyIORef calls (+ 1)
            when (n >= 1) (ioError (userError "EIO"))
      r <- try (withTheme write caps dark (throwIO (ExitFailure 1) :: IO ()))
      r `shouldBe` Left (ExitFailure 1)
    it "writes nothing when colour is off" $ do
      ref <- newIORef []
      withTheme (\s -> modifyIORef ref (s :)) (Caps NoColour False True) dark (pure ())
      readIORef ref `shouldReturn` ([] :: [String])
