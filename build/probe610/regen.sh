#!/bin/sh
# Regenerate 6.10.4's compiler parsers and lexers as portable Haskell
# (happy with no flags, alex without -g), for mhs.
set -eu
HAPPY=${HAPPY:?}; ALEX=${ALEX:?}
C=$(cd "$(dirname "$0")" && pwd)/ghc-6.10.4/compiler
mkdir -p "$C/../../shipped"
for y in parser/Parser.y parser/ParserCore.y parser/HaddockParse.y cmm/CmmParse.y main/ParsePkgConf.y; do
  [ -f "$C/$y.source" ] && cp "$C/$y.source" "$C/$y"
  hs=${y%.y}.hs; [ -f "$C/$hs" ] && cp -n "$C/$hs" "$C/../../shipped/$(basename "$hs")" || true
  "$HAPPY" "$C/$y" -o "$C/$hs"
done
for x in parser/Lexer.x parser/HaddockLex.x cmm/CmmLex.x; do
  cp "$C/$x.source" "$C/$x"
  hs=${x%.x}.hs; [ -f "$C/$hs" ] && cp -n "$C/$hs" "$C/../../shipped/$(basename "$hs")" || true
  "$ALEX" "$C/$x" -o "$C/$hs"
done
