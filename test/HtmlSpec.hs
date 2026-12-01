module HtmlSpec (htmlSpec) where

import Data.Char (GeneralCategory (Surrogate), generalCategory, isControl)
import Data.List (isInfixOf)
import Test.Hspec
import Test.QuickCheck
import Rasika.Adapter.Html

-- | What the escaping promises to leave of a character: itself, or U+FFFD for one HTML cannot carry.
kept :: Char -> Char
kept c | c `elem` "\t\n\r" = c
       | isControl c || generalCategory c == Surrogate = '\xFFFD'
       | otherwise = c

-- | The inverse of 'escapeAttribute' (the five entities it emits).
unescape :: String -> String
unescape [] = []
unescape s
  | Just r <- strip "&amp;" = '&' : unescape r
  | Just r <- strip "&quot;" = '"' : unescape r
  | Just r <- strip "&#39;" = '\'' : unescape r
  | Just r <- strip "&lt;" = '<' : unescape r
  | Just r <- strip "&gt;" = '>' : unescape r
  where strip p = if take (length p) s == p then Just (drop (length p) s) else Nothing
unescape (c : cs) = c : unescape cs

genText :: Gen String
genText = listOf (frequency [(4, elements "\"'<>&= \\/;:()\n\t\r\0\x7f\x85"), (2, choose ('\0', '\x2FF')), (1, choose ('\xD800', '\xDFFF')), (1, arbitrary)])

htmlSpec :: Spec
htmlSpec = describe "HTML adapter (HTML-01, HTML-02)" $ do
  describe "escaping" $ do
    it "an attribute value stays inside ONE quoted value: no raw quote, angle bracket or lone ampersand escapes it (property)" $
      forAll genText $ \v ->
        let out = renderHtml (el "p" [("title", v)] [])
            inner = takeWhile (/= '"') (drop (length "<p title=\"") out)
        in out == "<p title=\"" ++ inner ++ "\"></p>" && all (`notElem` ("<>\"'" :: String)) inner
    it "an attribute value round-trips: unescaping gives the input, with only unrepresentable characters replaced (property)" $
      forAll genText $ \v ->
        let out = renderHtml (el "p" [("title", v)] [])
            inner = takeWhile (/= '"') (drop (length "<p title=\"") out)
        in unescape inner == map kept v
    it "the classic breakout stays one value" $
      renderHtml (el "p" [("title", "\" onmouseover=\"alert(1)")] [])
        `shouldBe` "<p title=\"&quot; onmouseover=&quot;alert(1)\"></p>"
    it "text escapes &, < and > and cannot open a tag (property)" $
      forAll genText $ \v -> all (`notElem` ("<>" :: String)) (escapeText v)
    it "NUL, controls and lone surrogates become U+FFFD; tab, LF and CR survive" $
      escapeText "a\0\&b\x85\&c\xD800\&d\te\nf\rg" `shouldBe` "a\xFFFD\&b\xFFFD\&c\xFFFD\&d\te\nf\rg"
    it "apostrophes are escaped too, so a single-quoted context would also be safe" $
      escapeAttribute "it's" `shouldBe` "it&#39;s"
    it "text passed to 'text' inside an element is escaped" $
      renderHtml (el "p" [] [text "<script>alert(1)</script>"]) `shouldBe` "<p>&lt;script&gt;alert(1)&lt;/script&gt;</p>"
  describe "names" $ do
    it "safe names pass, unsafe ones fail" $
      map isSafeName ["div", "data-state", "aria-label", "h2", "", "2x", "A", "a b", "a\"b", "a>b", "onclick", "onmouseover"]
        `shouldBe` [True, True, True, True, False, False, False, False, False, False, False, False]
    it "an unsafe attribute name is dropped and an unsafe tag becomes a span; nothing is injected" $ do
      renderHtml (el "p" [("x\" onclick=\"y", "1"), ("onclick", "z"), ("class", "k")] []) `shouldBe` "<p class=\"k\"></p>"
      renderHtml (el "script" [] [text "x"]) `shouldBe` "<span>x</span>"
      renderHtml (el "p><img src=x" [] []) `shouldBe` "<span></span>"
    it "style is a valid ATTRIBUTE (the tag deny-list does not apply to attributes)" $
      renderHtml (el "span" [("style", "color: red")] []) `shouldBe` "<span style=\"color: red\"></span>"
  describe "the generated page" $ do
    let page = fragments "<!--@colours-->\n<!--@semantics-->\n<!--@components-->\n<!--@contrast-->\n<!--@editor-->\n<!--@icons-->\n<!--@diagnostics-->\n<!--@syntax-->\n<!--@types-->\n<!--@sprite-->\n"
    it "every table has a caption, a thead and a tbody, and its column headers carry scope=col" $ do
      let count n = length (filter (isPrefixAt n) (suffixes page))
      (count "<table", count "<caption", count "<thead>", count "<tbody>") `shouldBe` (5, 5, 5, 5)
    it "every table sits in its own named, focusable scroll region, so a wide table cannot widen the page" $ do
      let regions = length (filter (isPrefixAt "<div class=\"scroll\" role=\"region\" aria-label=\"") (suffixes page))
          bare = length (filter (isPrefixAt "<table") (suffixes page)) - length (filter (isPrefixAt "tabindex=\"0\"><table") (suffixes page))
      (regions, bare) `shouldBe` (5, 0)
      page `shouldSatisfy` ("<th scope=\"col\">" `isInfixOf`)
      page `shouldSatisfy` (not . ("<th>" `isInfixOf`))
    it "no decorative icon is exposed to assistive technology" $
      [s | s <- splitSvg page, "<svg xmlns" `isInfixOf` s, not ("aria-hidden=\"true\"" `isInfixOf` s)] `shouldBe` []
    it "colour swatches keep their style attribute and the unnamed ones are named" $ do
      page `shouldSatisfy` ("style=\"background: var(--rasika-color-ink)\"" `isInfixOf`)
      page `shouldSatisfy` ("role=\"img\" aria-label=\"ansi-bright-white\"" `isInfixOf`)
  where
    suffixes s = case s of [] -> []; _ : r -> s : suffixes r
    isPrefixAt p s = take (length p) s == p
    splitSvg s = case breakOn "<svg " s of (_, []) -> []; (_, r) -> takeWhile (/= '>') (drop 1 r) : splitSvg (drop 5 r)
    breakOn p s = case s of [] -> ([], []); _ | isPrefixAt p s -> ([], s); c : r -> let (a, b) = breakOn p r in (c : a, b)
