-- GHC 6.10.4's FastFunctions for mhs. The original works on GHC's IO
-- representation (IO (\s -> (# s, r #))) and Addr# indexing; here FastPtr is
-- Ptr Word8 (GHC.Exts shim) and the reads go through Storable.
module FastFunctions (
    unsafeChr, inlinePerformIO, unsafeDupableInterleaveIO,
    indexWord8OffFastPtr,
    indexWord8OffFastPtrAsFastChar, indexWord8OffFastPtrAsFastInt,
    global, Global
  ) where

import FastTypes
import Data.IORef
import Data.Word
import Data.Char (chr)
import Foreign.Storable (peekByteOff)
import System.IO.Unsafe

unsafeChr :: Int -> Char
unsafeChr = chr

inlinePerformIO :: IO a -> a
inlinePerformIO = unsafePerformIO

unsafeDupableInterleaveIO :: IO a -> IO a
unsafeDupableInterleaveIO = unsafeInterleaveIO

indexWord8OffFastPtr :: FastPtr Word8 -> FastInt -> Word8
indexWord8OffFastPtr p i = inlinePerformIO (peekByteOff p i)

indexWord8OffFastPtrAsFastChar :: FastPtr Word8 -> FastInt -> FastChar
indexWord8OffFastPtrAsFastChar p i = chr (fromIntegral (indexWord8OffFastPtr p i))

indexWord8OffFastPtrAsFastInt :: FastPtr Word8 -> FastInt -> FastInt
indexWord8OffFastPtrAsFastInt p i = fromIntegral (indexWord8OffFastPtr p i)

type Global a = IORef a
global :: a -> Global a
global a = unsafePerformIO (newIORef a)
