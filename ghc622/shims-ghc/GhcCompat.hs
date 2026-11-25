-- Names GHC 6.2.2's compiler expects from the Prelude that modern base has
-- moved or dropped, and the helpers the ghc622 patches call. HsVersions.h
-- imports this into every module that includes it, so there is one place to
-- record base drift rather than a patch per site.
--
-- The rule (DECISIONS.md D12): reproduce the *old* behaviour here rather than
-- adapt GHC's source to the new one, so the compiler's source keeps diffing
-- cleanly against the shipped tarball.
module GhcCompat(catch, genSym, castFloatToInt, castDoubleToInts, fixIO,
                 -- The boxing constructors, for modules that use them without
                 -- importing GlaExts themselves.
                 pattern I#, pattern C#, pattern W#, pattern F#, pattern D#) where

import GlaExts(pattern I#, pattern C#, pattern W#, pattern F#, pattern D#)

import System.IO.Error(catchIOError)
import Data.Double(castDoubleToWord64)
import Data.Float(castFloatToWord32)
import Data.Bits((.&.), shiftR)
import Data.IORef
import System.IO.Unsafe(unsafePerformIO, unsafeInterleaveIO)

-- Haskell 98's Prelude.catch, removed when exceptions were generalised.
catch :: IO a -> (IOError -> IO a) -> IO a
catch = catchIOError

-- GHC gets fresh unique numbers from the RTS's C counter genSymZh (patch
-- 0006). Same counter, in Haskell. It is the hottest allocation in the
-- compiler ("one of the most hammered bits", says UniqSupply), so it stays a
-- plain IORef bump rather than anything cleverer.
{-# NOINLINE symCounter #-}
symCounter :: IORef Int
symCounter = unsafePerformIO (newIORef 0)

genSym :: IO Int
genSym = do
  n <- readIORef symCounter
  writeIORef symCounter (n + 1)
  return n

-- PprAbsC emits floating literals as the integers with the same bit pattern
-- (patch 0018). GHC does it by writing a Float into an unboxed array and
-- reading an Int back out, which MicroHs has no equivalent of. MicroHs has
-- the casts directly.
castFloatToInt :: Float -> Int
castFloatToInt f = fromIntegral (castFloatToWord32 f)

-- Two Ints when a Double takes two words, one when it takes one.
castDoubleToInts :: Bool -> Double -> [Int]
castDoubleToInts big d
  | big       = [ fromIntegral (w .&. 0xffffffff), fromIntegral (w `shiftR` 32) ]
  | otherwise = [ fromIntegral w ]
  where w = castDoubleToWord64 d

-- The value-recursion combinator for IO, used by TcRnTypes.fixM to tie the
-- knot when typechecking recursive groups (through IOExts).
--
-- The obvious `fixIO k = fix (\ ~m -> m >>= k)` typechecks and *diverges*:
-- running the action requires the action, which is its own fixpoint. The real
-- definition needs a cell plus lazy IO, so that `k` receives a thunk which is
-- only forced after `k` has produced the answer. Getting this wrong cost a
-- silent infinite loop that looked like a stack-size problem.
fixIO :: (a -> IO a) -> IO a
fixIO k = do
  ref <- newIORef (error "fixIO: the computation forced its own result")
  ans <- unsafeInterleaveIO (readIORef ref)
  r <- k ans
  writeIORef ref r
  return r
