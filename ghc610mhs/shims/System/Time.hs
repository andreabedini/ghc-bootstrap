-- old-time's System.Time, as far as GHC 6.10.4's compiler and hpc use it:
-- ClockTime with its TOD constructor (seconds, picoseconds), as old-time
-- defines it, and getClockTime. MicroHs has no time library; the clock comes
-- from time(2) through the FFI, so the picoseconds are always 0.
module System.Time(ClockTime(..), getClockTime) where
import Foreign.Ptr(Ptr, nullPtr)
import Foreign.C.Types(CLong(..))

data ClockTime = TOD Integer Integer deriving (Eq, Ord, Show)

foreign import ccall "time" c_time :: Ptr CLong -> IO CLong

getClockTime :: IO ClockTime
getClockTime = do
  t <- c_time nullPtr
  return (TOD (toInteger t) 0)
