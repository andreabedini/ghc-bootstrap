#!/bin/sh
# Compile the whole 6.10.4 compiler with mhs from ghc/Main.hs in one process,
# reading the -C cache in work-cr but never writing it: mhs 0.17 takes hours
# to save a cache this big, while the compile itself takes minutes. mhs stops
# at the first error, which this prints with how far it got.
#   MHS=... sh build/probe610/main.sh
set -u
R="${GHC_BOOTSTRAP_ROOT:?}"; P="$R/build/probe610"
start=$(date +%s)
CACHEFLAG=-CR MODTIMEOUT="${MODTIMEOUT:-3000}" sh "$P/one.sh" cr -v Main > "$P/main.log" 2>&1
echo "secs=$(( $(date +%s) - start )) modules=$(grep -c 'importing done' "$P/main.log")"
grep -o "[^ ]*\.l\?hs[-a-z]*:[0-9]*:[0-9]*: error: .*" "$P/main.log" | sed "s|^.*\/||" | head -3 | cut -c1-300
grep -A3 "error:" "$P/main.log" | tail -3 | cut -c1-200
