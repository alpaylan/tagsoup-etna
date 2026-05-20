module Etna.Gens.Hedgehog where

import           Hedgehog        (Gen)
import qualified Hedgehog.Gen    as Gen
import qualified Hedgehog.Range  as Range

import Etna.Properties

-- | Wide printable-ASCII pool. Mirrors upstream tagsoup's HTML Arbitrary
-- alphabet plus full punctuation/whitespace coverage so generated
-- strings look like real HTML/XML text bodies.
htmlAsciiPool :: [Char]
htmlAsciiPool =
  ['a' .. 'z'] ++ ['A' .. 'Z'] ++ ['0' .. '9'] ++
  " \t!\"#$%&'()*+,-./:;<=>?@[]^_`{|}~"

gen_escape_quote_apostrophe_safe :: Gen QuoteSafeArgs
gen_escape_quote_apostrophe_safe = do
  body <- Gen.string (Range.linear 0 31) (Gen.element htmlAsciiPool)
  -- Force 1-3 apostrophes at random positions so the property exercises
  -- both the single- and multi-quote branches without ever discarding.
  k <- Gen.int (Range.linear 1 3)
  positions <- Gen.list (Range.singleton k)
                        (Gen.int (Range.linear 0 (length body)))
  let with = insertManyAt positions '\'' body
  pure (QuoteSafeArgs (take 32 with))
  where
    insertManyAt :: [Int] -> Char -> String -> String
    insertManyAt ps c xs =
      foldl (\acc p -> take p acc ++ [c] ++ drop p acc) xs (reverseSort ps)
    reverseSort = foldr ins []
    ins x []     = [x]
    ins x (y:ys) = if x >= y then x : y : ys else y : ins x ys

-- | Hex digits: cover 1-6 digit strings so values span up to U+10FFFF.
gen_lookup_numeric_entity_case_insensitive_prefix :: Gen HexEntityArgs
gen_lookup_numeric_entity_case_insensitive_prefix = do
  ds <- Gen.string (Range.linear 1 6) (Gen.element hexPool)
  pure (HexEntityArgs ds)
  where
    hexPool = ['0' .. '9'] ++ ['a' .. 'f'] ++ ['A' .. 'F']

-- | Wide non-negative integer span. Uniform digit count in 1..19 means
-- ~70% of draws fall above 1114111 (the chr overflow threshold) while
-- still routinely exercising small in-range values.
gen_lookup_numeric_entity_no_crash :: Gen OobNumericArgs
gen_lookup_numeric_entity_no_crash = do
  k  <- Gen.int (Range.linear 1 19)
  hd <- Gen.element ['1' .. '9']
  rs <- Gen.list (Range.singleton (k - 1)) (Gen.element ['0' .. '9'])
  let parsed = readDigits (hd : rs)
  pure (OobNumericArgs parsed)
  where
    readDigits :: String -> Integer
    readDigits []     = 0
    readDigits (c:cs) = foldl (\acc d -> acc * 10 + toInt d) (toInt c) cs
    toInt c = fromIntegral (fromEnum c - fromEnum '0')
