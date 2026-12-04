# GHC 6.10.4's compiler as C: mhs compiles ghc/Main.hs and every module it
# imports in one process (no -C cache: mhs 0.17 takes hours to save one this
# big) and writes the whole program as one C file, the combinator code and
# the program's FFI table. ghc.nix links it.
#
# The cpp defines are those of a stage-1 build by a 6.10 GHC: every version
# conditional takes its newest branch. No native code generator, no GHCi.
# The search path puts shims/ first (shadowing ../common/shims and 6.2.2's
# GHC shims), then the .hs-boot files, the compiler's directories, ghc/ and
# the libraries the compiler uses from the tree, and last 6.2.2's Haskell 98
# shims.
{ stdenv, mhs, cpphs, tree }:

stdenv.mkDerivation {
  pname = "ghc-6.10.4-mhs-c";
  version = "6.10.4";
  dontUnpack = true;
  nativeBuildInputs = [ mhs cpphs ];
  dontFixup = true;

  buildPhase = ''
    runHook preBuild
    T=${tree}; C=$T/compiler
    hscpp="-D__GLASGOW_HASKELL__=610 -DSTAGE=1 -DOMIT_NATIVE_CODEGEN"
    inc="-i${./shims} -i$T/hsboot -i${../common/shims} -i${../ghc622/shims-ghc}"
    for d in $C/*/; do
      case "$d" in */ghci/|*/nativeGen/|*/stage1/) continue ;; esac
      inc="$inc -i''${d%/}"
    done
    inc="$inc -i$C -i$T/ghc -i$T/libraries/filepath -i$T/libraries/Cabal"
    inc="$inc -i$T/libraries/hpc -i$T/libraries/pretty -i${../ghc622/shims-h98}"
    inc="$inc -I$C -I$C/stage1 -I$T/includes"
    ulimit -s unlimited 2>/dev/null || ulimit -s 4000000
    start=$(date +%s)
    mhs +RTS -K64M -RTS -XCPP $hscpp $inc Main -oghc610.c 2>&1 \
      | grep -v '^Warning: \|^  at line ' || true
    test -s ghc610.c
    echo "ghc610.c: $(wc -c < ghc610.c) bytes in $(( $(date +%s) - start )) s"
    runHook postBuild
  '';

  installPhase = ''
    install -Dm644 ghc610.c $out/ghc610.c
  '';
}
