-- Stand-in for happy's GLR backend.
--
-- happy's LALR path is all the bootstrap needs: every grammar the chain feeds
-- it is an ordinary LALR grammar, and `--glr` is never used. The real
-- ProduceGLRCode.lhs does not compile under mhs, and rather than patch happy's
-- source for a feature we do not use, this module shadows it on the include
-- path (DECISIONS.md D13).
--
-- Same interface, same types; the one entry point refuses at run time. A
-- happy built this way is correct for every grammar that does not pass --glr,
-- and says so loudly for one that does.
module ProduceGLRCode
  ( produceGLRParser
  , DecodeOption(..)
  , FilterOption(..)
  , GhcExts(..)
  , Options
  ) where

import Grammar (Grammar)
import Target ()

data DecodeOption = TreeDecode | LabelDecode
data FilterOption = NoFiltering | UseFiltering
data GhcExts      = NoGhcExts | UseGhcExts String String

type DebugMode = Bool
type Options   = (DecodeOption, FilterOption, GhcExts)

produceGLRParser
  :: FilePath                   -- output file name
  -> String                     -- templates directory
  -> a                          -- ActionTable
  -> b                          -- GotoTable
  -> Maybe String               -- module header
  -> Maybe String               -- user-defined stuff
  -> (DebugMode, Options)
  -> Grammar
  -> IO ()
produceGLRParser _ _ _ _ _ _ _ _ =
  ioError (userError
    "this happy was built without GLR support (happy/noglr)")
