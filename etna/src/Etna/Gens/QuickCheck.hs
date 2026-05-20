module Etna.Gens.QuickCheck where

import qualified Test.QuickCheck as QC

import Etna.Properties

------------------------------------------------------------------------------
-- Variant 1: HTML-soup-shaped printable string biased to contain at least
-- one apostrophe somewhere. The character pool spans the printable ASCII
-- range (HTML/XML text bodies, attribute values, CDATA, etc.) plus a few
-- markup-flavoured fragments mirroring upstream tagsoup's HTML Arbitrary
-- (test/TagSoup/Test.hs: `frags = " \n!-</>#&;xy01[]?'\""`).
--
-- The apostrophe is injected at a random position so the property never
-- discards on length grounds, but the surrounding characters are otherwise
-- drawn from a realistic HTML-text alphabet so the bug surfaces on
-- library-faithful input rather than hand-crafted bug bait.
------------------------------------------------------------------------------

-- | Wide printable-ASCII pool covering letters, digits, whitespace, and
-- the punctuation that real HTML/XML text bodies contain.
htmlAsciiPool :: [Char]
htmlAsciiPool =
  ['a' .. 'z'] ++ ['A' .. 'Z'] ++ ['0' .. '9'] ++
  " \t!\"#$%&'()*+,-./:;<=>?@[]^_`{|}~"

gen_escape_quote_apostrophe_safe :: QC.Gen QuoteSafeArgs
gen_escape_quote_apostrophe_safe = do
  n     <- QC.choose (0, 31)
  body  <- QC.vectorOf n (QC.elements htmlAsciiPool)
  -- Number of forced apostrophes: 1, 2, or 3 (small bias so multi-quote
  -- inputs are also exercised; the property checks the count).
  k     <- QC.choose (1 :: Int, 3)
  positions <- QC.vectorOf k (QC.choose (0, n))
  let with = insertManyAt positions '\'' body
  pure (QuoteSafeArgs (take 32 with))
  where
    -- Insert character c at each position in ps (positions are wrt the
    -- original list; sort descending so each insertion doesn't shift
    -- subsequent indices).
    insertManyAt :: [Int] -> Char -> String -> String
    insertManyAt ps c xs =
      foldl (\acc p -> take p acc ++ [c] ++ drop p acc) xs (reverseSort ps)
    reverseSort = foldr ins []
    ins x []     = [x]
    ins x (y:ys) = if x >= y then x : y : ys else y : ins x ys

------------------------------------------------------------------------------
-- Variant 2: 1-6 hex digits (covers the full Unicode plane up to U+10FFFF).
-- Mixed lower/upper case so the buggy lowercase-only branch is exercised.
------------------------------------------------------------------------------

gen_lookup_numeric_entity_case_insensitive_prefix
  :: QC.Gen HexEntityArgs
gen_lookup_numeric_entity_case_insensitive_prefix = do
  n  <- QC.choose (1, 6)
  ds <- QC.vectorOf n (QC.elements hexPool)
  pure (HexEntityArgs ds)
  where
    hexPool = ['0' .. '9'] ++ ['a' .. 'f'] ++ ['A' .. 'F']

------------------------------------------------------------------------------
-- Variant 3: a non-negative Integer drawn from a wide log-scale span. We
-- pick the digit count uniformly in [1, 19] so values cover everything
-- from a single digit through 10^18. The threshold for hitting the bug is
-- 1114112 (7 digits), so a uniform pick of digit count keeps roughly
-- 13/19 of generations in the bug-triggering range.
------------------------------------------------------------------------------

gen_lookup_numeric_entity_no_crash :: QC.Gen OobNumericArgs
gen_lookup_numeric_entity_no_crash = do
  k  <- QC.choose (1 :: Int, 19)
  -- Leading digit must be non-zero so the rendered digit string has the
  -- intended length (otherwise show :: Integer drops the leading 0s).
  hd <- QC.elements ['1' .. '9']
  rs <- QC.vectorOf (k - 1) (QC.elements ['0' .. '9'])
  let parsed = readDigits (hd : rs)
  pure (OobNumericArgs parsed)
  where
    readDigits :: String -> Integer
    readDigits []     = 0
    readDigits (c:cs) = foldl (\acc d -> acc * 10 + toInt d) (toInt c) cs
    toInt c = fromIntegral (fromEnum c - fromEnum '0')
