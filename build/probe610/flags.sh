# Sourced by probe.sh and one.sh: the cpp defines and the search path.
# Needs R, P, T and C set.
HSCPP="-D__GLASGOW_HASKELL__=610 -DSTAGE=1 -DOMIT_NATIVE_CODEGEN"
INC="-i$P/shims610 -i$P/hsboot -i$R/common/shims -i$R/ghc622/shims-ghc"
for d in "$C"/*/; do
  case "$d" in */ghci/|*/nativeGen/|*/stage1/) continue ;; esac
  INC="$INC -i${d%/}"
done
INC="$INC -i$C -i$T/ghc -i$T/libraries/filepath -i$T/libraries/Cabal -i$T/libraries/hpc -i$T/libraries/pretty -i$R/ghc622/shims-h98"
INC="$INC -I$C -I$C/stage1 -I$T/includes"

