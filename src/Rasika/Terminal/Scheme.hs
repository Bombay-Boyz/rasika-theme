-- | "Light and dark themes chosen automatically" (vision §8.10), as PURE functions. The editor performs the
-- IO (write 'backgroundQuery' to the tty, read a reply with a timeout); every decision below is a function of
-- the reply and the environment, so it is testable without a terminal.
--
-- Precedence: an explicit @RASIKA_THEME=dark|light@ (a diagnostic escape hatch, not a setting — see
-- @rasika doctor@) → the terminal's own background (OSC 11 reply) → @COLORFGBG@ → the brand default, dark.
-- Query BEFORE 'Rasika.Terminal.enter', which overwrites the background this asks about.
module Rasika.Terminal.Scheme (backgroundQuery, parseBackgroundReply, modeOfBackground, fromColorFgBg, chooseMode) where

import Data.Char (isHexDigit)
import Data.List (stripPrefix)
import Data.Maybe (fromMaybe)
import Numeric (readHex)
import Rasika.Core.Brand (Mode (..), Swatch (..), swatch)
import Rasika.Core.Colour (Rgb (..), contrast)
import Text.Read (readMaybe)

-- | OSC 11 with a @?@: "report your background colour".
backgroundQuery :: String
backgroundQuery = "\ESC]11;?\ESC\\"

-- | Parse an OSC 11 background reply: @rgb:R/G/B@ with EXACTLY three components of 1–4 hex digits each (xterm, kitty,
-- VTE, iTerm2, WezTerm all differ in width), scaled to 8 bits by rounding. Accepted framing, and only this: an
-- optional @ESC ] 11 ;@ introducer (the payload of 'Rasika.Terminal.Input.EOsc' has none) and an optional @ESC \\@ or
-- BEL terminator. Anything else (trailing text, a fourth component, empty or over-long components, @rgba:@) is
-- 'Nothing': a malformed reply must not be mistaken for a colour. Total. Law: @parse (format v) = Just v@ for the
-- 2- and 4-digit forms (property-tested).
parseBackgroundReply :: String -> Maybe Rgb
parseBackgroundReply s = do
  body <- stripPrefix "rgb:" (unterminate (introduced s))
  case splitOnSlash body of
    [r, g, b] -> Rgb <$> scale r <*> scale g <*> scale b
    _ -> Nothing
  where
    introduced x = fromMaybe x (stripPrefix "\ESC]11;" x)
    unterminate x = case (suffixStripped "\ESC\\" x, suffixStripped "\a" x) of
      (Just y, _) -> y
      (_, Just y) -> y
      _ -> x
    suffixStripped suf x = reverse <$> stripPrefix (reverse suf) (reverse x)
    splitOnSlash x = case break (== '/') x of
      (h, '/' : more) -> h : splitOnSlash more
      (h, _) -> [h]
    scale h
      | null h || length h > 4 || not (all isHexDigit h) = Nothing
      | otherwise = case readHex h of
          [(v, "")] -> Just (fromIntegral ((v * 255 + m `div` 2) `div` m :: Int))
            where m = 16 ^ length h - 1
          _ -> Nothing

-- | The mode whose body text reads better on this background: the brand's own definition of "dark terminal".
modeOfBackground :: Rgb -> Mode
modeOfBackground bgc = if contrast bgc (swatch Dark Text) >= contrast bgc (swatch Light Text) then Dark else Light

-- | @COLORFGBG@ is @fg;bg@ or @fg;default;bg@ with ANSI indices. Backgrounds 0–6 and 8 are dark, 7 and 9–15 light.
fromColorFgBg :: String -> Maybe Mode
fromColorFgBg v = case readMaybe (reverse (takeWhile (/= ';') (reverse v))) :: Maybe Int of
  Just n | n `elem` ([0 .. 6] ++ [8]) -> Just Dark
         | n `elem` (7 : [9 .. 15]) -> Just Light
  _ -> Nothing

-- | Dark or light, from the evidence available, strongest first: the @RASIKA_THEME@ override, then the terminal's own
-- background colour reply (see 'backgroundQuery'), then @COLORFGBG@; with none of them, dark.
chooseMode :: [(String, String)] -> Maybe Rgb -> Mode
chooseMode env reply = case (lookup "RASIKA_THEME" env, fmap modeOfBackground reply, lookup "COLORFGBG" env >>= fromColorFgBg) of
  (Just "dark", _, _) -> Dark
  (Just "light", _, _) -> Light
  (_, Just m, _) -> m
  (_, _, Just m) -> m
  _ -> Dark
