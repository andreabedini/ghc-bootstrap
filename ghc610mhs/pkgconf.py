#!/usr/bin/env python3
"""An installed package description in ghc-pkg's input form (`field: values`,
as rts/package.conf.in is after cpp) to the Show form of Cabal 1.6's
InstalledPackageInfo, one entry of the package.conf that GHC 6.10.4 reads
(compiler/main/ParsePkgConf.y). It stands in for ghc-pkg, which nothing here
builds.

    python3 pkgconf.py < description > entry
"""
import re
import sys

LISTS = [  # (input field, Show field), in InstalledPackageInfo's order
    ("exposed-modules", "exposedModules"), ("hidden-modules", "hiddenModules"),
    ("import-dirs", "importDirs"), ("library-dirs", "libraryDirs"),
    ("hs-libraries", "hsLibraries"), ("extra-libraries", "extraLibraries"),
    ("extra-ghci-libraries", "extraGHCiLibraries"),
    ("include-dirs", "includeDirs"), ("includes", "includes"),
    ("hugs-options", "hugsOptions"), ("cc-options", "ccOptions"),
    ("ld-options", "ldOptions"), ("framework-dirs", "frameworkDirs"),
    ("frameworks", "frameworks"), ("haddock-interfaces", "haddockInterfaces"),
    ("haddock-html", "haddockHTMLs"),
]


def fields(text):
    out, cur = {}, None
    for line in text.splitlines():
        if not line.strip():
            continue
        m = re.match(r"^([A-Za-z-]+):(.*)$", line)
        if m and not line[0].isspace():
            cur = m.group(1).lower()
            out[cur] = m.group(2)
        elif cur is not None:
            out[cur] += " " + line
    return out


def items(value):
    """A list value: quoted strings or bare words, separated by commas
    and/or white space."""
    return [m.group(1) if m.group(1) is not None else m.group(2)
            for m in re.finditer(r'"((?:[^"\\]|\\.)*)"|([^\s,"]+)', value)]


def show_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def show_list(xs):
    return "[" + ",".join(show_str(x) for x in xs) + "]"


def pkgid(s):
    name, ver = s.rsplit("-", 1)
    return ('PackageIdentifier {pkgName = PackageName %s, pkgVersion = '
            'Version {versionBranch = [%s], versionTags = []}}'
            % (show_str(name), ",".join(str(int(v)) for v in ver.split("."))))


def main():
    f = fields(sys.stdin.read())
    name, version = f["name"].strip(), f["version"].strip()
    parts = ["package = " + pkgid(name + "-" + version),
             "license = " + (f.get("license", "BSD3").strip() or "BSD3"),
             "exposed = " + (f.get("exposed", "True").strip() or "True")]
    for src, dst in LISTS:
        parts.append(dst + " = " + show_list(items(f.get(src, ""))))
    deps = items(f.get("depends", ""))
    parts.append("depends = [" + ",".join(pkgid(d) for d in deps) + "]")
    print("InstalledPackageInfo {" + ", ".join(parts) + "}")


main()
