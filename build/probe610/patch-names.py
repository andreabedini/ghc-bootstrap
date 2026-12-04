#!/usr/bin/env python3
"""Two name-level fixes for GHC 6.10.4's sources under mhs 0.17. Idempotent.

    patch-names.py DIR...

1. `f.g` becomes `f . g`. MicroHs lexes a `.` between a lowercase name and a
   lowercase letter as record-dot field selection (OverloadedRecordDot), so
   `not.wayRTSOnly` asks for a HasField instance. The same goes for a `.`
   after a string literal or a closing bracket: `expectJust "link".hm_linkable`. The same fix as 6.2.2's
   series patch 0015, but string literals, comments and cpp lines are left
   alone, and in .lhs files only the code blocks are touched.

2. Modern base's Prelude exports Semigroup's (<>), Functor's (<$>) and
   Applicative's (<*>), and List (our H98 shim) Data.List's singleton;
   Pretty, Outputable, HughesPJ, MonadUtils, MkZipCfg and Util define their
   own, and a module that uses one gets an ambiguous name. Every module that mentions one gets
   it hidden from the Prelude: an existing `import Prelude hiding (...)` is
   extended, otherwise `import Prelude hiding (...)` goes before the first
   import. (6.2.2 does this in HsVersions.h, but most of 6.10.4's modules
   that use (<>) do not include it.)
"""
import os, re, sys

# names modern base's Prelude exports that GHC 6.10.4 defines for itself
WORDS = ('singleton',)

EXTS = ('.hs', '.lhs', '.hs-boot', '.lhs-boot', '.y', '.x', '.y.pp', '.y.source', '.x.source')
IDCH = re.compile(r"[\w']")


def code_spans(s, literate):
    """(start, end) offsets of the Haskell code in s."""
    if not literate:
        return [(0, len(s))]
    spans, pos = [], 0
    for m in re.finditer(r'^\\begin\{code\}\n(.*?)^\\end\{code\}', s, re.M | re.S):
        spans.append((m.start(1), m.end(1)))
    return spans


def respace(code):
    """Space every `lower.lower` composition dot outside strings/comments."""
    out, i, n, depth = [], 0, len(code), 0
    bol = True
    while i < n:
        c = code[i]
        if depth:                                   # inside {- -}
            if code.startswith('{-', i): depth += 1; out.append('{-'); i += 2; continue
            if code.startswith('-}', i): depth -= 1; out.append('-}'); i += 2; continue
            out.append(c); i += 1; bol = c == '\n'; continue
        if bol and c == '#':                        # cpp line, with continuations
            j = i
            while True:
                k = code.find('\n', j)
                if k < 0: k = n; break
                if code[k - 1] != '\\': break
                j = k + 1
            out.append(code[i:k]); i = k; bol = False; continue
        bol = c == '\n'
        if code.startswith('{-', i):
            depth = 1; out.append('{-'); i += 2; continue
        if code.startswith('--', i) and not re.match(r'--+[!#$%&*+./<=>?@\\^|~:]', code[i:]):
            k = code.find('\n', i); k = n if k < 0 else k
            out.append(code[i:k]); i = k; continue
        if c == '"':                                # string, gaps included
            j = i + 1
            while j < n and code[j] != '"':
                j += 2 if code[j] == '\\' else 1
            out.append(code[i:j + 1]); i = j + 1
            if dot_field(code, i): out.append(' . '); i += 1
            continue
        if c == "'" and (i == 0 or not IDCH.match(code[i - 1])):
            m = re.match(r"'(?:\\[^']+|[^'\\])'", code[i:])
            if m: out.append(m.group(0)); i += len(m.group(0)); continue
        if c.isdigit():
            m = re.match(r"[0-9][\w.']*", code[i:])
            out.append(m.group(0)); i += len(m.group(0)); continue
        if c.isalpha() or c == '_':
            # a qualified name is a chain of conids joined by dots
            m = re.match(r"(?:[A-Z][\w']*\.)*[A-Za-z_][\w']*", code[i:])
            w = m.group(0); out.append(w); i += len(w)
            last = w.rsplit('.', 1)[-1]
            if (last[0].islower() or last[0] == '_') and code.startswith('.', i) \
                    and i + 1 < n and (code[i + 1].islower() or code[i + 1] == '_'):
                out.append(' . '); i += 1
            continue
        out.append(c); i += 1
        if c in ')]' and dot_field(code, i): out.append(' . '); i += 1
    return ''.join(out)


def dot_field(code, i):
    """A `.` at i that mhs would read as record-dot: followed by a lowercase
    name, right after an expression that ends in a string or a bracket."""
    return code.startswith('.', i) and i + 1 < len(code) and \
        (code[i + 1].islower() or code[i + 1] == '_')


def strip_noncode(code):
    """code with strings and comments blanked, for searching for operators."""
    code = re.sub(r'\{-.*?-\}', ' ', code, flags=re.S)
    code = re.sub(r'"(?:\\.|[^"\\\n])*"', '""', code)
    code = re.sub(r'--[^\n!#$%&*+./<=>?@\\^|~:][^\n]*|--$', ' ', code, flags=re.M)
    return code


def hide_prelude(code):
    plain = strip_noncode(code)
    sym = r'[!#$%&*+./<=>?@\\^|~:-]'
    want = ['(' + op + ')' for op in ('<>', '<$>')
            if re.search(r'(?<!' + sym + ')' + re.escape(op) + r'(?!' + sym + ')', plain)]
    # (<*>) only where MkZipCfg's is meant: elsewhere it is Applicative's,
    # used by the instances patch-monads.py adds
    if re.search(r'^import\s+(qualified\s+)?MkZipCfg(Cmm)?\b|^\(<\*>\)\s*::', plain, re.M):
        want.append('(<*>)')
    want += [w for w in WORDS if re.search(r"(?<![\w'.])" + w + r"(?![\w'])", plain)]
    if not want:
        return code
    m = re.search(r'^import\s+Prelude\s+hiding\s*\(', code, re.M)
    if m:
        # extend the existing hiding list
        j, depth = m.end(), 1
        while depth:
            depth += {'(': 1, ')': -1}.get(code[j], 0); j += 1
        lst = code[m.end():j - 1]
        have = set(x.strip() for x in lst.split(','))
        add = [w for w in want if w not in have]
        if not add:
            return code
        return code[:j - 1] + ', ' + ', '.join(add) + code[j - 1:]
    if re.search(r'^import\s+(qualified\s+)?Prelude\b', code, re.M) or \
            re.search(r'\{-#\s*(?:LANGUAGE|OPTIONS\w*)[^#]*\bNoImplicitPrelude|-fno-implicit-prelude', code):
        print('  explicit Prelude import, left alone', file=sys.stderr)
        return code
    if 'mhs: hide Prelude' in code:
        return code
    # the first import outside any cpp conditional
    m, depth = None, 0
    for mm in re.finditer(r'^(#\s*(?:if|endif)|import\b)', code, re.M):
        t = mm.group(1)
        if t.startswith('#'):
            depth += 1 if re.match(r'#\s*if', t) else -1
        elif depth == 0:
            m = mm; break
    if not m:
        return code
    line = 'import Prelude hiding (' + ', '.join(want) + \
        ')  -- mhs: hide Prelude\'s, the module uses its own\n'
    return code[:m.start()] + line + code[m.start():]


def patch(path):
    s = open(path, encoding='utf-8', errors='surrogateescape').read()
    lit = path.endswith(('.lhs', '.lhs-boot'))
    out, last = [], 0
    for a, b in code_spans(s, lit):
        out.append(s[last:a]); out.append(respace(s[a:b])); last = b
    out.append(s[last:])
    t = ''.join(out)
    # the hiding import goes in the first code span that has an import
    spans = code_spans(t, lit)
    for a, b in spans:
        if re.search(r'^import\b', t[a:b], re.M):
            whole = ''.join(t[x:y] for x, y in spans)
            if strip_noncode(whole) != strip_noncode(t[a:b]):
                # operators used in later blocks count too
                h = hide_prelude(t[a:b] + '\n' + whole)
                h = h[:len(h) - len(whole) - 1]
            else:
                h = hide_prelude(t[a:b])
            t = t[:a] + h + t[b:]
            break
    if t != s:
        open(path, 'w', encoding='utf-8', errors='surrogateescape').write(t)
        print('patched', path)


for d in sys.argv[1:]:
    for root, dirs, files in os.walk(d):
        dirs[:] = [x for x in dirs if x not in ('ghci', 'nativeGen', 'stage1', 'stage2', 'tests')]
        for f in sorted(files):
            if f.endswith(EXTS):
                patch(os.path.join(root, f))
