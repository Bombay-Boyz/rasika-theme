{-# LANGUAGE OverloadedStrings #-}
-- | Regression tests for the hardening items of the consolidated audit. Each was written to FAIL on the code as it
-- was and pass on the fix: terminal-cell safety, synchronized-output cleanup, JSON escaping, the background-reply
-- grammar, colour ranges, the input-flush contract, the palette-reset contract and the website's local assets.
module HardeningSpec (hardeningSpec) where

import Control.Monad (filterM)
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as BC
import Data.Char (chr, generalCategory, GeneralCategory (Surrogate), isControl, isHexDigit)
import Data.List (isPrefixOf, isSuffixOf, nub, stripPrefix, tails)
import Data.Maybe (isJust, isNothing)
import Numeric (readHex)
import System.Directory (doesFileExist, withCurrentDirectory)
import System.FilePath (isAbsolute, takeDirectory, (</>))
import Test.Hspec
import Test.QuickCheck
import Rasika.Adapter.Json (domainFiles)
import Rasika.Core.Colour (Rgb (..))
import Rasika.Core.Mark (asset, installedAsset)
import Rasika.Core.Token (Entry (..), Name (..), Provenance (..), Val (..))
import Rasika.Terminal (detect, leave)
import Rasika.Terminal.Attr
import Rasika.Terminal.Diff (Op (..), encode)
import Rasika.Terminal.Frame (cluster, controlGlyph, cwidth, mkCell, mkFrame)
import Rasika.Terminal.Input
import Rasika.Terminal.Present (initialPresenter, present)
import Rasika.Terminal.Scheme (parseBackgroundReply)
import Rasika.Terminal.Session

hardeningSpec :: Spec
hardeningSpec = describe "hardening (consolidated audit)" $ do
  cellSafety
  syncOutput
  jsonEscaping
  backgroundReply
  colourRanges
  flushContract
  paletteContract
  localAssets

-- ---------------------------------------------------------------- RT-01
controls :: [Char]
controls = ['\0' .. '\x1f'] ++ ['\x7f' .. '\x9f']

cellSafety :: Spec
cellSafety = describe "terminal cells carry text, never instructions (RT-01)" $ do
  it "every C0, DEL and C1 control character is refused, alone or inside a cluster" $ do
    [c | c <- controls, isJust (mkCell [c] 1 plain)] `shouldBe` []
    [c | c <- controls, isJust (mkCell ['a', c, 'b'] 1 plain)] `shouldBe` []
  it "an escape sequence cannot be smuggled in as a cell" $
    map (\s -> isNothing (mkCell s 1 plain)) ["\ESC[2J", "\ESC]0;title\a", "x\ESC", "\r", "\n", "\t", "\DEL", "\x9b" <> "2J"]
      `shouldBe` replicate 8 True
  it "ordinary text, wide characters, combining marks and joined emoji still work" $
    [fmap (\c -> (cluster c, cwidth c)) (mkCell s w plain)
    | (s, w) <- [("a", 1), (" ", 1), ("\233", 1), ("e\769", 1), ("\28450", 2), ("\128105\8205\128105", 2)]]
      `shouldBe` [Just ("a", 1), Just (" ", 1), Just ("\233", 1), Just ("e\769", 1), Just ("\28450", 2), Just ("\128105\8205\128105", 2)]
  it "accepted iff non-empty and free of control characters (property)" $
    forAll (listOf (frequency [(1, elements controls), (6, choose ('\32', '\126')), (2, choose ('\160', '\2000'))])) $ \s ->
      isJust (mkCell s 1 plain) === (not (null s) && not (any isControl s))

  describe "controlGlyph: the visible stand-in a caller uses instead of a control (decision A2)" $ do
    it "maps every control to a glyph that is not a control, which mkCell then accepts" $
      [c | c <- controls, isControl (controlGlyph c) || isNothing (mkCell [controlGlyph c] 1 plain)] `shouldBe` []
    it "uses the control pictures for C0 and DEL, and U+FFFD for C1" $ do
      map controlGlyph "\0\t\n\ESC\US\DEL" `shouldBe` "\x2400\x2409\x240A\x241B\x241F\x2421"
      map controlGlyph ['\x80', '\x85', '\x9B', '\x9F'] `shouldBe` replicate 4 '\xFFFD'
    it "keeps C0 and DEL distinguishable from each other (33 distinct glyphs)" $
      length (nub (map controlGlyph (['\0' .. '\x1f'] ++ ['\x7f']))) `shouldBe` 33
    it "leaves every other character alone (property)" $
      forAll (arbitrary `suchThat` (not . isControl)) $ \c -> controlGlyph c === c
    it "end to end: a hostile string, mapped and encoded, puts no escape or control byte on the wire (property)" $
      forAll (listOf (frequency [(3, elements controls), (3, choose ('a', 'z')), (1, arbitrary)])) $ \s ->
        let cells = [c | ch <- s, Just c <- [mkCell [controlGlyph ch] 1 plain]]
            wire = fst (encode plain [Put cells])
        in length cells === length s .&&. counterexample wire (not (any isControl wire))

-- ---------------------------------------------------------------- RT-03
-- | The last synchronized-output toggle in a stream: @Just True@ = begun (2026h), @Just False@ = ended (2026l).
lastSync :: ByteString -> Maybe Bool
lastSync = go Nothing
  where
    go acc s = case BS.breakSubstring "\ESC[?2026" s of
      (_, rest) | BS.null rest -> acc
                | otherwise -> case BC.uncons (BS.drop 7 rest) of      -- ESC [ ? 2 0 2 6 is seven bytes
                    Just ('h', more) -> go (Just True) more
                    Just ('l', more) -> go (Just False) more
                    _ -> go acc (BS.drop 7 rest)

syncOutput :: Spec
syncOutput = describe "synchronized output never outlives the session (RT-03)" $ do
  let modesList = [Modes a b c d e | a <- bs, b <- bs, c <- bs, d <- bs, e <- bs] where bs = [False, True]
      f = mkFrame plain 8 3 []
      (frameBytes, _) = present initialPresenter f Nothing
  it "leaveBytes begins by ending synchronized output, for every combination of modes" $
    [m | m <- modesList, not ("\ESC[?2026l" `BS.isPrefixOf` leaveBytes m)] `shouldBe` []
  it "a presented frame cut off at ANY byte, followed by the leave bytes, ends outside synchronized output" $
    [k | k <- [0 .. BS.length frameBytes], lastSync (BS.take k frameBytes <> leaveBytes defaultModes) == Just True] `shouldBe` []
  it "the test is not vacuous: a cut-off frame without the leave bytes can be stuck inside it" $
    [k | k <- [0 .. BS.length frameBytes], lastSync (BS.take k frameBytes) == Just True] `shouldSatisfy` (not . null)

-- ---------------------------------------------------------------- RT-04
-- | Decode a JSON string body (after the opening quote): the decoded text and what follows the closing quote.
decodeJson :: String -> Maybe (String, String)
decodeJson = go []
  where
    go acc s = case s of
      '"' : rest -> Just (reverse acc, rest)
      '\\' : e : rest -> case e of
        '"' -> go ('"' : acc) rest; '\\' -> go ('\\' : acc) rest; '/' -> go ('/' : acc) rest
        'n' -> go ('\n' : acc) rest; 'r' -> go ('\r' : acc) rest; 't' -> go ('\t' : acc) rest
        'b' -> go ('\b' : acc) rest; 'f' -> go ('\f' : acc) rest
        'u' -> case splitAt 4 rest of
          (h, more) | length h == 4, all isHexDigit h, [(v, "")] <- readHex h -> go (chr v : acc) more
          _ -> Nothing
        _ -> Nothing
      c : rest | c >= ' ' -> go (c : acc) rest     -- RFC 8259: an unescaped control character is invalid
      _ -> Nothing

-- | The value stored under @key@ in the rendered one-entry file.
valueOf :: String -> String -> Maybe String
valueOf key doc = case [r | t <- tails doc, Just r <- [stripPrefix ("\"" ++ key ++ "\": \"") t]] of
  r : _ -> fst <$> decodeJson r
  [] -> Nothing

entryFile :: String -> String
entryFile note = case domainFiles [Entry (Name ["color", "probe"]) (VText note) Specified note] of
  [(_, doc)] -> doc
  _ -> ""     -- never: one entry makes one file; an empty document fails every assertion below

jsonEscaping :: Spec
jsonEscaping = describe "JSON strings are escaped, never altered (RT-04)" $ do
  let nonSurrogate = arbitrary `suchThat` ((/= Surrogate) . generalCategory)
      text = listOf (frequency [(4, elements (controls ++ "\"\\/")), (4, nonSurrogate), (2, choose ('a', 'z'))])
  it "every control character round-trips exactly" $
    [c | c <- controls, valueOf "$description" (entryFile ['x', c, 'y']) /= Just ['x', c, 'y']] `shouldBe` []
  it "uses the short escapes where JSON has them, and \\u00XX for the rest" $ do
    let doc = entryFile "\n\r\t\b\f\SOH\US\DEL"
    ("\"$description\": \"\\n\\r\\t\\b\\f\\u0001\\u001f\\u007f\"" `isInfixOfS` doc) `shouldBe` True
  it "the output contains no raw control character inside any string (property)" $
    forAll text $ \s -> not (any isControl (stringBodies (entryFile s)))
  it "decoding the output returns the input: description (omitted when empty) and value (property)" $
    forAll text $ \s -> (valueOf "$description" (entryFile s), valueOf "$value" (entryFile s)) === (if null s then Nothing else Just s, Just s)
  where
    isInfixOfS needle hay = any (needle `isPrefixOf`) (tails hay)
    -- everything between quotes, ignoring the structural newlines the renderer itself emits between entries
    stringBodies doc = concat [b | (b, _) <- strings doc]
    strings doc = case dropWhile (/= '"') doc of
      [] -> []
      _ : rest -> case decodeRaw rest of
        Just (b, more) -> (b, ()) : strings more
        Nothing -> []
    decodeRaw = go []
      where go acc s = case s of
              '"' : r -> Just (reverse acc, r)
              '\\' : e : r -> go (e : '\\' : acc) r
              c : r -> go (c : acc) r
              [] -> Nothing

-- ---------------------------------------------------------------- RT-07
backgroundReply :: Spec
backgroundReply = describe "the OSC 11 reply grammar is exact (RT-07)" $ do
  it "rejects trailing text, extra, missing or empty components, and over-long components" $
    [s | s <- [ "rgb:ff/ff/ffjunk", "rgb:ff/ff/fg", "rgb:ff/ff/ff/ee", "rgb:ff/ff/ff;rm", "rgb:ff/ff/ff ", "rgb:/ff/ff", "rgb:ff//ff"
              , "rgb:ff/ff/", "rgb:ff/ff", "rgb:ff ff ff", "rgb:fffff/0/0", "rgb:0/00000/0", "rgb:0/0/0/", "rgba:1/2/3"
              , "\ESC]11;rgb:ff/ff/ff\ESC\\garbage", "\ESC]11;rgb:ff/ff/ff\a\a", "\ESC]11;rgb:ff/ff/ff\ESC\\\ESC\\"
              , "xrgb:1/2/3", "rgb:1/2/3\ESC", "\ESC]10;rgb:1/2/3\a" ]
      , isJust (parseBackgroundReply s)] `shouldBe` []
  it "still accepts every supported form: 1-4 digits per component, with or without the OSC framing" $
    map parseBackgroundReply
      [ "rgb:17/11/1f", "rgb:1717/1111/1f1f", "rgb:f/0/8", "rgb:f/ff/fff", "\ESC]11;rgb:17/11/1f\ESC\\", "\ESC]11;rgb:17/11/1f\a", "rgb:17/11/1f\a", "rgb:17/11/1f\ESC\\" ]
      `shouldBe` [Just (Rgb 23 17 31), Just (Rgb 23 17 31), Just (Rgb 255 0 136), Just (Rgb 255 255 255), Just (Rgb 23 17 31), Just (Rgb 23 17 31), Just (Rgb 23 17 31), Just (Rgb 23 17 31)]
  it "a valid reply followed by any junk character is rejected (property)" $
    forAll ((,,) <$> hexN <*> hexN <*> hexN) $ \(r, g, b) ->
      forAll (elements "jkxyz;!/ \t:#") $ \junk ->
        isJust (parseBackgroundReply ("rgb:" ++ r ++ "/" ++ g ++ "/" ++ b)) && isNothing (parseBackgroundReply ("rgb:" ++ r ++ "/" ++ g ++ "/" ++ b ++ [junk]))
  where hexN = do n <- choose (1, 4); vectorOf n (elements "0123456789abcdefABCDEF")

-- ---------------------------------------------------------------- RT-08
colourRanges :: Spec
colourRanges = describe "colour indices are validated where they are encoded (RT-08)" $ do
  let fgOf c = sgr [SetFg c]
      bgOf c = sgr [SetBg c]
  it "in-range colours encode exactly as before" $ do
    [fgOf (Ansi n) | n <- [0, 7, 8, 15]] `shouldBe` ["\ESC[30m", "\ESC[37m", "\ESC[90m", "\ESC[97m"]
    [bgOf (Ansi n) | n <- [0, 7, 8, 15]] `shouldBe` ["\ESC[40m", "\ESC[47m", "\ESC[100m", "\ESC[107m"]
    [fgOf (Cube n) | n <- [16, 231, 255]] `shouldBe` ["\ESC[38;5;16m", "\ESC[38;5;231m", "\ESC[38;5;255m"]
    fgOf (Direct (Rgb 1 2 3)) `shouldBe` "\ESC[38;2;1;2;3m"
  it "out-of-range indices encode as the default colour, at both ends of each range" $ do
    [fgOf (Ansi n) | n <- [-1, 16, 99, minBound, maxBound]] `shouldBe` replicate 5 (fgOf Default)
    [bgOf (Cube n) | n <- [-5, 0, 15, 256, 300, minBound, maxBound]] `shouldBe` replicate 7 (bgOf Default)
  it "no integer, however wild, ever yields a negative or oversized SGR parameter (property)" $
    forAll (oneof [arbitrary, choose (-300, 400)]) $ \n -> forAll (elements [Ansi n, Cube n]) $ \c ->
      let out = fgOf c ++ bgOf c
          nums = map read (words (map (\ch -> if ch `elem` ("\ESC[;m" :: String) then ' ' else ch) out)) :: [Int]
      in counterexample out ('-' `notElem` out && all (\v -> v >= 0 && v <= 255) nums)

-- ---------------------------------------------------------------- RT-10
press :: Key -> Event
press k = EKey k noMods Press

flushContract :: Spec
flushContract = describe "what an incomplete buffer becomes when the escape timeout expires (RT-10)" $ do
  let flushed bs = let (es, p) = feed (parser defaultLimits) bs in es ++ fst (flush p)
  it "a lone ESC is Escape" $ flushed "\ESC" `shouldBe` [press KEscape]
  it "ESC and one printable ASCII byte is that key with Alt, including a lone introducer" $
    map flushed ["\ESC[", "\ESCO", "\ESC]"] `shouldBe` [[EKey (KChar c) noMods {alt = True} Press] | c <- "[O]"]
  it "an unfinished CSI, OSC or mouse report is EUnknown with the ORIGINAL bytes" $
    map flushed ["\ESC[1;", "\ESC[<0;5", "\ESC]0;ti", "\ESC]11;rgb:1/2"]
      `shouldBe` [[EUnknown "\ESC[1;"], [EUnknown "\ESC[<0;5"], [EUnknown "\ESC]0;ti"], [EUnknown "\ESC]11;rgb:1/2"]]
  it "a cut-off UTF-8 sequence is U+FFFD" $
    map flushed ["\xE6", "\xE6\x97", "\xF0\x9F\x91"] `shouldBe` replicate 3 [press (KChar '\xFFFD')]
  it "nothing is pending afterwards, and a paste is never flushed" $ do
    pendingBytes (snd (flush (snd (feed (parser defaultLimits) "\ESC[1;")))) `shouldBe` 0
    fst (flush (snd (feed (parser defaultLimits) "\ESC[200~abc"))) `shouldBe` []

-- ---------------------------------------------------------------- RT-06
paletteContract :: Spec
paletteContract = describe "leaving the palette is a documented RESET, not a restore (RT-06)" $ do
  it "resets the palette, foreground, background and cursor colour to the terminal's defaults, and only that" $
    leave (detect [("COLORTERM", "truecolor")]) `shouldBe` "\ESC]104\ESC\\\ESC]110\ESC\\\ESC]111\ESC\\\ESC]112\ESC\\"
  it "writes nothing when colour is off" $ leave (detect [("NO_COLOR", "1")]) `shouldBe` ""

-- ---------------------------------------------------------------- RT-05 / RT-14
-- | Every @src=\"..\"@, @href=\"..\"@ and @url(..)@ value in a document.
references :: String -> [String]
references doc = [v | t <- tails doc, v <- attr "src=\"" t ++ attr "href=\"" t ++ cssUrl t]
  where
    attr key t = [takeWhile (/= '"') r | Just r <- [stripPrefix key t]]
    cssUrl t = [filter (`notElem` ("'\"" :: String)) (takeWhile (/= ')') r) | Just r <- [stripPrefix "url(" t]]

-- | A reference that must exist on disk next to the document: not a URL, a fragment or inline data.
isLocal :: String -> Bool
isLocal r = not (null r) && not (any (`isPrefixOf` r) ["http:", "https:", "//", "#", "data:", "mailto:", "var("])

localAssets :: Spec
localAssets = describe "everything the gallery loads from disk is in the package (RT-05, RT-14)" $ do
  let missingIn doc = do
        t <- readFile doc
        let refs = [takeWhile (`notElem` ("?#" :: String)) r | r <- references t, isLocal r]
        filterM (fmap not . doesFileExist . (takeDirectory doc </>)) refs
  it "every local file the gallery template and the generated page reference exists, relative to the page" $ do
    a <- missingIn "examples/website/index.template.html"
    b <- missingIn "examples/website/index.html"
    (a, b) `shouldBe` ([], [])
  it "every url() in the shipped stylesheets resolves, relative to the stylesheet" $ do
    ms <- mapM missingIn ["css/rasika.css", "css/dark.css", "css/light.css"]
    concat ms `shouldBe` []
  it "the mark asset path names a file that ships in the package" $
    doesFileExist asset `shouldReturn` True
  it "the installed-resource lookup finds the mark from any working directory, with the same bytes" $ do
    p <- installedAsset
    isAbsolute p `shouldBe` True
    here <- BS.readFile asset
    there <- withCurrentDirectory "/" (BS.readFile p)
    there `shouldBe` here
  it "the page does reference the mark (so the checks above are not vacuous)" $ do
    t <- readFile "examples/website/index.template.html"
    any (asset `isSuffixOf`) (references t) `shouldBe` True
