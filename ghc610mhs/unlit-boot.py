#!/usr/bin/env python3
"""Write each .lhs-boot of a GHC tree as a .hs-boot in an out directory
(mhs looks only for .hs-boot). Prose becomes blank lines, so line numbers hold."""
import os, sys
tree, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
for root, _, files in os.walk(tree):
    for f in files:
        p = os.path.join(root, f)
        if f.endswith('.lhs-boot'):
            lines, inside = [], False
            for l in open(p, encoding='utf-8', errors='surrogateescape'):
                if l.startswith('\\begin{code}'): inside = True; lines.append('\n'); continue
                if l.startswith('\\end{code}'): inside = False; lines.append('\n'); continue
                if inside: lines.append(l)
                elif l.startswith('>'): lines.append(' ' + l[1:])
                else: lines.append('\n')
            open(os.path.join(out, f[:-len('.lhs-boot')] + '.hs-boot'), 'w', encoding='utf-8', errors='surrogateescape').writelines(lines)
        elif f.endswith('.hs-boot'):
            open(os.path.join(out, f), 'w').write(open(p).read())
