#!/bin/sh
# Reproduce the whole seed chain: C compiler + Hugs source -> MicroHs,
# then verify it against MicroHs's own shipped pre-generated C.
#
# Tested with Fedora 44, GCC 16.2.1, x86_64.
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
MHS=${1:-$ROOT/MicroHs}
# MicroHs/ is the release tarball (SOURCES.md), extracted here if missing.
if [ ! -d "$MHS" ]; then
  tar xzf "$ROOT/MicroHs-0.17.0.0.tar.gz" -C "$ROOT"
  mv "$ROOT/MicroHs-0.17.0.0" "$MHS"
fi
# The runtime patches (D60), unless the tree already has them.
PATCHES=$ROOT/mhs/patches
if patch -s -f -p0 --dry-run -d "$MHS" < "$PATCHES/0001-microhs-array-args-after-gc.patch" >/dev/null; then
  patch -s -p0 -d "$MHS" < "$PATCHES/0001-microhs-array-args-after-gc.patch"
  patch -s -p0 -d "$MHS" < "$PATCHES/0002-microhs-new-array-gccheck.patch"
elif ! patch -s -f -p0 -R --dry-run -d "$MHS" < "$PATCHES/0002-microhs-new-array-gccheck.patch" >/dev/null; then
  echo "$MHS is neither MicroHs 0.17.0.0 nor 0.17.0.0 with mhs/patches" >&2
  exit 1
fi
OUT=${TMPDIR:-/tmp}

# 1. Hugs from source (patches 0002 pattern guards, 0003 stack limits).
"$ROOT/hugs/build-hugs.sh"
PATH=$ROOT/build/hugs/prefix/bin:$PATH
export PATH

# Hugs decodes source text with the locale; MicroHs's sources have non-ASCII.
LANG=C.UTF-8
export LANG

cd "$MHS"
# MicroHs's own hugs/ tree covers what Hugs's 2006 libraries lack (D58).
make mhs.conf

# 2. Generation 1: run the MicroHs compiler *interpreted under Hugs* to emit C
#    for itself.  MAX_EVAL_DEPTH is a guard on C recursion in eval(), so the
#    process needs a matching C stack.
ulimit -s unlimited 2>/dev/null || ulimit -s 4000000
make generated/hmhs.c
make bin/hmhs                     # -> a native mhs built from Hugs alone

# 3. Generation 2 and 3: the fixpoint.
MHSDIR=$PWD ./bin/hmhs -i -imhs -isrc -ilib MicroHs.Main -o"$OUT/mhs2.c"
cc -w -O1 -Isrc/runtime -Isrc/runtime/unix \
   src/runtime/main.c src/runtime/eval.c "$OUT/mhs2.c" -lm -o "$OUT/mhs2"
MHSDIR=$PWD "$OUT/mhs2" -i -imhs -isrc -ilib MicroHs.Main -o"$OUT/mhs3.c"
cmp "$OUT/mhs2.c" "$OUT/mhs3.c" && echo "OK: fixpoint, gen2 == gen3"

# 4. Diverse double compilation: does the seed-derived compiler agree with the
#    one built from the shipped generated/mhs.c?
make bin/mhs
MHSDIR=$PWD ./bin/mhs -i -imhs -isrc -ilib MicroHs.Main -o"$OUT/mhsShipped.c"
cmp "$OUT/mhsShipped.c" "$OUT/mhs2.c" \
  && echo "OK: Hugs-derived and shipped-derived compilers agree byte for byte"

# 5. cpphs, which mhs runs for -XCPP and the build/ scripts call.
make bin/cpphs
