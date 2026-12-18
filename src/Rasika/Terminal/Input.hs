{-# LANGUAGE OverloadedStrings #-}
-- | Terminal input as a PURE, INCREMENTAL state machine: bytes in, Rasika-owned 'Event's out. No terminal
-- library, no IO, no clock. The editor reads bytes however it likes, calls 'feed', and calls 'flush' when its
-- escape timeout expires (the one place time enters, and it enters as a function call).
--
-- Protocols understood: UTF-8 text; C0 controls; xterm and VT100 cursor, editing and function keys with
-- modifiers; the kitty keyboard protocol and fixterms (@CSI code ; mods : event u@, enabled by Rasika, which
-- removes the Esc/Alt and Tab/Ctrl-I ambiguities); SGR mouse; bracketed paste; focus events; and the REPLIES to
-- Rasika's own probes (cursor position, OSC colour queries, primary device attributes), so capability probing
-- is a parser concern and not a second ad hoc parser.
--
-- Laws (property-tested, see test/Spec.hs):
--
-- > parseAll lim (encodeEvent e) == [e]                          for every canonical event e
-- > events (feed in chunks c1..cn) == events (feed in c1<>..<>cn)  for ANY chunking, ANY bytes
-- > pendingBytes p <= a bound that depends only on 'Limits'      (hostile input cannot grow the state)
--
-- (The round-trip law found one real ambiguity while it was being written: modified F3 as @CSI 1;m R@ collides
-- with a cursor report, so the canonical form is @CSI 13;m ~@, which kitty also recommends.)
--
-- Hostile or broken input is contained, never interpreted: an over-long CSI or OSC is reported once as
-- 'EUnknown' and the REST of that sequence is discarded up to its terminator (so a long run of digits can never
-- leak out as typed characters); an unterminated bracketed paste is abandoned by 'abortPaste' (the reader calls
-- it after a long idle period) so a lost terminator cannot freeze the keyboard; and kitty private-use key codes
-- (keypad, media and lock keys) are 'EUnknown', never typed text. 'EPaste' payloads are raw bytes: a pasted
-- @ESC[201~@ ends the paste early (inherent to the protocol), so an editor must treat the payload as untrusted
-- text and strip control characters before inserting it.
--
-- Ambiguities that remain in legacy (non-kitty) input, resolved and documented: @CSI 1;m R@ is read as a cursor
-- report, never as modified F3; @ESC ESC@ is Escape followed by whatever comes next; @Alt+[@, @Alt+O@ and
-- @Alt+]@ cannot be distinguished from sequence introducers (they arrive correctly under the kitty protocol).
-- Modifiers hyper, meta, caps-lock and num-lock are not modelled.
module Rasika.Terminal.Input
  ( Event (..), Key (..), Mods (..), noMods, Phase (..), MouseKind (..), MouseButton (..)
  , Limits (..), defaultLimits, Parser, parser, feed, flush, parseAll, pendingBytes, awaitingTimeout
  , isPasting, abortPaste
  ) where

import Data.Bits (shiftL, (.&.), (.|.))
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as BC
import Data.Char (chr)
import Data.Maybe (isNothing)
import Data.Word (Word8)

-- | A key, independent of the modifiers held (see 'Mods'). @KChar@ is a typed character; @KF n@ is function key n.
data Key
  = KChar Char | KEnter | KTab | KBackspace | KEscape | KUp | KDown | KLeft | KRight | KHome | KEnd
  | KInsert | KDelete | KPageUp | KPageDown | KF Int
  deriving (Eq, Ord, Show)

-- | The modifier keys held with a key or mouse event.
data Mods = Mods
  { shift :: Bool
  , alt :: Bool
  , ctrl :: Bool
  , super :: Bool
  } deriving (Eq, Ord, Show)

-- | No modifier held.
noMods :: Mods
noMods = Mods False False False False

-- | Under the session's kitty keyboard flags (1 and 2) a terminal that supports them reports EVERY key as a 'Press',
-- then a 'Release', with a 'Repeat' for each auto-repeat while it is held; any other terminal reports 'Press' only. A
-- text editor handles 'Press' and 'Repeat' and ignores 'Release', or it acts on every keystroke twice
-- (@docs/robustness.md@).
data Phase = Press | Repeat | Release deriving (Eq, Ord, Show, Enum, Bounded)

-- | What the mouse did.
data MouseKind = MPress | MRelease | MDrag | MMove deriving (Eq, Ord, Show, Enum, Bounded)

-- | Which button, or which wheel direction, an event is for. @BNone@ is motion with no button held.
data MouseButton = BLeft | BMiddle | BRight | BNone | BWheelUp | BWheelDown | BWheelLeft | BWheelRight
  deriving (Eq, Ord, Show, Enum, Bounded)

-- | Coordinates are 0-based, like 'Rasika.Terminal.Frame'. Under the kitty protocol a typed character with no
-- modifiers is @KChar c@ as typed; with modifiers it is the key's unshifted identity plus the 'Mods'.
data Event
  = EKey Key Mods Phase
  | EMouse MouseKind MouseButton Mods Int Int      -- ^ column, row
  | EPaste ByteString                              -- ^ raw bytes; several events concatenate when a paste exceeds 'maxPaste'
  | EFocus Bool
  | ECursor Int Int                                -- ^ row, column of a cursor position report
  | EOsc Int ByteString                            -- ^ a reply such as OSC 11 (feed the payload to Scheme.parseBackgroundReply)
  | EDeviceAttrs [Int]
  | EUnknown ByteString                            -- ^ a well-delimited sequence this parser does not understand
  deriving (Eq, Show)

-- | Every buffer the parser can hold is bounded by these.
--
-- Valid range: every field is a byte count @>= 1@. 'parser' normalises, it never fails: a value below 1 behaves as 1,
-- so the parser stays total, terminating and bounded for any record a caller builds.
data Limits = Limits { maxSequence :: Int, maxOsc :: Int, maxPaste :: Int } deriving (Eq, Show)

-- | The limits the parser actually enforces: each field raised to at least 1.
normaliseLimits :: Limits -> Limits
normaliseLimits (Limits a b c) = Limits (max 1 a) (max 1 b) (max 1 c)

-- | 256 bytes for an escape sequence, 4,096 for an OSC string and 4 MiB for a bracketed paste. Generous for real
-- terminals, small enough that hostile input cannot grow the parser's memory without bound.
defaultLimits :: Limits
defaultLimits = Limits 256 4096 (4 * 1024 * 1024)

-- | Reversed payload chunks, their total length, and the few trailing bytes that might still become the terminator.
data PasteState = PasteState [ByteString] Int ByteString

-- | Which kind of over-long sequence is being discarded.
data Tail = CsiTail | OscTail

data Mode = Normal | Paste PasteState | Discard Tail

-- | The state of the input parser between reads: feed it bytes with 'feed'; it keeps whatever is not yet an event.
data Parser = Parser
  { limits :: Limits        -- ^ the (normalised) limits it enforces
  , mode :: Mode            -- ^ ordinary input, inside a paste, or discarding an over-long sequence
  , pending :: ByteString   -- ^ bytes seen but not yet an event
  }

-- | A parser in its initial state with the given limits (each raised to at least 1).
parser :: Limits -> Parser
parser lim = Parser (normaliseLimits lim) Normal BS.empty

-- | Bytes buffered but not yet an event (an incomplete sequence, or the tail of a paste).
pendingBytes :: Parser -> Int
pendingBytes p = BS.length (pending p) + case mode p of
  Normal -> 0
  Paste (PasteState _ n c) -> n + BS.length c
  Discard _ -> 0

-- | Is an escape timeout meaningful right now? True when an incomplete sequence is buffered, or the tail of an
-- over-long one is being discarded (the timeout then ends the discard). False inside a paste, which has its own
-- much longer timeout ('isPasting' / 'abortPaste'). The reader waits with a timeout exactly when this is True,
-- and calls 'flush' on expiry.
awaitingTimeout :: Parser -> Bool
awaitingTimeout p = case mode p of Normal -> not (BS.null (pending p)); Paste _ -> False; Discard _ -> True

-- | Is a bracketed paste open (its terminator not yet seen)?
isPasting :: Parser -> Bool
isPasting p = case mode p of Paste _ -> True; _ -> False

-- | Abandon an open paste whose terminator never arrived: emit what has accumulated as one 'EPaste' and return to
-- normal mode. The reader calls this after a long idle period, so a lost terminator cannot leave the keyboard
-- swallowed forever. Does nothing outside a paste.
abortPaste :: Parser -> ([Event], Parser)
abortPaste p = case mode p of
  Paste (PasteState acc _ held') -> ([EPaste (BS.concat (reverse acc) <> held')], parser (limits p))
  _ -> ([], p)

-- | 'Cut' reports an over-long sequence and says which kind of tail to discard from the remaining bytes.
data Result = Emit Event ByteString | Cut Event Tail ByteString | Begin ByteString | Wait

pasteEnd :: ByteString
pasteEnd = "\ESC[201~"

-- | One event stream from the whole input, as if the escape timeout expired at the end.
parseAll :: Limits -> ByteString -> [Event]
parseAll lim bs = let (es, p) = feed (parser lim) bs in es ++ fst (flush p)

-- | Feed bytes read from the terminal: the events they complete, and the parser to feed next. Total: any bytes are
-- accepted, and an incomplete sequence is kept until more arrive (or 'flush' says the escape timeout expired).
feed :: Parser -> ByteString -> ([Event], Parser)
feed p new = case mode p of
  Normal -> normal (limits p) (pending p <> new)
  Paste ps -> inPaste (limits p) ps new
  Discard t -> discard (limits p) t (pending p <> new)

normal :: Limits -> ByteString -> ([Event], Parser)
normal lim = go []
  where
    go evs s
      | BS.null s = (reverse evs, parser lim)
      | otherwise = case parseOne lim s of
          Wait -> (reverse evs, (parser lim) {pending = s})
          Emit e rest -> go (e : evs) rest
          Cut e t rest -> let (more, p') = discard lim t rest in (reverse (e : evs) ++ more, p')
          Begin rest -> let (more, p') = inPaste lim (PasteState [] 0 BS.empty) rest in (reverse evs ++ more, p')

-- | Throw away the rest of an over-long sequence, then carry on in normal mode. A CSI tail is the parameter and
-- intermediate bytes plus its final byte; an OSC tail runs to BEL or ST. Only the bytes decide where it ends, so
-- chunking cannot change the result; a split ST keeps its ESC in 'pending'.
discard :: Limits -> Tail -> ByteString -> ([Event], Parser)
discard lim t s = case t of
  CsiTail ->
    let rest = BS.dropWhile (\b -> b >= 0x20 && b <= 0x3F) s
    in case BS.uncons rest of
         Nothing -> ([], (parser lim) {mode = Discard CsiTail})
         Just (f, r) | f >= 0x40 && f <= 0x7E -> normal lim r
                     | otherwise -> normal lim rest
  OscTail ->
    let after = BS.dropWhile (\b -> b /= 0x07 && b /= 0x1B) s
    in case BS.uncons after of
         Nothing -> ([], (parser lim) {mode = Discard OscTail})
         Just (0x07, r) -> normal lim r
         Just (_, r) -> case BS.uncons r of
           Nothing -> ([], (parser lim) {mode = Discard OscTail, pending = after})
           Just (0x5C, r') -> normal lim r'
           Just _ -> normal lim after

-- | Accumulate a paste as a reversed chunk list (no quadratic copying), emitting 'maxPaste'-sized events whenever
-- that much has arrived. The final remainder (possibly empty) is emitted at the terminator. The emitted sequence
-- depends only on the payload, never on how it was split into reads.
inPaste :: Limits -> PasteState -> ByteString -> ([Event], Parser)
inPaste lim (PasteState acc n held') new = case BS.breakSubstring pasteEnd s of
  (before, after)
    | not (BS.null after) ->
        let (full, rest) = drain lim (before : acc) (n + BS.length before)
            (more, p') = normal lim (BS.drop (BS.length pasteEnd) after)
        in (map EPaste full ++ [EPaste (BS.concat (reverse rest))] ++ more, p')
    | otherwise ->
        let k = overlap s
            (body, tl) = BS.splitAt (BS.length s - k) s
            (full, rest) = drain lim (body : acc) (n + BS.length body)
        in (map EPaste full, (parser lim) {mode = Paste (PasteState rest (sum (map BS.length rest)) tl)})
  where s = held' <> new

-- | Longest suffix of the buffer that could still become the paste terminator.
overlap :: ByteString -> Int
overlap s = maximum (0 : [k | k <- [1 .. BS.length pasteEnd - 1], BS.take k pasteEnd `BS.isSuffixOf` s])

-- | Cut full 'maxPaste' chunks off the front of the accumulated payload.
drain :: Limits -> [ByteString] -> Int -> ([ByteString], [ByteString])
drain lim acc n
  | n < cap = ([], acc)
  | otherwise = let (c, r) = BS.splitAt cap (BS.concat (reverse acc))
                    (more, rest) = drain lim [r] (BS.length r)
                in (c : more, rest)
  where cap = max 1 (maxPaste lim)

-- | The escape timeout expired: what an INCOMPLETE buffer means, case by case (each case is tested):
--
-- > ESC                          Escape
-- > ESC then one printable ASCII  that key with Alt; this includes a lone introducer (ESC [, ESC O, ESC ] are Alt+[, Alt+O, Alt+])
-- > a cut-off UTF-8 sequence      U+FFFD
-- > any other incomplete protocol (a CSI or OSC with parameters or payload, …)  EUnknown carrying the original bytes
--
-- Mid-paste there is nothing to flush (see 'abortPaste'); a discard in progress simply ends.
flush :: Parser -> ([Event], Parser)
flush p = case (mode p, BS.unpack (pending p)) of
  (Paste _, _) -> ([], p)
  (Discard _, _) -> ([], parser (limits p))
  (Normal, []) -> ([], p)
  (Normal, [0x1B]) -> ([key KEscape noMods], parser (limits p))
  (Normal, [0x1B, b]) | b >= 0x20 && b < 0x7F -> ([key (KChar (chr (fromIntegral b))) noMods {alt = True}], parser (limits p))
  (Normal, b : _) | b >= 0xC2 -> ([key (KChar '\xFFFD') noMods], parser (limits p))
  (Normal, _) -> ([EUnknown (pending p)], parser (limits p))

key :: Key -> Mods -> Event
key k m = EKey k m Press

parseOne :: Limits -> ByteString -> Result
parseOne lim s = case BS.uncons s of
  Nothing -> Wait
  Just (0x1B, rest) -> escape lim rest
  Just _ -> plain s

escape :: Limits -> ByteString -> Result
escape lim rest = case BS.uncons rest of
  Nothing -> Wait
  Just (0x5B, r) -> csi lim r
  Just (0x4F, r) -> ss3 r
  Just (0x5D, r) -> osc lim r
  Just (0x1B, _) -> Emit (key KEscape noMods) rest
  Just _ -> case plain rest of
    Emit (EKey k m ph) r -> Emit (EKey k m {alt = True} ph) r
    other -> other

-- | A byte that is not part of an escape sequence: ASCII, a C0 control, or UTF-8.
plain :: ByteString -> Result
plain s = case BS.uncons s of
  Nothing -> Wait
  Just (b, rest)
    | b == 0x0D -> emit KEnter noMods rest
    | b == 0x09 -> emit KTab noMods rest
    | b == 0x7F || b == 0x08 -> emit KBackspace noMods rest
    | b == 0x00 -> emit (KChar ' ') noMods {ctrl = True} rest
    | b <= 0x1A -> emit (KChar (chr (fromIntegral b + 0x60))) noMods {ctrl = True} rest
    | b >= 0x1C && b <= 0x1F -> emit (KChar (chr (fromIntegral b + 0x40))) noMods {ctrl = True} rest
    | b < 0x80 -> emit (KChar (chr (fromIntegral b))) noMods rest
    | otherwise -> utf8 s
  where emit k m = Emit (key k m)

utf8 :: ByteString -> Result
utf8 s = case BS.unpack (BS.take 4 s) of
  [] -> Wait
  l : following -> case need l of
    Nothing -> bad
    Just n
      | not (all isCont given) -> bad
      | length given < n -> Wait
      | otherwise -> maybe bad (\c -> Emit (key (KChar c) noMods) (BS.drop (n + 1) s)) (decode l given)
      where given = take n following
  where
    bad = Emit (key (KChar '\xFFFD') noMods) (BS.drop 1 s)
    isCont b = b .&. 0xC0 == 0x80
    need l | l >= 0xC2 && l <= 0xDF = Just (1 :: Int)
           | l >= 0xE0 && l <= 0xEF = Just 2
           | l >= 0xF0 && l <= 0xF4 = Just 3
           | otherwise = Nothing

-- | The scalar value of a complete sequence; 'Nothing' for overlong forms, surrogates and values above U+10FFFF.
decode :: Word8 -> [Word8] -> Maybe Char
decode l cs = if valid then Just (chr cp) else Nothing
  where
    lead = case length cs of 1 -> fromIntegral l .&. 0x1F; 2 -> fromIntegral l .&. 0x0F; _ -> fromIntegral l .&. 0x07
    cp = foldl (\a c -> (a `shiftL` 6) .|. (fromIntegral c .&. 0x3F)) (lead :: Int) cs
    valid = case length cs of
      1 -> cp >= 0x80
      2 -> cp >= 0x800 && not (cp >= 0xD800 && cp <= 0xDFFF)
      _ -> cp >= 0x10000 && cp <= 0x10FFFF

ss3 :: ByteString -> Result
ss3 r = case BS.uncons r of
  Nothing -> Wait
  Just (f, r') -> Emit (maybe (EUnknown (BS.pack [0x1B, 0x4F, f])) (`key` noMods) (ss3Key f)) r'

ss3Key :: Word8 -> Maybe Key
ss3Key = \case
  0x41 -> Just KUp; 0x42 -> Just KDown; 0x43 -> Just KRight; 0x44 -> Just KLeft
  0x48 -> Just KHome; 0x46 -> Just KEnd
  f | f >= 0x50 && f <= 0x53 -> Just (KF (fromIntegral f - 0x4F))
  _ -> Nothing

-- | An over-long sequence is cut at exactly 'maxOsc' / 'maxSequence' bytes WHETHER OR NOT its terminator has
-- arrived, so the decision depends on the bytes and never on how they were split into reads (chunk law).
osc :: Limits -> ByteString -> Result
osc lim r
  | BS.length body >= maxOsc lim = Cut (EUnknown ("\ESC]" <> BS.take (maxOsc lim) body)) OscTail (BS.drop (maxOsc lim) r)
  | otherwise = case BS.uncons after of
      Nothing -> Wait
      Just (0x07, r') -> Emit (reply body) r'
      Just (_, r') -> case BS.uncons r' of
        Nothing -> Wait
        Just (0x5C, r'') -> Emit (reply body) r''
        Just _ -> Emit (EUnknown ("\ESC]" <> body)) after
  where
    (body, after) = BS.break (\b -> b == 0x07 || b == 0x1B) r
    reply b = case readNat (BS.takeWhile (/= 0x3B) b) of
      Just code -> EOsc code (BS.drop 1 (BS.dropWhile (/= 0x3B) b))
      Nothing -> EUnknown ("\ESC]" <> b)

csi :: Limits -> ByteString -> Result
csi lim r
  | BS.length body >= maxSequence lim = Cut (EUnknown ("\ESC[" <> BS.take (maxSequence lim) body)) CsiTail (BS.drop (maxSequence lim) r)
  | otherwise = case BS.uncons rest of
      Nothing -> Wait
      Just (f, r')
        | f >= 0x40 && f <= 0x7E -> classify body f r'
        | otherwise -> Emit (EUnknown ("\ESC[" <> body)) rest
  where (body, rest) = BS.span (\b -> b >= 0x20 && b <= 0x3F) r

-- | A natural number written as plain digits only (no sign), at most nine of them so it cannot overflow.
readNat :: ByteString -> Maybe Int
readNat x
  | BS.null x || BS.length x > 9 || not (BS.all (\b -> b >= 0x30 && b <= 0x39) x) = Nothing
  | otherwise = fst <$> BC.readInt x

-- | A CSI sequence's parameters: fields split on @;@, each split on @:@ into integers ('Nothing' when empty).
params :: ByteString -> [[Maybe Int]]
params b = [[sub x | x <- BS.split 0x3A f] | f <- BS.split 0x3B b]
  where sub = readNat

field :: Int -> [[Maybe Int]] -> [Maybe Int]
field i ps = case drop i ps of f : _ -> f; [] -> []

at :: Int -> [Maybe Int] -> Maybe Int
at i xs = case drop i xs of Just n : _ -> Just n; _ -> Nothing

classify :: ByteString -> Word8 -> ByteString -> Result
classify body f rest
  | body == "200" && f == 0x7E = Begin rest
  | prefix == Just 0x3C && (f == 0x4D || f == 0x6D) = out (mouse (f == 0x6D) (params args))
  | prefix == Just 0x3F && f == 0x63 = out (Just (EDeviceAttrs [n | (Just n : _) <- params args]))
  | BS.null body && f == 0x49 = out (Just (EFocus True))
  | BS.null body && f == 0x4F = out (Just (EFocus False))
  | isNothing prefix && f == 0x52 && length ps == 2 = out (cursor ps)
  | isNothing prefix = out (keyOf f ps)
  | otherwise = out Nothing
  where
    prefix = case BS.uncons body of Just (c, _) | c >= 0x3C && c <= 0x3F -> Just c; _ -> Nothing
    args = if isNothing prefix then body else BS.drop 1 body
    ps = params body
    out = \case
      Just e -> Emit e rest
      Nothing -> Emit (EUnknown ("\ESC[" <> body <> BS.singleton f)) rest

cursor :: [[Maybe Int]] -> Maybe Event
cursor ps = case (at 0 (field 0 ps), at 0 (field 1 ps)) of
  (Just r, Just c) | r >= 1 && c >= 1 -> Just (ECursor (r - 1) (c - 1))
  _ -> Nothing

-- | SGR mouse: @b ; x ; y@ with 1-based coordinates; @b@ packs button, modifiers, motion and wheel bits.
mouse :: Bool -> [[Maybe Int]] -> Maybe Event
mouse released ps = case (at 0 (field 0 ps), at 0 (field 1 ps), at 0 (field 2 ps)) of
  (Just b, Just x, Just y) | b >= 0 && b < 128 && x >= 1 && y >= 1 -> Just (EMouse (kind b) (button b) (mods b) (x - 1) (y - 1))
  _ -> Nothing
  where
    bit k b = b .&. k /= 0
    mods b = Mods (bit 4 b) (bit 8 b) (bit 16 b) False
    button b | bit 64 b = pick BNone [BWheelUp, BWheelDown, BWheelLeft, BWheelRight] (b .&. 3)
             | otherwise = pick BNone [BLeft, BMiddle, BRight, BNone] (b .&. 3)
    kind b | released = MRelease
           | bit 64 b = MPress
           | bit 32 b = if button b == BNone then MMove else MDrag
           | otherwise = MPress
    pick d xs i = case drop i xs of x : _ -> x; [] -> d

-- | Keys from a CSI final byte and its parameters, including the kitty form (final @u@).
keyOf :: Word8 -> [[Maybe Int]] -> Maybe Event
keyOf f ps
  | f == 0x75 = at 0 (field 0 ps) >>= kittyKey >>= \k -> Just (EKey k m ph)
  | f == 0x5A = Just (EKey KTab m {shift = True} ph)
  | f == 0x7E = at 0 (field 0 ps) >>= tildeKey >>= \k -> Just (EKey k m ph)
  | otherwise = ss3Key f >>= \k -> Just (EKey k m ph)
  where (m, ph) = modsOf (field 1 ps)

-- | Modifier and event-type sub-parameters: @1 + bits@ (shift 1, alt 2, ctrl 4, super 8), then 1 press, 2 repeat, 3 release.
modsOf :: [Maybe Int] -> (Mods, Phase)
modsOf xs = (Mods (bit 1) (bit 2) (bit 4) (bit 8), phase)
  where
    v = maybe 0 (subtract 1) (at 0 xs)
    bit k = v .&. k /= 0
    phase = case at 1 xs of Just 2 -> Repeat; Just 3 -> Release; _ -> Press

kittyKey :: Int -> Maybe Key
kittyKey = \case
  13 -> Just KEnter
  9 -> Just KTab
  27 -> Just KEscape
  127 -> Just KBackspace
  8 -> Just KBackspace
  -- Private-use code points are the kitty protocol's names for keys that have no character (keypad, media,
  -- lock and modifier keys): they are not text and must never be delivered as typed characters.
  c | c >= 0x20 && c <= 0x10FFFF && not (c >= 0xD800 && c <= 0xDFFF) && not (c >= 0xE000 && c <= 0xF8FF) -> Just (KChar (chr c))
  _ -> Nothing

tildeKey :: Int -> Maybe Key
tildeKey = \case
  1 -> Just KHome; 7 -> Just KHome; 2 -> Just KInsert; 3 -> Just KDelete; 4 -> Just KEnd; 8 -> Just KEnd
  5 -> Just KPageUp; 6 -> Just KPageDown
  n -> KF <$> lookup n [(11, 1), (12, 2), (13, 3), (14, 4), (15, 5), (17, 6), (18, 7), (19, 8), (20, 9), (21, 10), (23, 11), (24, 12)
                       , (25, 13), (26, 14), (28, 15), (29, 16), (31, 17), (32, 18), (33, 19), (34, 20)]
