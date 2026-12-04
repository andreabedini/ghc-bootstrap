#!/bin/sh
# Link GHC 6.10.4's compiler, compiled by mhs, into a binary.
#
#   MHS=... sh build/probe610/link.sh [hs|cc|all]     (default: all)
#
#  hs : mhs -o ghc610.c  whole-program C of ghc/Main.hs, reading work-cr's
#       -C cache and never writing it (as main.sh), ~15 min.
#  cc : ghc610.c + the MicroHs runtime of $MHS (with the two array GC
#       fixes) + cbits610.c and 6.10.4's own md5.c and WCsubst.c -> ghc610.
#       rtconf/config.h is the runtime's unix config with WANT_OVERFLOW 0:
#       GHC's Haskell counts on wrap-around Int (as build/ghc622-mhs/build.sh).
set -u
R="${GHC_BOOTSTRAP_ROOT:?}"; P="$R/build/probe610"; T="$P/ghc-6.10.4"; C="$T/compiler"
MHS="${MHS:?set MHS to the mhs binary}"
M="$(dirname "$(dirname "$MHS")")"
W="$P/work-cr"
. "$P/flags.sh"
step=${1:-all}
ulimit -s unlimited 2>/dev/null || ulimit -s 65536

if [ "$step" = hs ] || [ "$step" = all ]; then
  echo "== mhs -o ghc610.c  ($(date))"
  cd "$W" || exit 1
  start=$(date +%s)
  "$MHS" +RTS -K64M -RTS -CR -XCPP $HSCPP $INC Main -o"$W/ghc610.c" 2>&1 \
    | grep -v '^Warning: \|^  at line ' || true
  [ -s "$W/ghc610.c" ] || { echo "no ghc610.c"; exit 1; }
  echo "== ghc610.c: $(wc -c < "$W/ghc610.c") bytes, $(( $(date +%s) - start )) s"
fi

if [ "$step" = cc ] || [ "$step" = all ]; then
  echo "== cc  ($(date))"
  mkdir -p "$W/rtconf"
  sed 's/^#define WANT_OVERFLOW 1/#define WANT_OVERFLOW 0  \/* GHC needs wrap-around Int *\//' \
      "$M/src/runtime/unix/config.h" > "$W/rtconf/config.h"
  # mhs 0.17's runtimeFFI (src/MicroHs/FFI.hs) claims the runtime has
  # peek_/poke_ char, schar, uchar, short and ushort, so mhs leaves them out
  # of the program's imp_table, but eval.c defines those wrappers without
  # entering them in its ffi_table ("ERR: FFI unknown poke_char"). Enter
  # them in the program's table.
  if ! grep -q 'mhs_poke_char' "$W/ghc610.c"; then
    ents=""; decls=""
    for t in char schar uchar short ushort; do
      decls="$decls from_t mhs_peek_$t(int); from_t mhs_poke_$t(int);"
      ents="$ents{ \"peek_$t\", 1, mhs_peek_$t},\\n{ \"poke_$t\", 2, mhs_poke_$t},\\n"
    done
    sed -i "s|^static const struct ffi_entry imp_table\[\] = {\$|$decls\\nstatic const struct ffi_entry imp_table[] = {\\n$ents|" "$W/ghc610.c"
  fi
  # 6.10.4's helpers against its own HsFFI.h, apart from the runtime's.
  cc -c -O2 -w -I"$T/includes" -I"$C/utils" "$C/utils/md5.c" -o "$W/md5.o" || exit 1
  cc -c -O2 -w -I"$T/libraries/base/include" "$T/libraries/base/cbits/WCsubst.c" -o "$W/WCsubst.o" || exit 1
  cc -w -O3 -I"$W/rtconf" -I"$M/src/runtime" -I"$M/src/runtime/unix" -D__MHS__ \
     -include "$P/cbits610.h" \
     "$M/src/runtime/main.c" "$M/src/runtime/eval.c" "$P/cbits610.c" \
     "$W/ghc610.c" "$W/md5.o" "$W/WCsubst.o" \
     -lm -o "$W/ghc610" || exit 1
  ls -la "$W/ghc610"
fi
