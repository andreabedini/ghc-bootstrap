-- GHC.Exts for GHC 6.10.4's compiler on mhs: 6.2.2's GlaExts (unboxed types
-- as aliases of the boxed ones, boxing constructors as identity pattern
-- synonyms, primops as the ordinary operations), plus the names 6.10.4 adds.
module GHC.Exts(module GlaExts, unsafeCoerce#, addr2Int#, indexCharOffAddr#,
                lazy, inline,
                uncheckedIShiftL#, uncheckedIShiftRA#, uncheckedIShiftRL#,
                uncheckedShiftRL#, plusAddr#, minusAddr#, indexWord8OffAddr#, pattern Ptr, unpackCString#) where
import GlaExts
import Unsafe.Coerce(unsafeCoerce)
import Foreign.Ptr(ptrToIntPtr, plusPtr, castPtr)
import qualified Foreign.Ptr as FP
import Foreign.Storable(peek)
import Data.Char(chr)
import Foreign.C.String(peekCAString)
import System.IO.Unsafe(unsafePerformIO)

unsafeCoerce# :: a -> b
unsafeCoerce# = unsafeCoerce

addr2Int# :: Addr# -> Int#
addr2Int# p = fromIntegral (ptrToIntPtr p)

indexCharOffAddr# :: Addr# -> Int# -> Char#
indexCharOffAddr# p i = chr (fromIntegral (unsafePerformIO (peek (p `plusPtr` i) :: IO Word8)))

lazy, inline :: a -> a
lazy x = x
inline x = x

uncheckedIShiftL#, uncheckedIShiftRA#, uncheckedIShiftRL# :: Int# -> Int# -> Int#
uncheckedIShiftL# = shiftL
uncheckedIShiftRA# = shiftR
uncheckedIShiftRL# x n = fromIntegral ((fromIntegral x :: Word) `shiftR` n)

uncheckedShiftRL# :: Word# -> Int# -> Word#
uncheckedShiftRL# = shiftR

plusAddr# :: Addr# -> Int# -> Addr#
plusAddr# = plusPtr

minusAddr# :: Addr# -> Addr# -> Int#
minusAddr# a b = fromIntegral (ptrToIntPtr a) - fromIntegral (ptrToIntPtr b)

indexWord8OffAddr# :: Addr# -> Int# -> Word#
indexWord8OffAddr# p i = fromIntegral (unsafePerformIO (peek (p `plusPtr` i) :: IO Word8))

-- GHC's Ptr constructor wraps an Addr#; here Addr# is Ptr Word8, so the
-- constructor is a cast both ways.
pattern Ptr :: Addr# -> FP.Ptr a
pattern Ptr a <- (castPtr -> a) where Ptr a = castPtr a

unpackCString# :: Addr# -> [Char]
unpackCString# p = unsafePerformIO (peekCAString (castPtr p))
