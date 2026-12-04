-- Haskell 98's IO module, as ghc622/shims-h98/IO.hs, plus the bracket and
-- bracket_ that Haskell 98's IO exported and GHC 6.10.4's CodeOutput uses.
-- Control.Exception's catch every exception, Haskell 98's only IOErrors;
-- the cleanup runs either way.
module IO(module System.IO, module System.IO.Error, bracket, bracket_) where
import System.IO
import System.IO.Error
import Control.Exception (bracket, bracket_)
