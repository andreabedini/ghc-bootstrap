-- What GHC 6.10.4's SysTools takes from System.Process and
-- System.Posix.Internals that MicroHs does not have.
--
-- SysTools runs gcc, cpp and the rest through runInteractiveProcess with a
-- reader thread per output pipe. Under mhs its builderMainLoop calls
-- runProcessToFile instead: ghc610_run (cbits610.c) forks, sends stdout and
-- stderr to one file and waits, and SysTools parses that file afterwards.
module ProcessCompat(
  runProcessToFile, c_getpid,
  ) where

import Foreign.C.String (CString, newCString)
import Foreign.C.Types (CInt(..))
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (withArray0)
import Foreign.Ptr (Ptr, nullPtr)
import System.Exit (ExitCode(..))

foreign import ccall "ghc610_run" c_run :: CString -> Ptr CString -> Ptr CString -> CString -> IO Int
foreign import ccall "getpid" c_getpid :: IO CInt

-- | Run a program (searched in PATH) with its arguments, in the given
-- environment or the inherited one, with stdout and stderr both written to
-- the file. ExitFailure 127 if it could not be run, as rawSystem's.
runProcessToFile :: FilePath -> [String] -> Maybe [(String, String)] -> FilePath -> IO ExitCode
runProcessToFile pgm args mb_env out = do
  cpgm  <- newCString pgm
  cargs <- mapM newCString (pgm : args)
  cenv  <- maybe (return []) (mapM (\(k, v) -> newCString (k ++ "=" ++ v))) mb_env
  cout  <- newCString out
  rc <- withArray0 nullPtr cargs $ \argv ->
          case mb_env of
            Nothing -> c_run cpgm argv nullPtr cout
            Just _  -> withArray0 nullPtr cenv $ \envp -> c_run cpgm argv envp cout
  mapM_ free (cpgm : cout : cargs ++ cenv)
  case rc of
    0          -> return ExitSuccess
    n | n < 0  -> ioError (userError ("runProcessToFile " ++ pgm ++ ": fork, wait or signal"))
      | otherwise -> return (ExitFailure n)
