-- hashString as base-3's Data.HashTable defined it (golden-ratio multiply).
module Data.HashTable(hashString) where
import Data.Int(Int32)
import Data.Char(ord)
hashString :: String -> Int32
hashString = foldl f golden
  where f m c = fromIntegral (ord c) * magic + hashInt32 m
        magic = 0xdeadbeef
        golden = 1013904242
        hashInt32 x = x * golden
