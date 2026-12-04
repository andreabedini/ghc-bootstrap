-- The install check of ghc610mhs.inst while it has base only: common/test/T3.hs
-- without Data.Map. Sorting, Integer through GMP, Int bounds, Double
-- show/read/round, a caught divide by zero, and the length of 1000!.
-- Expected output: Hello.out.
import Data.List (sort)
import Control.Exception (evaluate, try, SomeException)
main :: IO ()
main = do
  putStrLn "hello from a ghc built by mhs"
  print (sort [3,1,2 :: Int])
  print (2 ^ (200 :: Int) :: Integer, minBound :: Int, maxBound :: Int)
  print (show (1.5 :: Double), read "2.25" :: Double, round (2.5 :: Double) :: Int)
  r <- try (evaluate (1 `div` (0 :: Int))) :: IO (Either SomeException Int)
  print r
  print (length (show (product [1..1000 :: Integer])))
