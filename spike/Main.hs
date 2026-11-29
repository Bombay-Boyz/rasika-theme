{-# LANGUAGE OverloadedStrings #-}
-- | Stage-0 spike (ADR 0001): the real stack on YOUR terminal, producing measurements for the gates.
--
-- > Ctrl-Q quit   Ctrl-Y copy to clipboard (OSC 52)   Ctrl-W measure widths   Ctrl-B benchmark   Ctrl-T theme
--
-- Every other key is logged (try Tab vs Ctrl-I, Esc, Alt-keys, arrows, F-keys, mouse, paste, focus) and its
-- keystroke-to-frame time recorded. On exit a report is printed: paste it back to settle the ADR with data.
module Main (main) where

import qualified Data.ByteString.Char8 as BC
import Data.List (sort)
import Data.Maybe (catMaybes, fromMaybe)
import GHC.Clock (getMonotonicTimeNSec)
import System.Environment (getEnvironment)
import System.Timeout (timeout)
import Rasika (Mode (..), Rgb, themeOf)
import Rasika.Core.Component (Component (StatusBar), State (Normal))
import Rasika.Core.Syntax (Syntax (HsKeyword))
import Rasika.Terminal
import Rasika.Terminal.Clipboard (describeClipboardError)
import Rasika.Terminal.Frame
import Rasika.Terminal.Input
import Rasika.Terminal.Input.Encode (encodeUtf8)
import Rasika.Terminal.Port
import Rasika.Terminal.Scheme (backgroundQuery, chooseMode, parseBackgroundReply)

data S = S { sLog :: [String], sLat :: [Double], sMode :: Mode, sProbe :: [String], sWidths :: [String], sBench :: [String] }

main :: IO ()
main = do
  env <- getEnvironment
  report <- withPort defaultConfig $ \port -> do
    (probeLines, bgReply) <- probe port
    let st0 = S [] [] (chooseMode env bgReply) probeLines [] []
    final <- loop port st0
    size <- portSize port
    pure (render' env (portCaps port) size final)
  putStr report

-- | OSC 11 (background), the kitty keyboard flags query and DA1 as a sentinel: every terminal answers DA1, so when
-- it arrives, every reply that will ever come to the earlier queries has come.
probe :: Port -> IO ([String], Maybe Rgb)
probe port = do
  portWrite port (BC.pack backgroundQuery <> "\ESC[?u\ESC[c")
  evs <- collect (800000 :: Int) []
  let bg = [p | PInput (EOsc 11 p) <- evs]
      kitty = [raw | PInput (EUnknown raw) <- evs, BC.isSuffixOf "u" raw, BC.isPrefixOf "\ESC[?" raw]
      da1 = [ns | PInput (EDeviceAttrs ns) <- evs]
  pure ( [ "background reply: " ++ firstOr "none" bg, "kitty keyboard query reply: " ++ firstOr "none (unsupported or ignored)" kitty
         , "primary device attributes: " ++ firstOr "none (the terminal did not answer the sentinel)" da1 ]
       , case bg of p : _ -> parseBackgroundReply (BC.unpack p); [] -> Nothing )
  where
    collect budget acc
      | budget <= 0 = pure (reverse acc)
      | otherwise = do
          ev <- timeout 100000 (portNextEvent port)
          case ev of
            Nothing -> collect (budget - 100000) acc
            Just e@(PInput (EDeviceAttrs _)) -> pure (reverse (e : acc))
            Just e -> collect budget (e : acc)

firstOr :: Show a => String -> [a] -> String
firstOr d xs = case xs of x : _ -> show x; [] -> d

loop :: Port -> S -> IO S
loop port st = do
  draw port st
  ev <- portNextEvent port
  t0 <- getMonotonicTimeNSec
  case ev of
    PClosed -> pure st
    PResize c r -> loop port st {sLog = ("resize " ++ show (c, r)) : sLog st}
    PInput e -> case e of
      EKey (KChar 'q') m Press | ctrl m -> pure st
      EKey (KChar 'c') m Press | ctrl m -> pure st
      EKey (KChar 'y') m Press | ctrl m -> portClipboard port "Rasika spike clipboard test" >>= \r -> loop port (note st (either describeClipboardError (const "sent via OSC 52 (check your clipboard)") r))
      EKey (KChar 't') m Press | ctrl m -> loop port st {sMode = if sMode st == Dark then Light else Dark}
      EKey (KChar 'w') m Press | ctrl m -> measureWidths port >>= \ws -> loop port st {sWidths = ws}
      EKey (KChar 'b') m Press | ctrl m -> benchmark port >>= \bs -> loop port st {sBench = bs}
      _ -> do
        let st' = st {sLog = take 14 (show e : sLog st)}
        draw port st'
        t1 <- getMonotonicTimeNSec
        loop port st' {sLat = fromIntegral (t1 - t0) / 1e6 : sLat st'}
  where note s l = s {sLog = l : sLog s}

-- | The frame, from the theme only; all text is ASCII (events are shown with 'show').
draw :: Port -> S -> IO ()
draw port st = do
  (cols, rows) <- portSize port
  let r = resolve (portCaps port) (themeOf (sMode st))
      heading = (syntaxAttr r HsKeyword, ) 
      plainLine = (baseAttr r, )
      ls = [ (body (look r StatusBar Normal), " Rasika Stage-0 spike   Ctrl-Q quit  Ctrl-Y copy  Ctrl-W widths  Ctrl-B bench  Ctrl-T theme")
           , plainLine (show (portCaps port) ++ "  " ++ show (cols, rows) ++ "  theme " ++ show (sMode st)) ]
           ++ map plainLine (sProbe st) ++ [heading "recent events (newest first):"] ++ map plainLine (sLog st)
           ++ [heading ("keystroke-to-frame ms: " ++ stats (sLat st))] ++ map plainLine (sWidths st) ++ map plainLine (sBench st)
      toRow (a, s) = mkRow (baseAttr r) cols (catMaybes [mkCell [c] 1 a | c <- s])
  portPresent port (mkFrame (baseAttr r) cols rows (map toRow ls)) Nothing

stats :: [Double] -> String
stats [] = "(press some keys)"
stats xs = "n=" ++ show (length xs) ++ " p50=" ++ f (pct 0.5 xs) ++ " p95=" ++ f (pct 0.95 xs) ++ " p99=" ++ f (pct 0.99 xs) ++ " max=" ++ f (maximum xs)
  where f x = show (fromIntegral (round (x * 100) :: Int) / 100 :: Double)

pct :: Double -> [Double] -> Double
pct p xs = case drop (min (length xs - 1) (floor (p * fromIntegral (length xs)))) (sort xs) of v : _ -> v; [] -> 0

-- | The width gate: write each string at column 0, ask the terminal where its cursor ended up (CPR). The measured
-- advance IS the terminal's width for that string, whatever any table says.
measureWidths :: Port -> IO [String]
measureWidths port = do
  ws <- mapM one corpus
  portInvalidate port
  pure ("terminal-measured display widths (columns):" : ws)
  where
    one (label, s) = do
      portWrite port (encodeUtf8 ("\ESC[1;1H\ESC[2K" ++ s ++ "\ESC[6n"))
      m <- awaitCursor
      pure (label ++ " " ++ show (map fromEnum s) ++ " -> " ++ maybe "no reply" show m)
    awaitCursor = do
      ev <- timeout 500000 (portNextEvent port)
      case ev of
        Just (PInput (ECursor _ c)) -> pure (Just c)
        Just _ -> awaitCursor
        Nothing -> pure Nothing

corpus :: [(String, String)]
corpus =
  [ ("ascii a", "a"), ("e + combining acute", "e\769"), ("CJK", "\28450"), ("fullwidth A", "\65313"), ("halfwidth katakana", "\65393")
  , ("emoji grinning", "\128512"), ("ZWJ family", "\128104\8205\128105\8205\128103"), ("flag JP", "\127471\127477")
  , ("heart + VS16", "\10084\65039"), ("warning sign", "\9888"), ("checkmark", "\10003"), ("arrow (ambiguous)", "\8594")
  , ("box light vertical", "\9474"), ("star (ambiguous)", "\9733"), ("ellipsis (ambiguous)", "\8230") ]

-- | The latency and throughput gates under load: a one-cell edit per frame (typing) and a full redraw per frame (scrolling).
benchmark :: Port -> IO [String]
benchmark port = do
  (cols, rows) <- portSize port
  let r = resolve (portCaps port) dark'
      line n = mkRow (baseAttr r) cols (catMaybes [mkCell [c] 1 (baseAttr r) | c <- take cols (cycle (show n ++ " lorem ipsum dolor sit amet "))])
      text n = mkFrame (baseAttr r) cols rows [line (n + i) | i <- [0 .. rows - 1]]
      typing n = mkFrame (baseAttr r) cols rows [if i == rows `div` 2 then mkRow (baseAttr r) cols (catMaybes [mkCell [c] 1 (baseAttr r) | c <- replicate (n `mod` cols + 1) 'x']) else line i | i <- [0 .. rows - 1]]
      run label frames = do
        portInvalidate port
        b0 <- portBytes port
        t0 <- getMonotonicTimeNSec
        mapM_ (\f -> portPresent port f Nothing) frames
        t1 <- getMonotonicTimeNSec
        b1 <- portBytes port
        let n = length frames
        pure (label ++ ": " ++ show n ++ " frames, " ++ show (round (fromIntegral (t1 - t0) / 1e3 / fromIntegral n :: Double) :: Int) ++ " us/frame, " ++ show ((b1 - b0) `div` n) ++ " bytes/frame")
  a <- run "one-cell edit" (map typing [1 .. 300])
  b <- run "full scroll" (map text [1 .. 150])
  portInvalidate port
  pure ["benchmark (through the terminal's own read speed):", a, b]
  where dark' = themeOf Dark

render' :: [(String, String)] -> Caps -> (Int, Int) -> S -> String
render' env caps size st = unlines $
  [ "== Rasika Stage-0 spike report =="
  , "env: " ++ unwords [k ++ "=" ++ fromMaybe "-" (lookup k env) | k <- ["TERM", "COLORTERM", "TERM_PROGRAM", "TMUX", "SSH_CONNECTION", "WT_SESSION", "VTE_VERSION"]]
  , "caps: " ++ show caps ++ "  size: " ++ show size ++ "  theme chosen: " ++ show (sMode st) ] ++ sProbe st
  ++ ["keystroke-to-frame ms: " ++ stats (sLat st)] ++ sWidths st ++ sBench st ++ ["== end =="]
