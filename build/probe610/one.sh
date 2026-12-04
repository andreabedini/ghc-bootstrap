#!/bin/sh
# Compile one module with probe.sh's flags against an existing work
# directory's -C cache and print mhs's whole output (for iterating on a
# failure without rerunning the probe).
#   MHS=... sh build/probe610/one.sh <label> [mhs flags...] <Module>
set -u
R="${GHC_BOOTSTRAP_ROOT:?}"; P="$R/build/probe610"; T="$P/ghc-6.10.4"; C="$T/compiler"
. "$P/flags.sh"
L=$1; shift
cd "$P/work-$L" || exit 1
timeout "${MODTIMEOUT:-900}" "$MHS" +RTS -K64M -RTS ${CACHEFLAG:--C} -c -XCPP $HSCPP $INC "$@" 2>&1 | grep --line-buffered -v '^Warning: \|^  at line '
