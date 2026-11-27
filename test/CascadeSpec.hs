-- | The generated stylesheet, tested as a CASCADE and not as text. A state rule may change a component's fill and
-- its text colour together (Active is violet with its @On…@ text), so correctness is a property of what the browser
-- RESOLVES after specificity and source order, not of any one rule. This module parses the generated rules,
-- resolves the cascade for every component under every combination of the dynamic conditions, and checks that a
-- fill and its text colour always come from the same pairing.
--
-- It would have failed on the stylesheet as first generated: a hovered, pressed button took Hover's background
-- (specificity 0,4,0) with Active's text colour (0,2,0), about 1.2:1.
module CascadeSpec (cascadeSpec) where

import Control.Monad (unless)
import Data.Char (isAlphaNum, isSpace)
import Data.List (isInfixOf, isPrefixOf, isSuffixOf, subsequences)
-- Qualified on purpose: @foldl'@ joined the Prelude in GHC 9.10, so an unqualified import is redundant (and -Werror)
-- there yet required on the pinned 9.4. A qualified use is correct on both.
import qualified Data.List as L
import qualified Data.Map.Strict as M
import Data.Maybe (fromMaybe, isJust, mapMaybe)
import Test.Hspec
import Rasika.Adapter.Css (stylesheet)
import Rasika.Core.Component (Component (..))
import Rasika.Core.Token (everything, slug)

data Simple = SClass String | SAttr String String | SPseudo String | SNot [Simple] | SWhere [Simple]

-- | One generated rule: its selector list and declarations, in source order.
data Rule = Rule { selectors :: [String], _declarations :: [(String, String)] }

-- | The component rules of the stylesheet (@.rk-…@ blocks; everything else is irrelevant here).
rules :: [Rule]
rules = go [] (lines stylesheet)
  where
    go sels (l : ls)
      | ".rk-" `isPrefixOf` l, "," `isSuffixOf` l = go (sels ++ [take (length l - 1) l]) ls
      | ".rk-" `isPrefixOf` l, " {" `isSuffixOf` l =
          let (body, rest) = break (== "}") ls
          in Rule (sels ++ [take (length l - 2) l]) (mapMaybe decl body) : go [] (drop 1 rest)
      | otherwise = go [] ls
    go _ [] = []
    decl l = case break (== ':') (dropWhile isSpace l) of
      (p, ':' : v) | not (null p) -> Just (p, dropWhile isSpace (filter (/= ';') v))
      _ -> Nothing

compound :: String -> Maybe [Simple]
compound [] = Just []
compound ('.' : r) = let (n, rest) = span ident r in (SClass n :) <$> compound rest
compound ('[' : r) =
  let (inner, rest) = break (== ']') r
      (a, v) = break (== '=') inner
  in (SAttr a (filter (/= '"') (drop 1 v)) :) <$> compound (drop 1 rest)
compound (':' : r) =
  let (n, rest) = span ident r
  in case rest of
       '(' : r' -> let (arg, rest') = balanced (1 :: Int) r'
                   in case n of
                        "not" -> (:) . SNot <$> compound arg <*> compound rest'
                        "where" -> (:) . SWhere <$> compound arg <*> compound rest'
                        _ -> Nothing
       _ -> (SPseudo n :) <$> compound rest
compound _ = Nothing

ident :: Char -> Bool
ident c = isAlphaNum c || c `elem` "-_"

balanced :: Int -> String -> (String, String)
balanced d (c : cs)
  | c == '(' = let (a, b) = balanced (d + 1) cs in (c : a, b)
  | c == ')' = if d == 1 then ("", cs) else let (a, b) = balanced (d - 1) cs in (c : a, b)
  | otherwise = let (a, b) = balanced d cs in (c : a, b)
balanced _ [] = ("", "")

-- | Class-level specificity (the generated selectors have no ids and no element names). @:where()@ weighs nothing.
weight :: [Simple] -> Int
weight = sum . map w
  where w = \case SClass _ -> 1; SAttr _ _ -> 1; SPseudo _ -> 1; SNot xs -> weight xs; SWhere _ -> 0

-- | A modelled element: its class, its attributes and the pseudo-classes that hold for it.
data El = El { cls :: String, attrs :: [(String, String)], pseudos :: [String] }

matches :: El -> Simple -> Bool
matches el = \case
  SClass c -> cls el == c
  SAttr a v -> lookup a (attrs el) == Just v
  SPseudo p -> p `elem` pseudos el
  SNot xs -> not (all (matches el) xs)
  SWhere xs -> all (matches el) xs

-- | Resolve the cascade: per property, the declaration with the highest (specificity, source order). The weight
-- is that of the MATCHING selector, since a rule's selector list can match with different specificities.
resolve :: El -> M.Map String String
resolve el = M.map snd (L.foldl' step M.empty (zip [0 :: Int ..] rules))
  where
    step acc (i, Rule sels ds) = L.foldl' (\a (k, v) -> M.insertWith keep k v a) acc
      [ (p, ((weight cs, i), v)) | s <- sels, Just cs <- [compound s], all (matches el) cs, (p, v) <- ds ]
    keep new old = if fst new >= fst old then new else old

conditions :: [(String, El -> El)]
conditions =
  [ ("hover", \e -> e {pseudos = "hover" : pseudos e})
  , ("active", \e -> e {pseudos = "active" : pseudos e})
  , ("focus", \e -> e {pseudos = "focus-visible" : pseudos e})
  , ("pressed", \e -> e {attrs = ("aria-pressed", "true") : attrs e})
  , ("selected", \e -> e {attrs = ("aria-selected", "true") : attrs e}) ]

scenarios :: Component -> [(String, El)]
scenarios c =
  [ (unwords (map fst sub), foldr (\(_, f) e -> f e) (El ("rk-" ++ slug c) [] []) sub) | sub <- subsequences conditions ]

-- | Signals that have a dedicated text colour: every @X@ for which a @--rasika-semantic-on-X@ token is used.
onSignals :: [String]
onSignals = [drop (length "var(--rasika-semantic-on-") (take (length v - 1) v) | Rule _ ds <- rules, (p, v) <- ds, p == "color", "var(--rasika-semantic-on-" `isPrefixOf` v]

fillOf :: String -> String
fillOf x = "var(--rasika-semantic-" ++ x ++ ")"

cascadeSpec :: Spec
cascadeSpec = describe "generated CSS cascade" $ do
  it "every generated selector is understood by the model (the test cannot be silently vacuous)" $ do
    length rules `shouldSatisfy` (> 100)
    all (all (isJust . compound) . selectors) rules `shouldBe` True

  it "a fill and its text colour always come from the same pairing, for every component under every combination of states" $
    sequence_
      [ unless (ok (bg, fg)) (expectationFailure (label ++ ": " ++ show (bg, fg)))
      | c <- everything, (state, el) <- scenarios c
      , let r = resolve el
            bg = fromMaybe "" (M.lookup "background" r)
            fg = fromMaybe "" (M.lookup "color" r)
            label = show c ++ " [" ++ state ++ "]"
      ]

  it "the original defect: a hovered, pressed button is violet with its on-violet text, never raised with on-violet text" $ do
    let r = resolve (El "rk-button" [] ["hover", "active"])
    M.lookup "background" r `shouldBe` Just (fillOf "action")
    M.lookup "color" r `shouldBe` Just (fillOf "on-action")

  it "hover never outranks a state hook" $ do
    let ws = [(s, weight cs) | Rule sels _ <- rules, s <- sels, Just cs <- [compound s]]
        isHover s = ":where(:hover" `isInfixOf` s
        hover = [w | (s, w) <- ws, isHover s]
        hooks = [w | (s, w) <- ws, not (isHover s), any (`isInfixOf` s) ["[", ":active", ":focus-visible"]]
    hover `shouldSatisfy` (not . null)
    hooks `shouldSatisfy` (not . null)
    maximum hover `shouldSatisfy` (< minimum hooks)

  it "only things a pointer presses use :active: containers, inputs and editors are never repainted by a held mouse button" $ do
    let activeOn c = or [":active" `isInfixOf` s | Rule sels _ <- rules, s <- sels, (".rk-" ++ slug c) `isPrefixOf` s]
        pressed = [c | c <- everything, activeOn c]
    pressed `shouldSatisfy` (Button `elem`)
    pressed `shouldSatisfy` all (`elem` [Button, PrimaryButton, IconButton, Tab])
  where
    -- Text on a signal fill is that signal's on-colour, and an on-colour appears only over its own signal.
    ok (bg, fg) = and [fg == fillOf ("on-" ++ x) | x <- onSignals, bg == fillOf x]
                  && and [bg == fillOf x | x <- onSignals, fg == fillOf ("on-" ++ x)]
