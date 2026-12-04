-- Data.Tree from containers, which MicroHs does not ship: the definitions
-- of the version GHC 6.10.4 came with (containers 0.2), without the
-- Foldable, Traversable and Typeable instances nothing here needs.
module Data.Tree(
  Tree(..), Forest,
  flatten, levels,
  unfoldTree, unfoldForest,
  drawTree, drawForest,
  ) where

data Tree a = Node { rootLabel :: a, subForest :: Forest a }
  deriving (Eq, Read, Show)

type Forest a = [Tree a]

instance Functor Tree where
  fmap f (Node x ts) = Node (f x) (map (fmap f) ts)

flatten :: Tree a -> [a]
flatten t = squish t []
  where squish (Node x ts) xs = x : foldr squish xs ts

levels :: Tree a -> [[a]]
levels t = map (map rootLabel) $ takeWhile (not . null) $ iterate (concatMap subForest) [t]

unfoldTree :: (b -> (a, [b])) -> b -> Tree a
unfoldTree f b = let (a, bs) = f b in Node a (unfoldForest f bs)

unfoldForest :: (b -> (a, [b])) -> [b] -> Forest a
unfoldForest f = map (unfoldTree f)

drawTree :: Tree String -> String
drawTree = unlines . draw

drawForest :: Forest String -> String
drawForest = unlines . map drawTree

draw :: Tree String -> [String]
draw (Node x ts0) = x : drawSubTrees ts0
  where
    drawSubTrees [] = []
    drawSubTrees [t] = "|" : shift "`- " "   " (draw t)
    drawSubTrees (t:ts) = "|" : shift "+- " "|  " (draw t) ++ drawSubTrees ts
    shift first other = zipWith (++) (first : repeat other)
