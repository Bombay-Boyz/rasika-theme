{-# LANGUAGE BangPatterns #-}
-- Without this GHC floats each measured expression out of its lambda, computes it once and the loop times a shared thunk.
{-# OPTIONS_GHC -fno-full-laziness #-}
-- | Opt-in measurements (@cabal bench@). They report; they never fail, and CI does not gate on them: wall-clock
-- numbers on shared runners are not a contract. Use them to compare a change against the previous commit on the
-- same machine. Deliberately dependency-free (base, bytestring): no benchmark framework to keep building.
module Main (main) where

import Control.Exception (evaluate)
import Control.Monad (forM)
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as BC
import Data.Char (chr)
import Data.List (sort)
import Data.Maybe (mapMaybe)
import GHC.Clock (getMonotonicTime)
import Text.Printf (printf)
import Rasika.Terminal.Attr (Attr (..), Colour (..), plain)
import Rasika.Terminal.Frame (Frame, mkCell, mkFrame, mkRow)
import Rasika.Terminal.Input (defaultLimits, feed, flush, parser)
import Rasika.Terminal.Present (initialPresenter, present)

-- | Run once to warm up, then @reps@ timed runs; report best and median, and a throughput in @unit@s per second.
bench :: String -> Int -> Double -> String -> (Int -> IO Int) -> IO ()
bench name reps amount unit act = do
  _ <- act 0
  ts <- forM [1 .. reps] $ \i -> do
    t0 <- getMonotonicTime
    n <- act i >>= evaluate
    t1 <- getMonotonicTime
    pure (t1 - t0, n)
  let xs = sort (map fst ts)
      best = minimum (map fst ts)
      med = case drop (length xs `div` 2) xs of (m : _) -> m; [] -> 0
      check = sum (map snd ts)
  printf "%-46s best %8.3f ms   median %8.3f ms   %10.1f %s/s   (check %d)\n"
    name (best * 1000) (med * 1000) (amount / med) unit check

-- | The whole input through the pure parser in 4 KiB reads, like the port's reader; the number of events.
parseChunks :: ByteString -> Int
parseChunks = go (parser defaultLimits) 0
  where
    go p !n bs
      | BS.null bs = n + length (fst (flush p))
      | otherwise = let (c, rest) = BS.splitAt 4096 bs
                        (es, p') = feed p c
                    in go p' (n + length es) rest

typing :: ByteString
typing = BS.concat (replicate 20000 (BC.pack "hello world \ESC[A\ESC[1;5C\ESC[<0;10;5M\xC3\xA9\xE6\x97\xA5 "))

paste :: ByteString
paste = BC.pack "\ESC[200~" <> BC.replicate (4 * 1024 * 1024) 'x' <> BC.pack "\ESC[201~"

attrFor :: Int -> Attr
attrFor k = case k `mod` 3 of
  0 -> plain
  1 -> plain {fg = Ansi 2}
  _ -> plain {bg = Cube 200}

-- | A frame of @cols x rows@ text cells with three attributes; @salt@ changes the text of the rows it selects.
frame :: Int -> Int -> (Int -> Int) -> Frame
frame cols rows salt = mkFrame plain cols rows
  [ mkRow plain cols (mapMaybe (\k -> mkCell [chr (97 + (r + k + salt r) `mod` 26)] 1 (attrFor k)) [0 .. cols - 1]) | r <- [0 .. rows - 1] ]

main :: IO ()
main = do
  let a = frame 200 50 (const 0)
      b = frame 200 50 (\r -> if r == 10 then 7 else 0)
      (_, shown) = present initialPresenter a Nothing
      (_, settled) = present shown a Nothing
  putStrLn "rasika-theme micro-benchmarks (report only; compare on one machine)"
  bench "input: typing, keys, mouse, UTF-8 (~1 MiB)" 20 (fromIntegral (BS.length typing) / 1048576) "MiB" (\_ -> evaluate (parseChunks typing))
  bench "input: one 4 MiB bracketed paste" 20 4 "MiB" (\_ -> evaluate (parseChunks paste))
  bench "present: full repaint, 200x50" 50 1 "frame" (\_ -> evaluate (BS.length (fst (present initialPresenter a Nothing))))
  bench "present: one row changed, 200x50" 200 1 "frame" (\_ -> evaluate (BS.length (fst (present shown b (Just (0, 0))))))
  bench "present: identical frame (writes nothing)" 200 1 "frame" (\_ -> evaluate (BS.length (fst (present settled a Nothing))))
