module Etna.Gens.Falsify where

import           Data.List.NonEmpty             (NonEmpty (..))
import qualified Test.Falsify.Generator         as F
import qualified Test.Falsify.Range             as FR

import Etna.Properties

ne :: [a] -> NonEmpty a
ne []     = error "Etna.Gens.Falsify.ne: empty"
ne (x:xs) = x :| xs

-- | Wide printable-ASCII pool. Mirrors upstream tagsoup's HTML Arbitrary
-- alphabet plus full punctuation/whitespace coverage so generated
-- strings look like real HTML/XML text bodies.
htmlAsciiPool :: [Char]
htmlAsciiPool =
  ['a' .. 'z'] ++ ['A' .. 'Z'] ++ ['0' .. '9'] ++
  " \t!\"#$%&'()*+,-./:;<=>?@[]^_`{|}~"

gen_escape_quote_apostrophe_safe :: F.Gen QuoteSafeArgs
gen_escape_quote_apostrophe_safe = do
  bodyLen <- F.integral (FR.between (0 :: Word, 31))
  body    <- F.list (FR.between (0 :: Word, bodyLen)) (F.elem (ne htmlAsciiPool))
  -- 1-3 apostrophes injected at random positions so the property never
  -- discards on the no-quote branch.
  k       <- F.integral (FR.between (1 :: Word, 3))
  let bodyLenInt = fromIntegral (length body) :: Word
  positions <- F.list (FR.between (k, k))
                       (F.integral (FR.between (0 :: Word, bodyLenInt)))
  let with = insertManyAt (map fromIntegral positions) '\'' body
  pure (QuoteSafeArgs (take 32 with))
  where
    insertManyAt :: [Int] -> Char -> String -> String
    insertManyAt ps c xs =
      foldl (\acc p -> take p acc ++ [c] ++ drop p acc) xs (reverseSort ps)
    reverseSort = foldr ins []
    ins x []     = [x]
    ins x (y:ys) = if x >= y then x : y : ys else y : ins x ys

-- | Hex digit strings of length 1-6 (covers up to U+10FFFF).
gen_lookup_numeric_entity_case_insensitive_prefix :: F.Gen HexEntityArgs
gen_lookup_numeric_entity_case_insensitive_prefix = do
  ds <- F.list (FR.between (1 :: Word, 6)) (F.elem (ne hexPool))
  pure (HexEntityArgs ds)
  where
    hexPool = ['0' .. '9'] ++ ['a' .. 'f'] ++ ['A' .. 'F']

-- | Non-negative integer with uniform digit count 1..19, so most draws
-- fall above 1114111 (the chr-overflow threshold).
gen_lookup_numeric_entity_no_crash :: F.Gen OobNumericArgs
gen_lookup_numeric_entity_no_crash = do
  k  <- F.integral (FR.between (1 :: Word, 19))
  hd <- F.elem (ne ['1' .. '9'])
  let rest = max 0 (fromIntegral k - 1) :: Word
  rs <- F.list (FR.between (rest, rest)) (F.elem (ne ['0' .. '9']))
  let parsed = readDigits (hd : rs)
  pure (OobNumericArgs parsed)
  where
    readDigits :: String -> Integer
    readDigits []     = 0
    readDigits (c:cs) = foldl (\acc d -> acc * 10 + toInt d) (toInt c) cs
    toInt c = fromIntegral (fromEnum c - fromEnum '0')
