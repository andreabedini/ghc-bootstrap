#!/usr/bin/env python3
"""Source-level fixes for GHC 6.10.4's compiler under mhs 0.17, each a place
where the code relied on GHC's lexer or cpp rather than on Haskell 2010.
Idempotent.

    patch-syntax.py <compiler dir>
"""
import os, re, sys

C = sys.argv[1]


def edit(rel, fn):
    p = os.path.join(C, rel)
    s = open(p, encoding='utf-8', errors='surrogateescape').read()
    t = fn(s)
    if t != s:
        open(p, 'w', encoding='utf-8', errors='surrogateescape').write(t)
        print('patched', rel)


# 1. GLOBAL_VAR expands to a line starting with {-# NOINLINE v #-};. GHC lexes
#    the pragma as a token in column 0, which closes a preceding do block; mhs
#    skips it like a comment, so the line's first token is the ';' and the
#    declaration joins the previous function's do block. Put the pragma last,
#    with no ';' after it: mhs rejects `{-# NOINLINE v #-};` as a module's
#    last declaration ("found } layout").
def global_var(s):
    return s.replace(
        '#define GLOBAL_VAR(name,value,ty)  \\\n'
        '{-# NOINLINE name #-};             \\\n'
        'name :: IORef (ty);                \\\n'
        'name = Util.global (value);\n',
        '#define GLOBAL_VAR(name,value,ty)  \\\n'
        'name :: IORef (ty);                \\\n'
        'name = Util.global (value);        \\\n'
        '{-# NOINLINE name #-}\n')
edit('HsVersions.h', global_var)


# 2. A string continued on the next line without the opening '\' of a string
#    gap: valid only because GHC's cpp -traditional joins backslash-newline.
edit('main/GHC.hs', lambda s: s.replace(
    'not found in\\\n                           module dependency graph"',
    'not found in\\\n                           \\module dependency graph"'))
edit('coreSyn/MkExternalCore.lhs', lambda s: re.sub(
    r'("MkExternalCore: newtype tcon\\\n)(\s*)(?![\s\\])', r'\1\2\\', s))


# 3. {-#SOURCE#-} without spaces: mhs does not see the SOURCE pragma.
# 4. \begin{code} / \end{code} followed by blanks: mhs's unlit wants them bare.
for root, _, files in os.walk(C):
    for f in files:
        if f.endswith(('.hs', '.lhs', '.hs-boot', '.lhs-boot', '.y.source', '.x.source')):
            rel = os.path.relpath(os.path.join(root, f), C)
            edit(rel, lambda s: re.sub(r'\{-#\s*SOURCE\s*#-\}', '{-# SOURCE #-}', s))
            if f.endswith(('.lhs', '.lhs-boot')):
                edit(rel, lambda s: re.sub(r'^(\\(?:begin|end)\{code\})[ \t]+$', r'\1', s, flags=re.M))


# 5. `do` with its explicit '{' on a later, less indented line. GHC opens the
#    block; under the Haskell 2010 layout rule the '{' line first closes the
#    enclosing case alternatives. Put the '{' on the do line.
def brace_up(s):
    return re.sub(r'(\bdo)([ \t]*(?:--[^\n]*)?)\n((?:[ \t]*\n)*)([ \t]*)\{', lambda m: m.group(1) + ' {' + m.group(2) + '\n' + m.group(3) + m.group(4) + ' ', s)
edit('rename/RnEnv.lhs', brace_up)
edit('typecheck/TcTyFuns.lhs', brace_up)
