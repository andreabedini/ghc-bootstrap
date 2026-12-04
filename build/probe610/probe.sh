#!/bin/sh
# Probe: compile GHC 6.10.4's compiler with mhs, one module at a time in
# dependency order, sharing the -C cache (the shape of
# ghc622/tools/probe-ordered.sh, DECISIONS.md D22).
#
#   MHS=/nix/store/...-mhs-0.17.0.0/bin/mhs sh build/probe610/probe.sh <label>
#
# Inputs, all under build/probe610 (see prepare.sh):
#   ghc-6.10.4/   the tree, configured; Config.hs, primop tables, Parser.y,
#                 Fingerprint.hs generated; parsers and lexers regenerated
#                 with happy (no flags) and alex (no -g)
#   order-6.10.4.txt  the module order (ORDER= picks another) from 6.10.4's own ghc -M
#   hsboot/       the tree's .lhs-boot files as .hs-boot
#   shims610/     shims for 6.10.4 (searched first)
# Writes build/probe610/probe-<label>.tsv (STATUS \t module \t message).
#
# Defines: __GLASGOW_HASKELL__=610, so every version conditional takes its
# newest branch (Control.Exception, GHC.IOBase); STAGE=1;
# OMIT_NATIVE_CODEGEN; GHCI undefined. ghc_boot_platform.h (from HsVersions.h)
# gives the platform macros.
set -u
R="${GHC_BOOTSTRAP_ROOT:?run under mise from the repo}"
P="$R/build/probe610"
MHS="${MHS:?set MHS to the mhs binary}"
LABEL="$1"
T="$P/ghc-6.10.4"
C="$T/compiler"

. "$P/flags.sh"

W="$P/work-$LABEL"
[ "${FRESH:-1}" = 1 ] && rm -rf "$W"
mkdir -p "$W" && cd "$W" || exit 1
OUT="$P/probe-$LABEL.tsv"
[ "${FRESH:-1}" = 1 ] && : > "$OUT"

run() {
  timeout "${MODTIMEOUT:-600}" "$MHS" ${MHSRTS:-+RTS -K64M -RTS} -C -c -XCPP $HSCPP $INC "$1" 2>&1
}
while read -r m; do
  [ -n "$m" ] || continue
  grep -q "	$m	" "$OUT" 2>/dev/null && continue
  start=$(date +%s)
  raw=$(run "$m"); rc=$?
  out=$(printf '%s' "$raw" | grep -v '^Warning: \|^  at line ' | tr '\n' ' ')
  # A corrupt cache (an earlier kill mid-write) fails every module: retry
  # once from the last good copy.
  case "$out" in *"LZMA"*)
    if [ -f .mhscache.good ]; then cp .mhscache.good .mhscache
      raw=$(run "$m"); rc=$?
      out=$(printf '%s' "$raw" | grep -v '^Warning: \|^  at line ' | tr '\n' ' ')
    fi ;;
  esac
  secs=$(( $(date +%s) - start ))
  case "$rc" in
    0)   printf 'OK\t%s\t%ss\n' "$m" "$secs" >> "$OUT"; cp .mhscache .mhscache.good 2>/dev/null ;;
    124) printf 'TIMEOUT\t%s\tkilled after %ss\n' "$m" "${MODTIMEOUT:-600}" >> "$OUT"
         # the kill can leave the cache half-written
         [ -f .mhscache.good ] && cp .mhscache.good .mhscache ;;
    *)   printf 'FAIL\t%s\t%s\n' "$m" \
           "$(printf '%s' "$out" | sed 's|.*uncaught exception: ||' | cut -c1-400)" >> "$OUT" ;;
  esac
done < "$P/${ORDER:-order-6.10.4.txt}"
echo "done $LABEL: $(grep -c '^OK' "$OUT") OK / $(wc -l < "$OUT") total"
