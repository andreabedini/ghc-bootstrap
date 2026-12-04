-- Haskell 98's List, as ghc622/shims-h98/List.hs, minus Data.List's
-- singleton: Haskell 98's List had none, and GHC 6.10.4's Util defines one,
-- so modules importing both would see an ambiguous name.
module List(module Data.List) where
import Data.List hiding (singleton)
