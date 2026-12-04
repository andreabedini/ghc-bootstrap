#!/bin/sh
# The probe's mhs: the chain's MicroHs 0.17.0.0 (`nix-build -A mhs`, with its
# two GC patches) plus mhs-patches/*.patch, built as mhs/default.nix builds
# generation 2 (the store mhs compiles MicroHs.Main) into mhs-rec/bin/mhs,
# which runs in place. Outside Nix so the chain's mhs keeps its hash.
#   MHS=/nix/store/...-mhs-0.17.0.0/bin/mhs sh build/probe610/build-mhs.sh
#
# 0003: dsUpdateCase (record update on a polymorphic type) gave a constructor
#   without fields the arm `x -> x` in constructor order, so when one came
#   first the update did nothing: `data R a = A | R { x :: a, y :: Int }`,
#   `(R 'c' 1) { y = 2 }` gives y = 1. GHC's Pat id starts with WildPat, so
#   its pattern checker saw variables under constructors unsimplified.
#   Open upstream (checked 2026-12-04 on master).
# 0004: upstream 16fc60ec (2026-11-20, after v0.17.0.0): mark never set
#   arr->marked for an empty array, so the sweep freed live empty arrays;
#   GHC 6.10.4 compiling ghc-prim's GHC.Tuple then segfaulted in mark.
set -eu
R="${GHC_BOOTSTRAP_ROOT:?}"; P="$R/build/probe610"
MHS="${MHS:?set MHS to the store mhs binary}"
SRC="$(dirname "$(dirname "$MHS")")"
W="$P/mhs-rec"
rm -rf "$W"; cp -r "$SRC" "$W"; chmod -R u+w "$W"
for p in "$P"/mhs-patches/*.patch; do (cd "$W" && patch -p0 < "$p"); done
ulimit -s unlimited 2>/dev/null || ulimit -s 4000000
cd "$W"
rm -f bin/mhs
MHSDIR="$W" "$MHS" -i -imhs -isrc -ilib MicroHs.Main -ogenerated/mhs-rec.c
cc -w -O1 -Isrc/runtime -Isrc/runtime/unix \
   src/runtime/main.c src/runtime/eval.c generated/mhs-rec.c -lm -o bin/mhs
ls -la "$W/bin/mhs"
