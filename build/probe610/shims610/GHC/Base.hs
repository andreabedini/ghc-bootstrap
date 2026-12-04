module GHC.Base(module GHC.Exts, unsafeChr) where
import GHC.Exts
import Data.Char(chr)
unsafeChr :: Int -> Char
unsafeChr = chr
