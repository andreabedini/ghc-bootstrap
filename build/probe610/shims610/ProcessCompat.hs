-- What GHC 6.10.4's SysTools takes from System.Process and
-- System.Posix.Internals that MicroHs does not have.
--
-- runInteractiveProcess is a typed stub for the typecheck probe: it fails
-- when called. A working version (for running gcc and friends) can follow
-- Cabal's non-GHC branch, system with redirection to temporary files.
module ProcessCompat(
  ProcessHandle, runInteractiveProcess, getProcessExitCode, c_getpid,
  ) where

import Foreign.C.Types (CInt(..))
import System.Exit (ExitCode)
import System.IO (Handle)

data ProcessHandle = ProcessHandle

runInteractiveProcess :: FilePath -> [String] -> Maybe FilePath -> Maybe [(String, String)]
                      -> IO (Handle, Handle, Handle, ProcessHandle)
runInteractiveProcess pgm _ _ _ =
  ioError (userError ("runInteractiveProcess " ++ pgm ++ ": not implemented under MicroHs"))

getProcessExitCode :: ProcessHandle -> IO (Maybe ExitCode)
getProcessExitCode _ = ioError (userError "getProcessExitCode: not implemented under MicroHs")

foreign import ccall "getpid" c_getpid :: IO CInt
