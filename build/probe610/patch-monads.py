#!/usr/bin/env python3
"""Give every Monad instance in the named files the Functor and Applicative
instances that base >= 4.8 (and MicroHs) require, and move a `fail` method
out of the Monad instance into a MonadFail instance; a monad without its own
`fail` gets the Haskell 98 default, `fail s = error s`.

The added instances are defined through the Monad instance (fmap via >>=,
pure = return), so they mean what the 2009 code meant. Idempotent: a file
that already has an instance for the type is left alone for that class.

    patch-monads.py FILE...
"""
import re, sys

HEAD = re.compile(r'^instance\s+(?P<ctx>(?:\([^)]*\)|[^=\n]*?)\s*=>\s*)?Monad\s+(?P<ty>\([^)]*\)|[A-Z]\w*)\s+where\s*$')


def tyname(ty):
    return ty.strip('()').split()[0]


def has_instance(lines, cls, name):
    pat = re.compile(r'^instance\b[^\n]*\b' + cls + r'\s+\(?' + re.escape(name) + r'\b')
    return any(pat.match(l) for l in lines)


def patch(path):
    lines = open(path, encoding='utf-8', errors='surrogateescape').read().split('\n')
    out, i, changed = [], 0, []
    while i < len(lines):
        m = HEAD.match(lines[i])
        if not m:
            out.append(lines[i]); i += 1; continue
        ctx = (m.group('ctx') or '').strip()
        ctx = ctx + ' ' if ctx else ''
        ty, name = m.group('ty'), tyname(m.group('ty'))
        # the instance body: following lines that are blank or indented
        j = i + 1
        while j < len(lines) and (lines[j].strip() == '' or lines[j][:1] in ' \t'):
            j += 1
        body = lines[i + 1:j]
        # pull a fail method (its first line and any more-indented lines after it)
        fail, rest, k = [], [], 0
        while k < len(body):
            l = body[k]
            mm = re.match(r'^(\s+)fail\b', l)
            if mm and not fail:
                ind = len(mm.group(1).expandtabs())
                fail.append(l); k += 1
                while k < len(body) and body[k].strip() and len(body[k]) - len(body[k].lstrip()) > 0 \
                        and len(body[k].expandtabs()) - len(body[k].expandtabs().lstrip()) > ind:
                    fail.append(body[k]); k += 1
                continue
            rest.append(l); k += 1
        add = []
        if not has_instance(lines, 'Functor', name):
            add.append(f'instance {ctx}Functor {ty} where {{ fmap f m = m >>= \\x -> return (f x) }}')
        if not has_instance(lines, 'Applicative', name):
            add.append(f'instance {ctx}Applicative {ty} where {{ pure x = return x; mf <*> mx = mf >>= \\f -> mx >>= \\x -> return (f x) }}')
        if fail:
            add.append(f'instance {ctx}MonadFail {ty} where')
            add.extend(fail)
        elif not has_instance(lines, 'MonadFail', name):
            # Haskell 98's Monad class defaulted fail to error
            add.append(f'instance {ctx}MonadFail {ty} where {{ fail s = error s }}')
        if add:
            changed.append(name)
        out.extend(add)
        out.append(lines[i])
        out.extend(rest)
        i = j
    if changed:
        open(path, 'w', encoding='utf-8', errors='surrogateescape').write('\n'.join(out))
        print(f'{path}: {", ".join(changed)}')


for p in sys.argv[1:]:
    patch(p)
