module GHC.IOBase(IO, IOErrorType(..), unsafePerformIO, unsafeInterleaveIO,
                  unsafeDupableInterleaveIO, unsafeDupablePerformIO) where
import System.IO.Error(IOErrorType(..))
import System.IO.Unsafe(unsafePerformIO, unsafeInterleaveIO)
unsafeDupableInterleaveIO :: IO a -> IO a
unsafeDupableInterleaveIO = unsafeInterleaveIO
unsafeDupablePerformIO :: IO a -> a
unsafeDupablePerformIO = unsafePerformIO
