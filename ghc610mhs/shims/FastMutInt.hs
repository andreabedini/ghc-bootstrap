-- GHC 6.10.4's FastMutInt for mhs: its own non-GHC branch (IORefs), with
-- the two slips that branch has fixed (Foreign.Ptr not imported, a Ptr ()
-- returned as a Ptr a).
module FastMutInt(
        FastMutInt, newFastMutInt, readFastMutInt, writeFastMutInt,
        FastMutPtr, newFastMutPtr, readFastMutPtr, writeFastMutPtr
  ) where

import Data.IORef
import Foreign.Ptr

newtype FastMutInt = FastMutInt (IORef Int)

newFastMutInt :: IO FastMutInt
newFastMutInt = fmap FastMutInt (newIORef 0)

readFastMutInt :: FastMutInt -> IO Int
readFastMutInt (FastMutInt r) = readIORef r

writeFastMutInt :: FastMutInt -> Int -> IO ()
writeFastMutInt (FastMutInt r) i = i `seq` writeIORef r i

newtype FastMutPtr = FastMutPtr (IORef (Ptr ()))

newFastMutPtr :: IO FastMutPtr
newFastMutPtr = fmap FastMutPtr (newIORef nullPtr)

readFastMutPtr :: FastMutPtr -> IO (Ptr a)
readFastMutPtr (FastMutPtr r) = fmap castPtr (readIORef r)

writeFastMutPtr :: FastMutPtr -> Ptr a -> IO ()
writeFastMutPtr (FastMutPtr r) p = writeIORef r (castPtr p)
