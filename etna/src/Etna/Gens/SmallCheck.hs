{-# LANGUAGE FlexibleInstances    #-}
{-# LANGUAGE FlexibleContexts     #-}
{-# LANGUAGE MultiParamTypeClasses #-}
module Etna.Gens.SmallCheck where

import qualified Test.SmallCheck.Series as SC

import Etna.Properties

------------------------------------------------------------------------------
-- Variant 1: an apostrophe-bearing printable string. The HTML-soup
-- alphabet covers the markup-flavoured characters (whitespace, ampersand,
-- angle-brackets, double-quote, slash, hyphen, hash, semicolon) that real
-- HTML/XML text bodies contain. SmallCheck enumerates depth-bounded
-- strings, so widening the alphabet directly increases the search space.
------------------------------------------------------------------------------

series_escape_quote_apostrophe_safe :: Monad m => SC.Series m QuoteSafeArgs
series_escape_quote_apostrophe_safe = do
  prefix <- shortString
  suffix <- shortString
  pure (QuoteSafeArgs (prefix ++ "'" ++ suffix))
  where
    -- Hand-rolled small-depth strings (length 0-3) drawn from a wider
    -- HTML-flavoured pool. Length is bounded by depth.
    shortString :: Monad m => SC.Series m String
    shortString = pure "" SC.\/ fmap (:[]) charSeries
              SC.\/ (do a <- charSeries
                        b <- charSeries
                        pure [a, b])
              SC.\/ (do a <- charSeries
                        b <- charSeries
                        c <- charSeries
                        pure [a, b, c])

    charSeries :: Monad m => SC.Series m Char
    charSeries =
            pure 'a' SC.\/ pure 'b' SC.\/ pure 'z'
      SC.\/ pure '0' SC.\/ pure '9'
      SC.\/ pure '<' SC.\/ pure '>'
      SC.\/ pure '&' SC.\/ pure ';'
      SC.\/ pure '"' SC.\/ pure '/'
      SC.\/ pure '-' SC.\/ pure '#'
      SC.\/ pure '!' SC.\/ pure ' '

------------------------------------------------------------------------------
-- Variant 2: hex digit strings of length 1-4. Mixed lower/upper case
-- with the full hex alphabet so the buggy lowercase-only branch is
-- exercised on a realistic span of numeric-entity hex inputs.
------------------------------------------------------------------------------

series_lookup_numeric_entity_case_insensitive_prefix
  :: Monad m => SC.Series m HexEntityArgs
series_lookup_numeric_entity_case_insensitive_prefix = do
  d  <- pure 1 SC.\/ pure 2 SC.\/ pure 3 SC.\/ pure 4
  ds <- replicateSeries d hexSeries
  pure (HexEntityArgs ds)
  where
    hexSeries :: Monad m => SC.Series m Char
    hexSeries =
            pure '0' SC.\/ pure '1' SC.\/ pure '4' SC.\/ pure '9'
      SC.\/ pure 'a' SC.\/ pure 'b' SC.\/ pure 'c' SC.\/ pure 'd'
      SC.\/ pure 'e' SC.\/ pure 'f'
      SC.\/ pure 'A' SC.\/ pure 'B' SC.\/ pure 'C' SC.\/ pure 'D'
      SC.\/ pure 'E' SC.\/ pure 'F'

    replicateSeries :: Monad m => Int -> SC.Series m a -> SC.Series m [a]
    replicateSeries 0 _ = pure []
    replicateSeries n s = do
      x  <- s
      xs <- replicateSeries (n - 1) s
      pure (x : xs)

------------------------------------------------------------------------------
-- Variant 3: a non-negative Integer drawn from a span that interleaves
-- in-range chars (where the buggy build returns Just c safely) with
-- a wide range of out-of-range values that exercise the unguarded
-- chr call. The list is enumerated in order, so SmallCheck's depth
-- bound naturally explores the in-range cases first, then crosses
-- the maxBound :: Char threshold (1114111).
------------------------------------------------------------------------------

series_lookup_numeric_entity_no_crash
  :: Monad m => SC.Series m OobNumericArgs
series_lookup_numeric_entity_no_crash =
  fmap OobNumericArgs $
        pure 0
   SC.\/ pure 1
   SC.\/ pure 65            -- 'A'
   SC.\/ pure 97            -- 'a'
   SC.\/ pure 0x2603        -- '☃' (snowman, in BMP)
   SC.\/ pure 0xFFFD        -- replacement char
   SC.\/ pure 0x10000       -- first non-BMP code point
   SC.\/ pure 0x10FFFF      -- maxBound :: Char (1114111)
   SC.\/ pure 0x110000      -- one above maxBound (1114112)
   SC.\/ pure 0x200000      -- 2x maxBound
   SC.\/ pure 0x80000000    -- 31-bit boundary
   SC.\/ pure 0x100000000   -- 32-bit boundary
   SC.\/ pure 999999999999999
   SC.\/ pure 89439085908539082
