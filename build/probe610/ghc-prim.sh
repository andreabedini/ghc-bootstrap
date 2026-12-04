#!/bin/sh
# Compile ghc-prim with the mhs-built GHC 6.10.4 (link.sh's work-cr/ghc610):
# each module to C (-C -O, one-shot in import order; --make refuses -C),
# then each .hc to an object through the driver, which runs gcc.
#   sh build/probe610/ghc-prim.sh
#
# The topdir work-cr/topdir holds only package.conf, with the rts package
# (the tree's includes and rts dirs, as rts/package.conf.in has them before
# installation), which CodeOutput needs for the .hc's #includes, and an
# empty extra-gcc-opts.
set -u
R="${GHC_BOOTSTRAP_ROOT:?}"; P="$R/build/probe610"; T="$P/ghc-6.10.4"
W="$P/work-cr"; G="$W/ghc610"; TOP="$W/topdir"
mkdir -p "$TOP"
cat > "$TOP/package.conf" <<EOF
[InstalledPackageInfo {package = PackageIdentifier {pkgName = PackageName "rts", pkgVersion = Version {versionBranch = [1,0], versionTags = []}}, license = BSD3, exposed = True, exposedModules = [], hiddenModules = [], importDirs = [], libraryDirs = ["$T/rts"], hsLibraries = ["HSrts"], extraLibraries = ["m","gmp","dl","rt"], extraGHCiLibraries = [], includeDirs = ["$T/includes","$T/rts"], includes = ["Stg.h"], hugsOptions = [], ccOptions = [], ldOptions = [], frameworkDirs = [], frameworks = [], haddockInterfaces = [], haddockHTMLs = [], depends = []}]
EOF
: > "$TOP/extra-gcc-opts"
L="$W/lib/ghc-prim"
rm -rf "$L"; mkdir -p "$W/lib"; cp -r "$T/libraries/ghc-prim" "$L"
cd "$L" || exit 1
for m in Generics Bool Ordering Tuple Unit Types PrimopWrappers IntWord32 IntWord64; do
  s=$(date +%s)
  "$G" -B"$TOP" -C -O -package-name ghc-prim -XCPP -XMagicHash -XForeignFunctionInterface \
    -XUnliftedFFITypes -XUnboxedTuples -XEmptyDataDecls -XNoImplicitPrelude \
    "GHC/$m.hs" > "GHC/$m.log" 2>&1 || { echo "GHC.$m: -C failed"; tail -5 "GHC/$m.log"; exit 1; }
  "$G" -B"$TOP" -c "GHC/$m.hc" -o "GHC/$m.o" >> "GHC/$m.log" 2>&1 || { echo "GHC.$m: gcc failed"; exit 1; }
  echo "GHC.$m: $(( $(date +%s) - s ))s, $(wc -c < "GHC/$m.hc") bytes hc, $(wc -c < "GHC/$m.o") bytes o"
done
