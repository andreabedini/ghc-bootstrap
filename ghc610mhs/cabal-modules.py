#!/usr/bin/env python3
"""The exposed modules of a .cabal file's Library section, one per line, as
GHC 6.10.4's libraries write them: every exposed-modules field, under
`if impl(ghc)` or not (these libraries only condition on GHC, and the
fields under `if os(windows)` name no modules).

    python3 cabal-modules.py foo.cabal
"""
import re
import sys

mods, inside = [], False
for line in open(sys.argv[1], encoding="utf-8"):
    code = line.split("--", 1)[0]
    if re.match(r"^\s*exposed-modules\s*:", code, re.I):
        inside = True
        code = code.split(":", 1)[1]
    elif re.match(r"^\s*([A-Za-z-]+\s*:|if\b|else\b|[{}])", code):
        inside = False
    if inside:
        mods += re.findall(r"[A-Z][A-Za-z0-9_]*(?:\.[A-Z][A-Za-z0-9_]*)*", code)
print("\n".join(mods))
