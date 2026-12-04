-- The System.Directory functions GHC 6.10.4 and its Cabal use that MicroHs's
-- System.Directory leaves out (they are commented out of its export list).
-- An importer keeps its System.Directory import for the rest and imports
-- these from here.
module DirectoryCompat(
  getModificationTime,
  renameFile, removeDirectory, removeDirectoryRecursive,
  findExecutable, getAppUserDataDirectory,
  ) where

import Control.Monad (forM_, when)
import Foreign.C.String (CString, withCString)
import Foreign.C.Types (CInt(..))
import System.Directory (doesDirectoryExist, doesFileExist, getDirectoryContents, removeFile)
import System.Environment (getEnv)
import System.Time (ClockTime)

foreign import ccall "rename" c_rename :: CString -> CString -> IO CInt
foreign import ccall "rmdir"  c_rmdir  :: CString -> IO CInt

check :: String -> FilePath -> IO CInt -> IO ()
check what path act = do
  r <- act
  when (r /= 0) $ ioError (userError (what ++ ": failed on " ++ path))

-- No stat in MicroHs. Compiling never calls it; --make's recompilation
-- check does, and would need a stat primitive.
getModificationTime :: FilePath -> IO ClockTime
getModificationTime _ = ioError (userError "getModificationTime: no stat in MicroHs")

renameFile :: FilePath -> FilePath -> IO ()
renameFile from to =
  withCString from $ \f -> withCString to $ \t -> check "renameFile" from (c_rename f t)

removeDirectory :: FilePath -> IO ()
removeDirectory d = withCString d $ \p -> check "removeDirectory" d (c_rmdir p)

removeDirectoryRecursive :: FilePath -> IO ()
removeDirectoryRecursive d = do
  es <- getDirectoryContents d
  forM_ [e | e <- es, e /= ".", e /= ".."] $ \e -> do
    let p = d ++ "/" ++ e
    isDir <- doesDirectoryExist p
    if isDir then removeDirectoryRecursive p else removeFile p
  removeDirectory d

findExecutable :: String -> IO (Maybe FilePath)
findExecutable name
  | '/' `elem` name = do ok <- doesFileExist name
                         return (if ok then Just name else Nothing)
  | otherwise = do
      path <- getEnv "PATH"
      go (splitPath path)
  where
    go [] = return Nothing
    go (d:ds) = do
      let p = (if null d then "." else d) ++ "/" ++ name
      ok <- doesFileExist p
      if ok then return (Just p) else go ds
    splitPath s = case break (== ':') s of
      (a, [])     -> [a]
      (a, _:rest) -> a : splitPath rest

getAppUserDataDirectory :: String -> IO FilePath
getAppUserDataDirectory app = do
  home <- getEnv "HOME"
  return (home ++ "/." ++ app)
