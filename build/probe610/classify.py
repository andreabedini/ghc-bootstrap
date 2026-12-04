#!/usr/bin/env python3
"""Split a probe TSV's failures into a module's own errors and errors it
inherits from a dependency that failed (mhs recompiles an uncached failed
dependency and reports that module's error).

    build/probe610/classify.py build/probe610/probe-run1.tsv
"""
import collections, re, sys

rows = [l.rstrip('\n').split('\t', 2) for l in open(sys.argv[1]) if l.strip()]
own, inherited, cause = [], [], collections.Counter()
for status, mod, msg in rows:
    if status == 'OK':
        continue
    m = re.search(r'/([A-Za-z0-9_]+)\.(?:l?hs|hs-boot)[:"]', msg)
    where = m.group(1) if m else None
    if status == 'FAIL' and where and where != mod:
        inherited.append((mod, where))
        cause[where] += 1
    else:
        own.append((status, mod, msg))

ok = sum(1 for r in rows if r[0] == 'OK')
print(f"{ok} OK, {len(own)} failing on their own, {len(inherited)} blocked by a dependency, of {len(rows)}")
print("\nOwn failures:")
for status, mod, msg in own:
    msg = re.sub(r'^\S*/', '', msg)
    msg = re.sub(r'\s+\|.*', '', msg)
    print(f"  {status:7} {mod:22} {msg[:150]}")
print("\nModules blocked, by the failing dependency:")
for where, n in cause.most_common():
    print(f"  {n:4}  {where}")
