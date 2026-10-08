module Main (main) where

import qualified Graphics.Vty as V
import Test.Hspec
import Rasika
import Rasika.Core.Colour (nearestXterm)
import Rasika.Showcase (frame, width)
import Rasika.Terminal
import Rasika.Terminal.Vty

main :: IO ()
main = hspec $ do
  describe "colour mapping" $ do
    it "maps each constructor" $
      map toVtyColor [Default, Ansi 5, Ansi 13, Cube 16, Cube 255, Direct (Rgb 1 2 3)]
        `shouldBe` [V.Default, V.SetTo (V.ISOColor 5), V.SetTo (V.ISOColor 13), V.SetTo (V.Color240 0), V.SetTo (V.Color240 239), V.SetTo (V.RGBColor 1 2 3)]
    it "an index below 16 can only be an ANSI slot (total, never underflows)" $ toVtyColor (Cube 3) `shouldBe` V.SetTo (V.ISOColor 3)
    it "the n-16 offset agrees with vty's own table for every Color240 (validated against vty, not assumed)" $
      [k | k <- [0 .. 239], Just (r, g, b) <- [V.color240CodeToRGB k]
         , fromIntegral (nearestXterm (Rgb (fromIntegral r) (fromIntegral g) (fromIntegral b))) /= (fromIntegral k + 16 :: Int)] `shouldBe` []

  describe "attributes" $ do
    it "plain is vty's default colours with an empty style" $
      toVtyAttr plain `shouldBe` V.Attr (V.SetTo 0) V.Default V.Default V.Default
    it "italic and any underline set vty's bits; a curly hole degrades to underline" $
      V.attrStyle (toVtyAttr plain {italic = True, under = Curly}) `shouldBe` V.SetTo (V.italic + V.underline)
    it "a resolved hole is chili with an underline, at truecolour" $ do
      let a = toVtyAttr (syntaxAttr (resolve (Caps TrueColour False True) dark) HsHole)
      (V.attrForeColor a, V.attrStyle a) `shouldBe` (V.SetTo (V.RGBColor 0xF0 0x64 0x6E), V.SetTo V.underline)

  describe "vty's negotiated depth drives resolution" $
    it "every ColorMode maps, and vty can never claim a curly underline" $
      map capsFromColorMode [V.NoColor, V.ColorMode8, V.ColorMode16, V.ColorMode240 255, V.FullColor]
        `shouldBe` [Caps NoColour False True, Caps Ansi16 False True, Caps Ansi16 False True, Caps Xterm256 False True, Caps TrueColour False True]

  describe "images" $
    it "every frame row is exactly the frame width, at every depth" $
      [(d, V.imageWidth (toVtyImage row)) | d <- [NoColour, Ansi16, Xterm256, TrueColour], row <- frame (resolve (Caps d False True) dark), V.imageWidth (toVtyImage row) /= width]
        `shouldBe` []
