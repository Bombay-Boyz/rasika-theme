-- | "Light and dark themes chosen automatically" (vision §8.10), as PURE functions. The editor performs the
-- IO (write 'backgroundQuery' to the tty, read a reply with a timeout); every decision below is a function of
-- the reply and the environment, so it is testable without a terminal.
--
-- Precedence: an explicit @RASIKA_THEME=dark|light@ (a diagnostic escape hatch, not a setting — see
-- @rasika doctor@) → the terminal's own background (OSC 11 reply) → @COLORFGBG@ → the brand default, dark.
-- Query BEFORE 'Rasika.Terminal.enter', which overwrites the background this asks about.
module Rasika.Terminal.Scheme (backgroundQuery, parseBackgroundReply, modeOfBackground, fromColorFgBg, chooseMode) where

import Data.Char (isHexDigit)
import Data.Maybe (mapMaybe)
import Numeric (readHex)
import Rasika.Core.Brand (Mode (..), Swatch (..), swatch)
import Rasika.Core.Colour (Rgb (..), contrast)
import Text.Read (readMaybe)

-- | OSC 11 with a @?@: "report your background colour".
backgroundQuery :: String
backgroundQuery = "\ESC]11;?\ESC\\"

-- | Parse @…rgb:R/G/B…@ with 1–4 hex digits per component (xterm, kitty, VTE, iTerm2, WezTerm all differ),
-- scaled to 8 bits by rounding. Total: anything else is 'Nothing'. Law: @parse (format v) = Just v@ for the
-- 2- and 4-digit forms (property-tested).
parseBackgroundReply :: String -> Maybe Rgb
parseBackgroundReply s = case breakOn "rgb:" s of
  Nothing -> Nothing
  Just rest -> case components rest of
    [r, g, b] -> Just (Rgb r g b)
    _ -> Nothing
  where
    components = mapMaybe scale . take 3 . fields
    fields r = case span isHexDigit r of
      ([], _) -> []
      (h, '/' : more) -> h : fields more
      (h, _) -> [h]
    scale h = case readHex h of
      [(v, "")] | length h <= 4 -> Just (fromIntegral ((v * 255 + m `div` 2) `div` m :: Int))
        where m = 16 ^ length h - 1
      _ -> Nothing

breakOn :: String -> String -> Maybe String
breakOn needle = go
  where
    go [] = Nothing
    go h@(_ : t) = case stripPrefix' needle h of Just r -> Just r; Nothing -> go t
    stripPrefix' [] r = Just r
    stripPrefix' (x : xs) (y : ys) | x == y = stripPrefix' xs ys
    stripPrefix' _ _ = Nothing

-- | The mode whose body text reads better on this background: the brand's own definition of "dark terminal".
modeOfBackground :: Rgb -> Mode
modeOfBackground bgc = if contrast bgc (swatch Dark Text) >= contrast bgc (swatch Light Text) then Dark else Light

-- | @COLORFGBG@ is @fg;bg@ or @fg;default;bg@ with ANSI indices. Backgrounds 0–6 and 8 are dark, 7 and 9–15 light.
fromColorFgBg :: String -> Maybe Mode
fromColorFgBg v = case readMaybe (reverse (takeWhile (/= ';') (reverse v))) :: Maybe Int of
  Just n | n `elem` ([0 .. 6] ++ [8]) -> Just Dark
         | n `elem` (7 : [9 .. 15]) -> Just Light
  _ -> Nothing

chooseMode :: [(String, String)] -> Maybe Rgb -> Mode
chooseMode env reply = case (lookup "RASIKA_THEME" env, fmap modeOfBackground reply, lookup "COLORFGBG" env >>= fromColorFgBg) of
  (Just "dark", _, _) -> Dark
  (Just "light", _, _) -> Light
  (_, Just m, _) -> m
  (_, _, Just m) -> m
  _ -> Dark
